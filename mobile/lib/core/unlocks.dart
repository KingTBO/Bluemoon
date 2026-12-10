// Which plans a person can choose (js/core.js, sections "unlock rules for long fasts" and "unlock ladder for the everyday plans").
// These protect people who fast. Do not loosen them: the numbers are product judgement awaiting a doctor or dietitian review.
import 'dart:math' as math;

import 'dates.dart';
import 'fasts.dart';
import 'plans.dart';

class LongState {
  final List<Fast> fasts;
  final int? unwell; // when the person last said they felt unwell
  final Map<int, int> unlocked; // when 24 h / 36 h first opened
  const LongState({this.fasts = const [], this.unwell, this.unlocked = const {}});
}

class LongNote {
  final String k; // unwell | gap | week | month
  final int until;
  const LongNote(this.k, this.until);
  Map<String, dynamic> toJson() => {'k': k, 'until': until};
}

/// st: hidden (Care mode) | locked | paused | wait | ok
class LongResult {
  final String st;
  final String? label;
  final double? pct;
  final int? until;
  final int? unlockedAt;
  final bool? exp, monthly, rest36;
  final LongNote? note;
  final bool hasNote; // people who have fasted before always get a note field, possibly null
  const LongResult(
    this.st, {
    this.label,
    this.pct,
    this.until,
    this.unlockedAt,
    this.exp,
    this.monthly,
    this.rest36,
    this.note,
    this.hasNote = false,
  });
  Map<String, dynamic> toJson() => {
    'st': st,
    if (label != null) 'label': label,
    if (pct != null) 'pct': pct,
    if (until != null) 'until': until,
    if (unlockedAt != null) 'unlockedAt': unlockedAt,
    if (exp != null) 'exp': exp,
    if (monthly != null) 'monthly': monthly,
    if (rest36 != null) 'rest36': rest36,
    if (hasNote) 'note': note?.toJson(),
  };
}

int _max(Iterable<int> xs) => xs.reduce(math.max);
int _min(Iterable<int> xs) => xs.reduce(math.min);

/// Advice for people who have fasted before: why the app would suggest a longer rest, and until when. Never a block.
LongNote? longNote(int kind, List<Fast> done, List<Fast> fasts, LongState state, int now) {
  if (state.unwell != null && state.unwell != 0 && now - state.unwell! < 14 * D) return LongNote('unwell', state.unwell! + 14 * D);
  final longs = [...done.where((f) => f.goalH >= 24), ...fasts.where((f) => f.goalH >= 24 && !isDone(f))];
  final last = longs.isEmpty ? 0 : _max(longs.map((f) => f.end!));
  if (last != 0 && now - last < 3 * D) return LongNote('gap', last + 3 * D);
  final same = longs.where((f) => kind == 24 ? f.goalH == 24 : f.goalH == 36).toList();
  if (kind == 24) {
    final w7 = same.where((f) => now - f.end! < 7 * D).toList();
    if (w7.isNotEmpty) return LongNote('week', _max(w7.map((f) => f.end!)) + 7 * D);
  } else {
    final c36 = same.where((f) => now - f.end! < 30 * D).toList();
    if (c36.length >= 2) return LongNote('month', _min(c36.map((f) => f.end!)) + 30 * D);
  }
  return null;
}

/// 36 h rests for 14 days after one is finished, for everyone. Returns when it opens again, or 0.
const rest36Ms = 14 * D;
int rest36(LongState state, int now) {
  final ends = state.fasts.where((f) => f.ended && f.goalH == 36 && isDone(f) && now - f.end! < rest36Ms).map((f) => f.end!);
  return ends.isEmpty ? 0 : _max(ends) + rest36Ms;
}

LongResult longStatus(int kind, Profile profile, LongState state, int now) {
  final r = _longStatus0(kind, profile, state, now);
  if (kind != 36 || r.st == 'hidden' || r.st == 'locked' || r.st == 'paused') return r;
  final until = rest36(state, now);
  if (until == 0 || (r.st == 'wait' && r.until! >= until)) return r;
  return LongResult('wait', until: until, rest36: true, exp: r.exp, unlockedAt: r.unlockedAt);
}

