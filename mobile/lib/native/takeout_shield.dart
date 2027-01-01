import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/edition.dart';
import '../core/now.dart';
import '../core/takeout_pass.dart';
import '../state/store.dart';

/// 轻伴's 断食时挡外卖 (Tengbo, 2026-12-20, after studying 怪兽轻断食's 外卖锁: "没有任何限制的app数量 免费 全断食期 限制外卖app
/// 如果想打开 则需要取消断食", then "把会员的那部分先去掉 后面再加"). She picks the takeout apps herself in Apple's own list,
/// as many as she likes; while a fast runs they are shielded, and they are let go when it ends. To open one she ends the
/// fast in 轻伴 (an early end stays kind, never red), or, since 0.280.0, uses some of her 15 minutes a week
/// (core/takeout_pass.dart; Tengbo, 2026-12-21, after testers called the first rule "too harsh"): she asks in 轻伴, the
/// apps open for 10 minutes or for all that is left, the fast keeps running and the shield comes back by itself.
/// Nothing paid, no calorie lock and no exercise to unlock. Off by default, never in Care mode, 轻伴 on iPhone (iOS 16+)
/// only.
///
/// Apple's Screen Time interface does the work (ios/Runner/TakeoutShield.swift, the page itself ios/TakeoutShield): the
/// app holds only Apple's opaque tokens for the pick, never the apps' names, and learns nothing about what she does in
/// them: the pass is counted by the clock from its opening. Nothing leaves the phone. The shield follows the fast from
/// the widgets' snapshot, so this class shows the state in Me, passes on the switch and the pick, and keeps the pass.
class TakeoutShield extends ChangeNotifier {
  TakeoutShield._();
  static final i = TakeoutShield._();
  static const _ch = MethodChannel('app.fasting/shield');

  /// This phone can have it: 轻伴 on an iPhone with iOS 16 or later.
  bool ready = false;

  /// Her switch in Me.
  bool on = false;

  /// Apple's Screen Time permission: approved, denied or notDetermined.
  String auth = 'notDetermined';

  /// How many apps, categories and sites she picked (Apple tells the app only the number).
  int count = 0;

  /// Waiting on Apple: its permission sheet can take several seconds to appear (Tengbo, 2026-12-20: "it will wait like
  /// 10 seconds to show up"), so the switch moves at once and the sheet says it is asking.
  bool busy = false;

  /// The switch as the sheet shows it: on at once while turning on is under way.
  bool get shown => busy || (on && auth == 'approved');

  /// Her 15 minutes a week (core/takeout_pass.dart), kept on this phone only.
  static const passKey = 'qingban:takeoutPass';
  TakeoutPass pass = const TakeoutPass();
  Store? _s;
  Timer? _end, _goal;

  /// She came from the shield's own notification (前往轻伴) and Today was not there yet to ask: Today asks once it is.
  bool wants = false;

  /// Called once when the app opens.
  void attach([Store? store]) {
    if (kIsWeb || !Platform.isIOS || !isChina) return;
    start(store);
    // back in 轻伴: the phone's state again, and a pass that ran out or a week that turned while it was away
    AppLifecycleListener(onResume: () => _ask('status').then((_) => settle()));
  }

  /// [attach] without the phone's checks (tests start here).
  @visibleForTesting
  void start(Store? store) {
    _s = store;
    try {
      pass = TakeoutPass.from(jsonDecode(store?.prefs?.getString(passKey) ?? '{}') as Map<String, dynamic>);
    } catch (_) {
      pass = const TakeoutPass();
    }
    // the fast ended (in the app, on the widget or the Lock Screen) while the apps were open: the minutes not used go back
    store?.addListener(settle);
    _ch.setMethodCallHandler((c) async {
      if (c.method == 'want') await _ask('status');
    });
    _ask('status').then((_) => settle(tell: true));
  }

  @visibleForTesting
  void stop() {
    _s?.removeListener(settle);
    _s = null;
    _end?.cancel();
    _end = null;
    _goal?.cancel();
    _goal = null;
    pass = const TakeoutPass();
    wants = false;
    _ch.setMethodCallHandler(null);
  }

  /// Minutes she can still open this week.
  int get left => passLeft(pass, Now.ms());

  /// The apps are open on a pass now.
  bool get open => passOpen(pass, Now.ms());

  /// Minutes the open pass still runs, rounded up.
  int get openMin => passOpenMin(pass, Now.ms());

  /// When the running fast reaches its goal (ms), or null with no fast.
  int? get _goalMs {
    final c = _s?.cur;
    return c == null ? null : c.start + (c.goalH * 3600000).round();
  }

  /// The running fast is at or past its goal: the shield has let go, although the fast runs on until she ends it
  /// (0.282.0; Tengbo, 2026-12-21: "只要是用户到了goal reached的时间了 那么app的限制就应该要解除掉 而不是彻底等用户自己结束").
  bool get reached {
    final g = _goalMs;
    return g != null && Now.ms() >= g;
  }

  /// The question can be asked: a fast runs towards its goal with the shield up, minutes are left and no pass is open.
  /// Never in Care mode (the feature is not there) and never for a Ramadan fast (the shield leaves those alone).
  bool get canAsk {
    final s = _s;
    return ready && on && auth == 'approved' && count > 0 && s != null && s.cur != null && !reached && !s.care && !const {'ramadan', 'sunna'}.contains(s.cur!.planId) && !open && left > 0;
  }

