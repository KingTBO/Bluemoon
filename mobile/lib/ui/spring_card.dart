import 'package:flutter/widgets.dart';

import 'sky.dart';
import 'spring_look.dart';
import 'theme.dart';

/// Today's cream card in 轻伴's 「节后轻断季」 (Tengbo, 2026-12-10: the one thing the season adds to Today; he turned
/// down every decoration on the sky itself): 「节后轻断 · 第 N 天」 and a dot for each of the season's days. A day
/// with a fast is seal red, the others pale, today has a ring. It counts the day of the season, nothing else: a day
/// without a fast costs nothing, and nothing here is a streak, a score or a nudge.
class SpringCard extends StatelessWidget {
  /// Today's number in the season (1 = the first day) and how many days it has.
  final int day, days;

  /// The numbers of the days that have a fast.
  final Set<int> lit;

  /// The quiet words at the right: the cheat days, as under the everyday streak (0.227.0, Tengbo: "banner 最好也能加上，
  /// 就是还有一个弹性日"), with 「今晚元宵」 first on that night.
  final String note;
  final VoidCallback? onTap;

  /// Without its own paper and edge: the same words and dots as a row inside Today's card (0.289.0; Tengbo, 2026-12-22,
  /// picked "丙 一张卡，圆点在卡里").
  final bool bare;
  const SpringCard({super.key, required this.day, required this.days, required this.lit, required this.note, this.onTap, this.bare = false});

  static const paper = Color(0xFFFBF6EC), ink = Color(0xFF2E2D2A), ink2 = Color(0xFF6D6658);

  @override
  Widget build(BuildContext context) {
    // on the paper sky (0.211.0) the card is white glass with a red hairline by day, and a dim pane on the ink night
    final sky = SkyScope.of(context), pn = sky.paper && sky.dark, pd = sky.paper && !sky.dark;
    final bg = pn ? const Color(0x14FFFFFF) : (pd ? const Color(0xA6FFFFFF) : paper);
    final edge = pn ? const Color(0x26F6ECDD) : (pd ? SpringColors.seal.withValues(alpha: .16) : null);
    final title = pn ? SpringColors.nightMark : SpringColors.seal, noteC = pn ? const Color(0xFFCFC3B3) : (bare ? sky.ink2 : ink2);
    final dots = pn ? const (pale: Color(0xFF5A3A34), fut: Color(0xFF3A332E), ring: Color(0xFFF6ECDD)) : (pale: SpringColors.seal.withValues(alpha: .18), fut: SpringColors.seal.withValues(alpha: .18), ring: ink);
    return Semantics(
      container: true,
      button: onTap != null,
      label: '节后轻断，第 $day 天，共 $days 天。其中 ${lit.length} 天有断食。',
      child: ExcludeSemantics(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            // as a bare row it is the whole lower row of Today's card, 52 pt to tap
            constraints: BoxConstraints(minHeight: bare ? 52 : 62),
            padding: bare ? EdgeInsets.zero : const EdgeInsets.fromLTRB(14, 10, 14, 11),
            decoration: bare ? null : BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16), border: edge == null ? null : Border.all(color: edge, width: .5)),
            child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Text('节后轻断 · 第 $day 天',
                      key: const ValueKey('springCardDay'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: kFont, fontSize: 14, fontWeight: FontWeight.w600, height: 1.3, letterSpacing: 0, color: title)),
                ),
                Text(note, key: const ValueKey('springCardNote'), maxLines: 1, style: TextStyle(fontFamily: kFont, fontSize: 14, height: 1.3, letterSpacing: 0, color: noteC)),
              ]),
              const SizedBox(height: 9),
              SizedBox(height: 14, child: CustomPaint(key: const ValueKey('springDots'), painter: SpringDots(day, days, lit, pale: dots.pale, fut: dots.fut, ring: dots.ring))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The small seal beside Today's disc on the season's paper (0.211.0): the 农历 date, 正月初八, in Song type inside a
/// thin red frame, read top to bottom like a painter's mark. Only a date; it counts nothing.
class SpringSeal extends StatelessWidget {
  final String text;
  const SpringSeal(this.text, {super.key});
  /// The seal's red: the paper's seal red by day, a warmer and lighter one on the ink night, where the dark red sank.
  static Color red(SkyTheme c) => c.paper && c.dark ? SpringColors.nightMark : SpringColors.seal;

  @override
  Widget build(BuildContext context) {
    final red = SpringSeal.red(SkyScope.of(context));
    return Semantics(
      label: '农历$text',
      child: ExcludeSemantics(
        child: Container(
          key: const ValueKey('springSeal'),
          padding: const EdgeInsets.fromLTRB(5, 5, 5, 4),
          decoration: BoxDecoration(border: Border.all(color: red.withValues(alpha: .9), width: 1.4), borderRadius: BorderRadius.circular(4)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final ch in text.split(''))
              Text(ch, textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: 'QingbanSong', fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.2, color: red)),
          ]),
        ),
      ),
    );
  }
}

