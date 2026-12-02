// The month's sky on Friends (the web app's .fr-sky): a 358-point-wide board, scaled down together on a narrower phone. The
// people are its stars, in the order they joined, joined by a line; the open places are dashed. A group's own sky also shows
// the sign's engraved figure, which fades in and out on a 14-second cycle (a tap holds the figure or the stars).
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';

import '../core/friends.dart';
import '../core/zodiac.dart';
import '../native/haptics.dart';
import '../ui/avatars.dart';
import '../ui/crown.dart';
import '../ui/l10n.dart';
import '../ui/theme.dart';

/// The sky's own colours (the web app's --fsky, --fseat ... on .fr-sky), light and dark.
class SkyInk {
  final bool dark;
  const SkyInk(this.dark);
  static SkyInk of(BuildContext c) => SkyInk(Palette.of(c).dark);
  List<Color> get sky => dark ? const [Color(0xFF0E1535), Color(0xFF18244F), Color(0xFF26224F)] : const [Color(0xFFE3EDFB), Color(0xFFEEEAFA), Color(0xFFF7EBDD)];
  List<double> get stops => dark ? const [0, .6, 1] : const [0, .55, 1];
  Color get seat => dark ? const Color(0xFF141B40) : const Color(0xFFF3F5FC);
  Color get lab => dark ? const Color(0xC70E1535) : const Color(0xC7FFFFFF);
  Color get line => dark ? const Color(0x6BBECDFF) : const Color(0x61323E78);
  Color get track => dark ? const Color(0x33FFFFFF) : const Color(0x2932325A);
  Color get dash => dark ? const Color(0x80FFFFFF) : const Color(0x6B32325A);
  Color get plab => dark ? const Color(0xFFFFFFFF) : const Color(0xFF2B2F4A);
  double get flare => dark ? .4 : .55;
  Color get art => dark ? const Color(0xFF9DB4FF) : const Color(0xFF5B6FD6);
  double get artO => dark ? .55 : .42;
  double get artFull => dark ? .85 : .72; // held: the figure in full view
  Color get story => dark ? const Color(0xF21B2350) : const Color(0xF7FFFFFF);
}

/// The twinkling stars (only at night): x, y, seconds.
const _tw = [[30, 26, 5.0], [208, 24, 7.0], [318, 64, 6.0], [260, 120, 8.0], [36, 210, 6.5], [78, 350, 5.5], [330, 170, 9.0], [224, 300, 7.5]];

/// One star in the sky.
class SkyStar {
  final String uid, name;
  final String? avatar;
  final FrDisc disc;
  final List<int> at;

  /// They reached their own goal that day and wear the crown.
  final bool crown;

  /// Days in a row (2 or more), beside the name on the star's label.
  final int streak;
  const SkyStar({required this.uid, required this.name, this.avatar, required this.disc, required this.at, this.crown = false, this.streak = 0});
}

class FrSky extends StatefulWidget {
  final double h;
  final List<SkyStar> stars;
  final List<List<int>> seats;
  final String? art; // the engraved figure (a group's own sky)
  final bool artByHeight; // a group that is just you: the figure keeps its shape on the shorter board
  final String title, sub;
  final bool card; // a group card or the example: nothing inside is a control
  final bool bigCap; // a group card's bigger caption
  final Widget? topRight, bottomRight;
  final String? sel;
  final int t0; // when the fade's clock started (the Stars look)
  final void Function(String uid)? onStar;
  final VoidCallback? onSeat;
  final double maxW;
  final int up; // the twinkles move up with a lifted pattern
  // the look a tap chose, kept by the group (the web app's view.look) so it lasts through every redraw of the page
  final String? look;
  final ValueChanged<String>? onLook;

