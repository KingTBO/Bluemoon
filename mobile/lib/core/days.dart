// Time off, days, streaks and cheat days (弹性日), and the Days totals (js/core.js).
import 'dart:math' as math;

import 'dates.dart';
import 'fasts.dart';
import 'fuel.dart' show flameFromH;

/// A break for travel (1 to 14 days) or for feeling unwell (14 days, can be ended early).
class TimeOff {
  final String id, kind;
  final int start, days;
  final int? endedAt;
  const TimeOff({required this.id, required this.kind, required this.start, required this.days, this.endedAt});
  factory TimeOff.fromJson(Map<String, dynamic> j) => TimeOff(
    id: j['id'] as String,
    kind: j['kind'] as String,
    start: (j['start'] as num).toInt(),
    days: (j['days'] as num).toInt(),
    endedAt: j['endedAt'] == null ? null : (j['endedAt'] as num).toInt(),
  );
  Map<String, dynamic> toJson() => {'id': id, 'kind': kind, 'start': start, 'days': days, if (endedAt != null) 'endedAt': endedAt};
}

const offMax = 14;

String _offLastKey(TimeOff o) {
  var last = addDays(dayKey(o.start), o.days - 1);
  if (o.endedAt != null && o.endedAt != 0) {
    final e = addDays(dayKey(o.endedAt!), -1);
    if (keyLT(e, last)) last = e;
  }
  return last;
}

List<String> offKeys(List<TimeOff> offs) {
  final out = <String>[];
  for (final o in offs) {
    var k = dayKey(o.start);
    final last = _offLastKey(o);
    var g = 0;
    while (keyLE(k, last) && g++ < 40) {
      if (!out.contains(k)) out.add(k);
      k = addDays(k, 1);
    }
  }
  return out;
}

TimeOff? offActive(List<TimeOff> offs, int now) {
  final t = dayKey(now);
  TimeOff? r;
  for (final o in offs) {
    if ((o.endedAt == null || o.endedAt == 0) && keyLE(dayKey(o.start), t) && keyLE(t, addDays(dayKey(o.start), o.days - 1))) r = o;
  }
  return r;
}

int offDayNo(TimeOff o, int now) => ((keyToMs(dayKey(now)) - keyToMs(dayKey(o.start))) / D).round() + 1;

Map<String, List<Fast>> fastDays(List<Fast> fasts) {
  final m = <String, List<Fast>>{};
  for (final f in fasts) {
    if (!f.ended) continue;
    m.putIfAbsent(dayKey(f.end!), () => []).add(f);
  }
  return m;
}

/// Birthday free days: every birthday ('YYYY-MM-DD', or 'MM-DD' from older test builds) from the day it was given
/// ([at]) up to today. Like a break day it keeps the streak without growing it, and it costs no cheat day.
/// Feb 29 counts as Feb 28 in other years.
List<String> bdayKeys(String? bday, num? at, int now) {
  if (bday == null || at == null || bday.length < 5) return const [];
  final p = bday.substring(bday.length - 5).split('-');
  final m = p.length == 2 ? int.tryParse(p[0]) : null, d = p.length == 2 ? int.tryParse(p[1]) : null;
  if (m == null || d == null) return const [];
  final from = dayKey(at.toInt()), to = dayKey(now), out = <String>[];
  for (var y = int.parse(from.substring(0, 4)); y <= int.parse(to.substring(0, 4)); y++) {
    final dd = m == 2 && d == 29 && DateTime(y, 3, 0).day == 28 ? 28 : d;
    final k = '$y-${'$m'.padLeft(2, '0')}-${'$dd'.padLeft(2, '0')}';
    if (keyLE(from, k) && keyLE(k, to)) out.add(k);
  }
  return out;
}

/// done | flex (a cheat day) | off (a break) | early (a fast that ended before its goal) | none
String dayStatus(String k, List<Fast> fasts, List<String> flexUsed, [List<String>? offKeys]) {
  final list = fastDays(fasts)[k] ?? const [];
  if (list.any(isDone)) return 'done';
  if (flexUsed.contains(k)) return 'flex';
  if (offKeys != null && offKeys.contains(k)) return 'off';
  if (list.isNotEmpty) return 'early';
  return 'none';
}

/// Days in a row that reached the goal. A cheat day or a break day keeps the streak but does not grow it.
int streak(List<Fast> fasts, List<String> flexUsed, int now) {
  var k = dayKey(now);
  var n = 0;
  final fm = fastDays(fasts);
  String st(String x) => (fm[x]?.any(isDone) ?? false)
      ? 'done'
      : flexUsed.contains(x)
      ? 'flex'
      : 'none';
  if (st(k) == 'none') k = addDays(k, -1);
  var guard = 0;
  while (st(k) != 'none' && guard++ < 4000) {
    if (st(k) == 'done') n++;
    k = addDays(k, -1);
  }
  return n;
}