/// The 「福」 seal under the date seal on the season's Today (0.302.0; Tengbo, 2026-12-23, picked 「福」 over the year's
/// 「羊」: "我同意"): a solid seal as wide as the date seal, the character in the paper's cream. An ornament: it says
/// nothing to a screen reader, cannot be tapped and counts nothing.
class SpringFu extends StatelessWidget {
  const SpringFu({super.key});
  static const width = 25.4;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          key: const ValueKey('springFu'),
          width: width,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 3.2),
          decoration: BoxDecoration(color: SpringSeal.red(SkyScope.of(context)), borderRadius: BorderRadius.circular(4)),
          child: const Text('福', textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: 'QingbanSong', fontSize: 15, fontWeight: FontWeight.w700, height: 1.2, color: SpringCard.paper)),
        ),
      );
}

/// The hairline inside Today's card: on the season's paper a 回纹, the old key pattern, in gold (0.302.0); anywhere else
/// the plain hairline it always was. It takes the hairline's own place and height, so nothing in the card moves: the
/// pattern is drawn about that line, 6 points high, in whole keys only and centred.
Widget cardLine(SkyTheme c, {Key? key}) => Container(
      key: key,
      width: double.infinity,
      height: .5,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      color: c.paper ? null : c.ink.withValues(alpha: .12),
      child: c.paper ? CustomPaint(painter: SpringKey(c.dark ? SpringColors.keyNight : SpringColors.keyDay)) : null,
    );

/// One row of the 回纹: a line that turns in on itself, key after key.
class SpringKey extends CustomPainter {
  final Color color;
  const SpringKey(this.color);

  /// A key is 4 squares wide and 3 high, a square 2 points.
  static const g = 2.0;
  static const _key = [(0, 0), (3, 0), (3, 2), (2, 2), (2, 1), (1, 1), (1, 3), (4, 3)];

  /// How many whole keys fit in [width].
  static int keys(double width) => (width / (4 * g)).floor();
  @override
  void paint(Canvas canvas, Size size) {
    final n = keys(size.width);
    if (n < 1) return;
    final x0 = (size.width - n * 4 * g) / 2, y0 = size.height / 2 - 1.5 * g;
    final path = Path()..moveTo(x0, y0 + 3 * g);
    for (var i = 0; i < n; i++) {
      for (final q in _key) {
        if (i == n - 1 && q.$1 == 4) break; // the last key ends on its own turn, not on the start of a next one
        path.lineTo(x0 + (i * 4 + q.$1) * g, y0 + q.$2 * g);
      }
    }
    canvas.drawPath(path, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7);
  }

  @override
  bool shouldRepaint(SpringKey o) => o.color != color;
}

/// The season's days as dots, spread over the card's width: seal red with a fast, pale without, a ring on today.
class SpringDots extends CustomPainter {
  final int day, days;
  final Set<int> lit;
  final Color pale, fut, ring;
  const SpringDots(this.day, this.days, this.lit, {required this.pale, required this.fut, required this.ring});

  @override
  void paint(Canvas canvas, Size size) {
    // 10 pt dots, 6 pt apart where there is room (a 393 pt phone); closer on a narrow phone, never touching
    final d = ((size.width - (days - 1) * 3.5 - 4) / days).clamp(6.0, 10.0);
    final step = days < 2 ? 0.0 : ((size.width - 4 - d) / (days - 1)).clamp(0.0, d + 6);
    final on = Paint()..color = SpringColors.seal, past = Paint()..color = pale, toCome = Paint()..color = fut;
    final ringP = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = ring;
    for (var i = 1; i <= days; i++) {
      final c = Offset(2 + d / 2 + (i - 1) * step, size.height / 2);
      canvas.drawCircle(c, d / 2, lit.contains(i) ? on : (i < day ? past : toCome));
      if (i == day) canvas.drawCircle(c, d / 2 + 1, ringP);
    }
  }

  @override
  bool shouldRepaint(SpringDots o) => o.day != day || o.days != days || o.lit.length != lit.length || !o.lit.containsAll(lit) || o.pale != pale || o.fut != fut || o.ring != ring;
}
