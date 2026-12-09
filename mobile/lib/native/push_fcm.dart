// Bluemoon's Cheer notifications through Firebase Cloud Messaging (docs/push.md). Not in 轻伴's build: tool/apply_brand.dart
// --edition cn swaps push_impl.dart for push_impl_cn.dart and takes Firebase out of pubspec.yaml (mainland China has no
// Google, and the filing's SDK list stays short).
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'firebase_cfg.dart';
import 'push_port.dart';

FirebaseOptions get _options => Platform.isIOS
    ? const FirebaseOptions(
        apiKey: FirebaseCfg.iosKey, appId: FirebaseCfg.iosApp, messagingSenderId: FirebaseCfg.sender, projectId: FirebaseCfg.project, iosBundleId: 'app.bluemoon.fasting')
    : const FirebaseOptions(apiKey: FirebaseCfg.androidKey, appId: FirebaseCfg.androidApp, messagingSenderId: FirebaseCfg.sender, projectId: FirebaseCfg.project);

class FirebasePort implements PushPort {
  FirebaseMessaging get _m => FirebaseMessaging.instance;

  static String _p(AuthorizationStatus a) => switch (a) {
    AuthorizationStatus.authorized || AuthorizationStatus.provisional => 'granted',
    AuthorizationStatus.denied => 'denied',
    _ => 'unknown',
  };

  @override
  Future<void> init() async {
    await Firebase.initializeApp(options: _options);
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
