import 'package:flutter/widgets.dart';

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

  /// The quiet words at the right: 「今晚元宵」 on that day, otherwise how long the season is.
  final String note;
  final VoidCallback? onTap;
  const SpringCard({super.key, required this.day, required this.days, required this.lit, required this.note, this.onTap});

  static const paper = Color(0xFFFBF6EC), ink = Color(0xFF2E2D2A), ink2 = Color(0xFF6D6658);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: onTap != null,
      label: '节后轻断，第 $day 天，共 $days 天。其中 ${lit.length} 天有断食。',
      child: ExcludeSemantics(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            constraints: const BoxConstraints(minHeight: 62),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
            decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(16)),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Text('节后轻断 · 第 $day 天',
                      key: const ValueKey('springCardDay'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontFamily: kFont, fontSize: 14, fontWeight: FontWeight.w600, height: 1.3, letterSpacing: 0, color: SpringColors.seal)),
                ),
                Text(note, key: const ValueKey('springCardNote'), maxLines: 1, style: const TextStyle(fontFamily: kFont, fontSize: 14, height: 1.3, letterSpacing: 0, color: ink2)),
              ]),
              const SizedBox(height: 9),
              SizedBox(height: 14, child: CustomPaint(key: const ValueKey('springDots'), painter: SpringDots(day, days, lit))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The season's days as dots, spread over the card's width: seal red with a fast, pale without, a ring on today.
class SpringDots extends CustomPainter {
  final int day, days;
  final Set<int> lit;
  const SpringDots(this.day, this.days, this.lit);

  @override
  void paint(Canvas canvas, Size size) {
    // 10 pt dots, 6 pt apart where there is room (a 393 pt phone); closer on a narrow phone, never touching
    final d = ((size.width - (days - 1) * 3.5 - 4) / days).clamp(6.0, 10.0);
    final step = days < 2 ? 0.0 : ((size.width - 4 - d) / (days - 1)).clamp(0.0, d + 6);
    final on = Paint()..color = SpringColors.seal, off = Paint()..color = SpringColors.seal.withValues(alpha: .18);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = SpringCard.ink;
    for (var i = 1; i <= days; i++) {
      final c = Offset(2 + d / 2 + (i - 1) * step, size.height / 2);
      canvas.drawCircle(c, d / 2, lit.contains(i) ? on : off);
      if (i == day) canvas.drawCircle(c, d / 2 + 1, ring);
    }
  }

  @override
  bool shouldRepaint(SpringDots o) => o.day != day || o.days != days || o.lit.length != lit.length || !o.lit.containsAll(lit);
}
