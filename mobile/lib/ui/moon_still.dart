// 轻伴's moon page (0.288.0, its words since 0.304.0). Tengbo, 2026-12-21, on the pull-down close-up: "我们可以把它视作一种
// 屏保", and on its pill: "我还挺喜欢 月亮这个 左上角写深夜 已9小时 然后进度多少 但就是要阐明更明确一点 … 如果这个说明清楚了 就不需要
// 剩余时间了". He first picked "丙 月亮钟", the time of day under the moon; then of the clock: "其实也没什么用 倒不如我们可以放一些
// 就是关于断食鼓励的话语" (2026-12-22), "可以把时钟去掉 然后换一些 比较激励人的话语" (2026-12-23), and from three real pages picked
// "乙 留农历日期".
//
// So in 轻伴 the close-up says the fast once, in the pill at the top left (a small ring and two plain lines: how long she
// has fasted, how long the goal is and how far she has come, in hours, never seconds; in the eating window the clock
// time of the next fast; with no fast Today's own words), and the lower half is one sentence in 楷 (LXGW WenKai, cnKai, 25 pt, since
// 0.316.0; it was Song at 23 pt, which he found stiff), two lines at most, over the 农历 date and the weekday. The sentence follows where the fast is and changes with the day
// (lib/core/still_words.dart). No clock, no stage line, no "剩余时间" and no countdown here; don't bring one back.
// Bluemoon's close-up keeps its own words (MoonInfo.still is null there).
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/still_words.dart';
import '../screens/friends_sky_cn.dart' show cnKai;

/// What 轻伴's close-up says: the pill's two lines, and the sentence and the date under the moon.
@immutable
class MoonStill {
  /// "深夜 · 已断食 9 小时", or the sky's name alone when no fast runs.
  final String top;

  /// "目标 16 小时 · 已完成 60%", "目标 16 小时 · 已达成", "下次断食 18:30", or Today's own words with no fast; empty: the
  /// pill is one line.
  final String sub;

  /// How far the fast has come (0..1) for the pill's ring; null: no ring (the eating window, no fast).
  final double? ring;

  /// The sentence (lib/core/still_words.dart), and under it "冬月十四 · 周二".
  final String say, date;

  /// The minute of the day: the words move a point or two with it, so nothing stays on the same pixels for hours.
  final int minute;
  const MoonStill({required this.top, this.sub = '', this.ring, required this.say, required this.date, this.minute = 0});

  /// Where the words stand this minute: at most 2 points off to a side and 1 up or down, back where they began every
  /// 32 minutes.
  Offset get drift => Offset(const <double>[0, 1, 2, 1, 0, -1, -2, -1][minute % 8], const <double>[0, 1, 0, -1][(minute ~/ 8) % 4]);

  String get spoken => [top, sub, say, date.replaceAll(' · ', '，')].where((x) => x.isNotEmpty).join('，');

  @override
  bool operator ==(Object other) => other is MoonStill && other.top == top && other.sub == sub && other.ring == ring && other.say == say && other.date == date && other.minute == minute;
  @override
  int get hashCode => Object.hash(top, sub, ring, say, date, minute);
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

/// The words under the moon: the sentence, two lines at most, and the date. [hint] is the quiet last line ("拖动月亮，
/// 转着看").
class StillSay extends StatelessWidget {
  final MoonStill s;
  final Color ink, ink2;
  final Widget hint;
  const StillSay(this.s, {super.key, required this.ink, required this.ink2, required this.hint});

  /// The sentence's size, and the room two lines of it take: a one-line sentence stands in the same room, so the date
  /// under it never moves.
  static const size = 25.0, room = 84.0;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: [s.say, s.date.replaceAll(' · ', '，')].where((x) => x.isNotEmpty).join('，'),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: room,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  stillLines(s.say),
                  key: const ValueKey('stillSay'),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  softWrap: false,
                  style: TextStyle(fontFamily: cnKai, fontSize: size, fontWeight: FontWeight.w400, color: ink, height: 1.55, letterSpacing: 1),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            s.date,
            key: const ValueKey('stillDate'),
            textAlign: TextAlign.center,
            maxLines: 1,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: ink2, height: 1.3, letterSpacing: .6),
          ),
          const SizedBox(height: 12),
          SizedBox(height: 22, child: Center(child: hint)),
        ],
      ),
    );
  }
}
