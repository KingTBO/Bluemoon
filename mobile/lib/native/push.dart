import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

import '../cloud/cloud.dart';
import '../core/edition.dart';
import '../state/store.dart';
import 'firebase_cfg.dart';
import 'push_impl.dart';
import 'push_port.dart';

export 'push_port.dart';

/// Cheer notifications, "Maya is cheering for you ✨" (0.149.0, docs/push.md). Firebase Cloud Messaging carries them on Android
/// and, through Apple's push service, on iPhone; in 轻伴 our China server sends them to Apple's push service itself. This phone's token and language go to Supabase (save_push_token) only
/// while signed in, with permission, and with Me's "Cheers from friends" on; signing out takes it back
/// (drop_push_token). A notification that arrives while the app is open shows nothing by itself (no popup on Today):
/// Friends reads the group again, so the cheer flies in when Friends is next on screen. Tapping one opens that group.
///
/// The ask for permission comes only from Friends, the first time the person is in a group, or from Me's switch.
/// Everything that is this phone's own (asked once, the switch, the token last saved) stays on the phone, out of the backup.
class Push {
  Push._();
  static final i = Push._();

  static const _k = 'bluemoon:push';
  static const _ch = MethodChannel('app.fasting/push');

  /// Tests swap this for a fake. Bluemoon: Firebase Cloud Messaging (push_fcm.dart). 轻伴: Apple's push service
  /// straight from our China server (push_apns.dart, 0.181.0), no Firebase in that build at all.
  static PushPort Function() port = makePushPort;
  static bool Function() enabled = () => FirebaseCfg.ok || (isChina && CloudCfg.ready && !kIsWeb && os() == 'ios');
  static String Function() os = () => Platform.isIOS ? 'ios' : 'android';

  Store? _s;
  PushPort? _p;
  bool get ready => _p != null;

  /// Me's switch, "Cheers from friends", for this phone.
  bool on = true;

  /// Me's switch "Wake me for suhoor" (0.200.0, Ramadan mode only), for this phone: off until the person turns it on.
  bool suhoor = false;

  /// The system's answer: 'granted', 'denied' or 'unknown' (never asked yet).
  String perm = 'unknown';
  bool asked = false; // Friends asked once (whatever the answer)
  String _saved = ''; // what Supabase last got: uid|token|lang|on
  String? _token;
  Timer? _again;

  /// Called once when the app opens. Does nothing until Firebase is set up for this app (lib/native/firebase_cfg.dart).
  Future<void> attach(Store s) async {
    _s = s;
    _load();
    if (!enabled()) return;
    try {
      final p = port();
      await p.init();
      _p = p;
    } catch (e) {
      debugPrint('push: $e');
      return;
    }
    perm = await _p!.permission();
    _p!.onToken.listen((t) {
      _token = t;
      sync();
    });
    _p!.onMessage.listen((data) {
      if (data['kind'] == 'cheer' || data['kind'] == 'suhoor' || data['kind'] == 'eid' || data['kind'] == 'together' || data['kind'] == 'pat') _s?.friends.refresh(); // the cheer flies in when Friends is next on screen
    });
    _p!.onOpen.listen(_open);
    final first = await _p!.initial();
    if (first != null) _open(first);
    s.cloud.addListener(sync); // signed in or out
    s.addListener(sync); // the language
    AppLifecycleListener(
      onResume: () async {
        perm = await _p!.permission(); // turned on or off in the phone's settings meanwhile
        sync();
        s.refresh();
      },
    );
    sync();
  }

  bool _zh(Store s) => s.lang == null ? WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'zh' : s.lang == 'zh';

  /// Friends shows a group for the first time on this phone: the system asks once. Never on Today.
  Future<void> askOnce() async {
    if (!ready || asked || perm != 'unknown') return;
    asked = true;
    _store();
    await ask();
  }

