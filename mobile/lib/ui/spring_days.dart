import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'spring_look.dart';

// 轻伴's 「节后轻断季」 on Days (Tengbo, 2026-12-10, picked "丙 黄历加灯笼"): the calendar card on cream paper under a
// red 黄历 header with a toothed edge, and each day of the season a lantern on a small gold hook: lit for a day with a fast,
// pale for a day without one, dashed for a day to come, today ringed. "断食一天，点亮一盏灯". Only while the season's
// look is on (Store.springLook); the 农历 line under each date stays all year (lib/core/lunar.dart).

/// What a season day's lantern shows.
enum LampState { lit, pale, future, today }

/// The red of the header, top to bottom.
const _band0 = Color(0xFFC23A31), _band1 = Color(0xFFB02A25);

/// Cream ink on the red header.
const springCream = Color(0xFFFBF1E0);

/// The colours of the Days card in the season, by light and dark.
class SpringDays {
  final SpringColors c;

  /// On 轻伴's Days since 0.324.0 the whole page is the season's paper, and its night the warm ink of setup and of
  /// Today's night: the lanterns that are not lit then stand in that ink's own greys, not the everyday dark card's.
  final bool paper;

  const SpringDays(this.c, {this.paper = false});
  bool get dark => c.dark;
  bool get _warm => dark && paper;

  /// The card: cream paper by day, the everyday dark card at night.
  Color get card => dark ? const Color(0xFF1C1C1E) : const Color(0xFFFBF6EC);
  Color get edge => dark ? const Color(0x00000000) : SpringColors.seal.withValues(alpha: .17);
  /// The red header band by day; at night only a thin seal line under cream type (Tengbo picked "乙 只留一条红线",
  /// 2026-12-10, as on Me at night: the everyday dark card, red only on small things).
  bool get redHead => !dark;
  Color get title => redHead ? springCream : c.red;
  Color get sub => redHead ? springCream.withValues(alpha: .85) : c.label2;
  Color get gold => dark ? const Color(0xFFC9A227).withValues(alpha: .7) : const Color(0xFFC9A227);
  Color get capOff => _warm ? const Color(0xFF8A7B69) : dark ? const Color(0xFF545456) : const Color(0xFFD9C9A8);
  Color get strokeOff => _warm ? const Color(0xFF93836F) : dark ? const Color(0xFF5A5A5E) : const Color(0xFFD9A79F);
  Color fill(LampState s) => switch (s) {
        LampState.lit => SpringColors.seal,
        LampState.today => _warm ? const Color(0xFF4A3F33) : dark ? const Color(0xFF3A3A3C) : const Color(0xFFFBE3B8),
        LampState.future => dark ? const Color(0x00000000) : const Color(0xFFF6ECE2),
        LampState.pale => _warm ? const Color(0xFF4B4034) : dark ? const Color(0xFF2C2C2E) : const Color(0xFFF3E1D8),
      };
  Color number(LampState s) => switch (s) {
        LampState.lit => const Color(0xFFFFF3CF),
        LampState.today => _warm ? SpringColors.nightInk : dark ? const Color(0xFFFFFFFF) : const Color(0xFF000000),
        LampState.future => _warm ? const Color(0xA6F3EBDD) : dark ? const Color(0x66EBEBF5) : const Color(0xFFB9A9A0),
        // on the paper page a step darker, so that the day reads on its pale lantern (4.5 to 1)
        LampState.pale => _warm ? const Color(0xD9F3EBDD) : dark ? const Color(0x99EBEBF5) : (paper ? const Color(0xFF755850) : const Color(0xFF8E6E66)),
      };
  Color get ring => dark ? c.red : SpringColors.seal;

  /// The 农历 line under a lantern: red for a festival or a 节气, grey otherwise (on the paper page, the page's own).
  Color get lunarRed => _warm ? SpringColors.nightWord : dark ? const Color(0xFFFF7A6E) : SpringColors.seal;
  Color get lunarInk => _warm ? const Color(0xFFA69C8C) : dark ? const Color(0x99EBEBF5) : (paper ? const Color(0xFF6B5E52) : const Color(0xFF8E8E93));
}

/// The red 黄历 header: the month in Song type over the year and its 农历, cream on red, with a toothed lower edge.
/// [child] is the row with the arrows and the title, already coloured with [SpringDays.title].
class SpringMonthHead extends StatelessWidget {
  final SpringDays look;
  final Widget child;
  const SpringMonthHead({super.key, required this.look, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!look.redHead) {
      // at night: no red band; one thin seal line with the toothed edge under the cream title.
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(8, 12, 8, 4), child: child),
        SizedBox(height: 6, child: CustomPaint(key: const ValueKey('springTeeth'), painter: _Teeth(SpringColors.seal, line: true))),
        const SizedBox(height: 6),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DecoratedBox(
        key: const ValueKey('springHead'),
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_band0, _band1])),
        child: Padding(padding: const EdgeInsets.fromLTRB(8, 8, 8, 6), child: child),
      ),
      SizedBox(height: 5, child: CustomPaint(key: const ValueKey('springTeeth'), painter: _Teeth(_band1))),
      const SizedBox(height: 8),
    ]);
  }
}

class _Teeth extends CustomPainter {
  final Color color;
  final bool line;
  const _Teeth(this.color, {this.line = false});

