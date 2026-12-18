import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'svg_path.dart';

/// 轻伴's 「节后轻断季」 tab bar icons (0.213.0): Tengbo picked "甲 吉祥四物" from pictures (2026-12-11) and asked that Today
/// keep its sun and moon apart ("今天 我觉得还是要以日月区分开来"), so the four are the sun 日 (as the oracle bone writes it:
/// a ring with a dot) by day and the moon 月 (a crescent with its one inner stroke) by night, a 黄历 page for Days, a 灯笼 for
/// Friends (0.218.0, Tengbo: "改成灯笼吧"; it was 双鱼) and a 中国结 for Me. Line icons at Apple's weight; the chosen tab's is filled, with its details cut out.
///
/// Each icon is a small list of drawing steps in a 29-point box centred on 0 (`-14.5` to `14.5`), written once here and
/// read by both the painter below and `tool/spring_tab_icons.mjs`, which draws the same steps into the template pictures
/// Apple's tab bar needs (ios/Runner/Assets.xcassets/Spring*.imageset). Steps are separated by `|`; a step is
/// `[@tx,ty,rot ]kind[width]:data`, where the kind is `s` (stroke a path), `f` (fill a path), `k` (cut a stroke out),
/// `K` (cut a fill out), `c` (stroke a circle `cx cy r`), `o` (fill a circle) or `x` (cut a circle out). The width after
/// `s`, `k` or `c` is the stroke's, 1.7 when left out. Change a drawing here and run the tool again.
class SpringTabIcon extends StatelessWidget {
  /// 'sun', 'moon', 'days', 'friends' or 'me'.
  final String kind;
  final bool on;
  final Color color;
  final double size;
  const SpringTabIcon(this.kind, {super.key, required this.on, required this.color, this.size = 24});

  static const _teeth = 'M-8.5 -5 L-7.44 -3.3 L-6.375 -5 L-5.315 -3.3 L-4.25 -5 L-3.19 -3.3 L-2.125 -5 L-1.065 -3.3 L0 -5 '
      'L1.06 -3.3 L2.125 -5 L3.185 -3.3 L4.25 -5 L5.31 -3.3 L6.375 -5 L7.435 -3.3 L8.5 -5';
  // the lantern's body: a round belly, a little flatter at the caps
  static const _lantern = 'M-9.2 -1.8 C-9.2 -6.4 -5.4 -9.3 0 -9.3 C5.4 -9.3 9.2 -6.4 9.2 -1.8 C9.2 2.8 5.4 5.7 0 5.7 C-5.4 5.7 -9.2 2.8 -9.2 -1.8Z';

  /// The drawings, off (a line) and on (filled).
  static const Map<String, (String, String)> art = {
    // 日 as the oracle bone script writes it: a ring with a dot in it
    'sun': ('c:0 0 9.2|o:0 0 1.9', 'o:0 0 9.6|x:0 0 2.1'),
    // 月: a crescent with the one short stroke the old character has inside
    'moon': (
      '@1.3,0,0 s:M3.2 -10.1 A10.1 10.1 0 1 0 9.9 1.7 A7.4 7.4 0 0 1 3.2 -10.1z|@1.3,0,0 s1.5:M-5.2 -2.6 L-3.6 3.4',
      '@1.3,0,0 f:M3.2 -10.1 A10.1 10.1 0 1 0 9.9 1.7 A7.4 7.4 0 0 1 3.2 -10.1z|@1.3,0,0 k1.5:M-5.2 -2.6 L-3.6 3.4',
    ),
    // 黄历: a hanging calendar page, a bar with two holes on top, a toothed tear line, two lines of the day
    'days': (
      's1.5:M-9.5 -11 H9.5 V-7 H-9.5Z|o:-5 -9 1|o:5 -9 1|s:M-8.5 -5 H8.5 V11 H-8.5Z|s1.1:$_teeth|s1.5:M-4.5 2 H4.5 M-4.5 6 H1.5',
      'f:M-8.2 -11 H8.2 Q9.5 -11 9.5 -9.7 V-8.3 Q9.5 -7 8.2 -7 H-8.2 Q-9.5 -7 -9.5 -8.3 V-9.7 Q-9.5 -11 -8.2 -11Z|x:-5 -9 1.1|x:5 -9 1.1|'
          'f:M-8.5 -5 H8.5 V11 H-8.5Z|k1.1:$_teeth|k1.6:M-4.5 2 H4.5 M-4.5 6 H1.5',
    ),
    // 灯笼: a round red lantern on its string (Tengbo, 2026-12-11: "朋友这一块儿，我觉得改成灯笼吧"; the fish of 0.213.0
    // went): a cap, the body with its two ribs (cut short of the rim when filled, so the body stays one piece), a foot and a tassel
    'friends': (
      's:M0 -13.5 V-11|s2.2:M-4.2 -10.2 H4.2|s:$_lantern|s1.2:M-4 -7.9 Q-5.9 -1.8 -4 4.3 M4 -7.9 Q5.9 -1.8 4 4.3|s2.2:M-4.2 6.6 H4.2|s:M0 7.8 V10.2|s1.4:M0 10.2 L-1.7 13.8 M0 10.2 V14 M0 10.2 L1.7 13.8',
      's:M0 -13.5 V-11|s2.2:M-4.2 -10.2 H4.2|f:$_lantern|k1.1:M-4 -7.4 Q-5.9 -1.8 -4 3.8 M4 -7.4 Q5.9 -1.8 4 3.8|s2.2:M-4.2 6.6 H4.2|s:M0 7.8 V10.2|s1.4:M0 10.2 L-1.7 13.8 M0 10.2 V14 M0 10.2 L1.7 13.8',
    ),
    // 中国结: a square knot on its point with two tassels
    'me': (
      's:M0 -11.5 L11 -.5 L0 10.5 L-11 -.5Z|s1.2:M-5.5 -.5 L5.5 -.5 M0 -6 L0 5 M-5.5 -.5 L0 -6 L5.5 -.5 L0 5Z|s:M-4 9.5 L-3 14 M4 9.5 L3 14',
      'f:M0 -11.5 L11 -.5 L0 10.5 L-11 -.5Z|k1.2:M-5.5 -.5 L5.5 -.5 M0 -6 L0 5 M-5.5 -.5 L0 -6 L5.5 -.5 L0 5Z|s2:M-4 9.5 L-3 14 M4 9.5 L3 14',
    ),
  };

