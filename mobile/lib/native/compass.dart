import 'dart:async';

import 'package:flutter/services.dart';

/// One reading: [h] degrees clockwise from MAGNETIC north (mode "mag") or from wherever the phone pointed when the
/// gyroscope started (mode "gyro"); [acc] the phone's own accuracy word, 3 high .. 0 unreliable; [flat] when the phone
/// lies flat enough for the reading to mean anything.
typedef Heading = ({double h, int acc, bool flat});

/// The phone's compass and gyroscope for the Qibla (0.189.0): android Compass.kt, iPhone CompassBridge in
/// AppDelegate.swift. Nothing is stored and nothing leaves the phone. Tests swap in [fake].
class Compass {
  static const _ch = MethodChannel('app.fasting/compass');
  static const _ev = EventChannel('app.fasting/compass/events');

  /// Tests: what the phone has, and the readings it sends.
  static ({bool mag, bool gyro})? fakeHas;
  static Stream<Heading> Function(String mode)? fake;

  static Future<({bool mag, bool gyro})> has() async {
    if (fakeHas != null) return fakeHas!;
    try {
      final m = await _ch.invokeMapMethod<String, Object?>('has');
      return (mag: m?['mag'] == true, gyro: m?['gyro'] == true);
    } on MissingPluginException {
      return (mag: false, gyro: false); // the web build
    } on PlatformException {
      return (mag: false, gyro: false);
    }
  }

  /// "mag" or "gyro". The sensors run only while someone listens.
  static Stream<Heading> watch(String mode) {
    final f = fake;
    if (f != null) return f(mode);
    return _ev
        .receiveBroadcastStream({'mode': mode})
        .map((e) {
          final m = (e as Map).cast<String, Object?>();
          return (h: (m['h'] as num).toDouble(), acc: (m['acc'] as num?)?.toInt() ?? 3, flat: m['flat'] != false);
        })
        .handleError((_) {});
  }
}
