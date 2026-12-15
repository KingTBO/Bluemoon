// The sky pictures (the web app's js/avatars.js), drawn from the same shapes in a 40 x 40 box centred on 0. Friends shows them
// for every person; the default picture for an account comes from its id, so each account starts with its own.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/edition.dart';
import 'svg_path.dart';
import 'theme.dart';

class AvatarInfo {
  final String id, en, _zh;
  final int unlock;
  const AvatarInfo(this.id, this.en, this._zh, [this.unlock = 0]);

  /// The name in 中文. 轻伴's Friends sky is the 二十四节气 with their 星宿, not the star signs, so there the picture of
  /// joined stars is 星宿 (Chen's copy review, 2026-12-15); Bluemoon keeps 星座.
  String get zh => isChina && id == 'stars' ? '星宿' : _zh;
}

const avatarList = [
  AvatarInfo('crescent', 'Crescent moon', '新月'),
  AvatarInfo('full', 'Full moon', '满月'),
  AvatarInfo('sunrise', 'Sunrise', '日出'),
  AvatarInfo('star', 'Morning star', '晨星'),
  AvatarInfo('stars', 'Your stars', '星座'),
  AvatarInfo('lantern', 'Lantern', '灯笼'),
  AvatarInfo('tea', 'A cup of tea', '一杯茶'),
  AvatarInfo('drop', 'Water drop', '一滴水'),
  AvatarInfo('eclipse', 'Eclipse', '日食'),
];

AvatarInfo? findAvatar(String? id) {
  for (final a in avatarList) {
    if (a.id == id) return a;
  }
  return null;
}

/// One of the open pictures, picked from the account id (the web app's defaultIcon: the same id gives the same picture).
String defaultIcon(String uid) {
  final open = avatarList.where((a) => a.id != 'eclipse').toList(); // the same defaults as before Eclipse opened
  var h = 0;
  for (final c in uid.codeUnits) {
    h = (h * 31 + c) & 0xFFFFFFFF;
  }
  return open[h % open.length].id;
}

/// A person's picture in a circle: theirs, or the default for their id.
class SkyAvatar extends StatelessWidget {
  final String? id;
  final String uid;
  final double size;
  const SkyAvatar(this.id, {super.key, this.uid = '', required this.size});
  @override
  Widget build(BuildContext context) {
    final k = findAvatar(id) != null ? id! : defaultIcon(uid);
    return SizedBox.square(dimension: size, child: ClipOval(child: CustomPaint(painter: _AvatarPainter(k))));
  }
}

class _AvatarPainter extends CustomPainter {
  final String k;
  _AvatarPainter(this.k);

  static final _paths = <String, Path>{};
  static Path _p(String d) => _paths[d] ??= svgPath(d);

  /// SVG's objectBoundingBox radial gradient over [box].
  static Shader _rad(Rect box, double cx, double cy, double r, List<Color> c, List<double> s) =>
      RadialGradient(center: Alignment(cx * 2 - 1, cy * 2 - 1), radius: r, colors: c, stops: s).createShader(box);
  static Rect _c(double x, double y, double r) => Rect.fromCircle(center: Offset(x, y), radius: r);
  static Shader _m(Rect b) => _rad(b, .35, .32, .75, const [Color(0xFFFFFFFF), Color(0xFFEEE8D9), Color(0xFFC9BFA7)], const [0, .6, 1]);
  static Shader _s(Rect b) => _rad(b, .38, .34, .8, const [Color(0xFFFFF6C2), Color(0xFFFFD21F), Color(0xFFFFA900)], const [0, .55, 1]);
  static Shader _g(Rect b) => _rad(b, .5, .5, .5, const [Color(0xB3FFD60A), Color(0xB3FFD60A), Color(0x00FFD60A)], const [0, .3, 1]);
  static Paint _f(Color c, [double o = 1]) => Paint()..color = c.withValues(alpha: c.a * o);
  static Paint _st(Color c, double w, [double o = 1]) => Paint()
    ..color = c.withValues(alpha: c.a * o)
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round;
  static const _w = Color(0xFFFFFFFF);