  /// The names of the template pictures in the iPhone app's asset catalog, off and on.
  static String asset(String kind, {required bool on}) => 'Spring${kind[0].toUpperCase()}${kind.substring(1)}${on ? 'On' : ''}';

  @override
  Widget build(BuildContext context) {
    final a = art[kind]!;
    return CustomPaint(size: Size.square(size), painter: SpringIconPainter(on ? a.$2 : a.$1, color));
  }
}

class SpringIconPainter extends CustomPainter {
  final String steps;
  final Color color;
  const SpringIconPainter(this.steps, this.color);

  static final _paths = <String, Path>{};

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 29;
    // one layer, so a cut-out step takes the colour away and whatever lies under the icon shows through
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(k);
    for (final step in parse(steps)) {
      canvas.save();
      if (step.at != null) {
        canvas.translate(step.at!.$1, step.at!.$2);
        canvas.rotate(step.at!.$3 * 3.141592653589793 / 180);
      }
      final cut = step.kind == 'k' || step.kind == 'K' || step.kind == 'x';
      final stroke = step.kind == 's' || step.kind == 'k' || step.kind == 'c';
      final p = Paint()
        ..color = color
        ..isAntiAlias = true
        ..style = stroke ? PaintingStyle.stroke : PaintingStyle.fill
        ..strokeWidth = step.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      if (cut) p.blendMode = BlendMode.clear;
      if (step.kind == 'c' || step.kind == 'o' || step.kind == 'x') {
        final n = step.data.split(' ').map(double.parse).toList();
        canvas.drawCircle(Offset(n[0], n[1]), n[2], p);
      } else {
        canvas.drawPath(_paths[step.data] ??= svgPath(step.data), p);
      }
      canvas.restore();
    }
    canvas.restore();
  }

  /// One step of a drawing: see [SpringTabIcon].
  static List<({String kind, double width, String data, (double, double, double)? at})> parse(String steps) => [
        for (final raw in steps.split('|'))
          () {
            var s = raw.trim();
            (double, double, double)? at;
            if (s.startsWith('@')) {
              final sp = s.indexOf(' ');
              final n = s.substring(1, sp).split(',').map(double.parse).toList();
              at = (n[0], n[1], n[2]);
              s = s.substring(sp + 1);
            }
            final colon = s.indexOf(':');
            final head = s.substring(0, colon), kind = head[0];
            final width = head.length > 1 ? double.parse(head.substring(1)) : 1.7;
            return (kind: kind, width: width, data: s.substring(colon + 1), at: at);
          }(),
      ];

  @override
  bool shouldRepaint(SpringIconPainter old) => old.steps != steps || old.color != color;

  /// For tests: the drawing as a picture, to check that a step leaves marks.
  static ui.Picture picture(String steps, Color color, double size) {
    final rec = ui.PictureRecorder();
    SpringIconPainter(steps, color).paint(Canvas(rec), Size.square(size));
    return rec.endRecording();
  }
}
