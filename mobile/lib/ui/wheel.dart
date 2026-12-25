import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../native/haptics.dart';
import '../native/sounds.dart';
import 'theme.dart';

/// The web app's wheel (`.pk-c`, `pkDrum` in js/app.js), drawn the same way on every phone: 36 pt rows on a flat
/// drum. Rows within three of the middle fade (1 − .24 a row), shrink (1 − .045 a row) and tilt 15° a row away
/// under a 260 pt perspective; the top and bottom fade out (mask 32 % to 68 %). One grey band behind all the
/// columns marks the choice ([WheelBox]). A flick coasts and comes to rest exactly on a row; a tap on a row glides
/// to it. It keeps one scroll controller for its whole life: every pick redraws the screen around the wheel, and a
/// wheel handed a new controller on each redraw stops between two rows (Tengbo's recording, 27 Nov 2026). When
/// [index] changes from outside while the wheel is still, it jumps there.
class KeptPicker extends StatefulWidget {
  final int index;
  final double itemExtent;
  final bool looping;
  final ValueChanged<int> onSelectedItemChanged;
  final List<Widget> children;

  /// Called once the wheel has come to rest.
  final VoidCallback? onRest;
  const KeptPicker({
    super.key,
    required this.index,
    required this.onSelectedItemChanged,
    required this.children,
    this.itemExtent = rowH,
    this.looping = false,
    this.onRest,
  });

  /// The web app's PKH.
  static const rowH = 36.0;
  @override
  State<KeptPicker> createState() => KeptPickerState();
}

class KeptPickerState extends State<KeptPicker> {
  late final FixedExtentScrollController controller = FixedExtentScrollController(initialItem: _clamp(widget.index));

  int _clamp(int i) => widget.children.isEmpty ? 0 : (widget.looping ? i % widget.children.length : i.clamp(0, widget.children.length - 1));

  /// The row in the middle right now (0 to n − 1).
  int get shown {
    final n = widget.children.length;
    if (!controller.hasClients || n == 0) return _clamp(widget.index);
    return widget.looping ? controller.selectedItem % n : controller.selectedItem.clamp(0, n - 1);
  }

  bool get moving => controller.hasClients && controller.position.isScrollingNotifier.value;

  /// Glide to row [i] the short way round (the web app's pkRun at 190 ms).
  void glideTo(int i) {
    if (!controller.hasClients) return;
    final n = widget.children.length, want = _clamp(i);
    final at = widget.looping ? controller.selectedItem - shown + want : want;
    if (at == controller.selectedItem) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      controller.jumpToItem(at);
    } else {
      controller.animateToItem(at, duration: Duration(milliseconds: 260 + 20 * math.min((at - controller.selectedItem).abs(), n)), curve: const Cubic(.16, 1, .3, 1));
    }
  }

  @override
  void didUpdateWidget(KeptPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!controller.hasClients || widget.children.isEmpty) return;
    final want = _clamp(widget.index);
    if (shown != want && !moving) {
      final at = widget.looping ? controller.selectedItem - shown + want : want;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && controller.hasClients && !moving) controller.jumpToItem(at);
      });
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Widget _row(int i, Widget child, bool still) {
    final ext = widget.itemExtent;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (!controller.hasClients) return;
        controller.animateToItem(i, duration: const Duration(milliseconds: 260), curve: const Cubic(.16, 1, .3, 1));
      },
      child: AnimatedBuilder(
        animation: controller,
        child: SizedBox(height: ext, child: Center(child: child)),
        builder: (context, row) {
          final cur = controller.hasClients ? controller.offset / ext : _clamp(widget.index).toDouble();
          final o = i - cur, a = math.min(o.abs(), 3.0);
          final faded = Opacity(opacity: (1 - a * .24).clamp(0.0, 1.0), child: row);
          if (still) return faded;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 1 / 260)
              ..rotateX(o.clamp(-3.0, 3.0) * 15 * math.pi / 180)
              ..scaleByDouble(1 - a * .045, 1 - a * .045, 1, 1),
            child: faded,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.children.length, still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final ListWheelChildDelegate rows = widget.looping
        ? _Loop((i) => _row(i, widget.children[i % n], still), n)
        : ListWheelChildBuilderDelegate(childCount: n, builder: (c, i) => _row(i, widget.children[i], still));
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x00000000), Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
        stops: [0, .32, .68, 1],
      ).createShader(r),
      child: NotificationListener<ScrollEndNotification>(
        onNotification: (_) {
          widget.onRest?.call();
          return false;
        },
        child: ListWheelScrollView.useDelegate(
          controller: controller,
          itemExtent: widget.itemExtent,
          physics: const FixedExtentScrollPhysics(),
          // a flat drum: the rows keep their 36 pt spacing and only tilt in place, like the web app's
          diameterRatio: 1000,
          perspective: .000001,
          onSelectedItemChanged: (i) {
            // every wheel ticks as it turns (the sound Tengbo picked, 2026-12-07), with the haptic its owner plays
            Sounds.play('tick');
            widget.onSelectedItemChanged(n == 0 ? 0 : (widget.looping ? i % n : i));
          },
          childDelegate: rows,
        ),
      ),
    );
  }
}

