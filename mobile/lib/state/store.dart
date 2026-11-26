import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/core.dart';
import '../native/haptics.dart';

/// Everything the app remembers, kept on the phone. Same idea as the web app's localStorage key lightly:v1:
/// a fast is just a start time, so it survives the app being closed or the phone restarting.
/// (A proper database and import from the web app come in a later step.)
class Store extends ChangeNotifier {
  static const _key = 'lightly:v1';
  SharedPreferences? _prefs;

  int? curStart; // the running fast, or null
  double curGoalH = 16;
  String planId = '16';
  int customH = 16;
  List<Fast> fasts = [];
  Profile profile = const Profile();
  bool haptics = true;
  String? lang; // 'en' or 'zh'; null follows the phone
  bool showLeft = true; // the big number shows time left (tap swaps to time elapsed)

  Plan get plan => planById(planId, customH);

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_key);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        final cur = j['cur'] as Map<String, dynamic>?;
        curStart = (cur?['start'] as num?)?.toInt();
        curGoalH = (cur?['goalH'] as num?)?.toDouble() ?? 16;
        planId = j['plan'] as String? ?? '16';
        customH = (j['customH'] as num?)?.toInt() ?? 16;
        fasts = [for (final f in (j['fasts'] as List? ?? const [])) Fast.fromJson(f as Map<String, dynamic>)];
        profile = Profile.fromJson((j['profile'] as Map<String, dynamic>?) ?? const {});
        final p = (j['prefs'] as Map<String, dynamic>?) ?? const {};
        haptics = p['haptics'] != false;
        lang = p['lang'] as String?;
        showLeft = p['showLeft'] != false;
      } catch (_) {
        // a damaged save: start fresh rather than crash
      }
    }
    Haptics.enabled = haptics;
    notifyListeners();
  }

  void _save() {
    _prefs?.setString(
      _key,
      jsonEncode({
        'cur': curStart == null ? null : {'start': curStart, 'goalH': curGoalH},
        'plan': planId,
        'customH': customH,
        'fasts': [for (final f in fasts) f.toJson()],
        'profile': {'fastedBefore': profile.fastedBefore, 'safety': profile.safety},
        'prefs': {'haptics': haptics, 'lang': lang, 'showLeft': showLeft},
      }),
    );
    notifyListeners();
  }

  void start(int now) {
    curStart = now;
    curGoalH = plan.fast.toDouble();
    _save();
  }

  /// Ends the running fast and keeps it. Returns it, so the screen can say how it went.
  Fast? end(int now) {
    if (curStart == null) return null;
    final f = Fast(id: 'f$now', start: curStart!, end: now, goalH: curGoalH, plan: planId);
    fasts = [...fasts, f];
    curStart = null;
    _save();
    return f;
  }

  void choosePlan(String id) {
    planId = id;
    if (curStart != null) curGoalH = plan.fast.toDouble();
    _save();
  }

  void setHaptics(bool on) {
    haptics = on;
    Haptics.enabled = on;
    _save();
  }

  void setLang(String? l) {
    lang = l;
    _save();
  }

  void setFastedBefore(bool on) {
    profile = Profile(fastedBefore: on, safety: profile.safety);
    _save();
  }

  void toggleShowLeft() {
    showLeft = !showLeft;
    _save();
  }
}
