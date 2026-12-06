import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The flat moon disc: an unlit circle that fills with a wedge from 12 o'clock, counter-clockwise, as the fast goes on.
/// Full at the goal and it stays full after (no colour change: extra time is not scored).
/// (The 3D moon and sun of the web app come later, once the creative team's design is final.)
class Disc extends StatelessWidget {
  final double progress; // 0..1
  final Color lit, unlit, rim;
  final double size;
  const Disc({super.key, required this.progress, required this.lit, required this.unlit, required this.rim, this.size = 220});
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _DiscPainter(progress.clamp(0, 1).toDouble(), lit, unlit, rim)),
  );
}

class _DiscPainter extends CustomPainter {
  final double p;
  final Color lit, unlit, rim;
  _DiscPainter(this.p, this.lit, this.unlit, this.rim);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = unlit);
    if (p >= 1) {
      canvas.drawCircle(c, r, Paint()..color = lit);
    } else if (p > 0) {
      final rect = Rect.fromCircle(center: c, radius: r);
      canvas.drawArc(rect, -math.pi / 2, -2 * math.pi * p, true, Paint()..color = lit);
    }
    canvas.drawCircle(
      c,
      r - .5,
      Paint()
        ..color = rim
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_DiscPainter o) => o.p != p || o.lit != lit || o.unlit != unlit || o.rim != rim;
}