  /// Ask the system (once it said no, it never asks again; Me then says where to turn it on).
  Future<void> ask() async {
    if (!ready) return;
    perm = await _p!.ask();
    await sync();
    _s?.refresh();
  }

  /// Me's switch.
  Future<void> setOn(bool v) async {
    on = v;
    _store();
    if (v && perm != 'granted') await ask();
    await sync();
    _s?.refresh();
  }

  /// Me's "Wake me for suhoor".
  Future<void> setSuhoor(bool v) async {
    suhoor = v;
    _store();
    if (v && perm != 'granted') await ask();
    await sync();
    _s?.refresh();
  }

  /// Supabase gets this phone's token, or loses it. Only what changed is sent; a failure tries again in a minute.
  Future<void> sync() async {
    final s = _s, p = _p;
    if (s == null || p == null) return;
    _channel(s);
    final cl = s.cloud;
    if (!cl.signedIn || perm != 'granted') return;
    try {
      _token ??= await p.token();
    } catch (_) {
      return;
    }
    final t = _token;
    if (t == null || t.isEmpty) return;
    final lang = _zh(s) ? 'zh' : 'en', key = '${cl.auth!.uid}|$t|$lang|$on|$suhoor';
    if (key == _saved) return;
    try {
      try {
        await cl.rpc('save_push_token', {'p_token': t, 'p_platform': os(), 'p_lang': lang, 'p_cheers': on, 'p_suhoor': suhoor});
      } catch (_) {
        // the database without supabase/ramadan_push.sql yet: save the rest as before
        await cl.rpc('save_push_token', {'p_token': t, 'p_platform': os(), 'p_lang': lang, 'p_cheers': on});
      }
      _saved = key;
      _store();
    } catch (_) {
      _again?.cancel();
      _again = Timer(const Duration(minutes: 1), sync);
    }
  }

  /// Signing out (lib/cloud/cloud.dart): this phone stops getting that account's cheers. [drop] calls drop_push_token
  /// with the session that is about to end.
  Future<void> signingOut(Future<dynamic> Function(String token) drop) async {
    final t = _token;
    _saved = '';
    _store();
    if (t == null || !ready) return;
    try {
      await drop(t);
    } catch (_) {}
  }

  // Android's notification channel, named in the app's language (Settings, Notifications shows it)
  String _chLang = '';
  void _channel(Store s) {
    final lang = _zh(s) ? 'zh' : 'en';
    if (os() != 'android' || lang == _chLang) return;
    _chLang = lang;
    _ch.invokeMethod('channel', {'lang': lang}).catchError((_) => null);
  }

  /// A tapped notification: Friends, on that group.
  Future<void> _open(Map<String, dynamic> data) async {
    final s = _s, gid = data['gid'] as String?;
    if (s == null || !const {'cheer', 'suhoor', 'eid', 'together', 'pat'}.contains(data['kind'])) return;
    s.goTab?.call(2);
    final f = s.friends;
    if (gid == null) return;
    if (!f.groups.any((g) => g['group_id'] == gid)) await f.refresh();
    if (f.enter(gid)) {
      f.poke();
      f.loadBoard(true);
    }
  }

  void _load() {
    try {
      final j = jsonDecode(_s?.prefs?.getString(_k) ?? '{}') as Map;
      on = j['on'] != false;
      suhoor = j['suhoor'] == true;
      asked = j['asked'] == true;
      _saved = j['saved'] as String? ?? '';
    } catch (_) {}
  }

  void _store() => _s?.prefs?.setString(_k, jsonEncode({'on': on, 'suhoor': suhoor, 'asked': asked, 'saved': _saved}));

  /// Tests: forget everything.
  @visibleForTesting
  void reset() {
    _s = null;
    _p = null;
    on = true;
    suhoor = false;
    perm = 'unknown';
    asked = false;
    _saved = '';
    _token = null;
    _chLang = '';
    _again?.cancel();
  }
}
