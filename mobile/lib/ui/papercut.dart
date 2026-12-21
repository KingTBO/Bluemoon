import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'svg_path.dart';

// 窗花 (paper-cuts) for 轻伴's 「节后轻断季」, the three weeks after Spring Festival (Tengbo, 2026-12-10, picked
// "B · 月与梅" from pictures: /mnt/project-files/fasting-app/china/spring-season/, src/cut.js is the drawing this
// file is a port of). Drawn the way paper is cut: one sheet, things removed. A design is a list of shapes, each
// either paper (kept) or a cut (removed), painted in order inside one layer. The two classic cuts are used
// throughout: 锯齿纹 (rows of fine teeth) and 月牙纹 (crescents).
//
// 月与梅's middle was cut again in 0.278.0 (Tengbo, 2026-12-20: "月与梅的窗花挺好看的 现在这个样式还是有点奇怪",
// then picked "甲 月与梅再刻，整朵放大" from /mnt/project-files/fasting-app/china/onboarding-redo/round5/, whose
// src/cut2.js `cutMei` this is a port of): the same moon, plum branch and clouds, as one connected sheet. The
// crescent's inner edge is toothed, the old wood thickens toward the border it grows from, the blossoms are larger
// and the clouds sit on the border's teeth, so nothing floats. The outer ring is unchanged.
//
// Everything is drawn on a circle of radius 1 and scaled when painted.

class _Op {
  final Path path;
  final bool keep; // paper, or a cut
  final double stroke; // 0 = filled
  const _Op(this.path, this.keep, [this.stroke = 0]);
}

Float64List _m(double x, double y, double deg, double s) {
  final a = deg * math.pi / 180, c = math.cos(a) * s, n = math.sin(a) * s;
  return Float64List.fromList([c, n, 0, 0, -n, c, 0, 0, 0, 0, 1, 0, x, y, 0, 1]);
}

Path _tf(Path p, {double x = 0, double y = 0, double deg = 0, double s = 1}) => p.transform(_m(x, y, deg, s));
Path _circle(double cx, double cy, double r) => Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));
String _f(double v) => v.toStringAsFixed(5);

/// [n] copies of a shape turned around the middle.
List<Path> _ringOf(int n, Path Function(int i) fn, [double off = 0]) => [for (var i = 0; i < n; i++) _tf(fn(i), deg: i * 360 / n + off)];

/// Small circles along a circle: the scalloped edge.
List<Path> _scallop(double r, int n, double rr) => [for (var i = 0; i < n; i++) _circle(r * math.sin(i * 2 * math.pi / n), -r * math.cos(i * 2 * math.pi / n), rr)];

/// 锯齿 around a circle: [n] teeth with their base on r0 and their tip at r1.
Path _teeth(double r0, double r1, int n, [double frac = .62]) {
  final p = Path(), w = math.pi / n * frac;
  for (var i = 0; i < n; i++) {
    final a = i * 2 * math.pi / n;
    p
      ..moveTo(r0 * math.sin(a - w), -r0 * math.cos(a - w))
      ..lineTo(r1 * math.sin(a), -r1 * math.cos(a))
      ..lineTo(r0 * math.sin(a + w), -r0 * math.cos(a + w))
      ..close();
  }
  return p;
}

/// 月牙纹: a crescent lying on the circle of radius r, at the top.
Path _moonCut(double r, double span, double thick, [double out = 1]) {
  final a = span * math.pi / 360, x = r * math.sin(a), y = -r * math.cos(a);
  return svgPath('M${_f(-x)} ${_f(y)} A${_f(r)} ${_f(r)} 0 0 1 ${_f(x)} ${_f(y)} Q0 ${_f(-(r - out * thick * 2))} ${_f(-x)} ${_f(y)} Z');
}

/// 梅花: five round petals; [_plumCut] is its heart and five stamens.
List<Path> _plum(double x, double y, double r, [double deg = 0]) => [
  for (final p in [..._ringOf(5, (_) => _circle(0, -r * .56, r * .5)), _circle(0, 0, r * .42)]) _tf(p, x: x, y: y, deg: deg),
];
List<Path> _plumCut(double x, double y, double r, [double deg = 0]) => [
  for (final p in [
    ..._ringOf(5, (_) => svgPath('M0 ${_f(-r * .2)} L${_f(r * .05)} ${_f(-r * .62)} L0 ${_f(-r * .7)} L${_f(-r * .05)} ${_f(-r * .62)} Z')),
    ..._ringOf(5, (_) => _circle(0, -r * .76, r * .07)),
    _circle(0, 0, r * .13),
  ])
    _tf(p, x: x, y: y, deg: deg),
];

