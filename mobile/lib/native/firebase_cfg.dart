import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../core/edition.dart';

/// The Firebase project of the Cheer notifications (docs/push.md): bluemoon-fasting (Tengbo made it on 4 Dec 2026). These are not secrets; they only name the project and the app (Firebase's google-services.json and
/// GoogleService-Info.plist of 4 Dec 2026). Android also needs them as resources (android/app/src/main/res/values/firebase.xml) so a
/// notification can arrive while the app is closed. Empty = notifications stay off. Always off in the China edition
/// (lib/core/edition.dart): Firebase Cloud Messaging goes through Google, which mainland China blocks.
class FirebaseCfg {
  static const project = 'bluemoon-fasting';
  static const sender = '192911569284';
  static const androidKey = 'AIzaSyA8lF-HkYr7T8P8ojh0z3YD5oD2HrckwRc';
  static const androidApp = '1:192911569284:android:a017c32c89be41e71dedd1';
  static const iosKey = 'AIzaSyBmSAB-n8i0F-43lhZjC_wVPaw8sKfcSq4';
  static const iosApp = '1:192911569284:ios:6acd1d31928cf2581dedd1';

  static bool get ok => kIsWeb || isChina
      ? false
      : Platform.isIOS ? iosKey.isNotEmpty && iosApp.isNotEmpty : androidKey.isNotEmpty && androidApp.isNotEmpty;

  static FirebaseOptions get options => Platform.isIOS
      ? const FirebaseOptions(apiKey: iosKey, appId: iosApp, messagingSenderId: sender, projectId: project, iosBundleId: 'app.bluemoon.fasting')
      : const FirebaseOptions(apiKey: androidKey, appId: androidApp, messagingSenderId: sender, projectId: project);
}
