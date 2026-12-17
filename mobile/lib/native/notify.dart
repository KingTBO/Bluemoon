import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/core.dart';
import '../state/ram.dart';
import '../state/store.dart';
import 'push.dart';
import 'sounds.dart';
import '../ui/fmt.dart' show clockMs;
import '../core/now.dart';

/// The notifications the phone makes by itself (0.154.0, plan: https://claude.ai/artifact/Xui4Zap624745izRNPgV2M,
/// Tengbo's answers 2026-12-04): Goal reached, the long-fast check-in and Time to start; since 0.163.0 also Breaks: a
/// take-care note when someone marks themselves unwell and the morning note after a break (none in Care mode). They are scheduled on this phone
/// from the running fast and the usual start time, so they work signed out and offline, and nothing is sent anywhere.
/// Cheers come from the server instead (push.dart).
///
/// Rules (the plan's ground rules): quiet hours 22:00 to 07:00 (Goal reached then arrives on time but silently, the
/// check-in waits until 07:00; Time to start is the person's own time, so it rings); nothing pops up while the app is
/// open; the system is asked once, when the first fast starts (never at launch). On Android, Goal reached must be on the
/// minute (Tengbo), so the app asks once for "Alarms & reminders"; refused, it may come a few minutes late.
///
/// The words: built in below, in English and 中文, and replaced by Tengbo's own from the Supabase table
/// notification_copy (supabase/notification_copy.sql) when the app could read it. Everything here is this phone's own
/// (the switches, asked once, the copy last read) and stays out of the backup.
class Notify extends ChangeNotifier {
  Notify._();
  static final i = Notify._();

  static const _k = 'bluemoon:notify', _kCopy = 'bluemoon:notify-copy';

  /// Tests swap these.
  static NotifyPort Function() port = () => LocalPort();
  static bool Function() enabled = () => !kIsWeb;
  static String Function() os = () => Platform.isIOS ? 'ios' : 'android';
  static int Function() clock = () => Now.ms();

  /// The switches in Me, Notifications, and how each starts (Tengbo kept the proposed defaults, 2026-12-04).
  /// 'breaks' (0.163.0, issue #366): the take-care note when someone marks themselves unwell, and the morning note after a break.
  static const defaults = {'goal': true, 'check': true, 'start': false, 'breaks': true};
  Map<String, bool> on = {...defaults};
  bool asked = false, exactAsked = false;
  Map<String, Map<String, String>> copy = {}; // 'goal:en' -> {title, body}

  /// The take-care note (0.163.0): [careFor] is the unwell break waiting for the person to leave the app, [careQueued] the one
  /// whose note is already on the phone's clock, [careDone] every break that has had its turn (so it is once per break), and
  /// [primed] that the breaks already running when this came in were counted as done (nobody gets a late note for them).
  String? careFor, careQueued;
  int careAt = 0; // when the queued note is due
  Set<String> careDone = {};
  bool primed = false;

  Store? _s;
  NotifyPort? _p;
  bool get ready => _p != null;
  String _plan = '';
  Timer? _soon;

  bool isOn(String k) => on[k] ?? defaults[k] ?? false;

  /// Called once when the app opens.
  Future<void> attach(Store s) async {
    _s = s;
    _load();
    if (!primed) {
      // a break already running when this came in does not get a late take-care note
      final o = s.offNow(clock());
      if (o != null) careDone.add(o.id);
      primed = true;
      _store();
    }
    if (!enabled()) return;
    try {
      final p = port();
      await p.init(onTap: () => s.goTab?.call(0));
      _p = p;
    } catch (e) {
      debugPrint('notify: $e');
      return;
    }
    s.addListener(_changed);
    AppLifecycleListener(
      onResume: () {
        _fetch();
        plan();
      },
      onHide: () => unawaited(leftApp()),
    );
    unawaited(_fetch());
    plan();
  }

