import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// The Firebase project of the Cheer notifications (docs/push.md): lightly-516017, the Google Cloud project the Play upload
/// already uses. These are not secrets; they only name the project and the app (Firebase's google-services.json and
/// GoogleService-Info.plist). Android also needs them as resources (android/app/src/main/res/values/firebase.xml) so a
/// notification can arrive while the app is closed. Empty = notifications stay off.
class FirebaseCfg {
  static const project = 'lightly-516017';
  static const sender = '514880360823';
  static const androidKey = '';
  static const androidApp = '';
  static const iosKey = '';
  static const iosApp = '';

  static bool get ok => kIsWeb
      ? false
      : Platform.isIOS ? iosKey.isNotEmpty && iosApp.isNotEmpty : androidKey.isNotEmpty && androidApp.isNotEmpty;

  static FirebaseOptions get options => Platform.isIOS
      ? const FirebaseOptions(apiKey: iosKey, appId: iosApp, messagingSenderId: sender, projectId: project, iosBundleId: 'app.bluemoon.fasting')
      : const FirebaseOptions(apiKey: androidKey, appId: androidApp, messagingSenderId: sender, projectId: project);
}
