// 轻伴's 「节后轻断季」 on Friends (Tengbo, 2026-12-10, in the 定稿 board jiehou-qingqi-final-v5.png, screen 9 "朋友 ·
// 红灯笼"): while the season's look is on, a group's sky is a night with a string of red 花灯, one per person: lit while
// that person's fast runs, out once it is ended (Tengbo, 2026-12-11; frSpringLit), dashed while resting. The day's 节气 stays, in
// brush on the right; the chip at the bottom left says the season's day. Only in the China edition. The sky is a night
// in light and dark mode alike (like Ramadan's family table), so it has no second look.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../ui/sheet.dart' show Pressable;
import '../ui/spring_look.dart';
import '../core/solar_terms.dart';
import 'friends_sky_cn.dart';

/// What the season's sky needs to know: the day of the season, its length, and the day's 节气.
class SpringSky {
  final int day, days;
  final CnSky cn;
  const SpringSky(this.day, this.days, this.cn);
}

/// Where the 花灯 hang, in the board's 358-point space: five from the garland, five more below them on the same strings,
/// all left of the 节气 column (which takes the right 100 points).
const springSlots = [
  [34, 112], [82, 134], [130, 130], [178, 114], [226, 102],
  [34, 226], [82, 248], [130, 244], [178, 228], [226, 216],
];

const _gold = Color(0xFFE8C46A), _amber = Color(0xFFFFD27A), _cream = Color(0xFFFBF1E0);

/// The garland's height at [x]: a sagging curve from the top left up towards the 节气 column.
double garlandY(double x) {
  // a quadratic through (-6, 40), (110, 92) and (262, 22), the curve of the 定稿's string
  const x0 = -6.0, y0 = 40.0, x1 = 110.0, y1 = 92.0, x2 = 262.0, y2 = 22.0;
  final l0 = (x - x1) * (x - x2) / ((x0 - x1) * (x0 - x2)), l1 = (x - x0) * (x - x2) / ((x1 - x0) * (x1 - x2)), l2 = (x - x0) * (x - x1) / ((x2 - x0) * (x2 - x1));
  return y0 * l0 + y1 * l1 + y2 * l2;
}

/// The gold garland and each lantern's drop from it (a lantern below another hangs on the same string).
class SpringGarland extends CustomPainter {
  final List<List<int>> at;
  const SpringGarland(this.at);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = _gold.withValues(alpha: .55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    final path = Path()..moveTo(-6, garlandY(-6));
    for (var x = -6.0; x <= 262; x += 4) {
      path.lineTo(x, garlandY(x));
    }
    canvas.drawPath(path, p);
    for (final q in at) {
      final x = q[0].toDouble();
      canvas.drawLine(Offset(x, garlandY(x)), Offset(x, q[1] - 20.0), p);
    }
  }

  @override
  bool shouldRepaint(SpringGarland o) => o.at.length != at.length || [for (var i = 0; i < at.length; i++) at[i][0] != o.at[i][0] || at[i][1] != o.at[i][1]].any((x) => x);
}