/// 月与梅's blossom cuts (0.278.0): in each petal a diamond and a 月牙 at its rim, five stamens between the petals.
List<Path> _plumCut2(double x, double y, double r, [double deg = 0]) => [
  for (final p in [
    ..._ringOf(5, (_) => svgPath('M0 ${_f(-r * .2)} L${_f(r * .075)} ${_f(-r * .5)} L0 ${_f(-r * .64)} L${_f(-r * .075)} ${_f(-r * .5)} Z')),
    ..._ringOf(5, (_) => _moonCut(r * .9, 36, r * .075, 1)),
    ..._ringOf(5, (_) => svgPath('M0 ${_f(-r * .12)} L${_f(r * .03)} ${_f(-r * .4)} L${_f(-r * .03)} ${_f(-r * .4)} Z'), 36),
    _circle(0, 0, r * .13),
  ])
    _tf(p, x: x, y: y, deg: deg),
];

/// Old wood: a stroke through [pts] (a Catmull-Rom curve) that thins from [w0] wide to [w1], with a round end.
List<Path> _limb(List<(double, double)> pts, double w0, double w1, [int per = 12]) {
  final c = <Offset>[];
  for (var i = 0; i < pts.length - 1; i++) {
    final p0 = pts[math.max(0, i - 1)], p1 = pts[i], p2 = pts[i + 1], p3 = pts[math.min(pts.length - 1, i + 2)];
    for (var j = 0; j < per; j++) {
      final t = j / per, t2 = t * t, t3 = t2 * t;
      double at(double a, double b, double c, double d) => .5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3);
      c.add(Offset(at(p0.$1, p1.$1, p2.$1, p3.$1), at(p0.$2, p1.$2, p2.$2, p3.$2)));
    }
  }
  c.add(Offset(pts.last.$1, pts.last.$2));
  final n = c.length, left = <Offset>[], right = <Offset>[];
  for (var i = 0; i < n; i++) {
    final a = c[math.max(0, i - 1)], b = c[math.min(n - 1, i + 1)];
    var d = b - a;
    d = d.distance == 0 ? const Offset(1, 0) : d / d.distance;
    final w = (w0 + (w1 - w0) * i / (n - 1)) / 2, side = Offset(-d.dy, d.dx) * w;
    left.add(c[i] + side);
    right.add(c[i] - side);
  }
  return [Path()..addPolygon([...left, ...right.reversed], true), _circle(c.last.dx, c.last.dy, w1 / 2)];
}

/// A lotus petal pointing up, from radius r0 to r1, half-width w.
Path _petal(double r0, double r1, double w, [double k = 1.05]) {
  final l = r1 - r0;
  return svgPath('M0 ${_f(-r0)} C${_f(w)} ${_f(-(r0 + l * .22))} ${_f(w * k)} ${_f(-(r0 + l * .62))} 0 ${_f(-r1)} '
      'C${_f(-w * k)} ${_f(-(r0 + l * .62))} ${_f(-w)} ${_f(-(r0 + l * .22))} 0 ${_f(-r0)} Z');
}

/// 锯齿纹 along a spine: a fine slit with teeth on both sides, like a feather.
Path _comb(double r0, double r1, int n, double t) {
  final p = Path()
    ..moveTo(-t * .12, -r0)
    ..lineTo(0, -r1)
    ..lineTo(t * .12, -r0)
    ..close();
  final l = r1 - r0, h = l / n * .3;
  for (var i = 0; i < n; i++) {
    final y = r0 + (i + .35) / n * l, tt = t * (1 - .55 * i / n);
    for (final sx in const [1.0, -1.0]) {
      p
        ..moveTo(0, -(y - h))
        ..lineTo(sx * tt, -(y + h * 2.2))
        ..lineTo(0, -(y + h))
        ..close();
    }
  }
  return p;
}

List<_Op> _keep(Iterable<Path> ps) => [for (final p in ps) _Op(p, true)];
List<_Op> _cut(Iterable<Path> ps) => [for (final p in ps) _Op(p, false)];

/// A paper-cut: paint it with [paint], or put it in the tree with [PaperCut].
class CutArt {
  final List<_Op> _ops;
  const CutArt._(this._ops);

  /// 月与梅's outer ring: a scalloped edge, a row of crescents, a ring of teeth. It is the part that turns on the
  /// season's opening page.
  static final CutArt ring = CutArt._([
    ..._keep([_circle(0, 0, .95), ..._scallop(.95, 36, .052)]),
    ..._cut(_scallop(.965, 36, .018)),
    ..._cut(_ringOf(36, (_) => _moonCut(.915, 6.2, .013, -1), 5)),
    ..._cut([_circle(0, 0, .85)]),
    ..._keep([_teeth(.86, .795, 84, .7)]),
  ]);

