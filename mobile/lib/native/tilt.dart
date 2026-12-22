// How the phone leans, for the few points of depth round 轻伴's fasting moon (0.290.0; Tengbo, 2026-12-22: "手机倾斜有
// 一点视觉差 还挺感兴趣的"). The iPhone sends gravity as it lies in the screen, x and y from -1 to 1, about thirty times a
// second (ios/Runner/AppDelegate.swift, TiltBridge: Core Motion's device motion, which asks no permission), and
// nothing in Low Power Mode. It is read only while Today shows a running fast, is never kept and never leaves the
// phone. There is no Android side: 轻伴 is an iPhone app, and nobody listens there.
import 'package:flutter/services.dart';

class Tilt {
  static const _ev = EventChannel('app.fasting/tilt');

  /// Gravity in the screen while the phone moves; null when the phone asks for rest.
  static Stream<Offset?> watch() => _ev.receiveBroadcastStream().map((e) {
        final l = e is List ? e : const [];
        return l.length < 2 ? null : Offset((l[0] as num).toDouble(), (l[1] as num).toDouble());
      });
}
