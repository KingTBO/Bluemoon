// The profile pictures: Me shows the one a person picked, Friends one for everybody. Thirteen by Alicja since 0.330.0
// (Figma "Bullshit UI", page Components), shipped as pictures and not drawn in code, because their soft shadows and grain
// are part of them: assets/avatars/<id>.webp, written with the group widget's faces by tool/avatars.py. The default
// picture for an account comes from its id, so each account starts with its own.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/avatar.dart';
import 'theme.dart';

class AvatarInfo {
  /// [en] and [zh] name it for a screen reader; [edge] is its colour at the rim, there until the picture is read.
  final String id, en, zh;
  final Color edge;
  final int unlock;
  const AvatarInfo(this.id, this.en, this.zh, this.edge, [this.unlock = 0]);
  String get asset => 'assets/avatars/$id.webp';
}

/// In the picker's order, three rows of a kind: see [AvatarGrid].
const avatarList = [
  AvatarInfo('redsun', 'Red sun over water', '水上红日', Color(0xFFBBA0B6)),
  AvatarInfo('sunrise', 'Sunrise', '日出', Color(0xFF98ABC9)),
  AvatarInfo('lantern', 'Lantern', '灯笼', Color(0xFF2A2D2E)),
  AvatarInfo('star', 'Two stars', '两颗星', Color(0xFF2D2D2F)),
  AvatarInfo('crescent', 'Crescent moon on blue', '蓝色夜空，弯月', Color(0xFF697D94)),
  AvatarInfo('blue1', 'Moon on blue, lit from the left', '蓝色夜空，左边亮的月亮', Color(0xFF667C96)),
  AvatarInfo('blue2', 'Moon on blue, lit from above', '蓝色夜空，上边亮的月亮', Color(0xFF667D96)),
  AvatarInfo('blue3', 'Moon on blue, lit from the right', '蓝色夜空，右边亮的月亮', Color(0xFF667D96)),
  AvatarInfo('blue4', 'Full moon on blue', '蓝色夜空，满月', Color(0xFF667D96)),
  AvatarInfo('full', 'Full moon on black', '黑色夜空，满月', Color(0xFF2D2D2F)),
  AvatarInfo('moon1', 'Moon on black, lit from the right', '黑色夜空，右边亮的月亮', Color(0xFF202324)),
  AvatarInfo('moon2', 'Moon on black, lit from the left', '黑色夜空，左边亮的月亮', Color(0xFF202425)),
  AvatarInfo('moon3', 'Moon on black, lit from above', '黑色夜空，上边亮的月亮', Color(0xFF1F2325)),
];

/// The picture an id stands for, an old one's successor included; null for one this app does not know.
AvatarInfo? findAvatar(String? id) {
  final k = avatarNowId(id);
  return k == null ? null : avatarList.firstWhere((a) => a.id == k);
}

/// One of the open pictures, picked from the account id.
String defaultIcon(String uid) => avatarDefault(uid);

/// A person's picture in a circle: theirs, or the default for their id.
class SkyAvatar extends StatelessWidget {
  final String? id;
  final String uid;
  final double size;
  const SkyAvatar(this.id, {super.key, this.uid = '', required this.size});
  @override
  Widget build(BuildContext context) {
    final a = findAvatar(id) ?? findAvatar(defaultIcon(uid))!;
    return SizedBox.square(
      dimension: size,
      child: ClipOval(
        child: ColoredBox(
          color: a.edge,
          child: Image.asset(a.asset, width: size, height: size, fit: BoxFit.cover, filterQuality: FilterQuality.medium, gaplessPlayback: true, excludeFromSemantics: true),
        ),
      ),
    );
  }
}

/// The thirteen to choose from, in Me and in Friends: four with a colour of their own, five on blue, four on black, each
/// row centred, so none stands alone at the end. [tile] draws one at the size it is given.
class AvatarGrid extends StatelessWidget {
  final Widget Function(AvatarInfo a, double size) tile;
  const AvatarGrid({super.key, required this.tile});
  static const rows = [4, 5, 4];
  static const double gap = 12, most = 64;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (c, b) {
          final size = math.min(most, ((b.maxWidth - 4 * gap) / 5).floorToDouble());
          var i = 0;
          return Column(mainAxisSize: MainAxisSize.min, children: [
            for (final (r, n) in rows.indexed)
              Padding(
                padding: EdgeInsets.only(top: r > 0 ? gap + 2 : 0),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var k = 0; k < n; k++) Padding(padding: EdgeInsets.only(left: k > 0 ? gap : 0), child: tile(avatarList[i++], size)),
                ]),
              ),
          ]);
        },
      );
}

/// The chosen picture's blue ring, 3 points out from its edge.
class AvatarRing extends CustomPainter {
  final bool dark;
  const AvatarRing(this.dark);
  @override
  void paint(Canvas canvas, Size size) => canvas.drawCircle(
        size.center(Offset.zero),
        size.width / 2 + 4.25,
        Paint()
          ..color = dark ? const Color(0xFF0A84FF) : const Color(0xFF0062D9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
  @override
  bool shouldRepaint(AvatarRing o) => o.dark != dark;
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
