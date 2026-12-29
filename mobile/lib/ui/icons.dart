import 'package:flutter/widgets.dart';

import 'svg_path.dart';

/// The web app's line icons (index.html, js/app.js), drawn from the same SVG paths in a 24 x 24 box.
///
/// 轻伴's icons are Phosphor's (lib/ui/ph.dart, 0.279.0): a [d] that starts with `@` holds finished drawings in a 256
/// box, `@regular;bold` or `@regular;bold;fill`. They are filled shapes, so [stroke] and [box] are not read: the bold
/// drawing is taken under 20 points, the regular one from 20, and the filled one when [fill] is asked for and there is one.
class LineIcon extends StatelessWidget {
  final String d; // SVG path data; circles as 'c cx cy r' entries separated by '|'
  final double size, stroke, box;
  final Color color;
  final bool fill;
  const LineIcon(this.d, {super.key, this.size = 24, this.stroke = 1.7, required this.color, this.box = 24, this.fill = false});

  // tab bar
  static const moon = 'M20.5 13.2A8.5 8.5 0 1 1 10.8 3.5a6.8 6.8 0 0 0 9.7 9.7z';
  static const sun = 'c 12 12 4|M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4';
  static const days = 'M7 4.5H17A3.5 3.5 0 0 1 20.5 8V17A3.5 3.5 0 0 1 17 20.5H7A3.5 3.5 0 0 1 3.5 17V8A3.5 3.5 0 0 1 7 4.5Z|M3.5 9.5h17M8 2.5v4M16 2.5v4';
  static const friends = 'c 9 8.5 3.4|M2.8 19.5a6.2 6.2 0 0 1 12.4 0|M15.6 5.4a3.2 3.2 0 0 1 0 6.2M17.5 14.2a6 6 0 0 1 3.7 5.3';
  static const me = 'c 12 12 9.5|c 12 10 3.2|M6.2 18.6a6.5 6.5 0 0 1 11.6 0';
  // small ones
  static const info = 'c 12 12 9.5|M12 11v5.2';
  static const edit = 'M4 20h4L19 9l-4-4L4 16z|M13.5 6.5l4 4';
  static const chevDown = 'M1.5 1.5 6 6l4.5-4.5'; // box 12 x 8
  static const chev = 'M1.5 1.5 7 7l-5.5 5.5'; // box 8 x 14
  static const chevUp = 'M1.5 9.25 7 3.75l5.5 5.5'; // box 14, centred: the handle of a sheet that comes up
  static const check = 'M5 12.5l4.5 4.5L19 7.5';
  static const near = 'M21 3 3 10.4l7.7 2.9 2.9 7.7z'; // the arrow that marks where you are, as in a weather app
  static const close = 'M7 7l10 10M17 7 7 17';
  static const plus = 'M12 5.5v13M5.5 12h13'; // one more and one less, on a small round button (Edit fast's goal)
  static const minus = 'M5.5 12h13';
  // a bowl with steam: "Eating again" after a long fast (lib/screens/eat_again.dart)
  static const bowl = 'M3.5 11.5h17a8.5 8.5 0 0 1-17 0z|M8.5 5v3M12 3.5v4.5M15.5 5v3';
  // Days before a first fast (0.340.0): the sky to hold, the widget, the stages of a fast, the backup, the import
  static const star = 'M12 3.6l2.55 5.2 5.75.83-4.15 4.05.98 5.72L12 16.7l-5.13 2.7.98-5.72L3.7 9.63l5.75-.83z';
  static const grid = 'M5 4H9.5A1 1 0 0 1 10.5 5V9.5A1 1 0 0 1 9.5 10.5H5A1 1 0 0 1 4 9.5V5A1 1 0 0 1 5 4Z|M14.5 4H19A1 1 0 0 1 20 5V9.5A1 1 0 0 1 19 10.5H14.5A1 1 0 0 1 13.5 9.5V5A1 1 0 0 1 14.5 4Z|M5 13.5H9.5A1 1 0 0 1 10.5 14.5V19A1 1 0 0 1 9.5 20H5A1 1 0 0 1 4 19V14.5A1 1 0 0 1 5 13.5Z|M14.5 13.5H19A1 1 0 0 1 20 14.5V19A1 1 0 0 1 19 20H14.5A1 1 0 0 1 13.5 19V14.5A1 1 0 0 1 14.5 13.5Z';
  static const path = 'c 5.5 18.5 2|c 18.5 5.5 2|M7.5 18.5H16A3.25 3.25 0 0 0 16 12H8A3.25 3.25 0 0 1 8 5.5H16.5';
  static const cloudUp = 'M7.5 18.5A4.3 4.3 0 0 1 7 9.93A5.4 5.4 0 0 1 17.4 10.6A4 4 0 0 1 17 18.5|M12 19.5v-6.5M9.3 15.4l2.7-2.7 2.7 2.7';
  static const importIn = 'M12 4v10M8.2 10.4l3.8 3.8 3.8-3.8|M4.5 15v2.5A2.5 2.5 0 0 0 7 20H17A2.5 2.5 0 0 0 19.5 17.5V15';
  // a phone with the Moon rising in it: make the close-up the phone's wallpaper (Android); the second fills the Moon in
  static const wallpaper = 'M9.5 2.5H14.5A3 3 0 0 1 17.5 5.5V18.5A3 3 0 0 1 14.5 21.5H9.5A3 3 0 0 1 6.5 18.5V5.5A3 3 0 0 1 9.5 2.5Z|M6.6 16.4a7.6 7.6 0 0 1 10.8 0';
  static const wallpaperOn = 'M6.6 16.4a7.6 7.6 0 0 1 10.8 0v2.1a3 3 0 0 1-3 3h-4.8a3 3 0 0 1-3-3z';