  /// 月与梅's middle: a toothed crescent moon, a branch of plum blossom on old wood and two clouds (cut again in 0.278.0).
  static final CutArt moonPlum = CutArt._(_moonPlum());

  /// The whole 月与梅 (Tengbo's pick "B"): the season's main 窗花.
  static final CutArt moonAndPlum = CutArt._([...ring._ops, ...moonPlum._ops]);

  /// A plum blossom in a toothed ring: the season's small mark (rows, legends).
  static final CutArt plum = CutArt._([
    ..._keep([_circle(0, 0, .9), ..._scallop(.9, 16, .11)]),
    ..._cut([_circle(0, 0, .75)]),
    ..._keep([_teeth(.77, .67, 32, .75)]),
    ..._keep(_plum(0, 0, .62)),
    ..._keep(_ringOf(5, (_) => svgPath('M-.05 -.5 L.05 -.5 L.04 -.74 L-.04 -.74 Z'), 36)),
    ..._cut(_plumCut(0, 0, .62)),
  ]);

  /// 角花: a 团花 for a corner, with its middle on the corner so the screen's edge cuts it (the setup pages).
  static final CutArt corner = CutArt._([
    ..._keep([_circle(0, 0, .95), ..._scallop(.95, 28, .06)]),
    ..._cut(_ringOf(28, (_) => _moonCut(.9, 8, .016, -1), 6.4)),
    ..._cut([_circle(0, 0, .82)]),
    ..._keep([_teeth(.83, .76, 64, .7)]),
    ..._keep(_ringOf(12, (_) => _petal(.3, .8, .1))),
    ..._cut(_ringOf(12, (_) => _comb(.42, .74, 6, .045))),
    ..._keep([_circle(0, 0, .34)]),
    ..._cut(_ringOf(12, (_) => _moonCut(.3, 20, .014, 1), 15)),
    ..._cut([_circle(0, 0, .2)]),
    ..._keep(_ringOf(6, (_) => _petal(.02, .2, .06))),
  ]);

  /// 月与梅's crescent alone, as plain paper, on a circle of radius [r] around [c]: the paper moon setup carries in
  /// its header. [wax] 0 is the crescent of the 窗花, 1 a whole disc; [at] 1 puts it where the 窗花 has it, 0 in the
  /// middle. [disc] sets the radius of the whole disc (as a share of [r]) when it grows into the real moon.
  static void paintMoon(Canvas canvas, Offset c, double r, Color color, {double wax = 0, double at = 0, double opacity = 1, double disc = moonDisc}) {
    if (opacity <= 0) return;
    final k = disc / moonDisc, m = c + _moonAt * (r * at), d = (_biteOff.distance + wax * (1.1 - _biteOff.distance)) * r * k;
    final moon = Path()..addOval(Rect.fromCircle(center: m, radius: disc * r));
    final bite = Path()..addOval(Rect.fromCircle(center: m + _biteOff / _biteOff.distance * d, radius: _biteR * r * k));
    canvas.drawPath(
      wax >= 1 ? moon : Path.combine(PathOperation.difference, moon, bite),
      Paint()
        ..color = color.withValues(alpha: opacity)
        ..isAntiAlias = true,
    );
  }

  /// the crescent of 月与梅: a disc of radius [moonDisc] at [_moonAt], with a disc of [_biteR] at [_moonAt] + [_biteOff] cut out
  static const double moonDisc = .585;
  static const Offset _moonAt = Offset(-.2, -.08), _biteOff = Offset(.2, -.09);
  static const double _biteR = .5;

