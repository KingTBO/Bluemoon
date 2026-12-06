import 'dart:ui';

/// A small SVG path reader (M L H V Q C S A Z, upper and lower case), so the web app's icons can be copied as they are.
Path svgPath(String d) {
  final p = Path();
  final tok = RegExp(r'[MmLlHhVvQqCcSsAaZz]|-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?').allMatches(d).map((m) => m.group(0)!).toList();
  var i = 0;
  double x = 0, y = 0, sx = 0, sy = 0;
  Offset? lastC; // the second control point of the last curve, for S
  String cmd = 'M';
  bool isCmd(String t) => RegExp(r'^[A-Za-z]$').hasMatch(t);
  double n() => double.parse(tok[i++]);
  while (i < tok.length) {
    if (isCmd(tok[i])) cmd = tok[i++];
    final rel = cmd == cmd.toLowerCase();
    final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
    final up = cmd.toUpperCase();
    final prevC = lastC;
    lastC = null;
    switch (up) {
      case 'M':
        x = ox + n();
        y = oy + n();
        p.moveTo(x, y);
        sx = x;
        sy = y;
        cmd = rel ? 'l' : 'L'; // more pairs after a move are lines
      case 'L':
        x = ox + n();
        y = oy + n();
        p.lineTo(x, y);
      case 'H':
        x = ox + n();
        p.lineTo(x, y);
      case 'V':
        y = oy + n();
        p.lineTo(x, y);
      case 'Q':
        final cx = ox + n(), cy = oy + n();
        x = ox + n();
        y = oy + n();
        p.quadraticBezierTo(cx, cy, x, y);
      case 'C':
        final c1x = ox + n(), c1y = oy + n(), c2x = ox + n(), c2y = oy + n();
        x = ox + n();
        y = oy + n();
        p.cubicTo(c1x, c1y, c2x, c2y, x, y);
        lastC = Offset(c2x, c2y);
      case 'S':
        // the first control point mirrors the last curve's second one (or is the current point)
        final c1 = prevC == null ? Offset(x, y) : Offset(2 * x - prevC.dx, 2 * y - prevC.dy);
        final c2x = ox + n(), c2y = oy + n();
        x = ox + n();
        y = oy + n();
        p.cubicTo(c1.dx, c1.dy, c2x, c2y, x, y);
        lastC = Offset(c2x, c2y);
      case 'A':
        final rx = n(), ry = n(), rot = n(), large = n() != 0, sweep = n() != 0;
        x = ox + n();
        y = oy + n();
        p.arcToPoint(Offset(x, y), radius: Radius.elliptical(rx, ry), rotation: rot, largeArc: large, clockwise: sweep);
      case 'Z':
        p.close();
        x = sx;
        y = sy;
      default:
        i++;
    }
  }
  return p;
}

final _svgCache = <String, Path>{};

/// [svgPath], read once and kept.
Path svgPathOf(String d) => _svgCache[d] ??= svgPath(d);