class _Loop extends ListWheelChildDelegate {
  final Widget Function(int i) row;
  final int n;
  _Loop(this.row, this.n);
  @override
  int? get estimatedChildCount => null;
  @override
  int trueIndexOf(int index) => index % n;
  @override
  Widget? build(BuildContext context, int index) => n == 0 ? null : row(index);
  @override
  bool shouldRebuild(covariant _Loop oldDelegate) => true;
}

/// The frame every wheel sits in (the web app's `.pk-w`): 180 pt tall, 8 pt in from the sides, with one rounded grey
/// band across all its columns behind the middle row. [flex] sets the columns' widths (the date column is 2.6). With a
/// [unit] (the fasting goal), the numbers end just left of the middle and the unit sits fixed beside them on the band,
/// like the iPhone timer (`.pk-un`, `.pk-u`).
class WheelBox extends StatelessWidget {
  final List<Widget> columns;
  final List<double>? flex;
  final String? unit;
  final Color? band, ink;
  const WheelBox({super.key, required this.columns, this.flex, this.unit, this.band, this.ink});

  /// A wheel row's text: 19 pt, regular, figures of one width (the web app's `.pk-i`).
  static TextStyle text(Palette p, {bool off = false}) =>
      TextStyle(fontSize: 19, fontWeight: FontWeight.w400, height: 1.2, color: off ? p.label3 : p.label, fontFeatures: const [FontFeature.tabularFigures()]);