  int? _curWas;
  void _changed() {
    final s = _s;
    if (s == null) return;
    final c = s.cur?.start;
    if (c != null && _curWas == null && !asked) unawaited(_askOnce());
    _curWas = c;
    // someone marked themselves unwell: the take-care note goes when they leave the app (leftApp), once per break
    final o = s.offNow(clock());
    final waiting = o != null && o.kind == 'unwell' && !careDone.contains(o.id) ? o.id : null;
    if (waiting != careFor) {
      careFor = waiting; // an unwell break that ended before they left the app gets no note
      _store();
    }
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 300), plan); // many small saves in a row: plan once
  }

  /// The first fast starts: the system asks about notifications once, and on Android about exact alarms.
  Future<void> _askOnce() async {
    final p = _p;
    if (p == null || asked) return;
    asked = true;
    _store();
    if (Push.i.ready) {
      await Push.i.ask(); // the same permission on both systems; Push also learns the answer
    } else {
      await p.ask();
    }
    if (os() == 'android' && isOn('goal') && !exactAsked && !await p.canExact()) {
      exactAsked = true;
      _store();
      await p.askExact();
    }
    plan();
  }

  /// A Ramadan reminder was switched on (0.188.0): ask the phone once, if it hasn't said yes yet.
  Future<void> askNow() async {
    if (Push.i.perm == 'granted') return plan();
    if (Push.i.ready) {
      await Push.i.ask();
    } else {
      await _p?.ask();
    }
    plan();
  }

  /// Me's switch.
  Future<void> setOn(String k, bool v) async {
    on = {...on, k: v};
    _store();
    notifyListeners();
    if (v && Push.i.perm != 'granted') {
      if (Push.i.ready) {
        await Push.i.ask();
      } else {
        await _p?.ask();
      }
    }
    if (v && k == 'goal' && os() == 'android' && _p != null && !await _p!.canExact()) await _p!.askExact();
    plan();
  }

  bool _zh(Store s) => s.lang == null ? WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'zh' : s.lang == 'zh';

  /// What should be waiting on the phone now, soonest first. Pure, so tests can read it.
  static List<Planned> want(Store s, Notify n, int now, bool zh) {
    final out = <Planned>[];
    final c = s.cur;
    String hrs(double h) => h == h.roundToDouble() ? '${h.round()}' : h.toStringAsFixed(1);
    if (c != null) {
      final goal = c.start + (c.goalH * H).round();
      // a Ramadan day ends at iftar (sunset keeps it, nothing runs past it), so its note says so and there is no check-in;
      // it always rings, at any hour, like the person's own start time
      final ram = c.planId == 'ramadan';
      if (n.isOn('goal') && goal > now) {
        out.add(Planned(idGoal, goal, n.words(ram ? 'iftar' : 'goal', zh, {'hours': hrs(c.goalH)}), quiet: !ram && quietAt(goal)));
      }
      // no check-in in Care mode for now (Tengbo, 2026-12-05: "I will not do notification at the care mode yet")
      if (n.isOn('check') && !s.care && !ram) {
        // 4 hours past the goal (Tengbo, 2026-12-04), or at 24 hours for someone who hasn't unlocked longer fasts
        var h = c.goalH + 4;
        if (h > 24 && c.goalH < 24 && s.unlocked[24] == null) h = 24;
        var at = c.start + (h * H).round();
        if (quietAt(at)) at = morning(at); // not urgent: waits for 07:00
        if (at > now) {
          final hh = hrs((at - c.start) / H);
          out.add(Planned(idCheck, at, n.words('check', zh, {'hours': hh})));
        }
      }
      // a custom fast over 36 hours (0.252.0, Tengbo picked "乙"): a quiet "Feeling OK?" every 12 hours from 36 hours,
      // before the goal; at night too, silently (the person may want to stop then)
      if (n.isOn('check') && !s.care && !ram && c.goalH > 36) {
        var k = 0;
        for (var h = 36; h < c.goalH && k < 3; h += 12, k++) {
          final at = c.start + h * H;
          if (at > now) out.add(Planned(idLong + k, at, n.words('long_check', zh, {'hours': '$h'}), quiet: true));
        }
      }
    }
    final us = s.usualStart;
    if (n.isOn('start') && us != null && !s.ramMode(now)) {
      final p = s.plan, parts = us.split(':');
      final hh = int.tryParse(parts[0]) ?? 20, mm = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
      final planTxt = p.eat > 0 ? ratio(p.fast, p.eat) : (zh ? '${p.fast} 小时断食' : '${p.fast}-hour fast');
      final d0 = DateTime.fromMillisecondsSinceEpoch(now);
      var k = 0;
      for (var d = 0; d < 8 && k < 7; d++) {
        final at = DateTime(d0.year, d0.month, d0.day + d, hh, mm).millisecondsSinceEpoch;
        if (at <= now) continue;
        // not while a fast is running (or planned to run) through that time
        if (c != null && at < c.start + ((c.goalH + 4) * H).round()) continue;
        // nothing during a cheat day (Tengbo, 2026-12-17: "once users turn on the cheat day, we shall not give them
        // notifications. Only notifications after the cheat day is cancelled"): not while Start is closed, nor for a
        // fast that would end on a cheat day; taking the cheat day back plans them again
        if (s.cheatNow(at) || s.flex.used.contains(dayKey(at + (p.fast * H).round()))) continue;
        out.add(Planned(idStart + k, at, n.words('start', zh, {'plan': planTxt, 'time': us})));
        k++;
      }
    }
    // fasting together, same time (0.260.0): one note when the group you joined starts, only if you are not fasting yet;
    // always on (joining is the ask for it), with the start's own sound, and nothing after it
    final tg = s.friends.togetherAt(now);
    if (tg != null && c == null && !s.ramMode(now) && s.offNow(tg) == null && !s.cheatNow(tg)) {
      out.add(Planned(idTogether, tg, n.words('together', zh, {'group': '${s.friends.joined?['group'] ?? ''}'})));
    }
    // the morning after a break ends (0.163.0): not in Care mode; a break ended early is no longer running, so it has no note
    final o = s.offNow(now);
    if (o != null && n.isOn('breaks') && !s.care) {
      final end = keyToDate(addDays(dayKey(o.start), o.days)); // local midnight after the break's last day
      final at = DateTime(end.year, end.month, end.day, breakNoteHour).millisecondsSinceEpoch;
      // not while a fast is running through that time
      if (at > now && !(c != null && at < c.start + ((c.goalH + 4) * H).round())) {
        out.add(Planned(idBreak, at, n.words(o.kind == 'unwell' ? 'break_over_unwell' : 'break_over_travel', zh, const {})));
      }
    }
    // Ramadan (0.188.0): the reminder half an hour before dawn and the prayers the person picked, for the next three days
    // in season. Chosen by the person, so they ring at any hour; quiet words, no call to prayer.
    if (s.suhoorRem || s.prayRem.isNotEmpty) {
      for (var d = 0; d < 3; d++) {
        final at = now + d * D, k = dayKey(at);
        if (!s.ramMode(at)) continue;
        final p = s.prayDayAt(at);
        final sh = p.fajr - 30 * 60000;
        if (s.suhoorRem && sh > now && !s.ramOff.contains(k)) out.add(Planned(idSuhoor + d, sh, n.words('suhoor', zh, {'time': clockMs(p.fajr)})));
        final times = {'fajr': p.fajr, 'dhuhr': p.dhuhr, 'asr': p.asr, 'maghrib': p.maghrib, 'isha': p.isha};
        for (var i = 0; i < pray5.length; i++) {
          final pk = pray5[i], ms = times[pk]!;
          if (!s.prayRem.contains(pk) || ms <= now) continue;
          out.add(Planned(idPray + d * 5 + i, ms, n.words('prayer', zh, {'prayer': zh ? prayNames[pk]!.$2 : prayNames[pk]!.$1, 'time': clockMs(ms)})));
        }
      }
    }
    out.sort((a, b) => a.at.compareTo(b.at));
    return out;
  }

  static const idGoal = 101, idCheck = 102, idLong = 104, idStart = 110, idBreak = 120, idCare = 130; // Time to start uses 110..116
  static const idTogether = 118; // fasting together: the group's start time
  static const idSuhoor = 140, idPray = 150; // Ramadan: suhoor 140..142, prayers 150..164 (three days of five)
  static final ours = [idGoal, idCheck, 104, 105, 106, 110, 111, 112, 113, 114, 115, 116, idTogether, idBreak, 140, 141, 142, for (var i = 150; i < 165; i++) i];

  /// The morning note after a break goes out at 08:00 (a proposal, 0.163.0: Tengbo may change it).
  static const breakNoteHour = 8;

  /// The person leaves the app. If they marked themselves unwell this visit, the take-care note goes now (a few seconds on), or
  /// at 07:00 when that is in quiet hours. Once per break; not in Care mode; not if Breaks is off or the break already ended.
  Future<void> leftApp() async {
    final s = _s, p = _p, id = careFor;
    if (s == null || p == null || id == null) return;
    careFor = null;
    careDone.add(id);
    final now = clock(), o = s.offNow(now);
    if (o == null || o.id != id || o.kind != 'unwell' || s.care || !isOn('breaks')) {
      _store();
      return;
    }
    var at = now + 3000;
    if (quietAt(at)) at = morning(at);
    careQueued = id;
    careAt = at;
    _store();
    final zh = _zh(s);
    try {
      await p.schedule(Planned(idCare, at, words('unwell_note', zh, const {}), quiet: quietAt(at)), zh: zh, exact: false);
    } catch (e) {
      debugPrint('notify: $e');
    }
  }

  /// A queued take-care note whose break has ended is taken back (they felt better before 07:00).
  Future<void> _dropCare(Store s, NotifyPort p) async {
    if (careQueued == null) return;
    if (s.offNow(clock())?.id == careQueued) return;
    final waiting = careAt > clock(); // one already shown stays in the notification list
    careQueued = null;
    _store();
    if (waiting) await p.cancel(const [idCare]);
  }

  /// 22:00 to 07:00 on this phone's clock.
  static bool quietAt(int ms) {
    final h = DateTime.fromMillisecondsSinceEpoch(ms).hour;
    return h >= 22 || h < 7;
  }

  static int morning(int ms) {
    final t = DateTime.fromMillisecondsSinceEpoch(ms);
    final day = t.hour >= 22 ? t.day + 1 : t.day;
    return DateTime(t.year, t.month, day, 7).millisecondsSinceEpoch;
  }

  /// Schedules what [want] says, replacing what was there; only what changed is sent to the phone.
  Future<void> plan() async {
    final s = _s, p = _p;
    if (s == null || p == null) return;
    final zh = _zh(s);
    try {
      await _dropCare(s, p);
    } catch (e) {
      debugPrint('notify: $e');
    }
    final w = want(s, this, clock(), zh);
    final key = jsonEncode([for (final x in w) [x.id, x.at, x.title, x.body, x.quiet, x.sound]]);
    if (key == _plan) return;
    _plan = key;
    try {
      await p.cancel(ours);
      for (final x in w) {
        await p.schedule(x, zh: zh, exact: x.id == idGoal || (x.id >= idSuhoor && x.id < idSuhoor + 3));
      }
    } catch (e) {
      debugPrint('notify: $e');
      _plan = '';
    }
  }

  // ---------- the words ----------
  /// Built-in words; Tengbo's own from notification_copy win when the app has read them. {braces} are filled in.
  static const builtIn = <String, Map<String, List<String>>>{
    'goal': {
      'en': ['Congratulations! You just managed to fast {hours} hours 🎉', 'Time to enjoy your meal!'],
      'zh': ['恭喜！你刚刚完成了 {hours} 小时断食 🎉', '好好享受这一餐吧！'],
    },
    // Ramadan (0.186.0): the day's fast reaches iftar. Plain words, no emoji; the Muslim reader checks them in January.
    'iftar': {
      'en': ['Iftar time', 'The sun has set. Time to break your fast.'],
      'zh': ['开斋时间到了', '太阳已经落下，可以开斋了。'],
    },
    // Ramadan (0.188.0): half an hour before dawn, and a prayer the person asked to be reminded of. No call to prayer.
    'suhoor': {
      'en': ['Suhoor ends at {time}', 'Half an hour left to eat and drink.'],
      'zh': ['封斋结束于 {time}', '还有半小时可以吃喝。'],
    },
    'prayer': {
      'en': ['{prayer} · {time}', 'Time for {prayer}.'],
      'zh': ['{prayer} · {time}', '{prayer}时间到了。'],
    },
    'check': {
      'en': ['Hey, still fasting? 👋', "It's been 4 hours past your goal. Time to listen to your body."],
      'zh': ['嘿，还在断食吗？👋', '已经超过目标四个小时了，别硬撑哦'],
    },
    // a custom fast over 36 hours (0.252.0): at 36, 48 and 60 hours, quiet
    'long_check': {
      'en': ['{hours} hours in. Feeling OK?', 'If you feel dizzy or unwell, end your fast and eat something light.'],
      'zh': ['已断食 {hours} 小时，感觉还好吗？', '如果头晕或不舒服，就结束断食，吃点清淡的。'],
    },
    'check_care': {
      'en': ['Time to eat something?', "You've been fasting for {hours} hours."],
      'zh': ['该吃点东西了吗？', '你已经断食 {hours} 小时了。'],
    },
    'start': {
      'en': ['Ready for your {plan}? 🌙', 'Finish your last bite and tap to start.'],
      'zh': ['准备好开始 {plan} 了吗？🌙', '吃完最后一口，点一下开始吧。'],
    },
    // fasting together, same time (0.260.0): when the group you joined starts
    'together': {
      'en': ['Starting together now ✨', '{group} starts now. Tap to start your fast.'],
      'zh': ['一起开始吧 ✨', '「{group}」现在开始。点一下开始你的断食。'],
    },
    // 0.163.0 (issue #366)
    'unwell_note': {
      'en': ['Take care of yourself 🍵', 'Nothing to do but rest. Your streak is safe.'],
      'zh': ['照顾好自己 🍵', '什么都不用做，好好休息。连续记录不会断。'],
    },
    'break_over_unwell': {
      'en': ['Hoping you feel better 🌿', "Your rest has ended. Start a fast only when you feel ready. There's no rush."],
      'zh': ['希望你好多了 🌿', '休养已经结束。等你觉得准备好了再开始断食，不用着急。'],
    },
    'break_over_travel': {
      'en': ['Your break is over ✨', 'Pick up where you left off whenever you like. No rush.'],
      'zh': ['休息结束了 ✨', '想接着断食的时候再开始就好，不用着急。'],
    },
  };

  ({String title, String body}) words(String key, bool zh, Map<String, String> fill) {
    final lang = zh ? 'zh' : 'en';
    final own = copy['$key:$lang'];
    final b = builtIn[key]![lang]!;
    var t = (own?['title'] ?? '').trim(), body = own?['body'];
    if (t.isEmpty) {
      t = b[0];
      body = b[1];
    }
    String f(String x) => x.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => fill[m[1]] ?? m[0]!);
    return (title: f(t), body: f(body ?? ''));
  }

  /// Reads Tengbo's words from Supabase (anyone may read them; only the dashboard writes). Kept on the phone for next time.
  Future<void> _fetch() async {
    final s = _s;
    if (s == null) return;
    try {
      final rows = await s.cloud.call('/rest/v1/notification_copy?select=key,lang,title,body&active=eq.true');
      if (rows is! List) return;
      final m = <String, Map<String, String>>{};
      for (final r in rows) {
        if (r is Map && r['key'] is String && r['lang'] is String) {
          m['${r['key']}:${r['lang']}'] = {'title': '${r['title'] ?? ''}', 'body': '${r['body'] ?? ''}'};
        }
      }
      copy = m;
      s.prefs?.setString(_kCopy, jsonEncode(m));
      plan();
    } catch (_) {
      // offline, or the table isn't there yet: the built-in words stay
    }
  }

  void _load() {
    try {
      final j = jsonDecode(_s?.prefs?.getString(_k) ?? '{}') as Map;
      on = {...defaults, for (final e in ((j['on'] as Map?) ?? const {}).entries) '${e.key}': e.value == true};
      asked = j['asked'] == true;
      exactAsked = j['exact'] == true;
      careFor = j['careFor'] as String?;
      careQueued = j['careQ'] as String?;
      careAt = (j['careAt'] as num?)?.toInt() ?? 0;
      careDone = {for (final x in (j['careDone'] as List? ?? const [])) '$x'};
      primed = j['primed'] == true;
      final c = jsonDecode(_s?.prefs?.getString(_kCopy) ?? '{}') as Map;
      copy = {for (final e in c.entries) '${e.key}': {for (final f in (e.value as Map).entries) '${f.key}': '${f.value}'}};
    } catch (_) {}
  }

  void _store() => _s?.prefs?.setString(
      _k,
      jsonEncode({
        'on': on,
        'asked': asked,
        'exact': exactAsked,
        'careFor': careFor,
        'careQ': careQueued,
        'careAt': careAt,
        'careDone': careDone.toList(),
        'primed': primed,
      }));

  @visibleForTesting
  void reset() {
    _s = null;
    _p = null;
    on = {...defaults};
    asked = false;
    exactAsked = false;
    careFor = null;
    careQueued = null;
    careAt = 0;
    careDone = {};
    primed = false;
    copy = {};
    _plan = '';
    _curWas = null;
    _soon?.cancel();
  }
}

