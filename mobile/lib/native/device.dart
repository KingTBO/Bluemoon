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

  /// A phone with little memory (0.241.1, Tengbo: "我们要预防那些用 low-end device ... 不要有 crashes"): an Android phone
  /// that calls itself low-RAM or gives an app less than 192 MB (as the Moon wallpaper already asks, MoonRenderer.small),
  /// or an iPhone with less than 2.5 GB. The close-up then opens its maps at half the points (8 MB each, not 32).
  static bool smallMem = false;

  /// An Android phone that calls itself low-RAM (Android Go): it gets the flat moon and sun until the person turns the
  /// 3D ones on in Me (the promise on the product page: "older phones get the flat version automatically").
  static bool lowRam = false;

  /// Asks the phone once at start how much room it has. Tests and the web build keep both false.
  static Future<void> loadMemory() async {
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('memory').timeout(const Duration(seconds: 2));
      lowRam = m?['lowRam'] == true;
      smallMem = lowRam || m?['small'] == true;
    } on MissingPluginException {
      // tests and the web build
    } on PlatformException {
      // keep the full maps
    } on TimeoutException {
      // never hold up the start
    }
  }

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

  /// 轻伴's moon clock (0.288.0): keep the screen on while the close-up stands there as a screensaver, and let it go
  /// again. The phone's own setting comes back the moment [on] is false; nothing is asked of the person.
  @visibleForTesting
  static bool awakeNow = false;
  static Future<void> awake(bool on) async {
    if (awakeNow == on) return;
    awakeNow = on;
    try {
      await _ch.invokeMethod<void>('awake', {'on': on});
    } on MissingPluginException {
      // tests and the web build
    } on PlatformException {
      // the screen dims as the phone is set to
    }
  }

  /// Whether the phone is saving its battery (Low Power Mode on an iPhone, Battery Saver on Android): 轻伴's
  /// light by day rests then (0.298.0); the stars twinkle on (0.328.1). False where it can't say. A test may say it itself.
  @visibleForTesting
  static bool? lowPowerIs;
  static Future<bool> lowPower() async {
    if (lowPowerIs != null) return lowPowerIs!;
    try {
      return await _ch.invokeMethod<bool>('lowPower') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Whether the phone is on a charger (or full on one). False where it can't say.
  static Future<bool> charging() async {
    try {
      return await _ch.invokeMethod<bool>('charging').timeout(const Duration(seconds: 2)) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } on TimeoutException {
      return false;
    }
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
