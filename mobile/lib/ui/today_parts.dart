import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'body_signs.dart';
import 'sky.dart';
import 'platform_look.dart';
import 'spring_look.dart';
import 'theme.dart';

/// The web app's stars: 70 dots from the same seeded sequence, in a 390 x 420 box at the top of the screen,
/// fading out below 270 px and kept off the disc.
class StarsPainter extends CustomPainter {
  final double opacity;
  final Offset disc; // centre of the disc, in this painter's coordinates
  final double discR;
  StarsPainter(this.opacity, this.disc, this.discR, {super.repaint});

  static final List<List<double>> _stars = () {
    var s = 7;
    double r() {
      s = (s * 9301 + 49297) % 233280;
      return s / 233280;
    }

    return [
      for (var i = 0; i < 70; i++) [(r() * 390).roundToDouble(), (r() * 400).roundToDouble(), double.parse((0.6 + r() * 1.1).toStringAsFixed(1)), double.parse((0.3 + r() * 0.6).toStringAsFixed(2))],
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= .01) return;
    final k = math.min(size.width / 390, 1.0), ox = (size.width - 390 * k) / 2;
    for (final st in _stars) {
      final x = ox + st[0] * k, y = st[1] * k;
      final fadeY = y <= 270 ? 1.0 : (y >= 322 ? 0.0 : 1 - (y - 270) / 52);
      final d = (Offset(x, y) - disc).distance;
      final hole = d < discR ? 0.0 : (d < discR + 1 ? d - discR : 1.0);
      final a = st[3] * opacity * fadeY * hole;
      if (a <= 0) continue;
      canvas.drawCircle(Offset(x, y), st[2] * k, Paint()..color = Color.fromRGBO(255, 255, 255, a));
    }
  }

  @override
  bool shouldRepaint(StarsPainter o) => o.opacity != opacity || o.disc != disc || o.discR != discR;
}

/// The timeline under the timer: a gentle arc from start to finish (viewBox 342 x 64, M8 52 Q171 4 334 52),
/// one dot per hour, the part done in ink, a marker for now, and the sunrise or sunset that falls inside the fast.
class TrackPainter extends CustomPainter {
  final SkyTheme c;
  final int n; // dots
  final double t; // 0..1 done
  final bool lineOn;
  final double? evtT; // where the sunrise or sunset falls, 0..1
  final String evtLabel;
  final double fontScale;

  /// The stages of the fast, where each begins on the curve (core's stageMarks): a small sign under the curve, the one
  /// the body is in now on a lit disc with a halo, the ones passed on a smaller lit disc (0.250.0), the ones ahead
  /// quiet. Empty where "Your body now" is not offered.
  final List<({String id, double t, int state})> signs;

  /// The warm light around the lit disc while the flame lights at 12 hours (0..1, 0 the rest of the time).
  final double glow;

  /// Ramadan mode (0.188.0): the prayers between the arc's ends, as dots named above them (the web app's prayArc). Filled
  /// once passed, the next one a little larger.
  final List<({double t, String label, bool past, bool next})> prays;
  TrackPainter({required this.c, required this.n, required this.t, required this.lineOn, this.evtT, this.evtLabel = '', this.fontScale = 1, this.signs = const [], this.glow = 0, this.prays = const []});

  /// The lit disc: the warm orange of "Your body now", a little brighter on a dark sky.
  static const litDay = Color(0xFFF28A1B), litNight = Color(0xFFFF9F0A), onLit = Color(0xFF1C1C1E);

  /// The centre of a sign, in the 342 x 64 box: 19 under its point on the curve, clear of the marker for now. Near the
  /// ends the curve comes down to the Start and Finish words, so there the sign keeps above them and steps inward instead.
  static Offset signAt(double t) {
    final q = pt(t), room = 55 - q.dy;
    if (room >= 19) return Offset(q.dx, q.dy + 19);
    final dy = math.max(room, 8.0), dx = math.sqrt(19 * 19 - dy * dy);
    return Offset(q.dx + (t < .5 ? dx : -dx), q.dy + dy);
  }

