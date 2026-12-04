import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../state/store.dart';
import 'firebase_cfg.dart';

/// Cheer notifications, "Maya is cheering for you ✨" (0.148.0, docs/push.md). Firebase Cloud Messaging carries them on Android
/// and, through Apple's push service, on iPhone. This phone's token and language go to Supabase (save_push_token) only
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

  /// Tests swap this for a fake.
  static PushPort Function() port = () => FirebasePort();
  static bool Function() enabled = () => FirebaseCfg.ok;
  static String Function() os = () => Platform.isIOS ? 'ios' : 'android';

  Store? _s;
  PushPort? _p;
  bool get ready => _p != null;

  /// Me's switch, "Cheers from friends", for this phone.
  bool on = true;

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
      if (data['kind'] == 'cheer') _s?.friends.refresh(); // the cheer flies in when Friends is next on screen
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
    final lang = _zh(s) ? 'zh' : 'en', key = '${cl.auth!.uid}|$t|$lang|$on';
    if (key == _saved) return;
    try {
      await cl.rpc('save_push_token', {'p_token': t, 'p_platform': os(), 'p_lang': lang, 'p_cheers': on});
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
    if (s == null || data['kind'] != 'cheer') return;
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
      asked = j['asked'] == true;
      _saved = j['saved'] as String? ?? '';
    } catch (_) {}
  }

  void _store() => _s?.prefs?.setString(_k, jsonEncode({'on': on, 'asked': asked, 'saved': _saved}));

  /// Tests: forget everything.
  @visibleForTesting
  void reset() {
    _s = null;
    _p = null;
    on = true;
    perm = 'unknown';
    asked = false;
    _saved = '';
    _token = null;
    _chLang = '';
    _again?.cancel();
  }
}

/// What Push needs from the phone; FirebasePort is the real one, tests use a fake.
abstract class PushPort {
  Future<void> init();
  Future<String> permission();
  Future<String> ask();
  Future<String?> token();
  Stream<String> get onToken;
  Stream<Map<String, dynamic>> get onMessage;
  Stream<Map<String, dynamic>> get onOpen;
  Future<Map<String, dynamic>?> initial();
}

class FirebasePort implements PushPort {
  FirebaseMessaging get _m => FirebaseMessaging.instance;

  static String _p(AuthorizationStatus a) => switch (a) {
    AuthorizationStatus.authorized || AuthorizationStatus.provisional => 'granted',
    AuthorizationStatus.denied => 'denied',
    _ => 'unknown',
  };

  @override
  Future<void> init() async {
    await Firebase.initializeApp(options: FirebaseCfg.options);
    await _m.setAutoInitEnabled(true);
  }

  @override
  Future<String> permission() async => _p((await _m.getNotificationSettings()).authorizationStatus);

  @override
  Future<String> ask() async => _p((await _m.requestPermission(alert: true, badge: false, sound: true)).authorizationStatus);

  @override
  Future<String?> token() async {
    // iPhone: Firebase's token needs Apple's first, which can take a moment after the permission
    if (Platform.isIOS) {
      for (var n = 0; n < 10 && await _m.getAPNSToken() == null; n++) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    }
    // the registration token the server sends to (FCM HTTP v1 message.token). firebase_messaging 17 also offers
    // Installation IDs (register / onRegistered); the token stays until the server side moves to those
    // ignore: deprecated_member_use
    return _m.getToken();
  }

  @override
  // ignore: deprecated_member_use
  Stream<String> get onToken => _m.onTokenRefresh;

  @override
  Stream<Map<String, dynamic>> get onMessage => FirebaseMessaging.onMessage.map((m) => m.data);

  @override
  Stream<Map<String, dynamic>> get onOpen => FirebaseMessaging.onMessageOpenedApp.map((m) => m.data);

  @override
  Future<Map<String, dynamic>?> initial() async => (await _m.getInitialMessage())?.data;
}
