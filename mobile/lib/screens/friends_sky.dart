// The month's sky on Friends (the web app's .fr-sky): a 358-point-wide board, scaled down together on a narrower phone. The
// people are its stars, in the order they joined, joined by a line; the open places are dashed. A group's own sky also shows
// the sign's engraved figure, which fades in and out on a 14-second cycle (a tap holds the figure or the stars).
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';

import '../core/edition.dart';
import '../core/friends.dart';
import '../core/solar_terms.dart';
import '../native/haptics.dart';
import '../ui/avatars.dart';
import '../ui/crown.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart' show Pressable;
import '../ui/theme.dart';
import 'friends_cheer.dart';
import 'friends_sky_cn.dart';

/// The sky's own colours (the web app's --fsky, --fseat ... on .fr-sky), light and dark. The China edition's sky is 宣纸 paper
/// instead (look A+C, Tengbo, 6 Dec 2026), a little greener in spring, warmer in summer and autumn, greyer in winter.
class SkyInk {
  final bool dark;
  final int season; // the China edition's paper: 0 春 .. 3 冬; -1 is Bluemoon's sky
  const SkyInk(this.dark, [this.season = -1]);
  static SkyInk of(BuildContext c) => SkyInk(Palette.of(c).dark, isChina ? termOfDay().i ~/ 6 : -1);
  bool get paper => season >= 0;
  static const _papers = [
    [Color(0xFFEFEEDF), Color(0xFFECEBDA), Color(0xFFE3E2CD)],
    [Color(0xFFF6EBDA), Color(0xFFF4E8D6), Color(0xFFEDDEC7)],
    [Color(0xFFF4E8D3), Color(0xFFF2E5CF), Color(0xFFE9DAC0)],
    [Color(0xFFF1EDE6), Color(0xFFEEEAE2), Color(0xFFE5E0D5)],
  ];
  List<Color> get sky => paper
      ? (dark ? const [Color(0xFF1D1C1A), Color(0xFF22201D), Color(0xFF2A2621)] : _papers[season])
      : dark
          ? const [Color(0xFF0E1535), Color(0xFF18244F), Color(0xFF26224F)]
          : const [Color(0xFFE3EDFB), Color(0xFFEEEAFA), Color(0xFFF7EBDD)];
  List<double> get stops => dark ? const [0, .6, 1] : const [0, .55, 1];
  Color get seat => paper ? (dark ? const Color(0xFF1F1E1B) : const Color(0xFFF8F5EE)) : dark ? const Color(0xFF141B40) : const Color(0xFFF3F5FC);
  Color get lab => paper ? (dark ? const Color(0xC71C1B19) : const Color(0xE0F7F2E8)) : dark ? const Color(0xC70E1535) : const Color(0xC7FFFFFF);
  Color get line => paper ? (dark ? const Color(0x80EDE3D0) : const Color(0x8C2E2D2A)) : dark ? const Color(0x6BBECDFF) : const Color(0x61323E78);
  Color get track => paper ? (dark ? const Color(0x33FFFFFF) : const Color(0x292E2D2A)) : dark ? const Color(0x33FFFFFF) : const Color(0x2932325A);
  Color get dash => paper ? (dark ? const Color(0x80EDE3D0) : const Color(0x732E2D2A)) : dark ? const Color(0x80FFFFFF) : const Color(0x6B32325A);
  Color get plab => paper ? (dark ? const Color(0xFFF3EBDD) : const Color(0xFF2B2A27)) : dark ? const Color(0xFFFFFFFF) : const Color(0xFF2B2F4A);
  double get flare => dark ? .4 : .55;
  Color get art => dark ? const Color(0xFF9DB4FF) : const Color(0xFF5B6FD6);
  double get artO => dark ? .55 : .42;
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

  /// A group's own sky: a tap on the sign's name opens the skies of the year.
  final VoidCallback? onSign;

  /// Today's cheers (0.144.0): a few tiny stars by each person cheered, and the shooting stars to fly.
  final Map<String, int> glints;
  final FrFx? fx;

  /// The China edition's paper sky for a group: the solar term, its mansion's lines and the right-hand column.
  final CnSky? cn;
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
    this.onSign,
    this.glints = const {},
    this.fx,
    this.cn,
  });
  @override
  State<FrSky> createState() => _FrSkyState();
}

