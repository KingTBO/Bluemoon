import 'package:flutter/widgets.dart';

import 'svg_path.dart';

/// A small line sign for each stage of a fast ("Your body now"), in a 24 x 24 box like [LineIcon]:
/// the main lines, then lines drawn fainter.
const stageSigns = <String, ({String d, String soft})>{
  // a fork and a knife
  'digest': (d: 'M7 3v7a2.5 2.5 0 0 0 5 0V3M9.5 3v18M17 3c-2 1.5-3 4-3 7h3zm0 7v11', soft: ''),
  // two calm waves
  'settle': (d: 'M3 9c3-3 5-3 8 0s5 3 10 0M3 15c3-3 5-3 8 0s5 3 10 0', soft: ''),
  // the six-sided ring of a sugar
  'sugar': (d: 'M12 3l7.5 4.5v9L12 21l-7.5-4.5v-9z', soft: 'M12 8.5l3.5 2v4l-3.5 2-3.5-2v-4z'),
  // one fuel out, another in
  'switch': (d: 'M4 8h13l-3.5-3.5M20 16H7l3.5 3.5', soft: ''),
  // a flame
  'fat': (
    d: 'M12 21c-3.6 0-6.5-2.7-6.5-6.3 0-2.6 1.6-4.3 3-6.2C9.8 6.6 10.8 5 11 3c3 1.8 6.5 5.6 7.5 9.5.9 4.3-2.3 8.5-6.5 8.5z',
    soft: 'M12 21c-1.7 0-3-1.3-3-3 0-1.6 1.2-2.6 3-5 1.8 2.4 3 3.4 3 5 0 1.7-1.3 3-3 3z',
  ),
  // the same flame, a day on
  'long': (
    d: 'M12 21c-3.6 0-6.5-2.7-6.5-6.3 0-2.6 1.6-4.3 3-6.2C9.8 6.6 10.8 5 11 3c3 1.8 6.5 5.6 7.5 9.5.9 4.3-2.3 8.5-6.5 8.5z',
    soft: 'M12 21c-1.7 0-3-1.3-3-3 0-1.6 1.2-2.6 3-5 1.8 2.4 3 3.4 3 5 0 1.7-1.3 3-3 3z',
  ),
};

/// Draws a stage's sign centred on [c], [size] across.
void paintStageSign(Canvas canvas, String id, Offset c, double size, Color color, {double stroke = 1.8}) {
  final sg = stageSigns[id];
  if (sg == null) return;
  canvas.save();
  canvas.translate(c.dx - size / 2, c.dy - size / 2);
  canvas.scale(size / 24);
  Paint p(double a) => Paint()
    ..color = color.withValues(alpha: color.a * a)
    ..style = PaintingStyle.stroke
    ..strokeWidth = stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  canvas.drawPath(svgPathOf(sg.d), p(1));
  if (sg.soft.isNotEmpty) canvas.drawPath(svgPathOf(sg.soft), p(.55));
  canvas.restore();
}

class StageSign extends StatelessWidget {
  final String id;
  final double size;
  final Color color;
  const StageSign(this.id, {super.key, this.size = 22, required this.color});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _S(id, color));
}

class _S extends CustomPainter {
  final String id;
  final Color color;
  _S(this.id, this.color);
  @override
  void paint(Canvas canvas, Size size) => paintStageSign(canvas, id, size.center(Offset.zero), size.width, color);
  @override
  bool shouldRepaint(_S o) => o.id != id || o.color != color;
}
