import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/core.dart';
import '../core/edition.dart';
import '../core/season.dart';
import '../core/solar_terms.dart';
import '../state/ram.dart';
import '../state/season.dart';
import '../state/store.dart';
import 'live.dart';

/// The Home Screen and Lock Screen widgets (轻伴 first, Tengbo 2026-12-11: picked "甲 夜空" with "乙"'s 节气 and its
/// seal, changing every 15 days; designs on the Figma page "10 轻伴 小组件"). The drawing is the widget extension's
/// (ios/LightlyLive/HomeWidgets.swift), which runs without the app: the app only hands it what Today knows, and the
/// extension works out the rest from the clock (the time left counts by itself, the moon fills by the minute, the
/// sky turns at sunrise and sunset, the 节气 and the season change on their days).
///
/// What it gets: a running fast's start and goal, how full the last fast left the moon and until when (the eating
/// window: the moon rests, as on Today) and when the next fast is planned, the plan as Today writes it ("16+8"),
/// whether there has been a fast yet, the next sunrises and sunsets, and in 轻伴 the 节气 and the season's days.
/// Nothing about weight, streak numbers, friends, places or the account. It stays on the phone (the keychain item the
/// app and the extension share, never backed up).
///
/// Both platforms call the same channel; a phone whose side is not built yet (Android, until the Bluemoon thread adds
/// it) just doesn't answer.
class HomeWidgets {
  static const _ch = MethodChannel('app.fasting/widgets');
  static Store? _s;
  static String _sent = '';

  /// Called once when the app opens.
  static void attach(Store s) {
    if (kIsWeb || !(Platform.isIOS || Platform.isAndroid)) return;
    _s = s;
    s.addListener(sync);
    AppLifecycleListener(onResume: () {
      _sent = '';
      sync();
    });
    sync();
  }

  static bool _zh(Store s) =>
      isChina || (s.lang == null ? WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'zh' : s.lang == 'zh');

  /// Local midnight of a calendar date (the phone's own days, as Friends and Days count them).
  static int _midnight(DateTime d) => DateTime(d.year, d.month, d.day).millisecondsSinceEpoch;

  /// The 节气 in force today and the next two, each from the start of its first day: [ms, name]. The widget takes the
  /// last one that has begun, so the name changes on its day while the app sleeps.
  static List<List<Object>> terms(int now) {
    final out = <List<Object>>[];
    var d = termOfDay(dayKey(now));
    for (var i = 0; i < 3; i++) {
      out.add([_midnight(d.from), d.term.zh]);
      final n = d.to.add(const Duration(days: 1));
      d = termOfDay('${n.year}-${'${n.month}'.padLeft(2, '0')}-${'${n.day}'.padLeft(2, '0')}');
    }
    return out;
  }

  /// 轻伴's 节后轻断季 for the widgets: its days (from the first day's start to the end of the last), the days that had
  /// a fast (1 = the first day), 元宵 night (noon to noon), and whether the 21 days may show (not in Care mode, as on
  /// Today). Null outside the China edition, with 节日外观 off, or when no season is near.
  static Map<String, dynamic>? spring(Store s, int now) {
    if (!isChina || !s.festive) return null;
    final se = s.springSeason(now) ?? _nextSeason(now);
    if (se == null) return null;
    final first = keyToMs(se.first), fd = fastDays(s.fasts);
    final lantern = s.springPreview != null ? addDays(se.first, 6) : lanternDays.firstWhere((k) => !keyLT(k, se.first) && !keyLT(se.last, k), orElse: () => '');
    final lt = lantern.isEmpty ? null : keyToMs(lantern) + 12 * H;
    return {
      'from': _midnight(DateTime.fromMillisecondsSinceEpoch(first)),
      'to': _midnight(DateTime.fromMillisecondsSinceEpoch(keyToMs(addDays(se.last, 1)))),
      'days': se.days,
      'lit': [for (var i = 1; i <= se.days; i++) if (fd.containsKey(addDays(se.first, i - 1))) i],
      if (lt != null) 'lantern': [lt, lt + D],
      if (s.care) 'care': 1,
    };
  }

  /// The next season within a month, so the widget changes on its first morning even if the app was not opened.
  static SpringSeason? _nextSeason(int now) {
    final k = dayKey(now), soon = dayKey(now + 31 * D);
    for (final se in springSeasons) {
      if (keyLT(k, se.first) && !keyLT(soon, se.first)) return se;
    }
    return null;
  }

  /// What the widgets draw from, for this state at [now].
  static Map<String, dynamic> payload(Store s, int now) {
    final c = s.cur, le = s.lastFast, p = s.plan;
    final rest = c == null && le != null && le.ended;
    return {
      'v': 1,
      'ed': isChina ? 'cn' : 'global',
      'lang': _zh(s) ? 'zh' : 'en',
      if (s.fasts.isEmpty) 'first': 1,
      if (c != null) 'start': c.start,
      if (c != null) 'goal': c.start + (c.goalH * H).round(),
      if (c != null && (c.planId == 'ramadan' || c.planId == 'sunna')) 'ram': 1,
      // the eating window: the moon rests as full as the last fast made it, and the next fast is a clock time, never a
      // countdown (Tengbo, 2026-12-03)
      if (rest) 'rest': discFill(hours(le), le.goalH),
      if (rest) 'restUntil': le.end! + (Store.eatH(le) * H).round(),
      if (rest) 'lastMin': (hours(le) * 60).round(),
      if (s.nextPlanned() != null) 'next': s.nextPlanned(),
      'plan': planLabel(p),
      'planH': p.fast,
      // time off, a cheat day or Ramadan's days: no Start, nobody is getting ready for a fast
      if (s.offNow(now) != null || s.cheatToday(now) || s.ramMode(now)) 'quiet': 1,
      'sky': LiveFast.skyTurns(s.place, now),
      if (isChina) 'terms': terms(now),
      'spring': ?spring(s, now),
    };
  }

  /// Hands the widgets the state when it changes, and once a day for the sunrises, sunsets and terms.
  static Future<void> sync() async {
    final s = _s;
    if (s == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final p = payload(s, now);
    final key = jsonEncode({...p, 'sky': null, 'day': dayKey(now)});
    if (key == _sent) return;
    _sent = key;
    try {
      await _ch.invokeMethod('state', jsonEncode(p));
    } on MissingPluginException {
      // a phone whose side is not built yet, and tests
    } on PlatformException {
      // nothing to keep
    }
  }
}
