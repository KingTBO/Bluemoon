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
import '../screens/body_sheet.dart' show nowTx;
import '../state/store.dart';
import 'live.dart';
import '../core/now.dart';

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
///
/// Start and End on 轻伴's medium widget (since 0.233.0, Tengbo 2026-12-12: "开始直接开始，结束要点两下") come back on
/// the same channel as "command" ({op: start|end, at: ms}), and taps kept while the app was not running come with
/// "pending" when it opens. [apply] does what Today's Start and hold-to-end do, at the time of the tap.
class HomeWidgets {
  static const _ch = MethodChannel('app.fasting/widgets');

  /// The iPhone's system version ("Version 18.2 (Build …)" gives 18), 0 where it cannot be told. The words that say how
  /// a widget is put on the Home Screen need it: iOS 18 moved "添加小组件" behind 编辑, before it was a "+".
  static int Function() iosMajor = () {
    if (kIsWeb || !Platform.isIOS) return 0;
    return int.tryParse(RegExp(r'(\d+)\.').firstMatch(Platform.operatingSystemVersion)?.group(1) ?? '') ?? 0;
  };
  static Store? _s;
  static String _sent = '';

  /// Called once when the app opens.
  static void attach(Store s) {
    if (kIsWeb || !(Platform.isIOS || Platform.isAndroid)) return;
    _s = s;
    s.addListener(sync);
    _ch.setMethodCallHandler((call) async {
      if (call.method != 'command') return null;
      final a = call.arguments;
      if (a is! Map) return false;
      final ok = apply(s, '${a['op']}', (a['at'] as num?)?.toInt() ?? Now.ms());
      // the phone already drew the tap on the widget: hand it the real state either way (a tap that did nothing goes back)
      _sent = '';
      sync();
      return ok;
    });
    AppLifecycleListener(onResume: () {
      _sent = '';
      _pending(s);
      sync();
    });
    _pending(s);
    sync();
  }

  /// Taps on the widget the app has not taken yet, oldest first.
  static Future<void> _pending(Store s) async {
    try {
      final q = await _ch.invokeListMethod<Object?>('pending');
      for (final t in q ?? const []) {
        if (t is Map) apply(s, '${t['op']}', (t['at'] as num?)?.toInt() ?? 0);
      }
    } on MissingPluginException {
      // Android, and tests
    } on PlatformException {
      // nothing kept
    }
    _sent = '';
    sync();
  }

  /// Start ("start") or End ("end") tapped on the widget at [at]. Start does what the Lock Screen's Start does, from
  /// the tap's time; a tap that something needs Today for first (a long fast's check, a plan not open yet, Ramadan
  /// mode, a break) does nothing, and the widget never offers Start then. End ends the running fast at the tap, as
  /// holding the button would (under 10 minutes it is not kept). A tap that arrives after the app already moved on (a
  /// fast started or ended since) does nothing. Returns whether it changed anything.
  static bool apply(Store s, String op, int at) {
    if (at <= 0) return false;
    if (op == 'start') {
      final le = s.lastFast;
      if (le != null && le.end != null && at < le.end!) return false;
      if (at > Now.ms() + 60000) return false;
      return LiveFast.startFromLink(s, at, quiet: true);
    }
    if (op == 'end') {
      final c = s.cur;
      if (c == null || at <= c.start) return false;
      s.end(at);
      return true;
    }
    return false;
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
      // Care mode: 轻伴's seal keeps saying 节气 / 轻伴 instead of the body's state (0.267.0, Tengbo: "关怀模式 就是保留 节气和轻伴")
      if (s.care) 'care': 1,
      // the stages of "Your body now" this fast passes (0.247.0, Tengbo picked the widgets from pictures, 2026-12-13):
      // when each begins, its sign and its name in the app's language, so the medium widget's third line can say
      // "Fat burning speeds up" from 12 hours, on the minute (a widget timeline redraws on time). Only stages inside
      // the plan; none in Care mode or for a Ramadan or sunset fast, as in the app.
      if (c != null && LiveFast.bodyOutside(s, c.planId)) 'stages': stages(c.start, c.goalH, _zh(s)),
      // the eating window: the moon rests as full as the last fast made it, and the next fast is a clock time, never a
      // countdown (Tengbo, 2026-12-03)
      if (rest) 'rest': discFill(hours(le), le.goalH),
      if (rest) 'restUntil': le.end! + (Store.eatH(le) * H).round(),
      if (rest) 'lastMin': (hours(le) * 60).round(),
      // the last fast's start, end and goal: only for the tester's switch in Bluemoon on the same iPhone (follow.dart)
      if (isChina && le != null && le.ended) 'last': [le.start, le.end!, (le.goalH * H).round()],
      if (s.nextPlanned() != null) 'next': s.nextPlanned(),
      'plan': planLabel(p),
      'planH': p.fast,
      // a plan Start can't begin on its own (a long fast's check, a plan not open yet): the widget's Start opens Today
      if (p.longGoal || !s.planOk(s.planId)) 'startApp': 1,
      // time off, a cheat day or Ramadan's days: no Start, nobody is getting ready for a fast
      if (s.offNow(now) != null || s.cheatToday(now) || s.ramMode(now)) 'quiet': 1,
      'sky': LiveFast.skyTurns(s.place, now),
      if (isChina) 'terms': terms(now),
      'spring': ?spring(s, now),
    };
  }

  /// The stages after the first that begin before the goal: when (ms), the sign ('waves' at 4 hours, 'sugar' at 8,
  /// 'flame' from 12) and a short name for the widget's caption (0.248.0): the name "Your body now" gives it, except
  /// the flame's, which keeps the two short words for small places, "Fat burning" / 燃脂中 ("Fat burning speeds up"
  /// was too long there, Tengbo 2026-12-13). Nothing beyond the plan. 's' is the two characters 轻伴's red seal
  /// says for the stage (0.267.0, [seal]).
  static List<Map<String, Object>> stages(int start, double goalH, bool zh) => [
    for (var i = 1; i < body.length; i++)
      if (body[i].from < goalH)
        {
          'at': start + body[i].from * H,
          'k': body[i].id == 'settle' ? 'waves' : (body[i].id == 'sugar' ? 'sugar' : 'flame'),
          'n': body[i].id == 'settle' || body[i].id == 'sugar' ? nowTx[body[i].id]!.n[zh ? 1 : 0] : (zh ? '燃脂中' : 'Fat burning'),
          's': seal[body[i].id]!,
        },
  ];

  /// What 轻伴's red seal says while a fast runs (0.267.0; Tengbo, 2026-12-15: the seal, which said 节气 all year and
  /// 轻伴 in the season, "可以用这个来表达你身体的状态", first three characters, then "把中给去掉吧 ... 太多了"): two
  /// characters for each stage of "Your body now", in its order, so the seal and the sheet never disagree. The widget
  /// adds 达成 past the goal, 进食 in the eating window and 休息 on time off, and keeps 节气 / 轻伴 before a fast,
  /// in Care mode and when the app sends no stages. Only on the widgets (Tengbo picked "只放小组件"): Today's and the
  /// Friends sky's seals stay as they are. Each character must be in the cut Song font (tool/cn_fonts.sh).
  static const seal = {'digest': '消化', 'settle': '平稳', 'sugar': '用糖', 'switch': '燃脂', 'fat': '生酮', 'long': '生酮'};

  /// Hands the widgets the state when it changes, and once a day for the sunrises, sunsets and terms.
  static Future<void> sync() async {
    final s = _s;
    if (s == null) return;
    final now = Now.ms();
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
