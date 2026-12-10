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

  /// 月与梅's middle: a crescent moon, a branch of plum blossom and two clouds.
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
  static void paintMoon(Canvas canvas, Offset c, double r, Color color, {double wax = 0, double at = 0, double opacity = 1, double disc = .56}) {
    if (opacity <= 0) return;
    final m = c + Offset(-.2, -.08) * (r * at), d = (.2012 + wax * (1.1 - .2012)) * r * disc / .56;
    final moon = Path()..addOval(Rect.fromCircle(center: m, radius: disc * r));
    final bite = Path()..addOval(Rect.fromCircle(center: m + Offset(.894, -.447) * d, radius: disc * r * .5 / .56));
    canvas.drawPath(
      wax >= 1 ? moon : Path.combine(PathOperation.difference, moon, bite),
      Paint()
        ..color = color.withValues(alpha: opacity)
        ..isAntiAlias = true,
    );
  }

  static List<_Op> _moonPlum() {
    const flowers = [(.36, .20, .115, 10.0), (.10, -.02, .1, 40.0), (.50, -.18, .105, 25.0), (.30, -.44, .095, 0.0), (.62, .44, .095, 50.0), (-.02, .36, .085, 20.0)];
    const buds = [(.40, -.64, .035), (.66, -.36, .032), (.16, -.26, .03), (.70, .10, .032), (-.18, .26, .028)];
    _Op br(String d, double w) => _Op(svgPath(d), true, w);
    List<_Op> cloud(double x, double y, double s, double deg) => [
      ..._keep([
        for (final p in [_circle(0, 0, .1), _circle(.15, .035, .075), _circle(-.14, .04, .065), svgPath('M-.3 .1 Q0 .02 .34 .1 Q0 .17 -.3 .1 Z')]) _tf(p, x: x, y: y, deg: deg, s: s),
      ]),
      for (final d in const [
        'M.05 .03 a.05 .05 0 1 0 -.07 .02 a.025 .025 0 1 0 .035 -.01',
        'M.19 .055 a.03 .03 0 1 0 -.045 .01',
        'M-.11 .06 a.026 .026 0 1 1 -.04 -.005',
      ])
        _Op(_tf(svgPath(d), x: x, y: y, deg: deg, s: s), false, .014 * s),
    ];
    const moonAt = [196.0, 214.0, 232.0, 250.0, 268.0, 286.0, 304.0, 322.0];
    return [
      // the crescent
      ..._keep([_circle(-.2, -.08, .56)]),
      ..._cut([_circle(-.02, -.17, .5)]),
      ..._cut([
        for (var i = 0; i < moonAt.length; i++) _tf(_moonCut(.515, 9, .02 * (1 - (i - 3.5).abs() * .13), 1), x: -.2, y: -.08, deg: moonAt[i]),
        for (final a in const [205.0, 223.0, 241.0, 259.0, 277.0, 295.0, 313.0]) _tf(_circle(0, -.455, .011), x: -.2, y: -.08, deg: a),
      ]),
      // the branch, from the ring at the lower right up through the middle
      br('M.74 .62 C.5 .5 .4 .3 .3 .08 C.24 -.1 .3 -.3 .38 -.6', .05),
      br('M.36 .2 C.24 .12 .16 .04 .1 -.02 L.16 -.24', .034),
      br('M.3 -.1 C.4 -.14 .46 -.16 .5 -.18 L.66 -.34', .032),
      br('M.48 .46 C.56 .36 .64 .26 .7 .12', .03),
      br('M.52 .5 L.62 .44', .03),
      br('M.3 .1 C.16 .2 .06 .3 -.02 .36 L-.18 .28', .03),
      ..._keep([for (final b in buds) _circle(b.$1, b.$2, b.$3)]),
      for (final f in flowers) ..._keep(_plum(f.$1, f.$2, f.$3, f.$4)),
      for (final f in flowers) ..._cut(_plumCut(f.$1, f.$2, f.$3, f.$4)),
      ...cloud(-.34, .56, 1, -8),
      ...cloud(.08, .68, .72, 6),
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
