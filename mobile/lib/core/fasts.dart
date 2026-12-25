// A fast and the small rules around it (js/core.js, sections "fasts" and "Care mode").
import 'dart:math' as math;

import 'dates.dart';
import 'edition.dart';
import 'plans.dart' show customLong;

class Fast {
  final String? id;
  final int start;
  final int? end;
  final double goalH;
  final String? plan;
  final String? feel;
  /// Anything else the web app keeps on a fast (an import's source, say), kept as it is so a backup loses nothing.
  final Map<String, dynamic>? more;
  const Fast({this.id, required this.start, this.end, required this.goalH, this.plan, this.feel, this.more});

  static const _known = {'id', 'start', 'end', 'goalH', 'plan', 'feel'};
  factory Fast.fromJson(Map<String, dynamic> j) {
    final more = {for (final e in j.entries) if (!_known.contains(e.key)) e.key: e.value};
    return Fast(
      id: j['id']?.toString(),
      start: (j['start'] as num).toInt(),
      end: j['end'] == null ? null : (j['end'] as num).toInt(),
      goalH: (j['goalH'] as num?)?.toDouble() ?? 16,
      plan: j['plan'] as String?,
      feel: j['feel'] as String?,
      more: more.isEmpty ? null : more,
    );
  }

  Map<String, dynamic> toJson() => {
    ...?more,
    if (id != null) 'id': id,
    'start': start,
    if (end != null) 'end': end,
    'goalH': goalH,
    if (plan != null) 'plan': plan,
    if (feel != null) 'feel': feel,
  };

  bool get ended => end != null && end != 0;

  /// The same fast with some fields changed (a feel answer, edited times).
  Fast copyWith({int? start, int? end, String? feel}) =>
      Fast(id: id, start: start ?? this.start, end: end ?? this.end, goalH: goalH, plan: plan, feel: feel ?? this.feel, more: more);

  /// The same fast with its feel answer set or cleared.
  Fast withFeel(String? feel) => Fast(id: id, start: start, end: end, goalH: goalH, plan: plan, feel: feel, more: more);
}

/// Hours a fast lasted (NaN while it runs, as in JavaScript).
double hours(Fast f) => f.end == null ? double.nan : (f.end! - f.start) / H;

/// Done = lasted at least its goal, with one minute of grace.
bool isDone(Fast f) => hours(f) + 1e-6 >= f.goalH - 0.0167;

/// How a fast felt: one optional tap at its end. It only describes; nothing rewards or reads it for a rule, and it is never shared.
const feels = ['easy', 'ok', 'hard'];
String? feelOf(Fast? f) => f != null && feels.contains(f.feel) ? f.feel : null;

Map<String, int> feelCount(Iterable<Fast> list) {
  final o = {'easy': 0, 'ok': 0, 'hard': 0, 'n': 0};
  for (final f in list) {
    final k = feelOf(f);
    if (k != null) {
      o[k] = o[k]! + 1;
      o['n'] = o['n']! + 1;
    }
  }
  return o;
}

/// What setup learned about the person. safety is true while Care mode is on.
class Profile {
  final bool fastedBefore;
  final bool safety;
  const Profile({this.fastedBefore = false, this.safety = false});
  factory Profile.fromJson(Map<String, dynamic> j) => Profile(fastedBefore: j['fastedBefore'] == true, safety: j['safety'] == true);
}

/// Care mode: a health answer (pregnant or breastfeeding, diabetes medication, eating disorder) caps plans at 16:8 and
/// custom at 16 h, never offers 24 h or 36 h, and has no streaks, cheat days or Ramadan mode.
const careKeys = ['preg', 'diab', 'ed'];
const careWait = 14 * D;
const careUndoMs = D; // the web app's CARE_UNDO
bool careOn(Profile? p) => p != null && p.safety;