/// How many cheat days someone can hold at once: one (Tengbo, 2026-12-09, picked "One at a time": "it's always one").
/// The frozen web app keeps two, so the parity test asks [flexRefill] for its old cap.
const flexCap = 1;

/// The cheat-day bank: one new cheat day each Monday once the first full week is over, at most [flexCap] held.
class Flex {
  int? bank;
  String? mon;
  List<String> used;
  /// When each day was last set as a cheat day ([on]) or taken back ([back]), so a backup that still lists a day that
  /// was taken back on this phone never brings it back (cloud/merge.dart: the later of the two wins).
  Map<String, int> on, back;
  Flex({this.bank, this.mon, List<String>? used, Map<String, int>? on, Map<String, int>? back})
      : used = used ?? [],
        on = on ?? {},
        back = back ?? {};
  Map<String, dynamic> toJson() => {'bank': bank, 'mon': mon, 'used': used, if (on.isNotEmpty) 'on': on, if (back.isNotEmpty) 'back': back};
}

Flex flexRefill(Flex flex, int? startMs, int now, {int cap = flexCap}) {
  final mon = mondayOf(now);
  final s = (startMs == null || startMs == 0) ? now : startMs;
  flex.bank ??= 1;
  // a phone that banked two before 0.179.0 keeps one
  if (flex.bank! > cap) flex.bank = cap;
  if (flex.mon == null || flex.mon!.isEmpty) flex.mon = mondayOf(s);
  var guard = 0;
  while (keyLT(flex.mon!, mon) && guard++ < 600) {
    flex.mon = addDays(flex.mon!, 7);
    if (keyToMs(flex.mon!) >= s + 7 * D) flex.bank = math.min(cap, flex.bank! + 1);
  }
  return flex;
}

/// The Monday the next cheat day arrives on: the first Monday after the last one counted that is at least a full week
/// after the start (the rule in [flexRefill]). Only the app shows this, so the web app's core has no such function.
String flexNext(Flex flex, int? startMs, int now) {
  final s = (startMs == null || startMs == 0) ? now : startMs;
  var m = addDays((flex.mon == null || flex.mon!.isEmpty) ? mondayOf(now) : flex.mon!, 7);
  var guard = 0;
  while (keyToMs(m) < s + 7 * D && guard++ < 600) {
    m = addDays(m, 7);
  }
  return m;
}

/// Can a cheat day be set ahead, for tomorrow? Only the app has this rule (Tengbo, 2026-12-01: a fast counts for the day
/// it ends, so in the evening, with today already counted, the day that needs a cheat day is tomorrow). Returns '' when
/// it can, 'window' while today is not settled yet (then today is the day to use it for), or a reason code as [flexBlock].
/// A running fast settles nothing: it may end today or tomorrow, so it keeps [flexBlock]'s "end the fast first".
/// [free] must hold tomorrow's free day too (a birthday).
String flexAheadBlock({required Flex flex, required List<Fast> fasts, List<TimeOff>? off, List<String> free = const [], required int now}) {
  final today = dayKey(now), k = addDays(today, 1);
  if (flex.used.contains(k)) return 'used';
  if (off != null && (offActive(off, now) != null || offKeys(off).contains(k))) return 'break';
  // today is settled when its goal is reached, or the day is free anyway
  if (!(dayStatus(today, fasts, const []) == 'done' || free.contains(today))) return 'window';
  if (free.contains(k)) return 'free';
  if (flex.bank != null && flex.bank! < 1) return 'bank';
  final recent = flex.used.where((x) {
    final d = (keyToMs(k) - keyToMs(x)) / D;
    return d > -7 && d < 7;
  });
  if (recent.length >= 2) return 'week';
  return '';
}

/// Can a cheat day be used for day k (today, or yesterday before noon)? Returns a reason code, or '' when it can.
String flexBlock(String k, {required Flex flex, required List<Fast> fasts, List<TimeOff>? off, List<String> free = const [], Fast? cur, required int now}) {
  final today = dayKey(now), y = addDays(today, -1), hr = DateTime.fromMillisecondsSinceEpoch(now).hour;
  if (k != today && !(k == y && hr < 12)) return 'window';
  if (flex.used.contains(k)) return 'used';
  if (off != null && (offActive(off, now) != null || offKeys(off).contains(k))) return 'break';
  if (free.contains(k)) return 'free'; // a birthday is already a free day
  if (dayStatus(k, fasts, const []) == 'done') return 'fasted';
  if (cur != null && k == today) return 'fasting';
  if (flex.bank != null && flex.bank! < 1) return 'bank'; // JavaScript: undefined < 1 is false
  final recent = flex.used.where((x) {
    final d = (keyToMs(k) - keyToMs(x)) / D;
    return d > -7 && d < 7;
  });
  if (recent.length >= 2) return 'week';
  return '';
}

