// 轻伴's picture of the day in the sheet behind Today's place pill (0.306.0; Tengbo, 2026-12-24, of 月亮和太阳 and
// 你的计划: "内容都很好 但你觉得还有什么提升的必要或者点吗？优化一下？", and of three ways on real pages picked the one with
// the arc): the sun's way over the horizon, sunrise on the left and sunset on the right (as on setup's compass: south
// on top, east to the left), a dot where the sun is now, and under the horizon by night its way back in dots.
//
// A picture of the day, not a measurement: the dot goes along the arc by the clock (halfway at the middle of the day
// or of the night), not by the sun's true height. It stands still, and it is the sun's way only: the moon on Today is
// how far the fast has come, so no real moon or phase is drawn here.
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

/// Where the sun is on the picture at [hour] of a day whose sun rises at [rise] and sets at [set] (hours of the
/// place's day): whether it is up, and how far along its way by day or by night, 0 to 1.
({bool up, double t}) dayArcAt(double rise, double set, double hour) {
  final len = (set - rise + 24) % 24, since = (hour - rise + 24) % 24;
  if (len <= 0) return (up: false, t: since / 24);
  if (since <= len) return (up: true, t: since / len);
  return (up: false, t: (since - len) / (24 - len));
}

class DayArc extends StatelessWidget {
  final double rise, set, hour;

  /// The line, the horizon, the sun and what is behind it (the card).
  final Color line, horizon, sun, card;
  const DayArc({super.key, required this.rise, required this.set, required this.hour, required this.line, required this.horizon, required this.sun, required this.card});

  static const height = 118.0;

  /// The horizon's height in the picture, the arc's top, how deep the night's way goes and how far the ends stand in.
  static const ground = 86.0, top = 8.0, deep = 26.0, inset = 18.0;

  /// Where the sun's dot is drawn in a picture [w] wide.
  static Offset spot(double w, double rise, double set, double hour) {
    final at = dayArcAt(rise, set, hour), cx = w / 2, rx = w / 2 - inset, a = math.pi * at.t;
    return at.up ? Offset(cx - rx * math.cos(a), ground - (ground - top) * math.sin(a)) : Offset(cx + rx * math.cos(a), ground + deep * math.sin(a));
  }

  @override
  Widget build(BuildContext context) => SizedBox(width: double.infinity, height: height, child: CustomPaint(painter: _DayArcPainter(this)));
}

class _DayArcPainter extends CustomPainter {
  final DayArc w;
  _DayArcPainter(this.w);

  @override
  void paint(Canvas c, Size z) {
    const g = DayArc.ground;
    final cx = z.width / 2, rx = z.width / 2 - DayArc.inset, ry = g - DayArc.top;
    c.drawLine(const Offset(0, g), Offset(z.width, g), Paint()..color = w.horizon..strokeWidth = 1);
    // the sun's way by day
    c.drawArc(Rect.fromCenter(center: Offset(cx, g), width: rx * 2, height: ry * 2), math.pi, math.pi, false, Paint()..color = w.line..style = PaintingStyle.stroke..strokeWidth = 1.4..strokeCap = StrokeCap.round);
    // and its way back under the horizon by night, in dots
    final dot = Paint()..color = w.line.withValues(alpha: w.line.a * .6);
    for (var i = 1; i < 28; i++) {
      final a = math.pi * i / 28;
      c.drawCircle(Offset(cx + rx * math.cos(a), g + DayArc.deep * math.sin(a)), .9, dot);
    }
    for (final x in [cx - rx, cx + rx]) {
      c.drawCircle(Offset(x, g), 2.6, Paint()..color = w.line.withValues(alpha: 1));
    }
    // where the sun is now: whole by day, a ring by night
    final at = DayArc.spot(z.width, w.rise, w.set, w.hour);
    if (dayArcAt(w.rise, w.set, w.hour).up) {
      c.drawCircle(at, 13, Paint()..color = w.sun.withValues(alpha: .16));
      c.drawCircle(at, 7, Paint()..color = w.sun);
    } else {
      c.drawCircle(at, 6.5, Paint()..color = w.card);
      c.drawCircle(at, 5.5, Paint()..color = w.sun..style = PaintingStyle.stroke..strokeWidth = 1.6);
    }
  }

  @override
  bool shouldRepaint(_DayArcPainter o) => o.w.rise != w.rise || o.w.set != w.set || o.w.hour != w.hour || o.w.line != w.line || o.w.horizon != w.horizon || o.w.sun != w.sun || o.w.card != w.card;
}