/// How long Custom can go. Everyone starts from 10 hours (customMin).
int customMax(Profile? profile, List<Fast> fasts) {
  final care = careOn(profile);
  if (!care && profile != null && profile.fastedBefore) return 23;
  final done = fasts.where((f) => f.ended && isDone(f));
  final earned = done.where((f) => f.goalH >= 13 && hours(f) >= 13 - 0.02).length >= 3;
  return care ? (earned ? 16 : 13) : (earned ? 23 : 16);
}

/// Custom past 23 hours (Tengbo picked "乙 · 自定义最长到 72 小时", 2026-12-13, after a friend who has fasted 100 hours
/// more than once, and Zero's custom goes to 7 days for its paying members), opened step by step since 0.273.0 (Tengbo,
/// 2026-12-19: "如果是24小时和36小时之间的，那先提示他们先做24小时，然后才能再做这个。如果是超过36个小时的，那就提示先得有一次36个小时";
/// picked "甲 一直显示到 72，没解锁的变灰"). The steps:
/// - 24 to 36 hours open once a fast with a goal of 24 hours or more has reached it; over 36 once one of 36 hours or more
///   has; never in Care mode;
/// - 14 days after any fast that ran 36 hours or more, and 14 days after feeling unwell, Custom stops at 23 again;
/// - a goal over 36 hours at most once in 30 days (in between, Custom stops at 36);
/// - every goal of 24 hours or more starts only after its check on Today (longSafety), five lines over 36 hours.
/// Past 72 hours most advice is: only with a doctor, so there is no goal beyond it; the timer still counts on quietly
/// past any goal, as for every fast. Numbers are product judgement and wait for a doctor's read before release.
const customRestMs = 14 * D, customOver36Ms = 30 * D;

bool customDayEarned(Profile? profile, List<Fast> fasts) =>
    !careOn(profile) && fasts.any((f) => f.ended && f.goalH >= 24 && isDone(f));
bool customLongEarned(Profile? profile, List<Fast> fasts) =>
    !careOn(profile) && fasts.any((f) => f.ended && f.goalH >= 36 && isDone(f));

/// How far this person has earned Custom, rests aside: 72 after a 36 hour fast, 36 after a 24 hour one, else customMax.
int customEarned(Profile? profile, List<Fast> fasts) =>
    customLongEarned(profile, fasts) ? customLong : customDayEarned(profile, fasts) ? 36 : customMax(profile, fasts);

/// How far Custom goes now, and until when it stays shorter (0 when it doesn't): customEarned minus the rests above.
({int max, int until}) customRange(Profile? profile, List<Fast> fasts, int now, {int? unwell}) {
  final base = customMax(profile, fasts), earned = customEarned(profile, fasts);
  if (earned <= base) return (max: base, until: 0);
  var rest = 0;
  if (unwell != null && unwell != 0 && now - unwell < customRestMs) rest = unwell + customRestMs;
  for (final f in fasts) {
    if (!f.ended || hours(f) < 36 - 0.02) continue;
    if (now - f.end! < customRestMs) rest = math.max(rest, f.end! + customRestMs);
  }
  if (rest > now) return (max: base, until: rest);
  if (earned > 36) {
    var gap = 0;
    for (final f in fasts) {
      if (f.ended && f.goalH > 36 && now - f.end! < customOver36Ms) gap = math.max(gap, f.end! + customOver36Ms);
    }
    if (gap > now) return (max: 36, until: gap);
  }
  return (max: earned, until: 0);
}

/// How far the Custom wheel shows: to 72 hours for everyone but Care mode, the hours not open yet greyed (0.273.0).
int customWheelTop(Profile? profile, List<Fast> fasts) => careOn(profile) ? customMax(profile, fasts) : customLong;

