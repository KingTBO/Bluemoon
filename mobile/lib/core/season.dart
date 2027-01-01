// 轻伴's 「节后轻断季」 (Tengbo, 2026-12-10): the three weeks after Spring Festival, when people in China go back to
// work and want their rhythm back. It comes and goes by the date, like Ramadan mode does in Bluemoon, and exists
// only in the China edition. The design (every tab and the setup) is
// /mnt/project-files/fasting-app/china/spring-season/jiehou-qingqi-final-v5.png; rules in docs/china-edition.md.
//
// Pure: dates in, answers out. Which edition is running and the person's switch are asked in lib/state/season.dart.

import 'dates.dart';

/// A season: its first and last day (day keys, both inside it).
class SpringSeason {
  final String first, last;

  /// What the last day is called, when it has a name (a 节气).
  final String? lastName;
  const SpringSeason(this.first, this.last, [this.lastName]);
  int get days => ((keyToMs(last) - keyToMs(first)) / D).round() + 1;
}

/// The seasons by year. 2027: 春节 is 6 February, the holiday runs to the 13th and Sunday the 14th is the first
/// workday (also 轻伴's launch day); the season ends on 惊蛰, 6 March. 21 days. A new year is a new line here, once
/// Tengbo has picked its dates.
const springSeasons = [SpringSeason('2027-02-14', '2027-03-06', '惊蛰')];

/// 元宵 (the 15th of the first lunar month) inside each season: the night the close-up shows a full moon.
const lanternDays = ['2027-02-20'];

/// Which day of the season the date [k] is (1 = the first), or null outside it. [preview] is the test page's
/// pretend first day: the season's length from there, whatever the calendar says.
int? springDayOf(String k, {String? preview}) {
  if (preview != null) {
    final n = ((keyToMs(k) - keyToMs(preview)) / D).round() + 1;
    return n >= 1 && n <= springSeasons.last.days ? n : null;
  }
  for (final s in springSeasons) {
    if (!keyLT(k, s.first) && !keyLT(s.last, k)) return ((keyToMs(k) - keyToMs(s.first)) / D).round() + 1;
  }
  return null;
}

/// The season the date [k] is in (the last one for a preview), or null.
SpringSeason? springSeasonOf(String k, {String? preview}) {
  if (preview != null) return springDayOf(k, preview: preview) == null ? null : SpringSeason(preview, addDays(preview, springSeasons.last.days - 1));
  for (final s in springSeasons) {
    if (!keyLT(k, s.first) && !keyLT(s.last, k)) return s;
  }
  return null;
}

/// A few words of her own in the envelope that ends a fast that reached its goal (0.303.0; Tengbo, 2026-12-23, of a
/// line for every one of the 21 days: "太多了 … 可以给第一天 … 中间你已经达到了50% … 倒数第2天和最后一天，我觉得就
/// 可以了"): on the season's first day, the day it is half done, its second-to-last and its last, and on no other.
/// They praise the day, never the hours, and ask for nothing. Set in Song (tool/cn_fonts.sh reads them from here).
const springWishes = {
  'first': '节后轻断季，第一天。开了个好头。',
  'half': '节后轻断季，过半了。慢慢来，就很好。',
  'eve': '明天是最后一天。走到这里，不容易。',
  'last': '节后轻断季，今天收尾。算是给自己的压岁钱。',
};

/// Which of [springWishes] day [day] of a season of [days] days has, or null: most days have none.
String? springWish(int day, int days) {
  if (day < 1 || day > days) return null;
  if (day == days) return 'last';
  if (day == days - 1) return 'eve';
  if (day == 1) return 'first';
  // the first day on which more than half the season's days have come: the 11th of 21
  return day == days ~/ 2 + 1 ? 'half' : null;
}