  /// A group's own sky names its sign: a hold then opens the sign's story, and a slide while holding turns the year.
  final Sign? sign;
  final bool hint; // nobody has held this sky yet: a small pill says it can be
  final VoidCallback? onExplore;
  const FrSky({
    super.key,
    required this.h,
    required this.stars,
    required this.seats,
    this.art,
    this.artByHeight = false,
    required this.title,
    required this.sub,
    this.card = false,
    this.topRight,
    this.bottomRight,
    this.sel,
    this.t0 = 0,
    this.onStar,
    this.onSeat,
    this.maxW = 358,
    this.up = 0,
    this.bigCap = false,
    this.look,
    this.onLook,
    this.sign,
    this.hint = false,
    this.onExplore,
  });
  @override
  State<FrSky> createState() => _FrSkyState();
}

class _FrSkyState extends State<FrSky> with TickerProviderStateMixin {
  // the clock runs on the frames' own time from when the ticker started, so it moves with every frame (and in tests)
  late final Ticker _tick = createTicker((e) => _now.value = _base + e.inMilliseconds);
  int _base = 0;
  late final _now = ValueNotifier<int>(DateTime.now().millisecondsSinceEpoch);
  String _look = 'auto';
  String get look => widget.look ?? _look;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.of(context).disableAnimations;
    final want = !still && (widget.art != null || SkyInk.of(context).dark);
    if (want && !_tick.isActive) {
      _base = DateTime.now().millisecondsSinceEpoch;
      _tick.start();
    }
    if (!want && _tick.isActive) _tick.stop();
  }

  @override
  void dispose() {
    _tick.dispose();
    _now.dispose();
    _ex.dispose();
    _home.dispose();
    super.dispose();
  }

  // ---------- hold the sky (0.132.0; Tengbo, 2 Dec 2026: nobody knows what the other eleven signs look like) ----------
  // A hold brings the engraved figure into full view with a card of sky facts about the real constellation; the card stays
  // until a tap. A slide while holding turns the year one sign at a time: at each sign a tick, and the stars glide to that
  // sign's pattern and settle there, so a finger that rests always shows a whole sky (following the finger left the stars
  // piled between two patterns). Letting go springs back to today. Never a horoscope, and nothing about the people changes.
  late final AnimationController _ex, _home;
  double _pos = 0, _homeFrom = 0, _x0 = 0; // signs away from today's
  bool _held = false, _slid = false, _open = false;
  int _tickAt = 0;
  static const _stepW = 34.0; // the finger's travel for one sign
  static const _homeEase = Cubic(.22, 1, .36, 1);
  bool get _can => widget.sign != null && !widget.card;
  double get _at => _pos + (_home.isAnimating ? _homeFrom * (1 - _homeEase.transform(_home.value)) : 0);

  /// Glide from where the sky is now to [to] signs away from today.
  void _glide(double to, int ms) {
    final from = _at - to;
    _home.stop();
    _pos = to;
    _homeFrom = from;
    if (from != 0 && !MediaQuery.of(context).disableAnimations) {
      _home.duration = Duration(milliseconds: ms);
      _home.forward(from: 0);
    }
  }

  @override
  void initState() {
    super.initState();
    void re() {
      if (mounted) setState(() {});
    }

    _ex = AnimationController(vsync: this, duration: const Duration(milliseconds: 320))..addListener(re);
    _home = AnimationController(vsync: this, duration: const Duration(milliseconds: 620))..addListener(re);
  }

  void _holdStart(LongPressStartDetails d) {
    // caught on its way home: it carries on from where it is
    final at = _at;
    _home.stop();
    _pos = at;
    _glide(0, 340);
    _x0 = d.globalPosition.dx;
    _tickAt = 0;
    _held = true;
    _slid = false;
    _open = true;
    Haptics.play('medium');
    widget.onExplore?.call();
    // the other eleven figures, so a turn never shows an empty sky
    for (final x in signs) {
      precacheImage(AssetImage('assets/sky/${x.k}.webp'), context, onError: (_, _) {});
    }
    _ex.forward();
    setState(() {});
  }

  void _holdMove(LongPressMoveUpdateDetails d) {
    if (!_held) return;
    final dx = d.globalPosition.dx - _x0;
    if (!_slid) {
      if (dx.abs() < 12) return; // a finger that only rests is reading, not turning
      _slid = true;
      _x0 += dx > 0 ? 12 : -12;
    }
    final k = ((d.globalPosition.dx - _x0) / _stepW).round();
    if (k == _tickAt) return;
    _tickAt = k;
    Haptics.play('select');
    setState(() => _glide(k.toDouble(), 340));
  }

  void _holdEnd() {
    if (!_held) return;
    _held = false;
    if (_slid) {
      _shut();
    } else {
      setState(() {});
    }
  }

  /// Back to today's sky, the short way round the year, and the story goes.
  void _shut() {
    if (!_open && _pos == 0) return;
    _open = false;
    _held = false;
    final at = _at;
    _home.stop();
    _pos = at - 12 * (at / 12).round();
    _glide(0, 620);
    _ex.reverse();
    setState(() {});
  }

  /// A screen reader's way round the year: one sign at a time, and it stays until the story is closed.
  void _nudge(int d) {
    Haptics.play('select');
    setState(() => _glide((_pos.round() + d).toDouble(), 340));
  }

  void _say() {
    if (_open) return _shut();
    _holdStart(const LongPressStartDetails());
    _holdEnd();
  }

  static const _io = Cubic(.42, 0, .58, 1); // the fade, in and out
  static const _out = Cubic(.16, 1, .3, 1); // the focus: settles fast, then softly
  static const _in = Cubic(.7, 0, .84, 0); // the blur as the figure leaves: starts slowly

  /// Where in the 14-second cycle: the figure's opacity share (0..1) and its blur. The figure comes into focus as it fades in,
  /// is fully sharp before it is fully there and stays sharp while it shows (the web app kept a 1.5 blur, which read as soft
  /// on a phone), then leaves a little faster than it came, softening only as it goes.
  static (double, double) _cycle(double t) {
    double seg(double a, double b, Curve c) => c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));
    if (t < .12 || t >= .82) return (0, 8);
    if (t < .64) return (seg(.12, .34, _io), 8 * (1 - seg(.12, .30, _out)));
    return (1 - seg(.64, .82, _io), 6 * seg(.64, .82, _in));
  }

  @override
  Widget build(BuildContext context) {
    final ink = SkyInk.of(context), w = widget, still = MediaQuery.of(context).disableAnimations;
    final lk = look == 'auto' && still ? 'lines' : look;
    final zh = Lang.of(context), sg = w.sign, t = sg == null ? 0 : signIndex(sg);
    final exv = Curves.easeOut.transform(_ex.value), at = still ? _at.roundToDouble() : _at, turned = _can && at != 0;
    var starAt = [for (final s in w.stars) Offset(s.at[0].toDouble(), s.at[1].toDouble())];
    var seatAt = [for (final p in w.seats) Offset(p[0].toDouble(), p[1].toDouble())];
    var i0 = t, i1 = t, mix = 0.0;
    if (turned) {
      // between two signs the stars glide, and they dwell a little at each one
      final a = at.floor(), fr = at - a, n = w.stars.length;
      mix = fr * fr * fr * (fr * (fr * 6 - 15) + 10);
      i0 = ((t + a) % 12 + 12) % 12;
      i1 = (i0 + 1) % 12;
      List<List<int>> slots(int i) => signLayout(signs[i], w.up).slots;
      final p0 = slots(i0), p1 = slots(i1);
      Offset q(int j) => Offset(p0[j][0] + (p1[j][0] - p0[j][0]) * mix, p0[j][1] + (p1[j][1] - p0[j][1]) * mix);
      starAt = [for (var j = 0; j < n && j < 10; j++) q(j)];
      seatAt = [for (var j = 0; j < w.seats.length && n + j < 10; j++) q(n + j)];
    }
    final shown = sg == null ? null : signAfter(sg, at.round());
    // While the sky is held, the ruler lies along the top and the story along the bottom: a star under the ruler moves
    // down to clear it, and a star or seat the story would cover goes out whole (half a name behind the card, or a star left
    // half faded beside it, read as a fault).
    final ts = MediaQuery.of(context).textScaler.clamp(maxScaleFactor: 1.25);
    final cardTop = w.h - 10 - _Story.height(ts);
    if (exv > 0) {
      Offset clear(Offset p) => p.dy < 68 ? Offset(p.dx, p.dy + (68 - p.dy) * exv) : p;
      starAt = [for (final p in starAt) clear(p)];
      seatAt = [for (final p in seatAt) clear(p)];
    }
    Widget over(Offset p, double foot, Widget child) => AnimatedOpacity(
      opacity: _open && p.dy + foot > cardTop - 4 ? 0 : 1,
      duration: Duration(milliseconds: still ? 0 : 200),
      curve: Curves.easeOut,
      child: child,
    );
    Widget artImg(String path, {Key? key}) => Image.asset(
      path,
      key: key,
      width: 358,
      height: w.h,
      fit: w.artByHeight ? BoxFit.fitHeight : BoxFit.fill,
      // the engraving is 716 pixels wide and a phone shows it at up to 1,074: the smoother scaling keeps its fine
      // lines crisp instead of soft
      filterQuality: FilterQuality.high,
      color: ink.art,
      colorBlendMode: BlendMode.srcIn,
      gaplessPlayback: true,
    );
    final inner = SizedBox(
      width: 358,
      height: w.h,
      child: Stack(clipBehavior: Clip.none, children: [
        if (ink.dark)
          for (final t in _tw)
            if (w.art != null || t[1] < w.h - 20)
              Positioned(
                left: t[0].toDouble(),
                top: t[1] - w.up.toDouble(),
                child: ValueListenableBuilder<int>(
                  valueListenable: _now,
                  builder: (c, n, _) {
                    final ph = still ? .5 : ((n / 1000) % t[2]) / t[2];
                    final o = .25 + .75 * (.5 - .5 * math.cos(ph * 2 * math.pi));
                    return Container(width: 2, height: 2, decoration: BoxDecoration(color: const Color(0xFFFFFFFF).withValues(alpha: still ? 1 : o), shape: BoxShape.circle));
                  },
                ),
              ),
        if (w.art != null)
          Positioned.fill(
            child: IgnorePointer(
              child: ValueListenableBuilder<int>(
                valueListenable: _now,
                builder: (c, n, child) {
                  double o, b;
                  if (lk == 'auto') {
                    final r = _cycle(((n - w.t0) / 1000 % 14) / 14);
                    o = r.$1 * ink.artO;
                    b = r.$2;
                  } else {
                    o = lk == 'art' ? ink.artO : 0;
                    b = 0;
                  }
                  // held: the figure comes into full view, sharp
                  o += (ink.artFull - o) * exv;
                  b *= 1 - exv;
                  if (o <= .005) return const SizedBox.shrink();
                  final img = Opacity(
                    opacity: o,
                    child: !turned
                        ? child
                        : Stack(fit: StackFit.expand, children: [
                            if (mix < .995) Opacity(opacity: 1 - mix, child: i0 == t ? child : artImg(signLayout(signs[i0], w.up).art)),
                            if (mix > .005) Opacity(opacity: mix, child: i1 == t ? child : artImg(signLayout(signs[i1], w.up).art)),
                          ]),
                  );
                  return b < .1 ? img : ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: b, sigmaY: b, tileMode: TileMode.decal), child: img);
                },
                child: artImg(w.art!, key: const ValueKey('frArt')),
              ),
            ),
          ),
        Positioned.fill(
          child: IgnorePointer(
            child: ValueListenableBuilder<int>(
              valueListenable: _now,
              builder: (c, n, _) {
                var o = 1.0;
                if (w.art != null) {
                  if (lk == 'art') o = .28;
                  if (lk == 'auto') o = 1 - .72 * _cycle(((n - w.t0) / 1000 % 14) / 14).$1;
                  o += (.5 - o) * exv;
                }
                return CustomPaint(painter: _Lines(starAt, seatAt, ink.line, o));
              },
            ),
          ),
        ),
        if (w.art != null && !w.card)
          Positioned.fill(
            child: Semantics(
              button: true,
              label: zh ? '在星星和星座图之间切换' : 'Switch between the stars and the figure',
              onLongPress: _can ? _say : null,
              onLongPressHint: _can ? (zh ? '看看这个星座的故事' : 'Open the story of this sign') : null,
              child: GestureDetector(
                key: const ValueKey('frLook'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (_open) return _shut();
                  final cur = look == 'auto' ? (still ? 'lines' : 'auto') : look, next = cur == 'art' ? 'lines' : 'art';
                  Haptics.play('light');
                  if (w.onLook != null) {
                    w.onLook!(next);
                  } else {
                    setState(() => _look = next);
                  }
                },
              ),
            ),
          ),
        for (final p in seatAt)
          Positioned(
            left: p.dx - 26,
            top: p.dy - 26,
            child: over(p, 22, _Seat(ink: ink, onTap: w.card ? null : w.onSeat)),
          ),
        for (final (i, s) in w.stars.indexed)
          if (i < starAt.length)
            Positioned(
              left: starAt[i].dx - 26,
              top: starAt[i].dy - 26,
              child: over(starAt[i], 46, _Star(s: s, ink: ink, on: w.sel == s.uid, onTap: w.card || w.onStar == null ? null : () => w.onStar!(s.uid))),
            ),
        if (_can && w.hint && exv < 1)
          Positioned(right: 14, top: 14, child: IgnorePointer(child: Opacity(opacity: 1 - exv, child: SkyPill(zh ? '长按看看' : 'Hold to explore', key: const ValueKey('frHint'), small: true)))),
        // the story is open and no finger is down: a tap anywhere closes it
        if (_open && !_held) Positioned.fill(child: GestureDetector(key: const ValueKey('frShut'), behavior: HitTestBehavior.opaque, excludeFromSemantics: true, onTap: _shut)),
        if (_can && exv > 0) ...[
          Positioned(
            left: 12,
            top: 12,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: exv,
                  child: Transform.translate(offset: Offset(0, still ? 0 : -8 * (1 - exv)), child: _Ruler(today: sg!, at: at, ink: ink)),
                ),
              ),
            ),
          ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: Opacity(
              opacity: exv,
              child: Transform.translate(
                offset: Offset(0, still ? 0 : 12 * (1 - exv)),
                child: () {
                  final st = signStory(shown!, zh, now: shown.k == sg.k);
                  return Semantics(
                    container: true,
                    liveRegion: true,
                    label: '${st.title}. ${st.when}. ${st.text}',
                    value: signName(shown, zh),
                    increasedValue: signName(signAfter(shown, 1), zh),
                    decreasedValue: signName(signAfter(shown, -1), zh),
                    hint: zh ? '上下轻扫看其他星座，轻点两下关闭' : 'Swipe up or down for the other signs, double tap to close',
                    onIncrease: () => _nudge(1),
                    onDecrease: () => _nudge(-1),
                    onTap: _shut,
                    child: ExcludeSemantics(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _shut, child: _Story(key: const ValueKey('frStory'), st: st, ink: ink))),
                  );
                }(),
              ),
            ),
          ),
        ],
        Positioned(
          left: 18,
          bottom: 16,
          right: w.bottomRight != null ? 60 : 18,
          child: IgnorePointer(
            child: Opacity(
              opacity: 1 - exv,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(w.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: w.bigCap ? 20 : 15, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: w.bigCap ? -.2 : -.15, color: ink.plab)),
              const SizedBox(height: 2),
              Text(w.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: w.bigCap ? 13 : 12, height: 1.3, color: ink.plab.withValues(alpha: .75))),
            ]),
            ),
          ),
        ),
      ]),
    );
    final board = !_can
        ? inner
        : GestureDetector(
            key: const ValueKey('frHold'),
            behavior: HitTestBehavior.translucent,
            excludeFromSemantics: true, // a screen reader opens the story from the sky's own button
            onLongPressStart: _holdStart,
            onLongPressMoveUpdate: _holdMove,
            onLongPressEnd: (_) => _holdEnd(),
            onLongPressCancel: _holdEnd,
            child: inner,
          );
    return LayoutBuilder(builder: (context, b) {
      // the board keeps its own size on a wide phone (only the sky behind it grows) and scales down on a narrow one
      final width = math.min(w.maxW, b.maxWidth), k = math.min(1.0, width / 358);
      return Container(
        width: width,
        height: w.h * width / 358,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: ink.sky, stops: ink.stops),
        ),
        // a card's pill and chevron sit in the card's own corners, outside the board, so they neither grow nor shrink with it
        child: Stack(children: [
          Positioned.fill(child: OverflowBox(alignment: Alignment.topLeft, minWidth: 358, maxWidth: 358, minHeight: w.h, maxHeight: w.h, child: Transform.scale(scale: k, alignment: Alignment.topLeft, child: board))),
          if (w.topRight != null) Positioned(right: 16, top: 16, child: w.topRight!),
          if (w.bottomRight != null) Positioned(right: 16, bottom: 16, child: w.bottomRight!),
        ]),
      );
    });
  }
}