  /// A row of a wheel with a unit: the number ends 16 pt left of the middle.
  static Widget unitRow(Widget t) => Row(children: [Expanded(child: Align(alignment: Alignment.centerRight, child: t)), const SizedBox(width: 32), const Expanded(child: SizedBox())]);

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return SizedBox(
      height: 180,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Stack(children: [
          Positioned(
            left: 0,
            right: 0,
            top: 72,
            height: 36,
            child: DecoratedBox(key: const ValueKey('wheelBand'), decoration: BoxDecoration(color: band ?? p.fill, borderRadius: BorderRadius.circular(9))),
          ),
          Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < columns.length; i++) Expanded(flex: ((flex?[i] ?? 1) * 10).round(), child: columns[i]),
          ]),
          if (unit != null)
            Positioned(
              left: 0,
              right: 0,
              top: 72,
              height: 36,
              child: IgnorePointer(
                child: Row(children: [
                  const Expanded(child: SizedBox()),
                  Expanded(
                    child: Transform.translate(
                      offset: const Offset(-8, 0),
                      child: Align(alignment: Alignment.centerLeft, child: Text(unit!, style: text(p).copyWith(color: ink))),
                    ),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Brings a row whose wheel has just opened fully into view, like the web app's pkToggle (scrollIntoView, nearest),
/// so nobody has to scroll down to see the wheel they opened (Tengbo, 27 Nov 2026). It looks twice: as the wheel starts
/// to open and once it has finished (the wheel takes .4 s). It only scrolls as far as needed, never past the row's
/// top, and [bottomInset] keeps the wheel above anything floating at the bottom, such as the tab bar.
class RevealOnOpen extends StatefulWidget {
  final bool open;
  final double bottomInset;
  final Widget child;
  const RevealOnOpen({super.key, required this.open, required this.child, this.bottomInset = 0});
  @override
  State<RevealOnOpen> createState() => _RevealOnOpenState();
}

class _RevealOnOpenState extends State<RevealOnOpen> {
  final _timers = <Timer>[];

  @override
  void initState() {
    super.initState();
    if (widget.open) _plan(); // a wheel that appears already open (Custom picked in the plan sheet)
  }

  @override
  void didUpdateWidget(RevealOnOpen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.open && !oldWidget.open) _plan();
  }

  void _plan() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers
      ..clear()
      ..addAll([for (final ms in const [60, 440]) Timer(Duration(milliseconds: ms), _reveal)]);
  }

  void _reveal() {
    if (!mounted || !widget.open) return;
    final box = context.findRenderObject() as RenderBox?, sc = Scrollable.maybeOf(context);
    if (box == null || !box.attached || sc == null) return;
    final vp = sc.context.findRenderObject() as RenderBox?;
    if (vp == null || !vp.attached) return;
    final top = box.localToGlobal(Offset.zero, ancestor: vp).dy, bottom = top + box.size.height;
    final over = math.min(bottom - (vp.size.height - widget.bottomInset), top);
    if (over <= .5) return;
    final pos = sc.position, to = (pos.pixels + over).clamp(pos.minScrollExtent, pos.maxScrollExtent);
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      pos.jumpTo(to);
    } else {
      pos.animateTo(to, duration: const Duration(milliseconds: 350), curve: const Cubic(.16, 1, .3, 1));
    }
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A row with a value that opens its wheel underneath (the web app's pkField): the label, the value in a grey pill
/// that turns a shade darker while open, and the wheel sliding open to 180 pt (.4 s). The opened wheel is brought
/// fully into view. [wheel] builds the wheel itself, usually a [WheelBox].
class PkField extends StatefulWidget {
  final String label, value;
  final WidgetBuilder wheel;
  final bool startOpen;
  final double bottomInset;
  const PkField({super.key, required this.label, required this.value, required this.wheel, this.startOpen = false, this.bottomInset = 0});
  @override
  State<PkField> createState() => PkFieldState();
}

class PkFieldState extends State<PkField> {
  late bool open = widget.startOpen;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context), still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return RevealOnOpen(
      open: open,
      bottomInset: widget.bottomInset,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          expanded: open,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => open = !open),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(children: [
                  Expanded(child: Text(widget.label, style: TextStyle(fontSize: 17, height: 1.3, color: p.label))),
                  const SizedBox(width: 12),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: open ? p.fill2 : p.fill, borderRadius: BorderRadius.circular(8)),
                    child: Text(widget.value,
                        key: const ValueKey('pkV'), style: TextStyle(fontSize: 17, color: p.label, fontFeatures: const [FontFeature.tabularFigures()])),
                  ),
                ]),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: still ? const Duration(microseconds: 1) : const Duration(milliseconds: 400), // never zero: AnimatedSize would re-lay itself out mid-layout
          curve: const Cubic(.16, 1, .3, 1),
          alignment: Alignment.topCenter,
          child: open ? Builder(builder: widget.wheel) : const SizedBox(width: double.infinity),
        ),
      ]),
    );
  }
}

/// A day, an hour and a minute, like the web app's date-and-time wheel ('dt'): the day column is 2.6 times as wide
/// and says Today, Yesterday or the date; hours and minutes loop. Nothing after [max] can be chosen (v0.128.0): the
/// later hours and minutes of the last day are greyed, and a wheel that comes to rest on one glides back to [max].
class DateTimeWheel extends StatefulWidget {
  final int value, min, max;
  final bool zh;
  final ValueChanged<int> onChanged;
  final int Function() now;
  const DateTimeWheel({super.key, required this.value, required this.min, required this.max, required this.zh, required this.onChanged, required this.now});
  @override
  State<DateTimeWheel> createState() => DateTimeWheelState();
}

class DateTimeWheelState extends State<DateTimeWheel> {
  late final DateTime d0 = _day(widget.min < widget.value ? widget.min : widget.value);
  late final int days = _day(widget.max).difference(d0).inDays + 1;
  late DateTime v = DateTime.fromMillisecondsSinceEpoch(widget.value.clamp(widget.min, widget.max));
  late int di = _day(v.millisecondsSinceEpoch).difference(d0).inDays, h = v.hour, m = v.minute;
  final _dk = GlobalKey<KeptPickerState>(), _hk = GlobalKey<KeptPickerState>(), _mk = GlobalKey<KeptPickerState>();

