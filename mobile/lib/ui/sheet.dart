import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';

import '../native/haptics.dart';
import 'icons.dart';
import 'theme.dart';

/// A sheet from the bottom, like the web app's .sheet: system background, 34 pt corners, a grab handle,
/// a title with a close button, and a soft blurred scrim behind it.
///
/// [look] gives the sheet its own paper, ink and handle colour instead of the system's (轻伴's "身体此刻" on the season's
/// paper, 0.288.0); every other sheet leaves it out.
///
/// [crown] is drawn at the sheet's top, edge to edge, behind the handle and the first of what is in the sheet, and
/// scrolls with it (the red flap of 轻伴's season envelope, 0.303.0); what is in the sheet leaves it room itself.
Future<T?> showSheet<T>(BuildContext context, WidgetBuilder builder, {SheetLook? look, Widget? crown}) =>
    Navigator.of(context, rootNavigator: true).push<T>(SheetRoute<T>(builder: (c) => _SheetFrame(look: look, crown: crown, child: Builder(builder: builder))));

/// A sheet's own colours: its background, the colour of its words and of the handle on top.
typedef SheetLook = ({Color bg, Color ink, Color grab});

/// A sheet that a finger pulls up from the bottom (Today's swipe up): it rises as far as the finger has gone, and when
/// the finger lets go it carries on at the finger's speed, or falls back if it was let go early.
///
/// While the finger is down the sheet is drawn above the pages without being a page of its own: opening a page takes
/// every finger off the screen (Flutter's Navigator cancels them), which would end the pull as it began. When the
/// finger lets go, the same sheet, in the same place, becomes an ordinary [SheetRoute] and finishes opening as one.
class SheetPull {
  SheetPull._(this._nav, this._builder, this._look) : _f = AnimationController.unbounded(vsync: _nav, value: 0);
  final NavigatorState _nav;
  final WidgetBuilder _builder;
  final SheetLook? _look;
  final AnimationController _f; // how far up, 0 to 1
  final _frame = GlobalKey();
  OverlayEntry? _entry;
  bool _done = false;
  double _up = 0;

  /// The spring a sheet opens with by itself (Flutter's popup spring), so a pulled sheet lands like any other.
  static const _spring = SpringDescription(mass: 1, stiffness: 522.35, damping: 45.7099552);
  static const _scrim = Color(0x3D000000);

  static SheetPull? start(BuildContext context, WidgetBuilder builder, {SheetLook? look}) {
    final nav = Navigator.of(context, rootNavigator: true), over = nav.overlay;
    if (over == null) return null;
    final p = SheetPull._(nav, builder, look);
    p._entry = OverlayEntry(builder: p._build);
    over.insert(p._entry!);
    return p;
  }

  Widget _sheet() => _SheetFrame(key: _frame, look: _look, child: Builder(builder: _builder));

  // the route's own picture: its scrim darkening and blurring with the sheet, and the sheet rising from the bottom
  Widget _build(BuildContext context) => AnimatedBuilder(
        animation: _f,
        child: CupertinoUserInterfaceLevel(data: CupertinoUserInterfaceLevelData.elevated, child: _sheet()),
        builder: (context, child) {
          final t = _f.value.clamp(0.0, 1.0);
          Widget scrim = ColoredBox(color: _scrim.withValues(alpha: _scrim.a * Curves.ease.transform(t)), child: const SizedBox.expand());
          if (t >= .02) scrim = BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 4 * t, sigmaY: 4 * t), child: scrim);
          return Stack(
            children: [
              Positioned.fill(child: IgnorePointer(child: scrim)),
              Align(
                alignment: Alignment.bottomCenter,
                child: FractionalTranslation(translation: Offset(0, 1 - t), child: child),
              ),
            ],
          );
        },
      );

  double? get _laid {
    final h = _frame.currentContext?.size?.height;
    return h != null && h > 0 ? h : null;
  }

  double get _height => _laid ?? MediaQuery.sizeOf(_nav.context).height * .6;

  /// The finger is now [up] points above where it started.
  void move(double up) {
    if (_done) return;
    _up = up;
    final h = _laid;
    if (h == null) {
      // its first frame: how tall it is is not known yet, so it waits below the edge and takes its place on the next
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_done && _entry != null) move(_up);
      });
      WidgetsBinding.instance.scheduleFrame();
      return;
    }
    _f.value = (up / h).clamp(0.0, 1.0);
  }

  /// The finger let go, moving up at [vy] points a second.
  void end(double vy) {
    if (_done) return;
    _done = true;
    final h = _height, at = _f.value.clamp(0.0, 1.0);
    // a flick counts for where it was heading: it glides on for a tenth of its speed
    if (_up + vy * .1 >= 90 || at >= .5) {
      final route = SheetRoute<void>(builder: (c) => _sheet());
      _nav.push(route);
      _close();
      final c = route.rise;
      if (c == null) return;
      c.value = at.clamp(.001, 1.0);
      c.animateWith(SpringSimulation(_spring, c.value, 1, vy / h, tolerance: const Tolerance(velocity: .03), snapToEnd: true));
    } else {
      _f.animateWith(SpringSimulation(_spring, at, 0, vy / h, tolerance: const Tolerance(velocity: .03), snapToEnd: true)).whenCompleteOrCancel(_close);
    }
  }

  void _close() {
    _entry?.remove();
    _entry = null;
    // after this frame: the picture above still listens to it until it is gone
    WidgetsBinding.instance.addPostFrameCallback((_) => _f.dispose());
  }
}

