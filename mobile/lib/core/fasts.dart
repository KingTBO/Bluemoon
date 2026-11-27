// A fast and the small rules around it (js/core.js, sections "fasts" and "Care mode").
import 'dates.dart';

class Fast {
  final String? id;
  final int start;
  final int? end;
  final double goalH;
  final String? plan;
  final String? feel;
  const Fast({this.id, required this.start, this.end, required this.goalH, this.plan, this.feel});

  factory Fast.fromJson(Map<String, dynamic> j) => Fast(
    id: j['id'] as String?,
    start: (j['start'] as num).toInt(),
    end: j['end'] == null ? null : (j['end'] as num).toInt(),
    goalH: (j['goalH'] as num).toDouble(),
    plan: j['plan'] as String?,
    feel: j['feel'] as String?,
  );

  Map<String, dynamic> toJson() => {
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
      Fast(id: id, start: start ?? this.start, end: end ?? this.end, goalH: goalH, plan: plan, feel: feel ?? this.feel);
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

String careEase(String key) => key == 'preg'
    ? 'now'
    : key == 'ed'
    ? 'never'
    : 'wait';

/// Weight units: kg, lb, and 斤 (jin, half a kilo).
const wUnit = {'kg': 1.0, 'lb': 2.20462, 'jin': 2.0};
double kgTo(double kg, String u) => kg * (wUnit[u] ?? 1);
double toKg(double v, String u) => v / (wUnit[u] ?? 1);

/// The optional weight is only for adults with numbers that can be right. No BMI cut-off on purpose.
bool weightFit({required num? age, required num? kg, num? cm}) {
  if (age == null || kg == null) return false;
  return kg >= 30 && kg <= 250 && (cm == null || (cm >= 120 && cm <= 220)) && age >= 18;
}