  static List<_Op> _moonPlum() {
    const flowers = [(.36, .2, .17, 10.0), (.08, -.04, .15, 40.0), (.52, -.2, .16, 25.0), (.3, -.5, .145, 0.0), (.6, .46, .135, 50.0), (-.02, .36, .135, 20.0), (.68, .1, .12, 5.0)];
    const buds = [(.42, -.68, .045), (.7, -.4, .042), (.17, -.28, .04), (-.2, .27, .038), (.48, .02, .036)];
    // 如意云: three lobes on a foot, with scroll cuts
    List<_Op> cloud(double x, double y, double s, double deg) => [
      ..._keep([
        for (final p in [_circle(0, 0, .105), _circle(.16, .03, .08), _circle(-.15, .035, .072), svgPath('M-.34 .11 Q0 0 .38 .11 Q0 .2 -.34 .11 Z')]) _tf(p, x: x, y: y, deg: deg, s: s),
      ]),
      for (final d in const [
        'M.055 .03 a.055 .055 0 1 0 -.08 .025 a.028 .028 0 1 0 .04 -.012',
        'M.2 .055 a.033 .033 0 1 0 -.05 .012',
        'M-.115 .06 a.03 .03 0 1 1 -.045 -.005',
      ])
        _Op(_tf(svgPath(d), x: x, y: y, deg: deg, s: s), false, .016 * s),
    ];
    final bite = _moonAt + _biteOff;
    return [
      // the crescent, its inner edge toothed, 月牙 and dots along its belly
      ..._keep([_circle(_moonAt.dx, _moonAt.dy, moonDisc)]),
      ..._cut([_circle(bite.dx, bite.dy, _biteR)]),
      ..._keep([for (var a = 205.0; a <= 322; a += 9) _tf(svgPath('M-.028 -.505 L0 -.445 L.028 -.505 Z'), x: bite.dx, y: bite.dy, deg: a)]),
      ..._cut([
        for (var i = 0; i < 9; i++) _tf(_moonCut(.54, 8.5, .02 * (1 - (i - 4).abs() * .1), 1), x: _moonAt.dx, y: _moonAt.dy, deg: 200.0 + 16 * i),
        for (var i = 0; i < 8; i++) _tf(_circle(0, -.478, .012), x: _moonAt.dx, y: _moonAt.dy, deg: 208.0 + 16 * i),
      ]),
      // old wood from the border at the lower right, young shoots off it
      ..._keep([
        ..._limb(const [(.66, .5), (.52, .42), (.4, .26), (.33, .06), (.31, -.2), (.37, -.5), (.42, -.68)], .1, .03),
        ..._limb(const [(.4, .26), (.26, .16), (.14, .04), (.08, -.04), (.17, -.28)], .05, .026),
        ..._limb(const [(.32, -.12), (.42, -.16), (.52, -.2), (.7, -.4)], .045, .026),
        ..._limb(const [(.54, .44), (.62, .34), (.68, .22), (.68, .1)], .05, .026),
        ..._limb(const [(.34, .12), (.2, .24), (.06, .33), (-.02, .36), (-.2, .27)], .045, .024),
        ..._limb(const [(.52, -.2), (.48, .02)], .03, .022),
        ..._limb(const [(.62, .5), (.6, .46)], .05, .04),
      ]),
      ..._keep([for (final b in buds) _circle(b.$1, b.$2, b.$3)]),
      ..._cut([for (final b in buds) _circle(b.$1, b.$2, b.$3 * .36)]),
      for (final f in flowers) ..._keep(_plum(f.$1, f.$2, f.$3, f.$4)),
      for (final f in flowers) ..._cut(_plumCut2(f.$1, f.$2, f.$3, f.$4)),
      // clouds along the bottom, each sitting on the border's teeth
      ...cloud(-.27, .59, .92, -6),
      ...cloud(.13, .68, .8, 5),
    ];
  }

  /// Paints the cut in [color] on a circle of radius [r] around [c], turned by [turns] (1 = once round), as
  /// see-through as [opacity] says.
  void paint(Canvas canvas, Offset c, double r, Color color, {double turns = 0, double opacity = 1}) {
    if (opacity <= 0) return;
    final box = Rect.fromCircle(center: c, radius: r * 1.06);
    canvas.saveLayer(box, Paint()..color = Color.fromRGBO(0, 0, 0, opacity.clamp(0.0, 1.0)));
    canvas.translate(c.dx, c.dy);
    if (turns != 0) canvas.rotate(turns * 2 * math.pi);
    canvas.scale(r);
    final paper = Paint()
      ..color = color.withValues(alpha: 1)
      ..isAntiAlias = true;
    final cut = Paint()
      ..blendMode = BlendMode.clear
      ..isAntiAlias = true;
    for (final o in _ops) {
      final p = o.keep ? paper : cut;
      if (o.stroke > 0) {
        p
          ..style = PaintingStyle.stroke
          ..strokeWidth = o.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
      } else {
        p.style = PaintingStyle.fill;
      }
      canvas.drawPath(o.path, p);
    }
    canvas.restore();
  }
}

/// A paper-cut in the tree: as large as its box allows, centred. Decoration only (no semantics).
class PaperCut extends StatelessWidget {
  final CutArt art;
  final Color color;
  final double? size;
  const PaperCut(this.art, {super.key, required this.color, this.size});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: SizedBox(width: size, height: size, child: CustomPaint(painter: _CutPainter(art, color))),
    ),
  );
}

class _CutPainter extends CustomPainter {
  final CutArt art;
  final Color color;
  const _CutPainter(this.art, this.color);
  @override
  void paint(Canvas canvas, Size size) => art.paint(canvas, size.center(Offset.zero), math.min(size.width, size.height) / 2 / 1.06, color);
  @override
  bool shouldRepaint(_CutPainter o) => o.art != art || o.color != color;
}