  void _bg(Canvas c, int a, int b) {
    final r = _c(0, 0, 20);
    c.drawCircle(Offset.zero, 20, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(a), Color(b)]).createShader(r));
  }

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.translate(size.width / 2, size.height / 2);
    c.scale(size.width / 40);
    switch (k) {
      case 'crescent':
        _bg(c, 0xFF2C3762, 0xFF0E1430);
        final moon = Path.combine(PathOperation.difference, Path()..addOval(_c(0, 0, 10)), Path()..addOval(_c(-5, -3, 9)));
        c.drawPath(moon, Paint()..shader = _m(_c(0, 0, 10)));
        c.drawCircle(const Offset(-11, 9), .8, _f(_w));
        c.drawCircle(const Offset(10, -11), .6, _f(_w, .7));
      case 'full':
        _bg(c, 0xFF33406E, 0xFF141B3D);
        c.drawCircle(Offset.zero, 15, _f(const Color(0xFFF4EFE2), .12));
        c.drawCircle(Offset.zero, 11, Paint()..shader = _m(_c(0, 0, 11)));
        const cr = Color(0xFFB9AF96);
        c.drawCircle(const Offset(-3, -4), 2.6, _f(cr, .45));
        c.drawCircle(const Offset(4, 3), 3.2, _f(cr, .38));
        c.drawCircle(const Offset(-4, 5), 1.6, _f(cr, .4));
      case 'sunrise':
        _bg(c, 0xFF8FC3E8, 0xFFF3C58E);
        c.save();
        c.clipRect(const Rect.fromLTWH(-20, -20, 40, 27));
        c.drawCircle(const Offset(0, 7), 14, Paint()..shader = _g(_c(0, 7, 14)));
        c.drawCircle(const Offset(0, 7), 9, Paint()..shader = _s(_c(0, 7, 9)));
        c.restore();
        c.drawRect(const Rect.fromLTWH(-20, 7, 40, 13), _f(const Color(0xFFF0B48C)));
        c.drawLine(const Offset(-20, 7), const Offset(20, 7), _st(_w, 1, .7)..strokeCap = StrokeCap.butt);
      case 'star':
        _bg(c, 0xFF33406E, 0xFFF0B48C);
        c.drawCircle(Offset.zero, 9, Paint()..shader = _g(_c(0, 0, 9)));
        c.drawPath(_p('M0 -10 C1 -2 2 -1 10 0 C2 1 1 2 0 10 C-1 2 -2 1 -10 0 C-2 -1 -1 -2 0 -10Z'), _f(const Color(0xFFFFF8E1)));
        c.drawCircle(const Offset(-11, -9), .7, _f(_w));
        c.drawCircle(const Offset(12, -6), .6, _f(_w, .8));
      case 'tea':
        _bg(c, 0xFFA9D8B4, 0xFF6FB383);
        c.drawPath(_p('M-4 -12c-2 2 2 3 0 6M1 -12c-2 2 2 3 0 6'), _st(_w, 1.6, .9));
        c.drawPath(_p('M-10 -3h17v4a8.5 8.5 0 0 1-17 0z'), _f(_w));
        c.drawPath(_p('M7 -1h1.5a3.5 3.5 0 0 1 0 7H6'), _st(_w, 2)..strokeCap = StrokeCap.butt);
        c.drawPath(_p('M-9 -1.5h15v2.5a7.5 7.5 0 0 1-15 0z'), _f(const Color(0xFF9CCB8E), .55));
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-12, 9.5, 21, 2), const Radius.circular(1)), _f(_w, .85));
      case 'drop':
        _bg(c, 0xFFCDE6F6, 0xFF8FC3E8);
        final d = _p('M0 -12C4 -6 9 -1 9 4a9 9 0 0 1-18 0c0-5 5-10 9-16z');
        c.drawPath(d, Paint()..shader = const LinearGradient(colors: [Color(0xFF7FC4FF), Color(0xFF0A60D0)]).createShader(d.getBounds()));
        c.drawPath(_p('M-4 1c-1 2-1 5 1 7'), _st(_w, 1.8, .8));
      case 'lantern':
        _bg(c, 0xFF2C3762, 0xFF141B3D);
        const gold = Color(0xFFE0B040);
        c.drawCircle(const Offset(0, 2), 13, Paint()..shader = _g(_c(0, 2, 13)));
        c.drawLine(const Offset(0, -15), const Offset(0, -12), _st(gold, 1.4)..strokeCap = StrokeCap.butt);
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4, -12, 8, 3), const Radius.circular(1)), _f(gold));
        final body = _p('M-6 -9h12l2 4v10l-2 4h-12l-2-4v-10z');
        c.drawPath(body, Paint()..shader = _s(body.getBounds()));
        c.drawPath(_p('M-2 -9v18M2 -9v18'), _st(const Color(0xFFC88A00), .8, .6)..strokeCap = StrokeCap.butt);
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-5, 9, 10, 2.5), const Radius.circular(1)), _f(gold));
      case 'stars':
        _bg(c, 0xFF0E1430, 0xFF2C3762);
        const p = [Offset(-11, -6), Offset(-4, -11), Offset(3, -4), Offset(10, -9), Offset(7, 6), Offset(-5, 8)];
        c.drawPath(Path()..addPolygon(p, false), _st(_w, .8, .45)..strokeCap = StrokeCap.butt);
        for (var i = 0; i < p.length; i++) {
          c.drawCircle(p[i], i == 2 ? 2 : 1.3, _f(_w));
        }
      case 'eclipse':
        _bg(c, 0xFF0E1430, 0xFF000000);
        c.drawCircle(Offset.zero, 14, Paint()..shader = _g(_c(0, 0, 14)));
        c.drawCircle(Offset.zero, 10.5, _st(const Color(0xFFFFE9A8), 1.2));
        c.drawCircle(Offset.zero, 10, _f(const Color(0xFF0B0F22)));
        c.drawCircle(const Offset(7, -7), 1.4, _f(const Color(0xFFFFF6C2)));
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_AvatarPainter o) => o.k != k;
}

