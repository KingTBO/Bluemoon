import 'package:flutter/services.dart';

import '../core/sun.dart';

/// What the app asks the phone itself: for now only its time zone's name (Europe/Oslo),
/// which Dart cannot read on its own (it only knows the offset, +01:00).
class Device {
  static const _ch = MethodChannel('app.fasting/device');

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
