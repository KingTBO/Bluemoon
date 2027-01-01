import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// One rough location fix for the sunrise and sunset (the web app's geo()). Rounded to 0.01 degree (about a kilometre),
/// like the web app, and kept only on the phone.
/// [why] when it fails: 'denied' (not allowed), 'none' (no fix, or location is off on the phone).
class Fix {
  final double? lat, lon;
  final String why;
  const Fix(this.lat, this.lon) : why = '';
  const Fix.fail(this.why)
      : lat = null,
        lon = null;
  bool get ok => lat != null;
}

class Locate {
  static double _r(double v) => (v * 100).round() / 100;

  static LocationSettings _settings(bool precise, Duration limit) {
    final acc = precise ? LocationAccuracy.high : LocationAccuracy.low;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      // the phone's own location service, not Google's, so it works on phones without Google Play services (mainland China)
      return AndroidSettings(accuracy: acc, forceLocationManager: true, timeLimit: limit);
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) return AppleSettings(accuracy: precise ? LocationAccuracy.best : LocationAccuracy.reduced, timeLimit: limit);
    return LocationSettings(accuracy: acc, timeLimit: limit);
  }

  /// Asks once (the system prompt the first time), then the quick network fix; if there is none, once more with GPS, which takes longer.
  static Future<Fix> once() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return const Fix.fail('denied');
      if (!await Geolocator.isLocationServiceEnabled()) return const Fix.fail('none');
      final last = await Geolocator.getLastKnownPosition(forceAndroidLocationManager: true);
      if (last != null && last.timestamp.isAfter(DateTime.now().subtract(const Duration(hours: 1)))) {
        return Fix(_r(last.latitude), _r(last.longitude));
      }
      Position p;
      try {
        p = await Geolocator.getCurrentPosition(locationSettings: _settings(false, const Duration(seconds: 8)));
      } catch (_) {
        p = await Geolocator.getCurrentPosition(locationSettings: _settings(true, const Duration(seconds: 25)));
      }
      return Fix(_r(p.latitude), _r(p.longitude));
    } catch (_) {
      return const Fix.fail('none');
    }
  }
}
