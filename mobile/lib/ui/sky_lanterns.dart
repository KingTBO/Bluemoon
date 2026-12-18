import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'svg_path.dart' show svgPathOf;

/// 孔明灯: the sky lanterns of 元宵 night in 轻伴's 「节后轻断季」 (Tengbo picked them for the moon's close-up,
/// 2026-12-10; the mock is m.html?v=y in /mnt/project-files/fasting-app/china/spring-season/src/). Paper, three ribs,
/// a flame and a halo, drawn in code. They rise slowly past the full moon; with Reduce Motion they hang still.
class SkyLanterns extends StatefulWidget {
  final bool still;
  const SkyLanterns({super.key, this.still = false});
  @override
  State<SkyLanterns> createState() => _SkyLanternsState();
}

class _SkyLanternsState extends State<SkyLanterns> with SingleTickerProviderStateMixin {
  final _t = ValueNotifier(0.0);
  late final Ticker _tick = createTicker((e) => _t.value = e.inMicroseconds / 1e6);

  @override
  void initState() {
    super.initState();
    if (!widget.still) _tick.start();
  }

  @override
  void didUpdateWidget(SkyLanterns old) {
    super.didUpdateWidget(old);
    if (widget.still && _tick.isActive) _tick.stop();
    if (!widget.still && !_tick.isActive) _tick.start();
  }

  @override
  void dispose() {
    _tick.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(child: ExcludeSemantics(child: RepaintBoundary(child: CustomPaint(painter: SkyLanternPainter(_t), size: Size.infinite))));
}

/// One lantern of the sky: where it starts on a 393 x 852 screen, its size, tilt and how clearly it shows.
typedef SkyLamp = ({double x, double y, double s, double rot, double op, double halo});

class SkyLanternPainter extends CustomPainter {
  final ValueListenable<double> t;
  SkyLanternPainter(this.t) : super(repaint: t);

  static final Path _body = svgPathOf('M-9 16 C-12 8 -15 0 -15 -8 C-15 -19 -8 -24 0 -24 C8 -24 15 -19 15 -8 C15 0 12 8 9 16 Z');
  static final Path _ribs = svgPathOf('M-5.2 -23.4 C-8.6 -8 -7 6 -4.6 16 M5.2 -23.4 C8.6 -8 7 6 4.6 16 M0 -24 V16');
  static final Path _crown = svgPathOf('M-15 -8 C-15 -19 -8 -24 0 -24 C8 -24 15 -19 15 -8');

  /// Far, middle and near, as in the picture: many small ones far away, ten in the middle, two close by.
  static final List<SkyLamp> lamps = () {
    var seed = 41;
    double rnd() {
      seed = (seed * 16807) % 2147483647;
      return (seed - 1) / 2147483646;
    }

    final l = <SkyLamp>[];
    for (var i = 0; i < 22; i++) {
      final x = 10 + rnd() * 373, y = 90 + rnd() * 560, s = .2 + rnd() * .22;
      l.add((x: x, y: y, s: s, rot: (rnd() - .5) * 14, op: .5 + rnd() * .3, halo: .7));
    }
    for (final (x, y, s, r) in const [(92.0, 470.0, .62, -5.0), (318.0, 392.0, .7, 6.0), (214.0, 566.0, .52, 3.0), (150.0, 270.0, .46, -4.0), (342.0, 612.0, .6, -7.0), (262.0, 196.0, .4, 5.0), (40.0, 236.0, .42, 7.0), (112.0, 600.0, .5, 4.0), (290.0, 640.0, .44, -3.0), (196.0, 430.0, .34, 2.0)]) {
      l.add((x: x, y: y, s: s, rot: r, op: .96, halo: .9));
    }
    for (final (x, y, s, r) in const [(44.0, 650.0, 1.5, -6.0), (358.0, 512.0, 1.15, 8.0)]) {
      l.add((x: x, y: y, s: s, rot: r, op: 1.0, halo: 1.0));
    }
    return l;
  }();

  static final _paper = ui.Gradient.linear(const Offset(0, -24), const Offset(0, 16), const [Color(0xFFA83218), Color(0xFFDD5A26), Color(0xFFF6A03A), Color(0xFFFFE9A6)], const [0, .32, .68, 1]);
  static final _inner = ui.Gradient.radial(const Offset(0, 9.4), 26, const [Color(0xF2FFF7D2), Color(0x80FFD27A), Color(0x00FFB040)], const [0, .5, 1]);
  static final _halo = ui.Gradient.radial(const Offset(0, 2), 58, const [Color(0x8CFFB45A), Color(0x2EFF9A3C), Color(0x00FF9A3C)], const [0, .45, 1]);

  /// One lantern at the origin, 30 wide and 40 tall before [s].
  static void lantern(Canvas canvas, Offset at, double s, {double rot = 0, double op = 1, double halo = 1}) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(rot * math.pi / 180);
    canvas.scale(s);
    int a(double v) => (255 * (v * op).clamp(0.0, 1.0)).round();
    if (halo > 0) canvas.drawCircle(const Offset(0, 2), 58, Paint()..shader = _halo..color = Color.fromARGB(a(halo), 255, 255, 255));
    canvas.drawPath(_body, Paint()..shader = _paper..color = Color.fromARGB(a(1), 255, 255, 255));
    canvas.save();
    canvas.clipPath(_body);
    canvas.drawRect(const Rect.fromLTWH(-16, -25, 32, 42), Paint()..shader = _inner..color = Color.fromARGB(a(1), 255, 255, 255));
    canvas.restore();
    canvas.drawPath(
        _ribs,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .7
          ..color = Color.fromARGB(a(.28), 0x7a, 0x2a, 0x10));
    canvas.drawPath(
        _crown,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8
          ..color = Color.fromARGB(a(.35), 0xFF, 0xD9, 0xA0));
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 16), width: 18, height: 4.6), Paint()..color = Color.fromARGB(a(1), 0x6a, 0x2a, 0x10));
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 15.6), width: 11, height: 4), Paint()..color = Color.fromARGB(a(.7), 0xFF, 0xE0, 0x8A));
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 15.2), width: 5.2, height: 6.8), Paint()..color = Color.fromARGB(a(1), 0xFF, 0xF8, 0xDA));
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, kx = w / 393, ky = h / 852, time = t.value;
    // the warm light of the town below
    canvas.drawRect(
      Rect.fromLTWH(0, h * .54, w, h * .46),
      Paint()..shader = ui.Gradient.linear(Offset(0, h * .54), Offset(0, h), const [Color(0x00FF9A3C), Color(0x33FF9A3C)]),
    );
    final span = 852.0 + 160;
    for (var i = 0; i < lamps.length; i++) {
      final l = lamps[i];
      // near ones rise faster than far ones; each sways a little on its own beat
      final y = ((l.y + 80 - time * (5 + 16 * l.s)) % span + span) % span - 80;
      final x = l.x + math.sin(time * .35 + i * 1.7) * 5 * l.s;
      // they come up out of the glow and thin out towards the top
      final fade = (y / 120).clamp(0.0, 1.0) * ((852 - y) / 60).clamp(0.0, 1.0);
      lantern(canvas, Offset(x * kx, y * ky), l.s * math.min(kx, ky), rot: l.rot + math.sin(time * .5 + i) * 2, op: l.op * fade, halo: l.halo);
    }
  }

  @override
  bool shouldRepaint(SkyLanternPainter o) => false;
}