/// A small pill on the sky ("Example", "Sagittarius sky").
class SkyPill extends StatelessWidget {
  final String text;
  final bool small;
  const SkyPill(this.text, {super.key, this.small = false});
  @override
  Widget build(BuildContext context) {
    final ink = SkyInk.of(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 9 : 10, vertical: 4),
      decoration: BoxDecoration(color: ink.lab, borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: TextStyle(fontSize: small ? 11 : 12, height: small ? 13 / 11 : 14 / 12, fontWeight: FontWeight.w600, letterSpacing: small ? .22 : 0, color: ink.plab)),
    );
  }
}

/// The year's ruler while the sky is held: twelve short names from today's sign on, a capsule on the one in view and a dot
/// under today's.
class _Ruler extends StatelessWidget {
  final Sign today;
  final double at;
  final SkyInk ink;
  const _Ruler({required this.today, required this.at, required this.ink});
  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context);
    const w = 334.0, pad = 3.0, cw = (w - pad * 2) / 12;
    final p = at % 12, cur = p.round() % 12;
    Widget cap(double x) => Positioned(
      left: pad + x * cw,
      top: pad,
      width: cw,
      height: 24,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ink.dark ? const Color(0x38FFFFFF) : const Color(0xFFFFFFFF),
          borderRadius: BorderRadius.circular(12),
          boxShadow: ink.dark ? null : const [BoxShadow(color: Color(0x1A000000), blurRadius: 4, offset: Offset(0, 1))],
        ),
      ),
    );
    return MediaQuery.withNoTextScaling(
      child: Container(
        key: const ValueKey('frRuler'),
        width: w,
        height: 30,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: ink.lab, borderRadius: BorderRadius.circular(15)),
        child: Stack(children: [
          cap(p),
          if (p > 11) cap(p - 12), // the year is a round: leaving on the right, it comes in on the left
          Positioned.fill(
            left: pad,
            right: pad,
            child: Row(children: [
              for (var j = 0; j < 12; j++)
                Expanded(
                  child: Center(
                    child: Text(
                      signShort(signAfter(today, j), zh),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                      style: TextStyle(fontSize: zh ? 10 : 10.5, height: 1.2, fontWeight: j == cur ? FontWeight.w700 : FontWeight.w600, letterSpacing: zh ? 0 : -.2, color: ink.plab.withValues(alpha: j == cur ? 1 : .62)),
                    ),
                  ),
                ),
            ]),
          ),
          Positioned(left: pad + cw / 2 - 1.5, bottom: 2, child: Container(width: 3, height: 3, decoration: const BoxDecoration(color: Color(0xFFFFB800), shape: BoxShape.circle))),
        ]),
      ),
    );
  }
}