/// Every finished fast counts (also one ended early and one imported). A fast belongs to the day it ended on.
List<Fast> finished(List<Fast> fasts) => fasts.where((f) => f.ended && f.end! > f.start).toList();

class Totals {
  final double hours;
  final int n;
  final double avg;
  final int since;
  const Totals(this.hours, this.n, this.avg, this.since);
  Map<String, dynamic> toJson() => {'hours': hours, 'n': n, 'avg': avg, 'since': since};
}

/// The everyday fasts: a Ramadan day ('ramadan') and a sunset fast after it ('sunna') stay in the calendar, marked as
/// their own, but totals and averages are about the person's own plan only (Tengbo, 2026-12-10: "the average fasting
/// data shall not be mixed, it shall only focus on regular fasting data").
List<Fast> everyday(List<Fast> fasts) => [for (final f in fasts) if (f.plan != 'ramadan' && f.plan != 'sunna') f];

Totals totals(List<Fast> fasts) {
  final l = finished(fasts);
  var h = 0.0;
  var since = 0;
  for (final f in l) {
    h += hours(f);
    if (since == 0 || f.start < since) since = f.start;
  }
  return Totals(h, l.length, l.isEmpty ? 0 : h / l.length, since);
}

double avgOf(List<Fast> l) {
  var h = 0.0;
  for (final f in l) {
    h += hours(f);
  }
  return l.isEmpty ? 0 : h / l.length;
}

String _monthFirst(int y, int m) => dayKey(DateTime(y, m + 1, 1).millisecondsSinceEpoch); // m is 0-based, as in JavaScript
String _monthLast(int y, int m) => dayKey(DateTime(y, m + 2, 0).millisecondsSinceEpoch);

/// Weeks of month m (0-based), Monday first; a week crossing into the next month only counts its days inside the month.
List<Map<String, dynamic>> weekAvgs(List<Fast> fasts, int y, int m) {
  final first = _monthFirst(y, m), last = _monthLast(y, m), fm = fastDays(finished(fasts)), out = <Map<String, dynamic>>[];
  for (var wk = mondayOf(keyToMs(first)); keyLE(wk, last); wk = addDays(wk, 7)) {
    final s = keyLT(wk, first) ? first : wk;
    var e = addDays(wk, 6);
    if (keyLT(last, e)) e = last;
    final l = <Fast>[];
    for (var k = s; keyLE(k, e); k = addDays(k, 1)) {
      if (fm[k] != null) l.addAll(fm[k]!);
    }
    out.add({'s': s, 'e': e, 'n': l.length, 'h': avgOf(l)});
  }
  return out;
}

/// Up to [count] months ending at (y, m): months before the first fast are left out.
List<Map<String, dynamic>> monthAvgs(List<Fast> fasts, int y, int m, [int count = 6]) {
  final by = <int, List<Fast>>{};
  var firstIdx = 1000000000;
  for (final f in finished(fasts)) {
    final d = DateTime.fromMillisecondsSinceEpoch(f.end!);
    final i = d.year * 12 + d.month - 1;
    by.putIfAbsent(i, () => []).add(f);
    firstIdx = math.min(firstIdx, i);
  }
  final end = y * 12 + m, start = math.max(end - count + 1, math.min(firstIdx, end)), out = <Map<String, dynamic>>[];
  for (var i = start; i <= end; i++) {
    final a = by[i] ?? const <Fast>[];
    out.add({'y': i ~/ 12, 'm': i % 12, 'n': a.length, 'h': avgOf(a)});
  }
  return out;
}

/// The month in review: totals, how many reached the goal, the week with the most fasts (at least two), one status per day.
Map<String, dynamic> monthRecap(List<Fast> fasts, int y, int m, [List<String> flexUsed = const [], List<String> offKeys = const []]) {
  final first = _monthFirst(y, m), dim = DateTime(y, m + 2, 0).day, last = _monthLast(y, m);
  final l = finished(fasts).where((f) {
    final k = dayKey(f.end!);
    return keyLE(first, k) && keyLE(k, last);
  }).toList();
  var h = 0.0;
  for (final f in l) {
    h += hours(f);
  }
  final days = [for (var d = 0; d < dim; d++) dayStatus(addDays(first, d), fasts, flexUsed, offKeys)];
  Map<String, dynamic>? busy;
  for (final w in weekAvgs(fasts, y, m)) {
    if ((w['n'] as int) >= 2 && (busy == null || (w['n'] as int) > (busy['n'] as int))) busy = w;
  }
  return {'n': l.length, 'hours': h, 'avg': l.isEmpty ? 0 : h / l.length, 'reached': l.where(isDone).length, 'days': days, 'busy': busy};
}