  /// The shapes a Phosphor drawing is made of at [size] points (for the tests: which of its drawings is taken).
  static List<Path> phPaths(String d, double size, {bool fill = false}) => [for (final st in _P._phSteps(d, size, fill)) st.path];

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _P(d, stroke, color, box, fill));
}

class _P extends CustomPainter {
  final String d;
  final double stroke, box;
  final Color color;
  final bool fill;
  _P(this.d, this.stroke, this.color, this.box, this.fill);

  static final _cache = <String, Path>{};
  static Path _path(String d) => _cache[d] ??= () {
        final p = Path();
        for (final part in d.split('|')) {
          if (part.startsWith('c ')) {
            final n = part.substring(2).split(' ').map(double.parse).toList();
            p.addOval(Rect.fromCircle(center: Offset(n[0], n[1]), radius: n[2]));
          } else {
            p.addPath(svgPath(part), Offset.zero);
          }
        }
        return p;
      }();

  // A Phosphor drawing: steps separated by '|'. `~w path` strokes a path w wide (our own two, drawn on Phosphor's grid),
  // `c cx cy r` fills a circle, anything else fills a path.
  static final _ph = <String, List<({Path path, double stroke})>>{};
  static List<({Path path, double stroke})> _phSteps(String d, double size, bool fill) {
    final key = '${fill ? 2 : (size < 20 ? 1 : 0)}$d';
    return _ph[key] ??= () {
      final all = d.substring(1).split(';');
      final one = fill && all.length > 2 ? all[2] : all[size < 20 ? 1 : 0];
      return [
        for (final st in one.split('|'))
          if (st.startsWith('~'))
            (path: svgPath(st.substring(st.indexOf(' ') + 1)), stroke: double.parse(st.substring(1, st.indexOf(' '))))
          else if (st.startsWith('c '))
            (path: _path(st), stroke: 0.0)
          else
            (path: svgPath(st), stroke: 0.0),
      ];
    }();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (d.startsWith('@')) {
      canvas.scale(size.width / 256);
      for (final st in _phSteps(d, size.width, fill)) {
        canvas.drawPath(
          st.path,
          Paint()
            ..color = color
            ..style = st.stroke > 0 ? PaintingStyle.stroke : PaintingStyle.fill
            ..strokeWidth = st.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }
      return;
    }
    final k = size.width / box;
    canvas.scale(k);
    canvas.drawPath(
      _path(d),
      Paint()
        ..color = color
        ..style = fill ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    if (d == LineIcon.info) canvas.drawCircle(const Offset(12, 7.9), 1.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_P o) => o.d != d || o.color != color || o.stroke != stroke || o.fill != fill;
}

/// Draws a Phosphor drawing ([LineIcon]'s `@` form) [size] across with its corner at the canvas's origin, for painters
/// that place an icon themselves.
void paintLineIcon(Canvas canvas, String d, double size, Color color, {bool fill = false}) {
  canvas.save();
  _P(d, 0, color, 256, fill).paint(canvas, Size.square(size));
  canvas.restore();
}

/// The small moon or sun beside the stage name and the start and finish times, drawn with the disc's own gradients.
class SkyGlyph extends StatelessWidget {
  final bool moon;
  final double size;
  final Color rim;
  final bool glow;

  /// 轻伴's 节后轻断季 on Today: the gold moon and the 朱砂 red sun of the large disc there (0.302.0, `Orb.ink`).
  final bool ink;
  const SkyGlyph({super.key, required this.moon, required this.rim, this.size = 22, this.glow = false, this.ink = false});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _G(moon, rim, glow, ink));
}

class _G extends CustomPainter {
  final bool moon, glow, ink;
  final Color rim;
  _G(this.moon, this.rim, this.glow, this.ink);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    const c = Offset(12, 12);
    final rect = Rect.fromCircle(center: c, radius: 10.5);
    final g = moon
        ? RadialGradient(center: const Alignment(-.24, -.32), radius: .78, colors: ink ? const [Color(0xFFE6D0A2), Color(0xFFC2AC80), Color(0xFF9E885D)] : const [Color(0xFFFFFFFF), Color(0xFFEEE8D9), Color(0xFFCFC7B2)], stops: const [0, .55, 1])
        : RadialGradient(center: const Alignment(-.2, -.28), radius: .78, colors: ink ? const [Color(0xFFFF7A4A), Color(0xFFEF6239), Color(0xFFE04A28)] : const [Color(0xFFFFF6C2), Color(0xFFFFD21F), Color(0xFFF5A800)], stops: const [0, .5, 1]);
    if (glow && !moon) {
      canvas.drawCircle(c, 10.5, Paint()
        ..color = ink ? const Color(0x73E04A28) : const Color(0x73FFBE00)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
    }
    canvas.drawCircle(c, 10.5, Paint()..shader = g.createShader(rect));
    canvas.drawCircle(c, 10.5, Paint()
      ..color = rim
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8);
    if (moon) {
      canvas.drawCircle(const Offset(8.6, 9.4), 2.1, Paint()..color = const Color(0x1A3C321E));
      canvas.drawCircle(const Offset(14.6, 14.6), 2.8, Paint()..color = const Color(0x173C321E));
      canvas.drawCircle(const Offset(14, 7.4), 1.2, Paint()..color = const Color(0x143C321E));
    }
  }

  @override
  bool shouldRepaint(_G o) => o.moon != moon || o.rim != rim || o.ink != ink;
}