/// The story card: the sign's figure, its dates, and sky facts about the real constellation.
class _Story extends StatelessWidget {
  final ({String title, String when, String text}) st;
  final SkyInk ink;
  const _Story({super.key, required this.st, required this.ink});

  /// Every sign's card is the same height (three lines of facts), so it does not jump as the year turns.
  static double _facts(TextScaler ts) => ts.scale(13) * 1.35 * 3;
  static double height(TextScaler ts) => 12 + ts.scale(15) * 1.2 + 2 + ts.scale(12) * 1.3 + 6 + _facts(ts) + 13;
  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return MediaQuery(
      // the card lives on a board of a fixed size: larger text grows a little, not past the sky
      data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.25)),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
        decoration: BoxDecoration(color: ink.story, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 18, offset: Offset(0, 6))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(st.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.15, color: ink.plab)),
          const SizedBox(height: 2),
          Text(st.when, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.3, color: ink.plab.withValues(alpha: .75))),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: _facts(mq.textScaler.clamp(maxScaleFactor: 1.25))),
            child: Text(st.text, style: TextStyle(fontSize: 13, height: 1.35, letterSpacing: -.05, color: ink.plab.withValues(alpha: .92))),
          ),
        ]),
      ),
    );
  }
}

class _Lines extends CustomPainter {
  final List<Offset> on, seats;
  final Color c;
  final double o;
  _Lines(this.on, this.seats, this.c, this.o);
  @override
  void paint(Canvas canvas, Size size) {
    if (o <= 0) return;
    final col = c.withValues(alpha: c.a * o);
    Offset p(Offset q) => q;
    if (on.length > 1) {
      canvas.drawPath(
        Path()..addPolygon([for (final q in on) p(q)], false),
        Paint()
          ..color = col
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    if (seats.isNotEmpty) {
      final pts = [if (on.isNotEmpty) p(on.last), for (final q in seats) p(q)];
      final paint = Paint()
        ..color = col
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round;
      // stroke-dasharray 2 6 along the whole line, round caps
      for (final m in (Path()..addPolygon(pts, false)).computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 8) {
          canvas.drawPath(m.extractPath(d, math.min(d + 2, m.length)), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Lines o2) => true;
}

class _Seat extends StatelessWidget {
  final SkyInk ink;
  final VoidCallback? onTap;
  const _Seat({required this.ink, this.onTap});
  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context);
    final body = SizedBox.square(
      dimension: 52,
      child: Center(
        child: CustomPaint(
          size: const Size.square(28),
          painter: _SeatPainter(ink),
        ),
      ),
    );
    if (onTap == null) return IgnorePointer(child: body);
    return Semantics(button: true, label: zh ? '邀请朋友' : 'Invite a friend', child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: body));
  }
}

class _SeatPainter extends CustomPainter {
  final SkyInk ink;
  _SeatPainter(this.ink);
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero);
    c.drawCircle(o, 14, Paint()..color = ink.seat);
    dashCircle(c, o, 13.2, Paint()
      ..color = ink.dash
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6, 3.4, 2.6);
    final p = Paint()
      ..color = ink.plab
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * .5
      ..strokeCap = StrokeCap.round;
    c.drawLine(o + const Offset(0, -3.5), o + const Offset(0, 3.5), p);
    c.drawLine(o + const Offset(-3.5, 0), o + const Offset(3.5, 0), p);
  }