/// One notification waiting on the phone.
class Planned {
  final int id, at;
  final String title, body;
  final bool quiet; // arrives without sound (quiet hours)
  Planned(this.id, this.at, ({String title, String body}) w, {this.quiet = false})
      : title = w.title,
        body = w.body;

  /// Its sound from the set "Light" (0.165.0, lib/native/sounds.dart): Goal reached has the goal's motif, Time to start
  /// an invitation, the check-in and the notes about a break the calm check-in. None in quiet hours.
  String? get sound => quiet
      ? null
      : id == Notify.idGoal
      ? Sounds.notify['goal']
      : (id >= Notify.idStart && id <= Notify.idStart + 6) || id == Notify.idTogether
      ? Sounds.notify['time_to_start']
      : Sounds.notify['checkin'];
}

/// What Notify needs from the phone; LocalPort is the real one, tests use a fake.
abstract class NotifyPort {
  Future<void> init({required VoidCallback onTap});
  Future<String> ask();
  Future<bool> canExact();
  Future<void> askExact();
  Future<void> cancel(List<int> ids);
  Future<void> schedule(Planned n, {required bool zh, required bool exact});
}

class LocalPort implements NotifyPort {
  final _n = FlutterLocalNotificationsPlugin();
  AndroidFlutterLocalNotificationsPlugin? get _a => _n.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<void> init({required VoidCallback onTap}) async {
    await _n.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_live_moon'),
        // asked later, when the first fast starts (Notify._askOnce), never here at launch
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ),
      onDidReceiveNotificationResponse: (_) => onTap(),
    );
    // the channel before 0.165.0 rang with the phone's default sound, and those of 0.165.0 with the first set ("Light");
    // their notifications are planned again on the channels of 0.171.0
    for (final old in ['fast', 'fast_goal', 'fast_start', 'fast_notes']) {
      try {
        await _a?.deleteNotificationChannel(channelId: old);
      } catch (_) {}
    }
    final first = await _n.getNotificationAppLaunchDetails();
    if (first?.didNotificationLaunchApp == true) onTap();
  }

  @override
  Future<String> ask() async {
    bool? ok;
    if (Platform.isIOS) {
      ok = await _n.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, sound: true);
    } else {
      ok = await _a?.requestNotificationsPermission();
    }
    return ok == true ? 'granted' : 'denied';
  }

  @override
  Future<bool> canExact() async => Platform.isIOS || (await _a?.canScheduleExactNotifications() ?? false);

  @override
  Future<void> askExact() async => _a?.requestExactAlarmsPermission();

  @override
  Future<void> cancel(List<int> ids) async {
    for (final id in ids) {
      await _n.cancel(id: id);
    }
  }

  @override
  Future<void> schedule(Planned n, {required bool zh, required bool exact}) async {
    // Android fixes a channel's sound when the channel is made, so each sound has its own channel, and a changed sound
    // a new channel (0.171.0: Tengbo's picks for the goal and the reminders replaced the first set's)
    final snd = n.sound;
    final (chId, chName) = switch (snd) {
      null => ('fast_quiet', zh ? '你的断食（夜间静音）' : 'Your fast (quiet at night)'),
      'bm_goal2.wav' => ('fast_goal2', zh ? '目标达成' : 'Goal reached'),
      'bm_start2.wav' => ('fast_start2', zh ? '该开始了' : 'Time to start'),
      _ => ('fast_notes2', zh ? '问候和提醒' : 'Check-ins and notes'),
    };
    final details = NotificationDetails(
      android: snd == null
          ? AndroidNotificationDetails(chId, chName,
              importance: Importance.low, priority: Priority.low, playSound: false, enableVibration: false, icon: 'ic_live_moon')
          : AndroidNotificationDetails(chId, chName,
              importance: Importance.defaultImportance, sound: RawResourceAndroidNotificationSound(snd.replaceAll('.wav', '')), icon: 'ic_live_moon'),
      // while the app is open nothing pops up (presentBanner false); it still goes to Notification Centre
      iOS: DarwinNotificationDetails(
        presentAlert: false,
        presentBanner: false,
        presentList: true,
        presentSound: false,
        sound: snd, // Library/Sounds/<file>, put there by Sounds.init
        interruptionLevel: n.quiet ? InterruptionLevel.passive : InterruptionLevel.active,
        threadIdentifier: 'fast',
      ),
    );
    final when = tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, n.at);
    var mode = AndroidScheduleMode.inexactAllowWhileIdle;
    if (exact && !Platform.isIOS && await canExact()) mode = AndroidScheduleMode.exactAllowWhileIdle;
    await _n.zonedSchedule(id: n.id, title: n.title, body: n.body, scheduledDate: when, notificationDetails: details, androidScheduleMode: mode, payload: 'today');
  }
}
