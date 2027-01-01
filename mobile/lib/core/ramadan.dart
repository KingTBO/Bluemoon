// Ramadan mode's rules for the native app (0.186.0, step 2 of 7): which days are Ramadan, the day's fast from dawn to
// iftar, the evening and the night. A port of js/core.js (design B, web 0.114.1 to 0.118.0) onto the prayer engine
// (prayer.dart), so dawn and iftar are the official times of the person's country, never the old sums.
// Never in the China edition (Store.ramOn is false there).
import 'dart:math' as math;

import 'dates.dart';
import 'prayer.dart';
import 'sun.dart';

/// Ramadan mode is OFF for the launch (Tengbo, 2026-12-15: "we will drop Ramadan ... I will hide the ramadan mode now in
/// the app. But we shall still include that on the onboarding so we can have a understanding about that"). Off, nobody
/// is in Ramadan mode (Store.ramOn is false, as in the China edition), so Today, Days, Friends, Me, notifications and the
/// tester preview show none of it; setup still offers "Ramadan" as an answer and keeps it in `why`, and a person's own
/// choice is kept, so turning this on again brings it back for them. Tests turn it on to keep it working.
bool ramadanOn = false;

/// Umm al-Qura's Ramadan (its calendar written out, as the phone has no Islamic calendar in Dart): the local date of
/// day 1 and the month's length, 29 or 30 days, never assumed 30. Checked against the Umm al-Qura calendar (Intl
/// "islamic-umalqura") for 1446 to 1467 AH. Where the moon is sighted a day later the person moves day 1 ([RamAdjust]).
const List<(String, int)> ramadanTable = [
  ('2025-03-01', 29), ('2026-02-18', 30), ('2027-02-08', 29), ('2028-01-28', 29), ('2029-01-16', 29), ('2030-01-05', 30),
  ('2030-12-26', 29), ('2031-12-16', 29), ('2032-12-04', 30), ('2033-11-23', 30), ('2034-11-12', 30), ('2035-11-01', 30),
  ('2036-10-21', 29), ('2037-10-10', 30), ('2038-09-30', 29), ('2039-09-19', 30), ('2040-09-08', 29), ('2041-08-28', 30),
  ('2042-08-17', 30), ('2043-08-06', 30), ('2044-07-26', 29), ('2045-07-16', 29),
];

/// Shawwal's length after each Ramadan of [ramadanTable], in the same order (Umm al-Qura, Intl "islamic-umalqura": the
/// days from 1 Shawwal to 1 Dhu al-Qa'dah, 1446 to 1467 AH). Six days of Shawwal are kept before its last day.
const List<int> shawwalTable = [30, 29, 30, 30, 30, 30, 30, 29, 29, 30, 30, 30, 30, 29, 30, 30, 30, 30, 30, 30, 30, 30];

/// A Ramadan as the person keeps it: [start] their day 1, [days] its length, [n] the day number of the date asked
/// about, and [cal] the calendar's own day 1 (the key their changes are kept under).
class RamSeason {
  final String start, cal;
  final int days, n;
  const RamSeason(this.start, this.days, this.n, this.cal);
}

/// The person's changes to the calendar, kept per season by the calendar's day 1: [shift] moves day 1 a day later
/// (the moon was sighted later where they live); [eid] says on the evening of day 29 whether Eid was announced:
/// 'eid' ends the month at 29 days, 'no' makes it 30.
class RamAdjust {
  final Set<String> shift;
  final Map<String, String> eid;
  const RamAdjust({this.shift = const {}, this.eid = const {}});
  static const none = RamAdjust();
}

int _daysBetween(String a, String b) => ((keyToMs(b) - keyToMs(a)) / D).round();

/// The calendar's own Ramadan for a date, before the person's changes, or null.
RamSeason? ramadanCal(String k) {
  for (final (st, len) in ramadanTable) {
    final n = _daysBetween(st, k) + 1;
    if (n >= 1 && n <= len) return RamSeason(st, len, n, st);
  }
  return null;
}

/// The Ramadan a date falls in, with the person's changes, or null.
RamSeason? ramadanSeason(String k, [RamAdjust adj = RamAdjust.none]) {
  for (final (st0, len0) in ramadanTable) {
    final st = adj.shift.contains(st0) ? addDays(st0, 1) : st0;
    final e = adj.eid[st0];
    final len = e == 'no' ? 30 : e == 'eid' ? 29 : len0;
    final n = _daysBetween(st, k) + 1;
    if (n >= 1 && n <= len) return RamSeason(st, len, n, st0);
  }
  return null;
}