  /// Opens the apps for [minutes]: the fast keeps running, and the phone puts the shield back by itself.
  Future<bool> grant(int minutes) async {
    if (!canAsk) return false;
    final now = Now.ms(), next = passGrant(pass, now, minutes);
    if (next == pass) return false;
    await _keep(next);
    return true;
  }

  /// Puts the shield back now; the whole minutes not used stay for later this week.
  Future<void> shut() async {
    if (!open) return;
    await _keep(passEnd(pass, Now.ms()));
  }

  /// Brings the pass up to now: over, cut short by the fast's end, or a new week. [tell] hands the phone the state even
  /// when nothing changed (once at the start, so the shield page knows the minutes left).
  void settle({bool tell = false}) {
    final s = _s;
    if (s == null) return;
    final now = Now.ms(), last = s.lastFast?.end ?? 0;
    // no fast runs: it ended when the last kept fast did, or, when that one is older than the pass (a fast of under ten
    // minutes is not kept), as far as anyone knows now
    // a fast that reached its goal let the shield go at that minute: an open pass ends there too
    final goal = _goalMs;
    final ended = s.cur != null ? (goal != null && goal <= now ? goal : null) : last >= pass.from ? last : now;
    final next = passSettle(pass, now, fastEnd: ended);
    if (next != pass || tell) _keep(next);
    // while the app is open it lets the shield go itself at the goal's minute (every status follows the fast again)
    _goal?.cancel();
    _goal = null;
    if (ready && goal != null && goal > now) {
      _goal = Timer(Duration(milliseconds: goal - now + 500), () {
        _ask('status').then((_) {
          settle();
          notifyListeners();
        });
      });
    }
  }

  Future<void> _keep(TakeoutPass next) async {
    final changed = next != pass;
    pass = next;
    _s?.prefs?.setString(passKey, jsonEncode(next.toJson()));
    _end?.cancel();
    _end = null;
    final now = Now.ms();
    // while the app is open it closes the pass itself at the minute, without waiting for the phone's own timer
    if (next.until > now) _end = Timer(Duration(milliseconds: next.until - now + 500), settle);
    if (changed) notifyListeners();
    final warn = next.until - passWarnMs;
    await _ask('pass', {
      'until': next.until,
      'left': passLeft(next, now),
      'week': next.week.isEmpty ? mondayOfNow() : next.week,
      // one quiet notification two minutes before the end, only when the pass is long enough to have one
      'warnAt': next.until > now && warn > now + 30000 ? warn : 0,
      'warn': '还有 2 分钟，到点我再帮你挡上。',
    });
  }

  @visibleForTesting
  static String mondayOfNow() => passWeekKey(Now.ms());

  /// The switch: turning it on asks Apple's permission the first time, then opens the list if nothing is picked yet.
  Future<void> setOn(bool v) async {
    if (!ready || busy) return;
    if (!v) return _ask('setOn', false);
    _busy(true);
    try {
      if (auth != 'approved') {
        await _ask('auth');
        if (auth != 'approved') return;
      }
      if (count == 0) {
        await _ask('pick');
        if (count == 0) return;
      }
      await _ask('setOn', true);
    } finally {
      _busy(false);
    }
  }

  /// Asks the phone again (when the sheet opens), so Apple's side is awake before she taps.
  Future<void> refresh() => ready ? _ask('status') : Future.value();

  void _busy(bool v) {
    if (busy == v) return;
    busy = v;
    notifyListeners();
  }

  /// Apple's own list of apps, to change the pick.
  Future<void> pick() async {
    if (!ready || busy) return;
    _busy(true);
    try {
      if (auth != 'approved') {
        await _ask('auth');
        if (auth != 'approved') return;
      }
      await _ask('pick');
    } finally {
      _busy(false);
    }
  }

  /// Takes what the phone says (also used by tests).
  @visibleForTesting
  void take(Map<dynamic, dynamic>? m) {
    final ok = m?['ok'] == true;
    final a = ok ? '${m!['auth']}' : 'notDetermined';
    final o = ok && m!['on'] == true, n = ok ? (m!['count'] as num?)?.toInt() ?? 0 : 0;
    if (ok && m!['want'] == true) _want();
    if (ok == ready && a == auth && o == on && n == count) return;
    if (!ok) busy = false;
    ready = ok;
    auth = a;
    on = o;
    count = n;
    notifyListeners();
  }

  Future<void> _ask(String method, [Object? arg]) async {
    try {
      take(await _ch.invokeMethod<Map<dynamic, dynamic>>(method, arg));
    } on MissingPluginException {
      // a phone without it, and tests
    } on PlatformException {
      // nothing to keep
    }
  }

  /// 前往轻伴 on the shield, then its notification: Today, and over it the question when there is something to ask.
  void _want() {
    final s = _s;
    if (s == null) return;
    s.goTab?.call(0);
    // the status that carried the tap is still being taken in: ask once it is
    scheduleMicrotask(() {
      if (!canAsk) return;
      if (s.showPass != null) {
        s.showPass!.call();
      } else {
        wants = true;
      }
    });
  }

  /// What Me shows beside the row (轻伴 is 中文 only).
  String value() => !on ? '关闭' : auth != 'approved' ? '没有权限' : count == 0 ? '还没选' : '已选 $count 个';
}