  @override
  void paint(Canvas canvas, Size size) {
    const w = 9.0;
    final h = size.height, n = (size.width / w).ceil(), step = size.width / n;
    final p = Path()..moveTo(0, 0);
    for (var i = 0; i < n; i++) {
      p
        ..lineTo(i * step + step / 2, h)
        ..lineTo((i + 1) * step, 0);
    }
    if (line) {
      canvas.drawLine(Offset.zero, Offset(size.width, 0), Paint()..color = color..strokeWidth = 1);
      canvas.drawPath(p, Paint()..color = color.withValues(alpha: .55)..style = PaintingStyle.stroke..strokeWidth = .8);
    } else {
      p.close();
      canvas.drawPath(p, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_Teeth o) => o.color != color || o.line != line;
}

/// One season day: a lantern on its small gold hook, the date on it, the 农历 line under it.
class LanternCell extends StatelessWidget {
  final int day;
  final LampState state;
  final bool selected;
  final SpringDays look;

  /// The 农历 line, as the everyday cell has it (red for festivals and 节气).
  final ({String text, bool red})? lunar;
  final double height;

  /// How large the lantern is drawn (1 = 30 points wide), and where the 农历 line stands: 轻伴's Days (0.324.0) draws
  /// it as large as the dots beside it, with the line where theirs is.
  final double scale, lunarTop;
  const LanternCell({super.key, required this.day, required this.state, required this.look, this.selected = false, this.lunar, this.height = 54, this.scale = 1, this.lunarTop = 41});

  @override
  Widget build(BuildContext context) {
    final lit = state == LampState.lit;
    return SizedBox(
      height: height,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: Transform.scale(scale: scale, alignment: Alignment.topCenter, child: CustomPaint(painter: LanternPainter(state, look, selected: selected)))),
        Positioned(
          left: 0,
          right: 0,
          top: 19 * scale - 10,
          height: 20,
          child: Center(
            child: Text('$day',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 15,
                  height: 1,
                  fontWeight: lit || state == LampState.today ? FontWeight.w700 : FontWeight.w500,
                  color: look.number(state),
                  fontFeatures: const [FontFeature.tabularFigures()],
                )),
          ),
        ),
        if (lunar != null)
          Positioned(
            left: -4,
            right: -4,
            top: lunarTop,
            child: Text(lunar!.text,
                key: const ValueKey('lunar'),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 9.5,
                  height: 11 / 9.5,
                  fontWeight: lunar!.red ? FontWeight.w600 : FontWeight.w400,
                  color: lunar!.red ? look.lunarRed : look.lunarInk,
                )),
          ),
      ]),
    );
  }
}

/// The lantern itself, drawn to the cell: a small gold hook,
/// a cap, the body, a cap and a tassel. Body centre at y 19.
class LanternPainter extends CustomPainter {
  final LampState state;
  final SpringDays look;
  final bool selected;
  const LanternPainter(this.state, this.look, {this.selected = false});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2, lit = state == LampState.lit, warm = lit || state == LampState.today;
    const cy = 19.0, ry = 12.0;
    final rx = math.min(15.0, size.width / 2 - 6);
    // a small gold hook above the cap and no string across the row (Tengbo, 2026-12-10: the gold line across the rows
    // "真的很不好看"; he picked "乙 小金钩")
    canvas.drawArc(Rect.fromCenter(center: Offset(cx, 2.6), width: 4.4, height: 4.4), math.pi * .15, math.pi * 1.7, false,
        Paint()
          ..color = look.gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
    if (lit) {
      canvas.drawCircle(
          Offset(cx, cy),
          rx + 9,
          Paint()
            ..shader = RadialGradient(colors: [
              const Color(0xFFFF9A5C).withValues(alpha: look.dark ? .34 : .42),
              const Color(0xFFF5C26B).withValues(alpha: look.dark ? .12 : .16),
              const Color(0x00F5C26B),
            ], stops: const [0, .6, 1])
                .createShader(Rect.fromCircle(center: Offset(cx, cy), radius: rx + 9)));
    }
    final cap = Paint()..color = warm ? const Color(0xFFC9A227) : look.capOff;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - 6, 4.5, 12, 3), const Radius.circular(1.2)), cap);
    final body = Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2);
    if (lit) {
      canvas.drawOval(
          body,
          Paint()
            ..shader = const RadialGradient(center: Alignment(-.1, -.2), radius: .75, colors: [Color(0xFFF0623F), Color(0xFFD5382E), Color(0xFFA82520)], stops: [0, .55, 1])
                .createShader(body));
    } else {
      canvas.drawOval(body, Paint()..color = look.fill(state));
    }
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = state == LampState.today ? 2 : 1
      ..color = lit ? const Color(0xFF9E241F) : (state == LampState.today ? look.ring : look.strokeOff);
    if (state == LampState.future) {
      _dashOval(canvas, body, stroke);
    } else {
      canvas.drawOval(body, stroke);
    }
    if (lit) {
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: rx * 1.03, height: ry * 2),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .8
            ..color = const Color(0xFFF3DFA8).withValues(alpha: .55));
      canvas.drawOval(Rect.fromCenter(center: Offset(cx - rx * .36, cy - 4), width: 7, height: 11), Paint()..color = const Color(0x24FFFFFF));
    }
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - 5, cy + ry - .5, 10, 2.6), const Radius.circular(1.1)), cap);
    canvas.drawLine(
        Offset(cx, cy + ry + 2), Offset(cx, cy + ry + 6),
        Paint()
          ..color = lit ? SpringColors.seal : look.strokeOff
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round);
    if (selected) {
      // the tapped day: a ring around the lantern, as the everyday disc has one
      canvas.drawOval(
          body.inflate(3.5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = look.dark ? const Color(0xFFFFFFFF) : const Color(0xFF000000));
    }
  }

  static void _dashOval(Canvas canvas, Rect r, Paint p) {
    final path = Path()..addOval(r);
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 5) {
        canvas.drawPath(m.extractPath(d, math.min(d + 2.5, m.length)), p);
      }
    }
  }

  @override
  bool shouldRepaint(LanternPainter o) => o.state != state || o.look.dark != look.dark || o.selected != selected;
}