  static DateTime _day(int ms) {
    final t = DateTime.fromMillisecondsSinceEpoch(ms);
    return DateTime(t.year, t.month, t.day);
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  DateTime _dayAt(int i) => DateTime(d0.year, d0.month, d0.day + i);
  int get _ms => DateTime(d0.year, d0.month, d0.day + di, h, m).millisecondsSinceEpoch;

  String _dayText(int i) {
    final d = _dayAt(i), t = _day(widget.now()), diff = t.difference(d).inDays, zh = widget.zh;
    if (diff == 0) return zh ? '今天' : 'Today';
    if (diff == 1) return zh ? '昨天' : 'Yesterday';
    if (d.year != t.year) {
      const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return zh ? '${d.year}年${d.month}月${d.day}日' : '${mo[d.month - 1]} ${d.day}, ${d.year}';
    }
    const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'], mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    const wz = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    return zh ? '${d.month}月${d.day}日${wz[d.weekday - 1]}' : '${wd[d.weekday - 1]}, ${mo[d.month - 1]} ${d.day}';
  }

  void _changed() {
    setState(() {});
    widget.onChanged(_ms);
  }

  /// Once every column is still: a moment after [max] goes back to it.
  void _rest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final k in [_dk, _hk, _mk]) {
        if (k.currentState?.moving ?? false) return;
      }
      if (_ms <= widget.max) return;
      final t = DateTime.fromMillisecondsSinceEpoch(widget.max);
      di = _day(widget.max).difference(d0).inDays;
      h = t.hour;
      m = t.minute;
      _dk.currentState?.glideTo(di);
      _hk.currentState?.glideTo(h);
      _mk.currentState?.glideTo(m);
      _changed();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context), t = DateTime.fromMillisecondsSinceEpoch(widget.max);
    final lastDay = di >= days - 1, hMax = lastDay ? t.hour : 23, mMax = lastDay && h >= t.hour ? t.minute : 59;
    Widget col(GlobalKey<KeptPickerState> k, String id, int n, int sel, bool loop, String Function(int) txt, int lim, ValueChanged<int> on) => KeptPicker(
          key: k,
          looping: loop,
          index: sel,
          onRest: _rest,
          onSelectedItemChanged: (i) {
            Haptics.play('select');
            on(i);
            _changed();
          },
          children: [for (var i = 0; i < n; i++) Text(txt(i), key: ValueKey('$id$i'), style: WheelBox.text(p, off: i > lim))],
        );
    return WheelBox(flex: const [2.6, 1, 1], columns: [
      col(_dk, 'd', days, di, false, _dayText, days - 1, (i) => di = i),
      col(_hk, 'h', 24, h, true, _two, hMax, (i) => h = i),
      col(_mk, 'm', 60, m, true, _two, mMax, (i) => m = i),
    ]);
  }
}

/// A birthday on three wheels: month, day and year in English, year, month and day in Chinese, as on the iPhone. Days a
/// month doesn't have are grey and pick its last day.
class DateWheel extends StatelessWidget {
  final DateTime value;
  final int minYear, maxYear;
  final bool zh;
  final ValueChanged<DateTime> onChanged;
  final Color? band, ink;
  const DateWheel({super.key, required this.value, required this.minYear, required this.maxYear, required this.zh, required this.onChanged, this.band, this.ink});

  static const _moEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final st = WheelBox.text(p).copyWith(color: ink), off = WheelBox.text(p, off: true);
    final dim = DateTime(value.year, value.month + 1, 0).day;
    DateTime mk(int y, int m, int d) => DateTime(y, m, math.min(d, DateTime(y, m + 1, 0).day));
    Widget col(String k, int n, int sel, Widget Function(int) row, DateTime Function(int) at) => KeptPicker(
          key: ValueKey(k),
          index: sel,
          onSelectedItemChanged: (i) {
            Haptics.play('select');
            onChanged(at(i));
          },
          children: [for (var i = 0; i < n; i++) row(i)],
        );
    final y = col('dwY', maxYear - minYear + 1, value.year - minYear, (i) => Text(zh ? '${minYear + i}年' : '${minYear + i}', style: st), (i) => mk(minYear + i, value.month, value.day));
    final m = col('dwM', 12, value.month - 1, (i) => Text(zh ? '${i + 1}月' : _moEn[i], style: st), (i) => mk(value.year, i + 1, value.day));
    final d = col('dwD', 31, value.day - 1, (i) => Text(zh ? '${i + 1}日' : '${i + 1}', style: i < dim ? st : off), (i) => mk(value.year, value.month, i + 1));
    return WheelBox(band: band, ink: ink, flex: zh ? const [1.3, 1, 1] : const [1.2, 1, 1.2], columns: zh ? [y, m, d] : [m, d, y]);
  }

  /// "27 Nov 1992" or "1992年11月27日".
  static String label(DateTime d, bool zh) => zh ? '${d.year}年${d.month}月${d.day}日' : '${d.day} ${_moEn[d.month - 1]} ${d.year}';
}
