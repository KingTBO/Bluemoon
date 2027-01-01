// 轻伴's moon page (0.288.0, its words since 0.304.0). Tengbo, 2026-12-21, on the pull-down close-up: "我们可以把它视作一种
// 屏保", and on its pill: "我还挺喜欢 月亮这个 左上角写深夜 已9小时 然后进度多少 但就是要阐明更明确一点 … 如果这个说明清楚了 就不需要
// 剩余时间了". He first picked "丙 月亮钟", the time of day under the moon; then of the clock: "其实也没什么用 倒不如我们可以放一些
// 就是关于断食鼓励的话语" (2026-12-22), "可以把时钟去掉 然后换一些 比较激励人的话语" (2026-12-23), and from three real pages picked
// "乙 留农历日期".
//
// So in 轻伴 the lower half of the close-up is one sentence in 楷 (LXGW WenKai, cnKai, 25 pt, since 0.316.0; it was Song
// at 23 pt, which he found stiff), two lines at most, over the 农历 date and the weekday. The sentence follows where the
// fast is and changes with the day (lib/core/still_words.dart). No clock, no stage line, no "剩余时间" and no countdown
// here; don't bring one back.
//
// The pill at the top left names the place and the sky's next turn since 0.334.0, 「奥斯陆 · 日出 09:20」, and a tap on it opens
// the sheet 月亮和太阳 (Tengbo, 2026-12-28: "换到大月亮的时候呢 … 左上角就写的就是比如说奥斯陆，然后日出多少 … 如果要点进去的话，就是显示月亮和太阳").
// Until then it said the fast in two lines with a ring; that is now in the small window behind Today's own pill
// (lib/ui/fasted_window.dart), without the goal's hours.
// Bluemoon's close-up keeps its own words (MoonInfo.still is null there).
import 'package:flutter/widgets.dart';

import '../core/still_words.dart';
import '../screens/friends_sky_cn.dart' show cnKai;

/// What 轻伴's close-up says: the place and the sky's next turn in the pill, the sentence and the date under the moon.
@immutable
class MoonStill {
  /// "商丘", empty where the place has no name; and "日出 06:53", as Today's pill has them with no fast.
  final String place, turn;

  /// The sentence (lib/core/still_words.dart), and under it "冬月十四 · 周二".
  final String say, date;

  /// The minute of the day: the words move a point or two with it, so nothing stays on the same pixels for hours.
  final int minute;
  const MoonStill({this.place = '', required this.turn, required this.say, required this.date, this.minute = 0});

  /// Where the words stand this minute: at most 2 points off to a side and 1 up or down, back where they began every
  /// 32 minutes.
  Offset get drift => Offset(const <double>[0, 1, 2, 1, 0, -1, -2, -1][minute % 8], const <double>[0, 1, 0, -1][(minute ~/ 8) % 4]);

  String get spoken => [place, turn, say, date.replaceAll(' · ', '，')].where((x) => x.isNotEmpty).join('，');

  @override
  bool operator ==(Object other) => other is MoonStill && other.place == place && other.turn == turn && other.say == say && other.date == date && other.minute == minute;
  @override
  int get hashCode => Object.hash(place, turn, say, date, minute);
}

/// Where the sky is and its next turn, as the close-up's pill says them: "Oslo", "Sunset 15:19".
typedef MoonSpot = ({String place, String turn});

/// The pill's words, one line: the place, a dot and the clock time of the next sunrise or sunset.
class StillPill extends StatelessWidget {
  final MoonSpot s;
  final Color ink, ink2;
  const StillPill(this.s, {super.key, required this.ink, required this.ink2});

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (s.place.isNotEmpty) ...[
            Text(s.place, key: const ValueKey('stillPlace'), maxLines: 1, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink, height: 1.2)),
            const SizedBox(width: 8),
            Container(width: 3, height: 3, decoration: BoxDecoration(color: ink2, shape: BoxShape.circle)),
            const SizedBox(width: 8),
          ],
          Text(s.turn, key: const ValueKey('stillTurn'), maxLines: 1, style: TextStyle(fontSize: 13, color: ink2, height: 1.2, letterSpacing: -.1, fontFeatures: const [FontFeature.tabularFigures()])),
        ]),
      );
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