/// A friend's disc (the web app's .frd): always a sun, filling counter-clockwise from 12 against their own plan.
class FrDiscView extends StatelessWidget {
  final String kind;
  final double fill, size;
  const FrDiscView({super.key, required this.kind, this.fill = 0, required this.size});
  @override
  Widget build(BuildContext context) => SizedBox.square(dimension: size, child: CustomPaint(painter: _DiscPainter(kind, fill, MediaQuery.platformBrightnessOf(context) == Brightness.dark)));
}

/// The web app's #frSun gradient.
Shader frSun(Rect r) => const RadialGradient(center: Alignment(-.2, -.28), radius: .78, colors: [Color(0xFFFFF4C8), Color(0xFFFFC93C), Color(0xFFFF9F1C)], stops: [0, .5, 1]).createShader(r);

class _DiscPainter extends CustomPainter {
  final String kind;
  final double fill;
  final bool dark;
  _DiscPainter(this.kind, this.fill, this.dark);
  @override
  void paint(Canvas c, Size size) {
    final s = size.width / 36, r = 16 * s, o = size.center(Offset.zero), box = Rect.fromCircle(center: o, radius: r);
    final pal = Palette(dark);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * s
      ..color = pal.label3;
    switch (kind) {
      case 'empty':
        c.drawCircle(o, r, ring);
      case 'rest':
        dashCircle(c, o, r, ring, 3 * s, 3.2 * s);
      case 'full':
        c.drawCircle(o, r, Paint()..shader = frSun(box));
      default:
        c.drawCircle(o, r, Paint()..color = pal.fill2);
        if (fill > 0) c.drawArc(box, -math.pi / 2, -fill * 2 * math.pi, true, Paint()..shader = frSun(box));
    }
  }

  @override
  bool shouldRepaint(_DiscPainter o) => o.kind != kind || o.fill != fill || o.dark != dark;
}

/// A dashed circle that starts at 3 o'clock, like an SVG circle's stroke-dasharray.
void dashCircle(Canvas c, Offset o, double r, Paint p, double on, double off) {
  final n = 2 * math.pi * r;
  if (n <= 0 || on + off <= 0) return; // a disc laid out at no size has nothing to dash (and would never end)
  var d = 0.0;
  while (d < n) {
    final a = d / r, b = math.min(d + on, n) / r;
    c.drawArc(Rect.fromCircle(center: o, radius: r), a, b - a, false, p);
    d += on + off;
  }
}