  static Offset pt(double t) => Offset(8 + 326 * t, 52 - 96 * t * (1 - t));
  static final List<double> _lut = () {
    final l = <double>[0];
    var acc = 0.0, prev = pt(0);
    for (var j = 1; j <= 64; j++) {
      final q = pt(j / 64);
      acc += (q - prev).distance;
      l.add(acc);
      prev = q;
    }
    return l;
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 342;
    canvas.scale(k);
    final line = Path()
      ..moveTo(8, 52)
      ..quadraticBezierTo(171, 4, 334, 52);
    Paint stroke(Color col, double w) => Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(line, stroke(c.unlit, 3));
    if (lineOn && t > 0) {
      final m = line.computeMetrics().first;
      canvas.drawPath(m.extractPath(0, m.length * (_len(t) / _lut.last)), stroke(c.ink, 3));
    }
    final done = lineOn ? (t * n + 1e-6).floor() : 0;
    for (var i = 1; i <= n; i++) {
      final q = pt(i / n);
      canvas.drawCircle(q, i == n ? 4.5 : (n > 24 ? 2 : 2.6), Paint()..color = i - 1 < done ? c.ink : c.rim);
    }
    for (final g in signs) {
      final at = signAt(g.t);
      if (g.state == 2) {
        // on the season's paper the lit disc is seal red (轻伴's 节后轻断季)
        final lit = c.paper ? SpringColors.seal : (c.dark ? litNight : litDay);
        if (glow > 0) {
          final r = 14 + 18 * glow;
          canvas.drawCircle(at, r, Paint()..shader = RadialGradient(colors: [const Color(0xFFFFAA3C).withValues(alpha: .55 * glow), const Color(0x00FFAA3C)]).createShader(Rect.fromCircle(center: at, radius: r)));
        }
        canvas.drawCircle(at, 14, Paint()..color = lit.withValues(alpha: .24));
        canvas.drawCircle(at, 10.5, Paint()..color = lit);
        paintStageSign(canvas, g.id, at, 14, c.paper ? const Color(0xFFFBF6EC) : onLit, stroke: 2);
      } else if (g.state == 1) {
        // a stage the body has passed is lit too, a smaller disc with no halo (Tengbo, 2026-12-13: "之前的两个stage都pass
        // 了之后 其实应该都被点亮 而不是 变灰"); only the stages still ahead are quiet
        final lit = c.paper ? SpringColors.seal : (c.dark ? litNight : litDay);
        canvas.drawCircle(at, 9, Paint()..color = lit);
        paintStageSign(canvas, g.id, at, 12, c.paper ? const Color(0xFFFBF6EC) : onLit, stroke: 1.8);
      } else {
        paintStageSign(canvas, g.id, at, 16, c.ink.withValues(alpha: .4));
      }
    }
    for (final pr in prays) {
      final q = pt(pr.t), r = pr.next ? 5.5 : 4.5;
      if (pr.past) {
        canvas.drawCircle(q, r, Paint()..color = c.ink);
      } else {
        canvas.drawCircle(q, r, Paint()..color = c.behindTrack);
        canvas.drawCircle(q, r - .75, stroke(c.ink2, 1.5));
      }
      final tp = TextPainter(
        text: TextSpan(text: pr.label, style: TextStyle(fontFamily: kFont, fontSize: 10.5 * fontScale, fontWeight: pr.next ? FontWeight.w700 : FontWeight.w600, color: pr.next ? c.ink : c.ink2)),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = q.dx.clamp(22.0 + tp.width / 2 - 14, 320.0 - tp.width / 2 + 14);
      tp.paint(canvas, Offset(x - tp.width / 2, q.dy - 10 - tp.height));
    }
    final et = evtT;
    if (et != null) {
      final q = pt(et);
      canvas.drawLine(Offset(q.dx, q.dy - 14), Offset(q.dx, q.dy - 6), stroke(c.ink2, 1.5));
      final tp = TextPainter(
        text: TextSpan(text: evtLabel, style: TextStyle(fontFamily: kFont, fontSize: 10.5 * fontScale, fontWeight: FontWeight.w600, color: c.ink2)),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = q.dx.clamp(34.0, 308.0);
      tp.paint(canvas, Offset(x - tp.width / 2, q.dy - 18 - tp.height * .8));
    }
    if (lineOn) {
      final q = pt(t);
      canvas.drawCircle(q, 9, Paint()..color = c.ink);
      canvas.drawCircle(q, 9, stroke(c.behindTrack, 3));
    }
  }

  static bool _same(List<({String id, double t, int state})> a, List<({String id, double t, int state})> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _samePr(List<({double t, String label, bool past, bool next})> a, List<({double t, String label, bool past, bool next})> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  double _len(double t) {
    final f = t * 64, i = math.min(f.floor(), 63);
    return _lut[i] + (_lut[i + 1] - _lut[i]) * (f - i);
  }

  @override
  bool shouldRepaint(TrackPainter o) => o.c != c || o.n != n || o.t != t || o.lineOn != lineOn || o.evtT != evtT || o.evtLabel != evtLabel || o.glow != glow || !_same(o.signs, signs) || !_samePr(o.prays, prays);
}

/// Frosted glass: the pills, the streak card, the tab bar and the end button (backdrop blur, like the web app).
class Glass extends StatelessWidget {
  final Widget child;
  final Color color;
  final BorderRadius radius;
  final double blur;
  final List<BoxShadow>? shadow;
  final Color? edge;
  final double saturate; // the web's backdrop-filter saturate(): 1.8 on the tab bar and the end button, 1.4 on the streak card

  /// A press: the surface shrinks about its centre. The blur itself is never scaled, only clipped smaller: on a
  /// phone a scaled bounded blur leaves a thin green and orange line along the edge (Tengbo, 2026-12-01).
  final double? scale;
  const Glass({super.key, required this.child, required this.color, required this.radius, this.blur = 20, this.shadow, this.edge, this.saturate = 1, this.scale});

  /// A bounded blur: it only reads what is under the glass, like CSS backdrop-filter, so a bright neighbour
  /// (the yellow Start button above the tab bar) can't bleed in as a coloured band along the edge.
  static ImageFilterConfig _filter(double blur, double s) {
    final b = ImageFilterConfig.blur(sigmaX: blur / 2, sigmaY: blur / 2, bounded: true);
    if (s == 1) return b;
    final m = <double>[
      .213 + .787 * s, .715 - .715 * s, .072 - .072 * s, 0, 0,
      .213 - .213 * s, .715 + .285 * s, .072 - .072 * s, 0, 0,
      .213 - .213 * s, .715 - .715 * s, .072 + .928 * s, 0, 0,
      0, 0, 0, 1, 0,
    ];
    return ImageFilterConfig.compose(outer: ImageFilterConfig(ui.ColorFilter.matrix(m)), inner: b);
  }

  @override
  Widget build(BuildContext context) {
    // Android: the same tinted surface without the frosted blur, which is Apple's material, not Android's
    final sc = scale;
    if (androidLook) {
      final box = DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: radius,
          boxShadow: shadow,
          border: edge == null ? null : Border.all(color: edge!, width: .5),
        ),
        child: child,
      );
      return sc == null ? box : Transform.scale(scale: sc, child: box);
    }
    final face = DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: radius,
        border: edge == null ? null : Border.all(color: edge!, width: .5),
      ),
      child: child,
    );
    return DecoratedBox(
        decoration: BoxDecoration(borderRadius: radius, boxShadow: shadow),
        child: ClipRRect(
          borderRadius: radius,
          clipper: sc == null ? null : _Pressed(radius, sc),
          child: BackdropFilter(
            filterConfig: _filter(blur, saturate),
            child: sc == null ? face : Transform.scale(scale: sc, child: face),
          ),
        ),
      );
  }
}

/// The glass's own shape, shrunk about its centre: what a pressed [Glass] shows of its blur.
class _Pressed extends CustomClipper<RRect> {
  final BorderRadius radius;
  final double scale;
  const _Pressed(this.radius, this.scale);
  @override
  RRect getClip(Size size) => (radius * scale).toRRect(Rect.fromCenter(center: size.center(Offset.zero), width: size.width * scale, height: size.height * scale));
  @override
  bool shouldReclip(_Pressed old) => old.scale != scale || old.radius != radius;
}
