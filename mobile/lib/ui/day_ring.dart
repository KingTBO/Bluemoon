// 轻伴's picture of the day in the sheet behind Today's place pill: the 24 hours as one ring, noon on top and the day
// going round with the clock, so the sun comes up on the left and goes down on the right (as on setup's compass: south
// on top, east to the left). The part of the ring where the sun is up is gold, the night is the night's blue, and the
// sun stands on the ring where the clock has it (0.313.0; Tengbo, 2026-12-24, of the arc of 0.309.0: "我不是特别满意 …
// 更有设计感一点"; from three ways on real pages he took the ring, "其实我觉得丙真不错 但是还有别的什么颜色吗", and from
// four colours on real pages picked "金与夜蓝").
//
// A picture of the day, not a measurement: the sun goes round by the clock, an hour is the same step all the way. It
// stands still, and it is the sun's day only: the moon on Today is how far the fast has come, so no real moon or phase
// is drawn here.
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

/// Where the sun is on the ring at [hour] of a day whose sun rises at [rise] and sets at [set] (hours of the place's
/// day): whether it is up, and how far round the ring it stands, 0 at the top (the middle of the day), .25 on the right,
/// .5 at the foot (the middle of the night), .75 on the left.
({bool up, double turn}) dayRingAt(double rise, double set, double hour) {
  final len = (set - rise + 24) % 24, since = (hour - rise + 24) % 24;
  return (up: len > 0 && since <= len, turn: ((since - len / 2) / 24 + 1) % 1);
}

/// The ring's colour where the sun stands [alt] degrees over the horizon: the night's blue under it, a dusk in between,
/// and gold over it, amber while the sun is low and pale gold when it is high. On the season's paper ([paper]) the gold
/// is the season's own and the night is ink; [dark] is the phone's dark mode, or the season's night.
Color dayRingTint(double alt, {required bool paper, required bool dark}) {
  double smooth(double x) {
    x = x.clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  final t = smooth((alt + 7) / 14), hi = smooth(alt / 32);
  final Color night, dusk, low, high;
  if (paper) {
    night = dark ? const Color(0xFF131218) : const Color(0xFF3B3431);
    dusk = dark ? const Color(0xFF7A5A3A) : const Color(0xFFB98A52);
    low = const Color(0xFFD9A441);
    high = const Color(0xFFF0D896);
  } else {
    night = dark ? const Color(0xFF2A3266) : const Color(0xFF161D45);
    dusk = const Color(0xFFC0626A);
    low = const Color(0xFFFFA83D);
    high = const Color(0xFFFFE19A);
  }
  final day = Color.lerp(low, high, hi)!;
  return t < .5 ? Color.lerp(night, dusk, t * 2)! : Color.lerp(dusk, day, (t - .5) * 2)!;
}

class DayRing extends StatelessWidget {
  final double rise, set, hour;

  /// The ring's colours once round from the top, with the clock; the first and the last are the same place.
  final List<Color> tints;

  /// The sun: its disc and the line round it by day, its ring by night, and its glow.
  final Color sun, rim, glow;

  /// What is behind the ring (the card), which also cuts the two marks at sunrise and sunset, and its fine edges.
  final Color card, edge;
  const DayRing({super.key, required this.rise, required this.set, required this.hour, required this.tints, required this.sun, required this.rim, required this.glow, required this.card, required this.edge});

  static const size = 168.0;

  /// How thick the ring is, and how far its middle line is from the middle of the picture.
  static const thick = 15.0, radius = size / 2 - thick / 2 - 5;

  /// How wide the room inside the ring is.
  static const room = (radius - thick / 2) * 2;

  /// Where on the picture the ring is [turn] of the way round from the top.
  static Offset at(double turn) {
    final a = turn * 2 * math.pi - math.pi / 2;
    return const Offset(size / 2, size / 2) + Offset(math.cos(a), math.sin(a)) * radius;
  }

  /// Where the sun is drawn.
  static Offset spot(double rise, double set, double hour) => at(dayRingAt(rise, set, hour).turn);

  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _DayRingPainter(this)));
}

class _DayRingPainter extends CustomPainter {
  final DayRing w;
  _DayRingPainter(this.w);

  @override
  void paint(Canvas c, Size z) {
    const o = Offset(DayRing.size / 2, DayRing.size / 2), r = DayRing.radius, th = DayRing.thick;
    final rect = Rect.fromCircle(center: o, radius: r);
    c.drawCircle(o, r, Paint()..shader = SweepGradient(colors: w.tints, transform: const GradientRotation(-math.pi / 2)).createShader(rect)..style = PaintingStyle.stroke..strokeWidth = th);
    final edge = Paint()..color = w.edge..style = PaintingStyle.stroke..strokeWidth = 1;
    c.drawCircle(o, r + th / 2, edge);
    c.drawCircle(o, r - th / 2, edge);
    // a mark where the sun rises and where it sets
    final cut = Paint()..color = w.card..strokeWidth = 2.4;
    for (final h in [w.rise, w.set]) {
      final p = DayRing.spot(w.rise, w.set, h), out = (p - o) / r;
      c.drawLine(p - out * (th / 2 + 2), p + out * (th / 2 + 2), cut);
    }
    // where the sun is now: whole and lit by day, a ring by night
    final now = dayRingAt(w.rise, w.set, w.hour), p = DayRing.at(now.turn);
    if (now.up) {
      c.drawCircle(p, 17, Paint()..shader = RadialGradient(colors: [w.glow.withValues(alpha: .5), w.glow.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: p, radius: 17)));
      c.drawCircle(p, 8.5, Paint()..color = w.sun);
      c.drawCircle(p, 8.5, Paint()..color = w.rim..style = PaintingStyle.stroke..strokeWidth = 1.4);
    } else {
      final i = (now.turn * (w.tints.length - 1)).round();
      c.drawCircle(p, 8, Paint()..color = w.tints[i]);
      c.drawCircle(p, 6.5, Paint()..color = w.rim..style = PaintingStyle.stroke..strokeWidth = 1.8);
    }
  }

  @override
  bool shouldRepaint(_DayRingPainter o) =>
      o.w.rise != w.rise || o.w.set != w.set || o.w.hour != w.hour || o.w.sun != w.sun || o.w.rim != w.rim || o.w.glow != w.glow || o.w.card != w.card || o.w.edge != w.edge || !_same(o.w.tints, w.tints);

  static bool _same(List<Color> a, List<Color> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
