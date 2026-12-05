// The crown a friend wears on the day they reached their own goal: on their picture in the list and on their star in the
// sky (Tengbo picked "A · Crown on top" on 2 Dec 2026). Everyone who reaches their own goal wears one, so it is never a
// ranking, and it says nothing about how long anyone fasted. Since 0.132.0 it is worn only while the fast still runs past
// the goal (core/friends.dart frCrown), and this file also draws the spark for days in a row.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'theme.dart';

/// The gold crown, drawn in a 26 x 20 box and scaled to [width].
class Crown extends StatelessWidget {
  final double width;
  const Crown({super.key, required this.width});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(width, width * 20 / 26), painter: _CrownPainter());
}

/// [child] (a round picture [size] wide) with the crown worn a little tilted on its top left when [on].
class Crowned extends StatelessWidget {
  final bool on;
  final double size;
  final Widget child;
  const Crowned({super.key, required this.on, required this.size, required this.child});
  @override
  Widget build(BuildContext context) {
    if (!on) return child;
    return Stack(clipBehavior: Clip.none, children: [
      child,
      Positioned(
        left: -size * .16,
        top: -size * .29,
        child: IgnorePointer(child: Transform.rotate(angle: -20 * math.pi / 180, child: Crown(key: const ValueKey('crown'), width: size * .63))),
      ),
    ]);
  }
}

class _CrownPainter extends CustomPainter {
  static const _edge = Color(0xFFB87400);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 26);
    final body = Path()
      ..moveTo(4.2, 16.2)
      ..lineTo(2.6, 6.2)
      ..lineTo(8.2, 10.1)
      ..lineTo(13, 3.2)
      ..lineTo(17.8, 10.1)
      ..lineTo(23.4, 6.2)
      ..lineTo(21.8, 16.2)
      ..close();
    final band = RRect.fromRectAndRadius(const Rect.fromLTWH(4, 15.2, 18, 3.2), const Radius.circular(1.2));
    // a soft shadow so the crown sits on the picture instead of floating over it
    final shade = Paint()
      ..color = const Color(0x4D784600)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);
    canvas.drawPath(body.shift(const Offset(0, 1)), shade);
    canvas.drawRRect(band.shift(const Offset(0, 1)), shade);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..color = _edge;
    canvas.drawPath(
      body,
      Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE98A), Color(0xFFFFC81E), Color(0xFFF29A00)], stops: [0, .55, 1]).createShader(const Rect.fromLTWH(0, 3, 26, 14)),
    );
    canvas.drawPath(body, line..strokeWidth = 1);
    final ball = Paint()..color = const Color(0xFFFFD84A);
    line.strokeWidth = .8;
    for (final (c, r) in const [(Offset(2.6, 5.4), 1.7), (Offset(13, 2.6), 1.9), (Offset(23.4, 5.4), 1.7)]) {
      canvas.drawCircle(c, r, ball);
      canvas.drawCircle(c, r, line);
    }
    canvas.drawRRect(band, Paint()..color = const Color(0xFFF5A800));
    canvas.drawRRect(band, line);
  }

  @override
  bool shouldRepaint(_CrownPainter oldDelegate) => false;
}

/// Days in a row by a friend's name (0.132.0): a gold four-point spark and the count. [small] is the star's label in the sky.
class StreakMark extends StatelessWidget {
  final int n;
  final bool small;
  const StreakMark(this.n, {super.key, this.small = false});
  @override
  Widget build(BuildContext context) {
    final dark = Palette.of(context).dark, s = small ? 9.0 : 11.0;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      CustomPaint(size: Size.square(s), painter: SparkPainter()),
      SizedBox(width: small ? 2 : 2.5),
      Text('$n', style: TextStyle(fontSize: small ? 11 : 13, height: small ? 12 / 11 : 1.25, fontWeight: FontWeight.w600, letterSpacing: -.1, color: dark ? const Color(0xFFFFD45E) : const Color(0xFF9A6200), fontFeatures: const [FontFeature.tabularFigures()])),
    ]);
  }
}

/// The spark: four points drawn in to a narrow waist, in the crown's gold.
class SparkPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size z) {
    final k = z.width / 20;
    c.translate(z.width / 2, z.height / 2);
    c.scale(k);
    final p = Path()
      ..moveTo(0, -10)
      ..cubicTo(1.2, -3.6, 3.6, -1.2, 10, 0)
      ..cubicTo(3.6, 1.2, 1.2, 3.6, 0, 10)
      ..cubicTo(-1.2, 3.6, -3.6, 1.2, -10, 0)
      ..cubicTo(-3.6, -1.2, -1.2, -3.6, 0, -10)
      ..close();
    c.drawPath(p, Paint()..color = const Color(0xFFFFB800));
  }

  @override
  bool shouldRepaint(SparkPainter o) => false;
}