/// The day of Ramadan on a date (1 to 29 or 30), or 0 outside it.
int ramadanDay(String k, [RamAdjust adj = RamAdjust.none]) => ramadanSeason(k, adj)?.n ?? 0;

/// The next Ramadan's day 1 on or after a date (for "Ramadan begins in 3 days" and the sheet two evenings before).
String? nextRamadanStart(String k, [RamAdjust adj = RamAdjust.none]) {
  for (final (st0, _) in ramadanTable) {
    final st = adj.shift.contains(st0) ? addDays(st0, 1) : st0;
    if (keyLE(k, st)) return st;
  }
  return null;
}

/// Half an hour of iftar after sunset, then the night; the night counts down only in its last two hours.
const double ramIftarH = .5, ramCountH = 2;

/// Where a Ramadan day stands at hour [h] of the place's clock. [fajr], [set] and [fajrNext] are hours too
/// (dawn, iftar, tomorrow's dawn). Same answers as the web app's ramadanPhase.
class RamPhase {
  /// 'night', 'day' or 'iftar'
  final String k;

  /// hours until iftar (day only), hours until dawn (night and iftar)
  final double toSet, toDawn;

  /// the night's countdown is showing
  final bool count;

  /// share of the night still to come: 1 at iftar, 0 at dawn
  final double left;
  const RamPhase(this.k, {this.toSet = 0, this.toDawn = 0, this.count = false, this.left = 0});
}

RamPhase ramadanPhase(double h, double fajr, double set, [double? fajrNext]) {
  h = ((h % 24) + 24) % 24;
  final fn = fajrNext ?? fajr;
  final night = 24 - set + fn;
  if (h < fajr) {
    final a = fajr - h;
    return RamPhase('night', toDawn: a, count: a <= ramCountH, left: math.min(a / night, 1));
  }
  if (h < set) return RamPhase('day', toSet: set - h);
  final b = 24 - h + fn;
  final k = h - set < ramIftarH ? 'iftar' : 'night';
  return RamPhase(k, toDawn: b, count: k == 'night' && b <= ramCountH, left: math.min(b / night, 1));
}

/// The day's fast as moments (ms): dawn, when suhoor ends and the fast begins; iftar, Maghrib; and tomorrow's dawn.
class RamDay {
  final int dawn, iftar, dawnNext;
  const RamDay(this.dawn, this.iftar, this.dawnNext);

  /// The fast's length in hours, its goal.
  double get goalH => (iftar - dawn) / H;
}

/// Dawn and iftar for the place's day at [at], by the person's prayer method (the official time of their country).
RamDay ramadanTimes(PlaceInfo pi, String? method, int at) {
  final today = prayerDay(pi, method, at: at, ramadan: true);
  final next = prayerDay(pi, method, at: at + D, ramadan: true);
  return RamDay(today.fajr, today.maghrib, next.fajr);
}

/// Where the day stands at [at], from the prayer engine's dawn and iftar (see [ramadanPhase]).
RamPhase ramadanNow(PlaceInfo pi, String? method, int at) {
  final t = ramadanTimes(pi, method, at), today = prayerDay(pi, method, at: at, ramadan: true);
  return ramadanPhase(placeHour(pi, at), today.hour(t.dawn), today.hour(t.iftar), today.hour(t.dawnNext));
}

/// The moon tonight: days since the last new moon (mean synodic month from 6 January 2000, 18:14 UTC; within about half
/// a day), and the phase angle Today lights the moon with on a Ramadan night: 0 new, pi full.
const double synodic = 29.530588853;
final int _new0 = DateTime.utc(2000, 1, 6, 18, 14).millisecondsSinceEpoch;
double moonAge(int at) {
  final a = (at - _new0) / D % synodic;
  return a < 0 ? a + synodic : a;
}

double moonPhase(int at) => 2 * math.pi * moonAge(at) / synodic;

/// The days of a Ramadan the regular streak waits through: every day of a season in which the person kept a Ramadan
/// fast, up to today. Ramadan fasts never count towards the streak (a different fast), so these days hold it like a
/// break: it pauses and does not break. [fastEnds] are the end moments of the person's Ramadan fasts.
List<String> ramadanHold(Iterable<int> fastEnds, int now, [RamAdjust adj = RamAdjust.none]) {
  final out = <String>[], seen = <String>{}, today = dayKey(now);
  for (final e in fastEnds) {
    final s = ramadanSeason(dayKey(e), adj);
    if (s == null || !seen.add(s.start)) continue;
    for (var i = 0; i < s.days; i++) {
      final k = addDays(s.start, i);
      if (keyLT(today, k)) break;
      out.add(k);
    }
  }
  return out;
}