class _FrSkyState extends State<FrSky> with SingleTickerProviderStateMixin {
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
    super.dispose();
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
    final at = {for (final s in w.stars) s.uid: Offset(s.at[0].toDouble(), s.at[1].toDouble())};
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
                  if (o <= .005) return const SizedBox.shrink();
                  final img = Opacity(opacity: o, child: child);
                  return b < .1 ? img : ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: b, sigmaY: b, tileMode: TileMode.decal), child: img);
                },
                child: Image.asset(
                  w.art!,
                  key: const ValueKey('frArt'),
                  width: 358,
                  height: w.h,
                  fit: w.artByHeight ? BoxFit.fitHeight : BoxFit.fill,
                  // the engraving is 716 pixels wide and a phone shows it at up to 1,074: the smoother scaling keeps its fine
                  // lines crisp instead of soft
                  filterQuality: FilterQuality.high,
                  color: ink.art,
                  colorBlendMode: BlendMode.srcIn,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ),
        if (w.cn != null) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: CnPaper(w.cn!.day.i, ink.dark)))),
        if (w.cn != null) ...cnSkyParts(context, w.cn!, onTerms: w.card ? null : w.onSign),
        Positioned.fill(
          child: IgnorePointer(
            child: ValueListenableBuilder<int>(
              valueListenable: _now,
              builder: (c, n, _) {
                var o = 1.0;
                if (w.art != null) {
                  if (lk == 'art') o = .28;
                  if (lk == 'auto') o = 1 - .72 * _cycle(((n - w.t0) / 1000 % 14) / 14).$1;
                }
                if (w.cn != null) return CustomPaint(painter: CnLines(w.cn!.slots, w.cn!.term.edges, w.stars.length, ink.line));
                return CustomPaint(painter: _Lines([for (final s in w.stars) s.at], w.seats, ink.line, o));
              },
            ),
          ),
        ),
        if (w.art != null && !w.card)
          Positioned.fill(
            child: Semantics(
              button: true,
              label: Lang.of(context) ? '在星星和星座图之间切换' : 'Switch between the stars and the figure',
              child: GestureDetector(
                key: const ValueKey('frLook'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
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
        for (final p in w.seats)
          Positioned(
            left: p[0] - 26,
            top: p[1] - 26,
            child: _Seat(ink: ink, onTap: w.card ? null : w.onSeat),
          ),
        for (final s in w.stars)
          Positioned(
            left: s.at[0] - 26,
            top: s.at[1] - 26,
            child: CheerBump(fx: w.fx, uid: s.uid, child: _Star(s: s, ink: ink, on: w.sel == s.uid, onTap: w.card || w.onStar == null ? null : () => w.onStar!(s.uid))),
          ),
        // keyed where they sit in the stack: the day's first cheer adds the tiny stars, and before 0.152.0 that took the flights'
        // place, so they were built anew and the star that was about to fly was lost
        if (w.glints.isNotEmpty) Positioned.fill(key: const ValueKey('frGlintsAt'), child: IgnorePointer(child: CustomPaint(key: const ValueKey('frCheerGlints'), painter: CheerGlints(at, w.glints)))),
        if (w.fx != null) Positioned.fill(key: const ValueKey('frFlightsAt'), child: CheerFlights(key: const ValueKey('frCheerFlights'), fx: w.fx!, at: at, top: 8.0 - w.up)),
        // the sign's name: on a group's own sky it opens the year's twelve skies (the chevron says it can be tapped); the
        // China edition's paper has its chip and the term's column instead
        if (w.cn == null)
        Positioned(
          left: 8,
          bottom: 6,
          right: w.bottomRight != null ? 50 : 8,
          child: () {
            final cap = Padding(
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(child: Text(w.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: w.bigCap ? 20 : 15, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: w.bigCap ? -.2 : -.15, color: ink.plab))),
                  if (w.onSign != null) Padding(padding: const EdgeInsets.only(left: 5, top: 1), child: SizedBox(width: 6, height: 10.5, child: LineIcon(LineIcon.chev, size: 6, box: 8, stroke: 2.2, color: ink.plab.withValues(alpha: .6)))),
                ]),
                const SizedBox(height: 2),
                Text(w.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: w.bigCap ? 13 : 12, height: 1.3, color: ink.plab.withValues(alpha: .75))),
              ]),
            );
            if (w.onSign == null) return IgnorePointer(child: cap);
            return Align(
              alignment: Alignment.bottomLeft,
              child: Semantics(
                button: true,
                label: '${w.title}. ${w.sub}',
                hint: Lang.of(context) ? '看看一年的十二片星空' : 'Opens the skies of the year',
                excludeSemantics: true,
                child: Pressable(key: const ValueKey('frSign'), scale: .97, haptic: 'light', onTap: w.onSign!, child: cap),
              ),
            );
          }(),
        ),
      ]),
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
          Positioned.fill(child: OverflowBox(alignment: Alignment.topLeft, minWidth: 358, maxWidth: 358, minHeight: w.h, maxHeight: w.h, child: Transform.scale(scale: k, alignment: Alignment.topLeft, child: inner))),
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

class _Lines extends CustomPainter {
  final List<List<int>> on, seats;
  final Color c;
  final double o;
  _Lines(this.on, this.seats, this.c, this.o);
  @override
  void paint(Canvas canvas, Size size) {
    if (o <= 0) return;
    final col = c.withValues(alpha: c.a * o);
    Offset p(List<int> q) => Offset(q[0].toDouble(), q[1].toDouble());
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
