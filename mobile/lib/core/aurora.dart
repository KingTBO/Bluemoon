// The winter-night aurora of 轻伴 (0.342.0): on which nights it is there.
//
// Tengbo, 2026-12-29: "尤其是冬天晚上的时候，他可能都想看到极光", then, once it stood on real pages: "可以每周有一次这个极光，
// 然后呢它是随机的，我也不知道它什么时候会出现 … 就看用户的运气了", and until the launch "次数多一点，比如说每周2到3次 … 这样我可以多
// 测试一下".
//
// So chance picks the nights, for each person their own, and nothing in the app says which. Weeks begin on Sunday, so
// the 21 days of 节后轻断季 (14 February to 6 March 2027) are three whole weeks with one night each. After that it comes
// back each winter, from 立冬 to 立春. The nights hang on [seed], a number the phone makes up once and keeps to itself.
//
// Pure: a time and a number in, yes or no out.
import 'dates.dart';
import 'solar_terms.dart';

/// Weeks that begin before this day have two or three nights, for testing before the launch; every later week one.
const auroraTestTo = '2027-01-31';

/// The first winter ends with the season after Spring Festival, a month after 立春.
const auroraFirstTo = '2027-03-06';

/// The evening [ms] belongs to: until noon it is still the night before.
String auroraNight(int ms) => dayKey(ms - 12 * H);

/// Whether the evening [k] is in the part of the year that has an aurora: 立冬 to the day before 立春, and the first
/// winter until the end of 节后轻断季.
bool auroraTime(String k) => !keyLT(auroraFirstTo, k) || termIndex(termOfDay(k).term) >= 18;

/// The evenings of the week of [k] that have one, whatever the time of year, 0 for Sunday to 6 for Saturday.
Set<int> auroraNights(String k, int seed) {
  final d = (keyToMs(k) / D).round(), week = d - (d + 4) % 7;
  // a small mixer of its own, so a week's nights stay the same on every phone and in every version
  var x = (seed ^ (week * 0x9E3779B1)) & 0x7FFFFFFF;
  int next(int n) {
    x = (x ^ (x >> 15)) * 0x2C1B3C6D & 0x7FFFFFFF;
    x = (x ^ (x >> 12)) * 0x297A2D39 & 0x7FFFFFFF;
    x ^= x >> 15;
    return x % n;
  }

  final n = keyLT(addDays(k, week - d), auroraTestTo) ? 2 + next(2) : 1;
  final days = [0, 1, 2, 3, 4, 5, 6];
  return {for (var i = 0; i < n; i++) days.removeAt(next(days.length))};
}

/// Whether there is an aurora in the night of [ms] for the phone with [seed]. The sky's own darkness is asked elsewhere.
bool auroraOn(int ms, int seed) {
  final k = auroraNight(ms), d = (keyToMs(k) / D).round();
  return auroraTime(k) && auroraNights(k, seed).contains((d + 4) % 7);
}