  @override
  bool shouldRepaint(_SeatPainter o) => o.ink.dark != ink.dark;
}

class _Star extends StatefulWidget {
  final SkyStar s;
  final SkyInk ink;
  final bool on;
  final VoidCallback? onTap;
  const _Star({required this.s, required this.ink, required this.on, this.onTap});
  @override
  State<_Star> createState() => _StarState();
}

class _StarState extends State<_Star> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final s = widget.s, ink = widget.ink, d = s.disc, dim = d.kind == 'rest' || d.kind == 'empty';
    final body = SizedBox.square(
      dimension: 52,
      child: Stack(clipBehavior: Clip.none, children: [
        if (d.kind == 'full')
          Positioned(left: -4, top: -4, child: CustomPaint(size: const Size.square(60), painter: _Flare(ink.flare))),
        Positioned(left: 4, top: 4, child: CustomPaint(size: const Size.square(44), painter: RingPainter(d, widget.on, ink, Palette.of(context).tint))),
        Positioned(left: 11, top: 11, child: Opacity(opacity: dim ? .7 : 1, child: SkyAvatar(s.avatar, uid: s.uid, size: 30))),
        // worn on the ring's top left, tilted like the one in the list
        if (s.crown) Positioned(left: 2, top: -3.5, child: Transform.rotate(angle: -20 * math.pi / 180, child: const Crown(width: 22))),
        Positioned(
          left: -16,
          right: -16,
          top: 52,
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 84),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(color: ink.lab, borderRadius: BorderRadius.circular(9)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false, style: TextStyle(fontSize: 11, height: 12 / 11, fontWeight: widget.on ? FontWeight.w700 : FontWeight.w600, color: ink.plab))),
                if (s.streak > 0) ...[const SizedBox(width: 4), StreakMark(s.streak, small: true)],
              ]),
            ),
          ),
        ),
      ]),
    );
    if (widget.onTap == null) return IgnorePointer(child: body);
    return Semantics(
      button: true,
      selected: widget.on,
      label: s.name,
      value: s.streak > 0 ? frStreakText(s.streak, Lang.of(context)) : null,
      child: GestureDetector(
        key: ValueKey('frStar-${s.uid}'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(scale: _down ? .94 : 1, duration: const Duration(milliseconds: 140), curve: const Cubic(.32, .72, 0, 1), child: body),
      ),
    );
  }
}