LongResult _longStatus0(int kind, Profile profile, LongState state, int now) {
  if (profile.safety) return const LongResult('hidden');
  final fasts = state.fasts.where((f) => f.ended).toList();
  final done = fasts.where(isDone).toList();
  final first = fasts.isEmpty ? null : _min(fasts.map((f) => f.start));
  final n16 = done.where((f) => f.goalH >= 16 && hours(f) >= 15.98).toList();
  final l24 = done.where((f) => f.goalH >= 24).toList()..sort((a, b) => a.end!.compareTo(b.end!));
  final unwellRecent = state.unwell != null && state.unwell != 0 && now - state.unwell! < 14 * D;
  final unlockedAt = state.unlocked[kind];
  if (profile.fastedBefore) {
    return LongResult('ok', exp: true, unlockedAt: unlockedAt ?? now, note: longNote(kind, done, fasts, state, now), hasNote: true);
  }
  bool ok;
  String label;
  double pct;
  if (kind == 24) {
    final weeks = first != null ? ((now - first) / (7 * D)).floor() : 0;
    ok = weeks >= 2 && n16.length >= 6 && !unwellRecent;
    final a = math.min(n16.length, 6), w = math.min(weeks, 2);
    label = '$a of 6 fasts of 16 h or more, week $w of 2';
    pct = (a / 6 + w / 2) / 2;
  } else {
    final f24 = l24.isEmpty ? null : l24.first;
    final wk = f24 != null ? ((now - f24.end!) / (7 * D)).floor() : 0;
    ok = f24 != null && wk >= 2;
    label = '${f24 != null ? '24 h done, ' : 'First finish a 24 h fast, '}week ${math.min(wk, 2)} of 2';
    pct = (f24 != null ? .5 : 0) + math.min(wk, 2) / 4;
  }
  if (!ok) return LongResult('locked', label: label, pct: pct);
  final u = unlockedAt ?? now;
  if (unwellRecent) return LongResult('paused', until: state.unwell! + 14 * D, unlockedAt: u);
  final longs = [...done.where((f) => f.goalH >= 24), ...fasts.where((f) => f.goalH >= 24 && !isDone(f))];
  final last = longs.isEmpty ? 0 : _max(longs.map((f) => f.end!));
  if (last != 0 && now - last < 3 * D) return LongResult('wait', until: last + 3 * D, unlockedAt: u);
  final early = now - u < 61 * D;
  final same = longs.where((f) => kind == 24 ? f.goalH == 24 : f.goalH == 36).toList();
  if (early) {
    final m = longs.where((f) => now - f.end! < 30 * D).toList();
    if (m.isNotEmpty) return LongResult('wait', until: _max(m.map((f) => f.end!)) + 30 * D, unlockedAt: u, monthly: true);
  } else if (kind == 24) {
    final w7 = same.where((f) => now - f.end! < 7 * D).toList();
    if (w7.isNotEmpty) return LongResult('wait', until: _max(w7.map((f) => f.end!)) + 7 * D, unlockedAt: u);
  } else {
    final m36 = same.where((f) => now - f.end! < 7 * D).toList();
    final c36 = same.where((f) => now - f.end! < 30 * D).toList();
    if (m36.isNotEmpty || c36.length >= 2) {
      return LongResult(
        'wait',
        until: m36.isNotEmpty ? _max(m36.map((f) => f.end!)) + 7 * D : _min(c36.map((f) => f.end!)) + 30 * D,
        unlockedAt: u,
      );
    }
  }
  return LongResult('ok', unlockedAt: u);
}

/// st: ok | soft (allowed with a gentle warning) | locked | hidden
class PlanState {
  final String st;
  final int? n, need, from;
  final double? pct;
  const PlanState(this.st, {this.n, this.need, this.from, this.pct});
  Map<String, dynamic> toJson() => {
    'st': st,
    if (n != null) 'n': n,
    if (need != null) 'need': need,
    if (from != null) 'from': from,
    if (pct != null) 'pct': pct,
  };
}

/// Everyone else starts at 13:11 and climbs one rung after 3 completed fasts at the rung below. 18:6 and 20:4 stay
/// open to first-timers as "Advanced" and lose that tag after [stepUp] fasts at the rung below (Tengbo, 2026-12-10:
/// "先尝试4-5次的16+8 再开始18+6 然后再20+4"); the frozen web app's goldens keep 3, so core_parity_test passes stepUp: 3.
const ladder = {'13': 0, '16': 13, '18': 16, '20': 18, '23': 20, 'custom': 0};

PlanState planStatus(String id, Profile? profile, List<Fast> fasts, {int stepUp = 4}) {
  if (const ['ramadan', '24', '36', '24L', '36L'].contains(id)) return const PlanState('ok');
  final from = ladder[id];
  if (from == null || from == 0) return const PlanState('ok');
  if (careOn(profile) && (id == '18' || id == '20' || id == '23')) return const PlanState('hidden');
  if (profile != null && profile.fastedBefore && !profile.safety) return const PlanState('ok');
  final done = fasts.where((f) => f.ended && isDone(f)).toList();
  final need = id == '18' || id == '20' ? stepUp : 3;
  final n = done.where((f) => f.goalH >= from && hours(f) >= from - 0.02).length;
  final own = id == 'custom' ? 16 : planById(id, 16).fast;
  if (id != 'custom' && done.any((f) => hours(f) >= own - 0.02 && f.goalH >= own)) {
    return PlanState('ok', n: n, need: need, from: from, pct: 1);
  }
  if (n >= need) return PlanState('ok', n: n, need: need, from: from, pct: 1);
  if (!careOn(profile)) {
    if (id == '16') return PlanState('ok', n: n, need: need, from: from, pct: n / need);
    if (id == '18' || id == '20') return PlanState('soft', n: n, need: need, from: from, pct: n / need);
  }
  return PlanState('locked', n: n, need: need, from: from, pct: n / need);
}

/// The line under the plans while an Advanced plan is picked: the steps up from 16:8 (Tengbo, 2026-12-10). Someone
/// already past 16:8 (18:6 open, 20:4 picked) gets only the last step.
String planStepNote(bool zh, {bool past16 = false}) => past16
    ? (zh ? '先做 4 到 5 次 ${ratio(18, 6)}，再到 ${ratio(20, 4)}。' : 'Do ${ratio(18, 6)} four or five times first, then ${ratio(20, 4)}.')
    : (zh
        ? '刚开始断食，建议先做 4 到 5 次 ${ratio(16, 8)}，再试 ${ratio(18, 6)}，然后再到 ${ratio(20, 4)}。'
        : 'New to fasting? Do ${ratio(16, 8)} four or five times first, then try ${ratio(18, 6)}, then ${ratio(20, 4)}.');

String planStatusLabel(PlanState st) => '${math.min(st.n!, st.need!)} of ${st.need} fasts of ${st.from} h or more';
