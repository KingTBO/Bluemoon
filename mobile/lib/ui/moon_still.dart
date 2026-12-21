// 轻伴's moon clock (0.288.0). Tengbo, 2026-12-21, on the pull-down close-up: "我们可以把它视作一种屏保 … 当你开始fasting
// 的时候 你可以选择 啥也不看 就下拉 然后进入app里的屏保模式", then on its pill: "我还挺喜欢 月亮这个 左上角写深夜 已9小时 然后
// 进度多少 但就是要阐明更明确一点 … 如果这个说明清楚了 就不需要剩余时间了", and picked "丙 月亮钟" from the second board.
//
// So in 轻伴 the close-up says the fast once, in the pill at the top left (a small ring and two plain lines: how long she
// has fasted, how long the goal is and how far she has come, in hours, never seconds), and the lower half is a clock:
// the time of day, the 农历 date and the weekday, and one line with the body's stage and when the fast is complete. No
// "剩余时间" and no countdown here; don't bring one back. In the eating window there is no ring and only the clock time
// of the next fast. Bluemoon's close-up keeps its own words (MoonInfo.still is null there).
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../screens/friends_sky_cn.dart' show cnSong;
import 'body_signs.dart';

/// What 轻伴's close-up says: the pill's two lines and the clock under the moon.
@immutable
class MoonStill {
  /// "深夜 · 已断食 9 小时", or the sky's name alone when no fast runs.
  final String top;

  /// "目标 16 小时 · 已完成 60%", "目标 16 小时 · 已达成", "下次断食 18:30"; empty: the pill is one line.
  final String sub;

  /// How far the fast has come (0..1) for the pill's ring; null: no ring (the eating window, no fast).
  final double? ring;

  /// The time of day, "04:30", and under it "冬月十四 · 周二".
  final String clock, date;

  /// The stage of "Your body now" (its id, for the sign) or empty: Care mode, past the goal, no fast.
  final String stage;

  /// "动用储存的糖 · 10:54 完成"; may be empty.
  final String line;

  /// One sentence about [stage], shown for a few seconds when the fast comes to it while the clock is up.
  final String note;

  /// The minute of the day: the words move a point or two with it, so nothing stays on the same pixels for hours.
  final int minute;
  const MoonStill({required this.top, this.sub = '', this.ring, required this.clock, required this.date, this.stage = '', this.line = '', this.note = '', this.minute = 0});

  /// Where the words stand this minute: at most 2 points off to a side and 1 up or down, back where they began every
  /// 32 minutes.
  Offset get drift => Offset(const <double>[0, 1, 2, 1, 0, -1, -2, -1][minute % 8], const <double>[0, 1, 0, -1][(minute ~/ 8) % 4]);

  String get spoken => [top, sub, '现在 $clock', date.replaceAll(' · ', '，'), line.replaceAll(' · ', '，')].where((x) => x.isNotEmpty).join('，');

  @override
  bool operator ==(Object other) =>
      other is MoonStill &&
      other.top == top &&
      other.sub == sub &&
      other.ring == ring &&
      other.clock == clock &&
      other.date == date &&
      other.stage == stage &&
      other.line == line &&
      other.note == note &&
      other.minute == minute;
  @override
  int get hashCode => Object.hash(top, sub, ring, clock, date, stage, line, note, minute);
}

/// The pill's words: a ring that fills as the fast goes on, and two lines that say what the ring means.
class StillPill extends StatelessWidget {
  final MoonStill s;
  final Color ink, ink2;
  const StillPill(this.s, {super.key, required this.ink, required this.ink2});

  @override
  Widget build(BuildContext context) {
    final one = s.sub.isEmpty;
    return Semantics(
      label: one ? s.top : '${s.top}，${s.sub}',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (s.ring != null) ...[CustomPaint(key: const ValueKey('stillRing'), size: const Size.square(26), painter: _Ring(s.ring!.clamp(0.0, 1.0), ink)), const SizedBox(width: 10)],
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.top,
                  key: const ValueKey('stillTop'),
                  maxLines: 1,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink, height: 1.25, letterSpacing: -.1, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
                if (!one)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      s.sub,
                      key: const ValueKey('stillSub'),
                      maxLines: 1,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w400, color: ink2, height: 1.25, fontFeatures: const [FontFeature.tabularFigures()]),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  final double p;
  final Color ink;
  _Ring(this.p, this.ink);
  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero), r = size.width / 2 - 1.75;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(o, r, pen..color = ink.withValues(alpha: .22));
    if (p >= .999) {
      canvas.drawCircle(o, r, pen..color = ink);
    } else if (p > .004) {
      canvas.drawArc(Rect.fromCircle(center: o, radius: r), -math.pi / 2, 2 * math.pi * p, false, pen..color = ink);
    }
  }

  @override
  bool shouldRepaint(_Ring o) => o.p != p || o.ink != ink;
}

/// The clock under the moon: the time of day, the date, and one line about the fast. [rise] (0..1) is the moment a
/// new stage begins: its sign and name grow a little and [MoonStill.note] stands under them, then both settle back.
/// [hint] is the quiet last line ("拖动月亮，转着看") that the note takes the place of.
class StillClock extends StatelessWidget {
  final MoonStill s;
  final Color ink, ink2;
  final double rise;
  final Widget hint;
  const StillClock(this.s, {super.key, required this.ink, required this.ink2, this.rise = 0, required this.hint});

  @override
  Widget build(BuildContext context) {
    final up = rise.clamp(0.0, 1.0);
    return Semantics(
      container: true,
      label: ['现在 ${s.clock}', s.date.replaceAll(' · ', '，'), s.line.replaceAll(' · ', '，')].where((x) => x.isNotEmpty).join('，'),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              s.clock,
              key: const ValueKey('stillClock'),
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: TextStyle(fontFamily: cnSong, fontSize: 88, fontWeight: FontWeight.w400, color: ink, height: 1.05, letterSpacing: 1, fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            s.date,
            key: const ValueKey('stillDate'),
            textAlign: TextAlign.center,
            maxLines: 1,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: ink2, height: 1.3, letterSpacing: .6),
          ),
          if (s.line.isNotEmpty) ...[
            const SizedBox(height: 18),
            Transform.scale(
              scale: 1 + .16 * up,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (s.stage.isNotEmpty) ...[
                    Container(
                      key: const ValueKey('stillSeal'),
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: ink.withValues(alpha: .55 + .45 * up), width: 1.4),
                      ),
                      alignment: Alignment.center,
                      child: StageSign(s.stage, size: 17, color: ink),
                    ),
                    const SizedBox(width: 9),
                  ],
                  Flexible(
                    child: Text(
                      s.line,
                      key: const ValueKey('stillLine'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: ink, height: 1.3, fontFeatures: const [FontFeature.tabularFigures()]),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          // one line's room, whichever of the two stands in it
          SizedBox(
            height: 22,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Opacity(opacity: 1 - up, child: hint),
                if (up > 0 && s.note.isNotEmpty)
                  Opacity(
                    opacity: up,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(s.note, key: const ValueKey('stillNote'), textAlign: TextAlign.center, maxLines: 1, style: TextStyle(fontSize: 13, color: ink2, height: 1.3)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
