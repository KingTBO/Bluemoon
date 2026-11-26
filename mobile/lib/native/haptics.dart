import 'package:flutter/services.dart';

/// One fixed vocabulary, so the same thing always feels the same (the web app's FX in js/app.js):
/// select = a wheel detent, light = a touch or toggle, hour = the hour turns, medium = a fast starts or a hold completes,
/// success = the goal is reached, nope = a gentle "not now", warn = a sheet asks you to check a change.
/// On Android it keeps working when the phone is on silent, like the keyboard (docs/haptics.md); only [enabled] turns it off.
class Haptics {
  static const _ch = MethodChannel('app.fasting/haptics');
  static const fx = <String, List<int>>{
    'select': [3],
    'light': [6],
    'hour': [8],
    'medium': [14],
    'success': [30, 60, 30],
    'nope': [8, 70, 8],
    'warn': [22, 50, 22, 50, 34],
  };

  /// The Vibration switch (Me tab in the finished app). Nothing else may turn vibration off.
  static bool enabled = true;

  static Future<void> play(String kind) async {
    if (!enabled) return;
    try {
      await _ch.invokeMethod('play', {'kind': kind, 'pattern': fx[kind] ?? const <int>[]});
    } on MissingPluginException {
      // not on Android (tests, or iPhone before its own haptics land)
    } on PlatformException {
      // a phone without a vibrator
    }
  }
}
