import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/sun.dart';

/// What the app asks the phone itself: for now only its time zone's name (Europe/Oslo),
/// which Dart cannot read on its own (it only knows the offset, +01:00).
class Device {
  static const _ch = MethodChannel('app.fasting/device');

  /// iOS 26 or later: the tab bar sits on Apple's own Liquid Glass (Tengbo's choice, 2026-11-28). Android and older iPhones
  /// keep the app's own glass. Tests can turn it on to check the layout around it.
  static bool liquidGlass = false;

  /// Asks an iPhone for its iOS version once at start.
  static Future<void> loadGlass() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      final info = await _ch.invokeMapMethod<String, dynamic>('info');
      final major = int.tryParse('${info?['ios'] ?? ''}'.split('.').first) ?? 0;
      liquidGlass = major >= 26 && info?['glass'] == true;
    } on MissingPluginException {
      // tests
    } on PlatformException {
      // keep the app's own glass
    }
  }

  /// The phone's model and system for a feedback message ("iPhone17,1 · iOS 26.1", "Google Pixel 9 · Android 16"), or
  /// just the system where the phone can't say (tests, the web build). Never a name, a number or anything that is the person's.
  static Future<String> model() async {
    try {
      final m = await _ch.invokeMethod<String>('model').timeout(const Duration(seconds: 2));
      if (m != null && m.trim().isNotEmpty) return m.trim();
    } on MissingPluginException {
      // tests and the web build
    } on PlatformException {
      // fall through
    } on TimeoutException {
      // a stuck channel never holds up a message
    }
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'iOS',
      TargetPlatform.android => 'Android',
      _ => defaultTargetPlatform.name,
    };
  }

  /// Reads the zone into [deviceZoneName]; keeps the old value when the phone can't say (tests, the web build).
  static Future<void> loadZone() async {
    try {
      final z = await _ch.invokeMethod<String>('zone');
      if (z != null && z.isNotEmpty) deviceZoneName = z;
    } on MissingPluginException {
      // tests and the web build
    } on PlatformException {
      // keep the old value
    }
  }
}