/// The sheet's route. Its scrim blurs and darkens with the sheet, both ways, like the web app's .scrim (blur 0 to 4 px
/// as it fades in). Flutter's own popup keeps a full blur until the sheet has gone, so closing one (Appearance) showed
/// a blurred screen that snapped sharp at the end.
class SheetRoute<T> extends CupertinoModalPopupRoute<T> {
  SheetRoute({required super.builder}) : super(barrierColor: const Color(0x3D000000));

  /// How far the sheet is up, 0 to 1: a sheet that was pulled up by a finger ([SheetPull]) carries on from where it is.
  AnimationController? get rise => controller;

  @override
  Widget buildModalBarrier() {
    final barrier = super.buildModalBarrier();
    return AnimatedBuilder(
      key: const ValueKey('sheetScrim'),
      animation: animation!,
      child: barrier,
      builder: (context, child) {
        final t = animation!.value.clamp(0.0, 1.0);
        if (t < .02) return child!;
        return BackdropFilter(key: const ValueKey('sheetBlur'), filter: ui.ImageFilter.blur(sigmaX: 4 * t, sigmaY: 4 * t), child: child);
      },
    );
  }
}

/// A floating card in the middle of the screen (the web app's .sheet.float), for short choices like the month picker:
/// it rises a little and grows from 94 % as it opens.
/// [palette]: the colours the card and what is in it wear, where a page has its own (轻伴's Days in 节后轻断季).
Future<T?> showFloat<T>(BuildContext context, WidgetBuilder builder, {Palette? palette}) => showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: Lang2.close(context),
      barrierColor: const Color(0x3D000000),
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (c, a, b) {
        final p = palette ?? Palette.of(c), mq = MediaQuery.of(c);
        return SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: mq.size.height * .82),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: const [BoxShadow(color: Color(0x47000000), blurRadius: 64, offset: Offset(0, 24))],
                ),
                child: DefaultTextStyle(
                  style: TextStyle(fontFamily: kFont, fontSize: 17, height: 1.3, color: p.label, letterSpacing: -.2),
                  child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(0, 22, 0, 16), child: palette == null ? Builder(builder: builder) : PaletteScope(palette: palette, child: Builder(builder: builder))),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (c, a, b, child) {
        final reduce = MediaQuery.of(c).disableAnimations;
        final k = const Cubic(.2, 1, .3, 1).transform(a.value);
        return BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 4 * a.value, sigmaY: 4 * a.value),
          child: FadeTransition(
            opacity: CurvedAnimation(parent: a, curve: const Interval(0, .55)),
            child: reduce ? child : Transform.translate(offset: Offset(0, 18 * (1 - k)), child: Transform.scale(scale: .94 + .06 * k, child: child)),
          ),
        );
      },
    );

/// The sheet itself. A finger can draw it down by its handle, its title or anything in it (Tengbo, 2026-12-04: "I can
/// swipe up but I can't swipe down"): once what is in the sheet is at its top, a drag down moves the whole sheet with
/// the finger, and letting go either sends it away or lets it spring back.
///
/// It listens to its own scroll view, so the scroll view stays the one that takes the finger: a wheel or a row of
/// pages inside the sheet still wins its own drags, and a sheet scrolled down scrolls back to its top first.
class _SheetFrame extends StatefulWidget {
  final Widget child;
  final SheetLook? look;
  final Widget? crown;
  const _SheetFrame({super.key, required this.child, this.look, this.crown});
  @override
  State<_SheetFrame> createState() => _SheetFrameState();
}