/// A red 花灯: [lit] glowing red with gold ribs; otherwise dark red with a pale edge; [rest] a dashed outline only.
/// Drawn into a 40-point box like Ramadan's lantern, so it takes the same place, label and tap.
class HuaDengPainter extends CustomPainter {
  final bool lit, rest, sel;
  const HuaDengPainter({this.lit = false, this.rest = false, this.sel = false});
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.height / 40, cx = size.width / 2, cy = size.height / 2 + 1 * k;
    final body = Rect.fromCenter(center: Offset(cx, cy), width: 30 * k, height: 25 * k);
    final cap = Paint()..color = lit ? const Color(0xFFE6B422) : const Color(0x66E8C46A);
    if (lit) {
      canvas.drawCircle(
          Offset(cx, cy),
          26 * k,
          Paint()
            ..shader = RadialGradient(colors: [const Color(0xFFFF7A45).withValues(alpha: .5), const Color(0xFFF5C26B).withValues(alpha: .14), const Color(0x00F5C26B)], stops: const [0, .6, 1])
                .createShader(Rect.fromCircle(center: Offset(cx, cy), radius: 26 * k)));
    }
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (sel ? 2.2 : 1.2) * k
      ..color = sel ? const Color(0xFFFFCC00) : (lit ? const Color(0xFFFFB08A) : const Color(0x73FFFFFF));
    if (rest) {
      final path = Path()..addOval(body);
      for (final m in path.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 6 * k) {
          canvas.drawPath(m.extractPath(d, math.min(d + 3 * k, m.length)), edge..color = sel ? const Color(0xFFFFCC00) : const Color(0x66FFFFFF));
        }
      }
      return;
    }
    // the cap, the body, its ribs, the lower cap and the tassel
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, body.top - .5 * k), width: 13 * k, height: 3.4 * k), Radius.circular(1.2 * k)), cap);
    if (lit) {
      canvas.drawOval(
          body,
          Paint()
            ..shader = const RadialGradient(center: Alignment(-.1, -.2), radius: .8, colors: [Color(0xFFF0623F), Color(0xFFD5382E), Color(0xFFA82520)], stops: [0, .55, 1])
                .createShader(body));
    } else {
      canvas.drawOval(body, Paint()..color = const Color(0xFF4A2228));
    }
    canvas.drawOval(body, edge);
    final rib = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8 * k
      ..color = lit ? const Color(0x8CF3DFA8) : const Color(0x26FFFFFF);
    canvas.drawOval(Rect.fromCenter(center: body.center, width: body.width * .52, height: body.height), rib);
    canvas.drawLine(Offset(cx, body.top), Offset(cx, body.bottom), rib);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, body.bottom + .5 * k), width: 11 * k, height: 3 * k), Radius.circular(1.1 * k)), cap);
    canvas.drawLine(
        Offset(cx, body.bottom + 2 * k), Offset(cx, body.bottom + 7 * k),
        Paint()
          ..color = lit ? SpringColors.seal : const Color(0x59FFFFFF)
          ..strokeWidth = 1.8 * k
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(HuaDengPainter o) => o.lit != lit || o.rest != rest || o.sel != sel;
}

/// The 节气 column on the night (in brush, amber), its dates, the seal, and along the bottom left the 「二十四节气 ›」 chip
/// that opens the year's ring all year round (Tengbo, 2026-12-11: "我们已经应该也让他们看到那个24节气的转盘") with the
/// season's chip beside it. [onTerms] is null on a group card, which opens nothing.
List<Widget> springSkyParts(SpringSky sp, {VoidCallback? onTerms}) {
  final d = sp.cn.day, t = sp.cn.term;
  return [
    Positioned(right: 16, top: 18, child: VText(t.zh, step: 50, style: const TextStyle(fontFamily: cnBrush, fontSize: 46, color: _amber))),
    Positioned(right: 66, top: 22, child: VText(termDates(d), step: 14.5, style: const TextStyle(fontFamily: cnSong, fontSize: 12, color: Color(0xB3EBEBF5)))),
    const Positioned(right: 24, top: 124, child: ExcludeSemantics(child: CnSeal('轻\n断'))),
    Positioned(
      right: 0,
      top: 0,
      width: 100,
      height: 200,
      child: Semantics(label: '${t.zh}，${termDates(d)}', child: const SizedBox.expand()),
    ),
    Positioned(
      left: 12,
      right: 12,
      bottom: onTerms != null ? 5 : 12,
      child: Row(children: [
        if (onTerms != null)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Semantics(
              button: true,
              label: '二十四节气',
              hint: '看看一年的二十四个节气',
              excludeSemantics: true,
              // 44 points to the finger, 30 to the eye, like the season's chip beside it
              child: Pressable(
                key: const ValueKey('frSign'),
                scale: .97,
                haptic: 'light',
                onTap: onTerms,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: _nightChip(const [
                    Text('二十四节气', textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: cnSong, fontSize: 13, height: 1.2, color: _cream)),
                    SizedBox(width: 6),
                    Text('›', textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 14, height: 1.1, color: Color(0xB3EBEBF5))),
                  ]),
                ),
              ),
            ),
          ),
        // on a phone whose font runs wide the season's chip gives way, never past the sky's edge
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: _nightChip([
              Text('节后轻断 · 第 ${sp.day} 天 / ${sp.days}',
                  textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 13, height: 1.2, color: _cream, fontFeatures: [FontFeature.tabularFigures()])),
            ], key: const ValueKey('frSpringChip')),
          ),
        ),
      ]),
    ),
  ];
}

/// A chip on the night: pale glass with a hairline, 30 points high.
Widget _nightChip(List<Widget> kids, {Key? key}) => Container(
      key: key,
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0x26FFFFFF),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0x44FFFFFF), width: .5),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: kids),
    );

