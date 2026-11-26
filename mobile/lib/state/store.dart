import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/core.dart';
import '../native/haptics.dart';

/// The running fast (the web app's S.cur).
class CurFast {
  int start;
  double goalH;
  String planId;
  bool reached, nudged;
  CurFast({required this.start, required this.goalH, required this.planId, this.reached = false, this.nudged = false});
  factory CurFast.fromJson(Map<String, dynamic> j) => CurFast(
        start: (j['start'] as num).toInt(),
        goalH: (j['goalH'] as num?)?.toDouble() ?? 16,
        planId: j['planId'] as String? ?? '16',
        reached: j['reached'] == true,
        nudged: j['nudged'] == true,
      );
  Map<String, dynamic> toJson() => {'start': start, 'goalH': goalH, 'planId': planId, 'reached': reached, if (nudged) 'nudged': true};
}

/// Everything the app remembers, kept on the phone, in the same shape as the web app's localStorage key lightly:v1
/// (so the later import from the web app is a copy). A fast is just a start time, so it survives the app closing.
class Store extends ChangeNotifier {
  static const _key = 'lightly:v1';
  SharedPreferences? _prefs;

  String? lang; // 'en' or 'zh'; null follows the phone
  Profile profile = const Profile();
  String planId = '16';
  int customH = 16;
  Place place = Place.zoneOnly;
  CurFast? cur;
  List<Fast> fasts = [];
  Flex flex = Flex(bank: 1);
  List<TimeOff> off = [];
  int? unwell;
  Map<int, int> unlocked = {};
  int? startedAt;
  bool haptics = true;
  bool showElapsed = false; // the big number shows time left; a tap swaps to time elapsed
  String? usualStart; // 'HH:MM' from setup