class _SheetFrameState extends State<_SheetFrame> {
  final _sc = ScrollController();
  ModalRoute<Object?>? _route;
  bool _grab = false; // this finger has the sheet, not what is in it
  int? _ptr;
  VelocityTracker? _vt;
  double _acc = 0; // Reduce Motion: how far down the finger has drawn at the top, with nothing moving under it

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context); // null while a finger is still pulling the sheet up (SheetPull): nothing to close yet
  }

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  /// How far up the sheet is, 0 to 1, when it is a page that can be closed.
  AnimationController? get _rise {
    final r = _route;
    return r is SheetRoute && r.isActive ? r.rise : null;
  }

  double get _h => context.size?.height ?? 0;

  /// The finger moved [d] points down (up when negative) with the sheet in its hand.
  void _move(double d) {
    final c = _rise, h = _h;
    if (c == null || h <= 0) return;
    final down = ((1 - c.value) * h + d).clamp(0.0, h);
    c.value = (1 - down / h).clamp(.001, 1.0); // setting it also stops a spring that was still running
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || _ptr == null) return false;
    final c = _rise;
    if (c == null) return false;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      // Reduce Motion: nothing follows the finger; a clear swipe down closes the sheet when the finger lets go
      if (n is OverscrollNotification && n.dragDetails != null && n.overscroll < 0) {
        _grab = true;
        _acc -= n.overscroll;
      } else if (n is ScrollUpdateNotification && n.dragDetails != null && _grab) {
        _acc -= n.scrollDelta ?? 0;
      }
      return false;
    }
    if (n is OverscrollNotification && n.dragDetails != null && n.overscroll < 0) {
      // at its top and still drawn down: the sheet goes with the finger
      _grab = true;
      _move(-n.overscroll);
    } else if (n is ScrollUpdateNotification && n.dragDetails != null && _grab && (n.scrollDelta ?? 0) > 0 && c.value < 1) {
      // the finger comes back up: the sheet returns first, and only then does what is in it scroll
      final h = _h, take = math.min(n.scrollDelta!, (1 - c.value) * h);
      _move(-take);
      if (_sc.hasClients) _sc.position.correctBy(-take);
    }
    return false;
  }

  void _down(PointerDownEvent e) {
    if (_ptr != null) return;
    _ptr = e.pointer;
    _grab = false;
    _acc = 0;
    _vt = VelocityTracker.withKind(e.kind)..addPosition(e.timeStamp, e.position);
  }

  void _up(PointerEvent e, {bool cancelled = false}) {
    if (e.pointer != _ptr) return;
    final vy = cancelled ? 0.0 : (_vt?.getVelocity().pixelsPerSecond.dy ?? 0.0);
    _ptr = null;
    _vt = null;
    if (!_grab) return;
    _grab = false;
    final c = _rise, r = _route, h = _h;
    if (c != null && r != null && !cancelled && _acc >= 48 && r.isCurrent && (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      r.navigator?.pop();
      return;
    }
    if (c == null || r == null || h <= 0 || c.value >= 1) return;
    final down = (1 - c.value) * h;
    const tol = Tolerance(velocity: .03);
    // a flick counts for where it was heading (a tenth of its speed); a finger on its way back up keeps the sheet
    if (vy > -80 && down + vy * .1 >= math.min(150.0, h * .35) && r.isCurrent) {
      r.navigator?.pop();
      // the page closes from where the finger left it, at the finger's speed
      c.animateBackWith(SpringSimulation(SheetPull._spring, c.value, 0, -vy / h, tolerance: tol, snapToEnd: true));
    } else {
      c.animateWith(SpringSimulation(SheetPull._spring, c.value, 1, -vy / h, tolerance: tol, snapToEnd: true));
    }
    // what is in the sheet does not glide on by itself after the finger had the sheet
    scheduleMicrotask(() {
      if (mounted && _sc.hasClients) _sc.jumpTo(_sc.offset);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context), mq = MediaQuery.of(context), crown = widget.crown;
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 36,
            height: 5,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(color: widget.look?.grab ?? p.label3, borderRadius: BorderRadius.circular(3)),
          ),
        ),
        widget.child,
      ],
    );
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: mq.size.height * .92),
        child: Container(
          key: const ValueKey('sheetFrame'),
          width: double.infinity,
          // a crown reaches the sheet's round corners, so the sheet cuts it there
          clipBehavior: crown == null ? Clip.none : Clip.antiAlias,
          decoration: BoxDecoration(color: widget.look?.bg ?? p.bg, borderRadius: const BorderRadius.vertical(top: Radius.circular(34))),
          child: DefaultTextStyle(
            style: TextStyle(fontFamily: kFont, fontSize: 17, height: 1.3, color: widget.look?.ink ?? p.label, letterSpacing: -.2),
            child: Listener(
              onPointerDown: _down,
              onPointerMove: (e) {
                if (e.pointer == _ptr) _vt?.addPosition(e.timeStamp, e.position);
              },
              onPointerUp: _up,
              onPointerCancel: (e) => _up(e, cancelled: true),
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: SingleChildScrollView(
                  controller: _sc,
                  physics: const _SheetPhysics(),
                  padding: EdgeInsets.fromLTRB(0, crown == null ? 8 : 0, 0, 24 + mq.padding.bottom),
                  child: crown == null
                      ? column
                      : Stack(
                          children: [
                            Positioned(left: 0, right: 0, top: 0, child: crown),
                            Padding(padding: const EdgeInsets.only(top: 8), child: column),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How a sheet's own content scrolls: as everywhere else, except that it never goes past its top (there the sheet
/// itself moves with the finger), it always takes a finger, also when everything fits, and a sheet with nothing to
/// scroll does not bounce at its bottom either.
class _SheetPhysics extends ScrollPhysics {
  const _SheetPhysics({super.parent});
  @override
  _SheetPhysics applyTo(ScrollPhysics? ancestor) => _SheetPhysics(parent: buildParent(ancestor));
  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => true;
  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    if (value < position.pixels && position.pixels <= position.minScrollExtent) return value - position.pixels;
    if (value < position.minScrollExtent && position.minScrollExtent < position.pixels) return value - position.minScrollExtent;
    if (position.maxScrollExtent <= position.minScrollExtent) {
      if (position.pixels >= position.maxScrollExtent && value > position.pixels) return value - position.pixels;
      if (value > position.maxScrollExtent) return value - position.maxScrollExtent;
    }
    return super.applyBoundaryConditions(position, value);
  }
}

/// Title (22 pt bold) with the round close button, then the grey lede line.
class SheetHead extends StatelessWidget {
  final String title;
  final String? lede;
  final bool close;
  const SheetHead(this.title, {super.key, this.lede, this.close = true});
  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4, top: 2),
                  child: Text(title, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.2, color: p.label, letterSpacing: -.3)),
                ),
              ),
              if (close)
                Semantics(
                  button: true,
                  label: Lang2.close(context),
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: p.fill, shape: BoxShape.circle),
                      child: LineIcon(LineIcon.close, size: 18, stroke: 2.2, color: p.label2),
                    ),
                  ),
                ),
            ],
          ),
          if (lede != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(lede!, style: TextStyle(fontSize: 15, height: 1.4, color: p.label2)),
            )
          else
            const SizedBox(height: 10),
        ],
      ),
    );
  }
}