/// Why Custom can't be [h] hours now, or null when it can: 'base' (three fasts of 13 hours first), 'd24' (one 24 hour
/// fast first), 'd36' (one 36 hour fast first), 'rest' or 'gap' (earned, but resting until [until]).
({String k, int until})? customLock(Profile? profile, List<Fast> fasts, int now, int h, {int? unwell}) {
  final r = customRange(profile, fasts, now, unwell: unwell);
  if (h <= r.max) return null;
  if (h <= customEarned(profile, fasts)) return (k: r.max == 36 ? 'gap' : 'rest', until: r.until);
  if (h <= 23) return (k: 'base', until: 0);
  if (h <= 36) return (k: 'd24', until: 0);
  return (k: 'd36', until: 0);
}

int customMaxNow(Profile? profile, List<Fast> fasts, int now, {int? unwell}) => customRange(profile, fasts, now, unwell: unwell).max;

/// Which check a goal needs before it starts: 0 none, 1 the short one (24 to 36 hours), 2 the long one (over 36).
int longTier(num h) => h > 36 ? 2 : h >= 24 ? 1 : 0;

String careEase(String key) => key == 'preg'
    ? 'now'
    : key == 'ed'
    ? 'never'
    : 'wait';

/// Weight units: kg, lb, and 斤 (jin, half a kilo).
const wUnit = {'kg': 1.0, 'lb': 2.20462, 'jin': 2.0};
double kgTo(double kg, String u) => kg * (wUnit[u] ?? 1);
double toKg(double v, String u) => v / (wUnit[u] ?? 1);

/// The units offered on the weight wheels. 斤 is offered in Chinese only (Tengbo, 2026-11-30); 轻伴 offers 斤 and 公斤
/// only, no pounds (Tengbo, 2026-12-14: nobody in mainland China weighs in pounds).
List<String> weightUnits(bool zh) => isChina ? const ['jin', 'kg'] : (zh ? const ['kg', 'lb', 'jin'] : const ['kg', 'lb']);

/// Age now, from About you ({age, at, ageAt?, bday?}). With a birthday ('MM-DD') it goes up on the birthday; without one,
/// once a year on the day the age was given (Tengbo, 2026-11-30). 29 February counts on 28 February in other years.
int bodyAge(Map<String, dynamic> b, DateTime now) {
  final age = (b['age'] as num?)?.toInt() ?? 0;
  final t0 = DateTime.fromMillisecondsSinceEpoch(((b['ageAt'] ?? b['at']) as num?)?.toInt() ?? now.millisecondsSinceEpoch);
  DateTime on(int y, int m, int d) => DateTime(y, m, math.min(d, DateTime(y, m + 1, 0).day));
  final bd = b['bday'] as String?;
  final p = bd?.split('-');
  if (p != null && p.length == 2) {
    final m = int.tryParse(p[0]) ?? 1, d = int.tryParse(p[1]) ?? 1;
    final born = t0.year - age - (t0.isBefore(on(t0.year, m, d)) ? 1 : 0);
    return math.max(age, now.year - born - (now.isBefore(on(now.year, m, d)) ? 1 : 0));
  }
  var n = now.year - t0.year;
  if (now.isBefore(on(now.year, t0.month, t0.day))) n--;
  return age + math.max(0, n);
}

/// Age now from a birthday with its year ('YYYY-MM-DD'). 29 February counts on 28 February in other years.
int ageOn(String ymd, DateTime now) {
  final p = ymd.split('-');
  final y = int.parse(p[0]), m = int.parse(p[1]), d = int.parse(p[2]);
  final bd = DateTime(now.year, m, math.min(d, DateTime(now.year, m + 1, 0).day));
  return now.year - y - (now.isBefore(bd) ? 1 : 0);
}

/// The optional weight is only for adults with numbers that can be right. No BMI cut-off on purpose.
bool weightFit({required num? age, required num? kg, num? cm}) {
  if (age == null || kg == null) return false;
  return kg >= 30 && kg <= 250 && (cm == null || (cm >= 120 && cm <= 220)) && age >= 18;
}