  Plan get plan => planById(planId, customH);
  int? get curStart => cur?.start;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_key);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        lang = j['lang'] as String?;
        profile = Profile.fromJson((j['profile'] as Map<String, dynamic>?) ?? const {});
        planId = (j['planId'] ?? j['plan']) as String? ?? '16';
        customH = (j['customH'] as num?)?.toInt() ?? 16;
        place = Place.fromJson(j['place'] as Map<String, dynamic>?);
        final c = j['cur'] as Map<String, dynamic>?;
        cur = c == null || c['start'] == null ? null : CurFast.fromJson({'planId': planId, ...c});
        fasts = [for (final f in (j['fasts'] as List? ?? const [])) Fast.fromJson(f as Map<String, dynamic>)];
        final fl = j['flex'] as Map<String, dynamic>?;
        if (fl != null) {
          flex = Flex(bank: (fl['bank'] as num?)?.toInt(), mon: fl['mon'] as String?, used: [for (final k in (fl['used'] as List? ?? const [])) k as String]);
        }
        off = [for (final o in (j['off'] as List? ?? const [])) TimeOff.fromJson(o as Map<String, dynamic>)];
        unwell = (j['unwell'] as num?)?.toInt();
        unlocked = {for (final e in ((j['unlocked'] as Map?) ?? const {}).entries) int.parse('${e.key}'): (e.value as num).toInt()};
        startedAt = (j['startedAt'] as num?)?.toInt();
        final p = (j['prefs'] as Map<String, dynamic>?) ?? const {};
        haptics = p['haptics'] != false;
        lang ??= p['lang'] as String?; // test builds before v0.129.0 kept it in prefs
        showElapsed = p['showElapsed'] == true;
        usualStart = p['usualStart'] as String?;
      } catch (_) {
        // a damaged save: start fresh rather than crash
      }
    }
    startedAt ??= DateTime.now().millisecondsSinceEpoch;
    Haptics.enabled = haptics;
    notifyListeners();
  }

  /// Writes everything to the phone. [quiet] skips telling the screens (for small fixes made while a screen is drawn).
  void save({bool quiet = false}) {
    _prefs?.setString(
      _key,
      jsonEncode({
        'v': 1,
        'lang': lang,
        'profile': {'fastedBefore': profile.fastedBefore, 'safety': profile.safety},
        'planId': planId,
        'customH': customH,
        'place': place.toJson(),
        'cur': cur?.toJson(),
        'fasts': [for (final f in fasts) f.toJson()],
        'flex': flex.toJson(),
        'off': [for (final o in off) o.toJson()],
        'unwell': unwell,
        'unlocked': {for (final e in unlocked.entries) '${e.key}': e.value},
        'startedAt': startedAt,
        'prefs': {'haptics': haptics, 'showElapsed': showElapsed, if (usualStart != null) 'usualStart': usualStart},
      }),
    );
    if (!quiet) notifyListeners();
  }

  // ---------- what Today reads (the web app's helpers of the same names) ----------
  bool get care => careOn(profile);
  List<Fast> get streakFasts => fasts.where((f) => f.plan != 'ramadan').toList();
  Fast? get lastFast {
    Fast? b;
    for (final f in fasts) {
      if (b == null || (f.end ?? 0) > (b.end ?? 0)) b = f;
    }
    return b;
  }

  static double eatH(Fast f) => f.goalH >= 24 ? 12 : (24 - f.goalH).clamp(1, 24).toDouble();
  int curStreak(int now) => streak(streakFasts, [...flex.used, ...offKeys(off)], now);
  PlanState pst(String id) => planStatus(id, profile, fasts);
  bool planOk(String id) => pst(id).st == 'ok' || pst(id).st == 'soft';
  bool planEarned(String id) => pst(id).st == 'ok';
  int cMax() => customMax(profile, fasts);
  LongResult longSt(int k, int now) {
    checkUnlocks(now);
    return longStatus(k, profile, LongState(fasts: fasts, unwell: unwell, unlocked: unlocked), now);
  }

  TimeOff? offNow(int now) => offActive(off, now);
  bool cheatToday(int now) => flex.used.contains(dayKey(now));

  void checkUnlocks(int now) {
    for (final k in [24, 36]) {
      final r = longStatus(k, profile, LongState(fasts: fasts, unwell: unwell, unlocked: unlocked), now);
      if ((r.st == 'ok' || r.st == 'wait' || r.st == 'paused') && unlocked[k] == null) {
        unlocked[k] = now;
        save(quiet: true);
      }
    }
  }

  void flexTick(int now) {
    final f = flexRefill(flex, startedAt ?? now, now);
    flex = Flex(bank: f.bank, mon: f.mon, used: flex.used);
  }

  /// If the chosen plan isn't open (any more), fall back to the longest earned everyday plan (the web app's normalisePlan).
  void normalisePlan() {
    if (planId == 'ramadan') return;
    if (customH > cMax()) {
      customH = cMax();
      final c = cur;
      if (c != null && c.planId == 'custom' && c.goalH > customH) c.goalH = customH.toDouble();
    }
    if (planOk(planId)) return;
    planId = ['20', '18', '16', '13'].firstWhere(planEarned, orElse: () => '13');
  }

  // ---------- changes ----------
  void start(Plan p, int now) {
    cur = CurFast(start: now, goalH: p.fast.toDouble(), planId: p.id);
    save();
  }

  /// Ends the running fast. Under 10 minutes it is not kept and null comes back.
  Fast? end(int now) {
    final c = cur;
    if (c == null) return null;
    cur = null;
    if ((now - c.start) / H < 1 / 6) {
      save();
      return null;
    }
    final f = Fast(id: 'f$now', start: c.start, end: now, goalH: c.goalH, plan: c.planId);
    fasts = [...fasts, f];
    save();
    checkUnlocks(now);
    return f;
  }

  void choosePlan(String id, int now) {
    final p = planById(id, customH);
    planId = id;
    final c = cur;
    if (c != null) {
      c.planId = id;
      c.goalH = p.fast.toDouble();
      c.reached = (now - c.start) / H >= p.fast;
    }
    save();
  }

  void setCustom(int h, int now) {
    customH = h.clamp(customMin, cMax());
    choosePlan('custom', now);
  }

  /// "When did you start?" Returns an error message key, or null when saved.
  String? editStart(int s, int now) {
    final c = cur;
    if (c == null) return null;
    s = s > now ? now : s;
    if (now - s > 72 * H) return 'old';
    if (fasts.any((f) => f.ended && s < f.end! && now > f.start)) return 'clash';
    c.start = s;
    c.reached = (now - s) / H >= c.goalH;
    save();
    return null;
  }

  /// Edit a saved fast's start and end. Returns an error key, or null when saved.
  String? editFast(String id, int s, int e, int now) {
    if (e > now) e = now;
    if (e <= s) return 'order';
    if (e - s > 72 * H) return 'long';
    if (fasts.any((f) => f.id != id && f.ended && s < f.end! && e > f.start)) return 'clash';
    if (cur != null && e > cur!.start) return 'clash';
    fasts = [for (final f in fasts) f.id == id ? f.copyWith(start: s, end: e) : f];
    save();
    return null;
  }

  void setFeel(String id, String? feel) {
    fasts = [for (final f in fasts) f.id == id ? Fast(id: f.id, start: f.start, end: f.end, goalH: f.goalH, plan: f.plan, feel: feel) : f];
    save();
  }

  void useCheat(String k) {
    flex.used = [...flex.used, k];
    flex.bank = (flex.bank ?? 0) - 1;
    save();
  }

  void undoCheat(String k) {
    flex.used = flex.used.where((x) => x != k).toList();
    flex.bank = ((flex.bank ?? 0) + 1).clamp(0, 2);
    save();
  }

  void toggleElapsed() {
    showElapsed = !showElapsed;
    save();
  }

  void setHaptics(bool on) {
    haptics = on;
    Haptics.enabled = on;
    save();
  }

  void setLang(String? l) {
    lang = l;
    save();
  }

  void setFastedBefore(bool on) {
    profile = Profile(fastedBefore: on, safety: profile.safety);
    normalisePlan();
    save();
  }
}