class Lang2 {
  static String close(BuildContext c) => Localizations.maybeLocaleOf(c)?.languageCode == 'zh' ? '关闭' : 'Close';
}

/// A white rounded group of rows (the web app's .group).
class Group extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsets margin;
  const Group({super.key, required this.children, this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 16)});
  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final out = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) out.add(Padding(padding: const EdgeInsets.only(left: 16), child: Container(height: .5, color: p.separator)));
      out.add(children[i]);
    }
    return Container(
      margin: margin,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: out),
    );
  }
}

/// A plain row: label on the left, value on the right.
class ValueRow extends StatelessWidget {
  final String label;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  const ValueRow(this.label, {super.key, this.value, this.trailing, this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        // the value stays on one line like the web app's (nowrap; the label gives way), and only wraps past 75 % of the row,
        // with very large text, instead of running off it
        child: LayoutBuilder(
          builder: (context, b) => Row(children: [
            Expanded(child: Text(label, style: TextStyle(fontSize: 17, color: p.label))),
            if (value != null) ...[
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: b.maxWidth * .75),
                child: Text(value!, textAlign: TextAlign.right, style: TextStyle(fontSize: 17, color: p.label2, fontFeatures: const [FontFeature.tabularFigures()])),
              ),
            ],
            ?trailing,
          ]),
        ),
      ),
    );
    return onTap == null ? row : Pressable(onTap: onTap!, child: row);
  }
}