class _Flare extends CustomPainter {
  final double o;
  _Flare(this.o);
  @override
  void paint(Canvas c, Size s) {
    c.translate(30, 30);
    final p = Path()
      ..moveTo(0, -28)
      ..cubicTo(2, -9, 9, -2, 28, 0)
      ..cubicTo(9, 2, 2, 9, 0, 28)
      ..cubicTo(-2, 9, -9, 2, -28, 0)
      ..cubicTo(-9, -2, -2, -9, 0, -28)
      ..close();
    c.drawPath(p, Paint()..color = const Color(0xFFFFC93C).withValues(alpha: o));
  }

  @override
  bool shouldRepaint(_Flare o2) => o2.o != o;
}

/// A star's ring (the web app's .fr-ring): today's disc as a ring round the picture, against that person's own plan.
class RingPainter extends CustomPainter {
  final FrDisc d;
  final bool on;
  final SkyInk ink;
  final Color tint;
  RingPainter(this.d, this.on, this.ink, this.tint);

  static Shader ring(Rect r) => const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFD84D), Color(0xFFFF9F1C)]).createShader(r);

  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero), box = Rect.fromCircle(center: o, radius: 22);
    if (ink.dark) c.drawCircle(o, 19, Paint()..color = const Color(0x8CFFC93C)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    Paint st(double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;
    if (on) c.drawCircle(o, 21, st(2)..color = tint);
    c.drawCircle(o, 17, Paint()..color = ink.seat);
    switch (d.kind) {
      case 'full':
        c.drawCircle(o, 17.5, st(3.8)..shader = ring(box));
      case 'rest':
        dashCircle(c, o, 17.5, st(2.4)..color = ink.dash, 3.4, 3.6);
      case 'wedge':
        c.drawCircle(o, 17.5, st(3)..color = ink.track);
        if (d.fill > 0) {
          final f = (d.fill * 100).round() / 100;
          c.drawArc(Rect.fromCircle(center: o, radius: 17.5), -math.pi / 2, -f * 2 * math.pi, false, st(3.6)
            ..shader = ring(box)
            ..strokeCap = StrokeCap.round);
        }
      default:
        c.drawCircle(o, 17.5, st(2)..color = ink.track);
    }
  }

  @override
  bool shouldRepaint(RingPainter o2) => o2.d != d || o2.on != on || o2.ink.dark != ink.dark;
}
