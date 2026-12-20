import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/edition.dart';

/// 轻伴's 断食时挡外卖 (Tengbo, 2026-12-20, after studying 怪兽轻断食's 外卖锁: "没有任何限制的app数量 免费 全断食期 限制外卖app
/// 如果想打开 则需要取消断食", then "把会员的那部分先去掉 后面再加"). She picks the takeout apps herself in Apple's own list,
/// as many as she likes; while a fast runs they are shielded, and they are let go when it ends. The shield has one
/// button, 好: to open the app she ends the fast in 轻伴 (an early end stays kind, never red). Nothing paid, no 15-minute
/// pass, no calorie lock and no exercise to unlock. Off by default, never in Care mode, 轻伴 on iPhone (iOS 16+) only.
///
/// Apple's Screen Time interface does the work (ios/Runner/TakeoutShield.swift, the page itself ios/TakeoutShield): the
/// app holds only Apple's opaque tokens for the pick, never the apps' names, and learns nothing about how long anything
/// was used. Nothing leaves the phone. The shield follows the fast from the widgets' snapshot, so this class only shows
/// the state in Me and passes on the switch and the pick.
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

  /// Called once when the app opens.
  void attach() {
    if (kIsWeb || !Platform.isIOS || !isChina) return;
    _ask('status');
    AppLifecycleListener(onResume: () => _ask('status'));
  }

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

  /// What Me shows beside the row (轻伴 is 中文 only).
  String value() => !on ? '关闭' : auth != 'approved' ? '没有权限' : count == 0 ? '还没选' : '已选 $count 个';
}
