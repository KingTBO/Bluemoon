// 轻伴's 「节后轻启季」 (Tengbo, 2026-12-10): the three weeks after Spring Festival, when people in China go back to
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