/// Shrinks a little while pressed, like the web app's :active scale.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final double scale;
  final String? haptic;
  const Pressable({super.key, required this.child, required this.onTap, this.scale = .985, this.haptic});
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: () {
          if (widget.haptic != null) Haptics.play(widget.haptic!);
          widget.onTap();
        },
        child: AnimatedScale(scale: _down ? widget.scale : 1, duration: const Duration(milliseconds: 100), child: widget.child),
      );
}

/// The big buttons at the foot of a sheet: yellow for the main action, grey for the others.
class Btn extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool sec;
  final bool quiet; // the web app's .btn.quiet: no fill, grey, 44 pt (a side way out, like "Export my fasts first")
  final bool danger; // the web app's .btn.red.solid: white on red, for a step like Leave group
  final Color? fill, ink; // a main button in a colour of its own (the season envelope's seal red, 0.303.0)
  const Btn(this.label, {super.key, this.onTap, this.sec = false, this.quiet = false, this.danger = false, this.fill, this.ink});
  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    if (quiet) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Pressable(
          scale: .97,
          onTap: onTap ?? () {},
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            child: Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: p.label2)),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Opacity(
        opacity: onTap == null ? .4 : 1,
        child: Pressable(
          scale: .97,
          onTap: onTap ?? () {},
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: danger ? const Color(0xFFC70012) : sec ? p.fill : fill ?? p.tint, borderRadius: BorderRadius.circular(999)),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: sec ? FontWeight.w500 : FontWeight.w600, color: danger ? const Color(0xFFFFFFFF) : sec ? p.label : ink ?? p.onTint),
            ),
          ),
        ),
      ),
    );
  }
}

/// A grey note under a group (the web app's .note / .gf).
class Note extends StatelessWidget {
  final String text;
  final double size;
  const Note(this.text, {super.key, this.size = 15});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Text(text, style: TextStyle(fontSize: size, height: 1.4, color: Palette.of(context).label2)),
      );
}

/// A segmented control (the web app's .seg).
class Seg extends StatelessWidget {
  final List<String> labels;
  final int? selected;
  final ValueChanged<int> onTap;

  /// Other colours for the track and the thumb (轻伴's 节后轻断季 setup, on paper); null = the usual ones.
  final Color? track, thumb;
  const Seg({super.key, required this.labels, required this.selected, required this.onTap, this.track, this.thumb});

  /// How the white thumb glides to the picked segment: quick off the mark, soft landing, no bounce, like the
  /// iPhone's segmented control. Only the thumb moves and the labels never fade, so the control never flashes grey.
  static const glide = Duration(milliseconds: 380);
  static const curve = Cubic(.2, .8, .2, 1);

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context), n = labels.length, sel = selected;
    // Reduce Motion: the thumb moves at once, no glide.
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: track ?? p.fill, borderRadius: BorderRadius.circular(9)),
      child: LayoutBuilder(builder: (context, box) {
        final sw = box.maxWidth / n;
        return Stack(children: [
          // Keyed on whether anything is picked, so a first pick lands in place instead of sliding in from the left.
          AnimatedPositioned(
            key: ValueKey('segThumb-${sel == null}'),
            duration: still ? Duration.zero : glide,
            curve: curve,
            left: (sel ?? 0) * sw,
            width: sw,
            top: 0,
            bottom: 0,
            child: sel == null
                ? const SizedBox.shrink()
                : RepaintBoundary(
                    child: DecoratedBox(
                      key: const ValueKey('segThumb'),
                      // Dark mode lifts the thumb to #636366 like the web app and the iPhone; the card colour would
                      // vanish into the dark track and hide which half is picked.
                      decoration: BoxDecoration(
                        color: thumb ?? (p.dark ? const Color(0xFF636366) : p.card),
                        borderRadius: BorderRadius.circular(7),
                        boxShadow: p.dark
                            ? const [BoxShadow(color: Color(0x4D000000), blurRadius: 8, offset: Offset(0, 3)), BoxShadow(color: Color(0x1F000000), blurRadius: 1, offset: Offset(0, 3))]
                            : const [BoxShadow(color: Color(0x1F000000), blurRadius: 8, offset: Offset(0, 3)), BoxShadow(color: Color(0x0A000000), blurRadius: 1, offset: Offset(0, 3))],
                      ),
                    ),
                  ),
          ),
          Row(children: [
            for (var i = 0; i < n; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: sel == i,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(labels[i],
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14, fontWeight: sel == i ? FontWeight.w600 : FontWeight.w500, color: p.label)),
                    ),
                  ),
                ),
              ),
          ]),
        ]);
      }),
    );
  }
}
