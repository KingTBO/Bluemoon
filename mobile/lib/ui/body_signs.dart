import 'package:flutter/widgets.dart';

import '../core/edition.dart';
import 'icons.dart';
import 'ph.dart';
import 'svg_path.dart';

/// A small line sign for each stage of a fast ("Your body now"), in a 24 x 24 box like [LineIcon]:
/// the main lines, then lines drawn fainter.
const _flame = 'M12 21c-3.6 0-6.5-2.7-6.5-6.3 0-2.6 1.6-4.3 3-6.2C9.8 6.6 10.8 5 11 3c3 1.8 6.5 5.6 7.5 9.5.9 4.3-2.3 8.5-6.5 8.5z';
const _flameIn = 'M12 21c-1.7 0-3-1.3-3-3 0-1.6 1.2-2.6 3-5 1.8 2.4 3 3.4 3 5 0 1.7-1.3 3-3 3z';

const stageSigns = <String, ({String d, String soft})>{
  // a fork and a knife
  'digest': (d: 'M7 3v7a2.5 2.5 0 0 0 5 0V3M9.5 3v18M17 3c-2 1.5-3 4-3 7h3zm0 7v11', soft: ''),
  // two calm waves
  'settle': (d: 'M3 9c3-3 5-3 8 0s5 3 10 0M3 15c3-3 5-3 8 0s5 3 10 0', soft: ''),
  // the six-sided ring of a sugar
  'sugar': (d: 'M12 3l7.5 4.5v9L12 21l-7.5-4.5v-9z', soft: 'M12 8.5l3.5 2v4l-3.5 2-3.5-2v-4z'),
  // fat burning speeds up: the flame (Tengbo, 2026-12-03)
  'switch': (d: _flame, soft: _flameIn),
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

/// 轻伴's signs are Phosphor's (lib/ui/ph.dart, 0.279.0): a fork and knife, waves, a hexagon and the fire. Each stage has
/// its own since 0.310.0 (Tengbo, 2026-12-24, of the two flames round the moon: "当身体在用新燃料的时侯 这个图标是一样的 …
/// 要和燃脂区分开", picked "甲 闪电"): the fire is 燃脂's alone, 新燃料 is a bolt of lightning (the body runs on another
/// source of energy) and 长时间断食 an hourglass. Bluemoon's are the same since 0.314.0, with its page per stage
/// ([newStages]); its three flames of before ([stageSigns]) are behind that switch.
const phStageSigns = {'digest': Ph.forkKnife, 'settle': Ph.waves, 'sugar': Ph.hexagon, 'switch': Ph.fire, 'fat': Ph.lightning, 'long': Ph.hourglass};

/// Draws a stage's sign centred on [c], [size] across.
void paintStageSign(Canvas canvas, String id, Offset c, double size, Color color, {double stroke = 1.8}) {
  final sg = stageSigns[id];
  if (sg == null) return;
  if (newStages) {
    canvas.save();
    canvas.translate(c.dx - size / 2, c.dy - size / 2);
    paintLineIcon(canvas, phStageSigns[id]!, size, color);
    canvas.restore();
    return;
  }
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

/// The filled flame of "Your body now" (orange, with a yellow heart), centred on [c], [size] across; [glow] (0..1) a
/// warm light around it, for the moment it lights.
void paintFlame(Canvas canvas, Offset c, double size, {double glow = 0}) {
  if (glow > 0) {
    final r = size * (.7 + .5 * glow);
    canvas.drawCircle(
      c.translate(0, size * .08),
      r,
      Paint()..shader = RadialGradient(colors: [const Color(0xFFFFB347).withValues(alpha: .7 * glow), const Color(0x00FFB347)]).createShader(Rect.fromCircle(center: c, radius: r)),
    );
  }
  canvas.save();
  canvas.translate(c.dx - size / 2, c.dy - size / 2);
  canvas.scale(size / 24);
  canvas.drawPath(svgPathOf(_flame), Paint()..color = flameOrange);
  canvas.drawPath(svgPathOf(_flameIn), Paint()..color = const Color(0xFFFFD84A));
  canvas.restore();
}

const flameOrange = Color(0xFFF28A1B);

/// The flame beside "Your body now" on Today, [size] across in a box of [box]; [scale] and [glow] carry the moment it
/// lights.
class Flame extends StatelessWidget {
  final double size, box, scale, glow;
  const Flame({super.key, required this.size, this.box = 22, this.scale = 1, this.glow = 0});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(box * .7, box), painter: _F(size * scale, glow)); // the flame is narrow: a box as narrow keeps the words close
}

class _F extends CustomPainter {
  final double size, glow;
  _F(this.size, this.glow);
  @override
  void paint(Canvas canvas, Size s) {
    if (size > .5) paintFlame(canvas, s.center(Offset.zero), size, glow: glow);
  }

  @override
  bool shouldRepaint(_F o) => o.size != size || o.glow != glow;
}