// ---------- 轻伴's Days of 0.317.0: the week, and how long fat burning had sped up ----------

/// How long fat burning had sped up in a finished fast: from its 12th hour to its end, counted no further than its own
/// goal (so a longer fast never earns more than its plan asked), and nothing on a plan of 12 hours or less, which never
/// lights the flame. The same sum as the line "For 8 h of this fast" in "Your last fast".
double burnHours(Fast f) {
  if (!f.ended || f.goalH <= flameFromH) return 0;
  final h = math.min(hours(f), f.goalH);
  return h <= flameFromH ? 0 : h - flameFromH;
}

/// How high each day's hill stands in the week's fat burning, from 0 to 1 (轻伴's Days, 0.323.1): by the day's hours,
/// 8 twice as high as 4. The most of the week is the full height, but never less than the smallest of its days would
/// have had at her own goal, so a week with one early end shows it as part of a hill and not as a whole one. A day with
/// very little beside a very long one keeps a hill that can still be seen.
List<double> burnShares(List<WeekDay> w) {
  final on = [for (final d in w) if (d.burn > 0) d];
  if (on.isEmpty) return [for (final _ in w) 0.0];
  final top = math.max(on.map((d) => d.burn).reduce(math.max), on.map((d) => d.span).reduce(math.min));
  return [for (final d in w) d.burn <= 0 ? 0.0 : (d.burn / top).clamp(.06, 1.0)];
}

/// [burnHours] of every finished everyday fast that ended from [from] on (all of them without it).
double burnTotal(List<Fast> fasts, {int? from, int? until}) {
  var t = 0.0;
  for (final f in finished(everyday(fasts))) {
    if (from != null && f.end! < from) continue;
    if (until != null && f.end! >= until) continue;
    t += burnHours(f);
  }
  return t;
}

/// One day of the week on Days: what the day was ('done', 'early', 'flex', 'off' or 'none'), the hours of the fasts that
/// ended on it, how long fat burning had sped up in them, how long that is when they reach their goals ([span]), and
/// whether the day is still ahead.
class WeekDay {
  final String key, st;
  final double h, burn, span;
  final bool ahead;
  const WeekDay(this.key, this.st, this.h, this.burn, this.ahead, [this.span = 0]);
}

/// The week [now] is in, Monday first.
List<WeekDay> weekOf(List<Fast> fasts, List<String> flexUsed, List<String> offKeys, int now) {
  final t = dayKey(now), d = keyToDate(t), fm = fastDays(everyday(fasts));
  return [
    for (var i = 0; i < 7; i++)
      () {
        final k = dayKey(DateTime(d.year, d.month, d.day - (d.weekday - 1) + i, 12).millisecondsSinceEpoch), l = fm[k] ?? const <Fast>[];
        var h = 0.0, b = 0.0, span = 0.0;
        for (final f in l) {
          h += hours(f);
          b += burnHours(f);
          if (burnHours(f) > 0) span += f.goalH - flameFromH;
        }
        return WeekDay(k, dayStatus(k, everyday(fasts), flexUsed, offKeys), h, b, k.compareTo(t) > 0, span);
      }(),
  ];
}

/// The last [count] weeks, the one [now] is in last (Monday first): each week's Monday, how many everyday fasts ended
/// in it and how long they were on average. Weeks before the first fast are left out.
List<({String s, int n, double h})> weeksBack(List<Fast> fasts, int now, [int count = 8]) {
  final fm = fastDays(finished(everyday(fasts))), out = <({String s, int n, double h})>[];
  if (fm.isEmpty) return out;
  final first = mondayOf(keyToMs(fm.keys.reduce((a, b) => keyLT(a, b) ? a : b)));
  for (var wk = addDays(mondayOf(now), -7 * (count - 1)); keyLE(wk, mondayOf(now)); wk = addDays(wk, 7)) {
    if (keyLT(wk, first)) continue;
    final l = <Fast>[];
    for (var i = 0; i < 7; i++) {
      l.addAll(fm[addDays(wk, i)] ?? const <Fast>[]);
    }
    out.add((s: wk, n: l.length, h: avgOf(l)));
  }
  return out;
}
