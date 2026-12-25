// Pins the app's clock (lib/core/now.dart) for one test, so the test gives the same answer on any day at any hour.
// Every test that failed on CI between 29 November and 12 December 2026 failed because it read the real clock: on the
// first of a month, after midnight, on the day of a 节气, after noon. Pin instead, and test those moments on purpose.
import 'package:fasting_app/core/now.dart';
import 'package:flutter_test/flutter_test.dart';

/// Makes [at] (the phone's local time; tests run in Europe/Oslo) the app's "now" until the test ends.
///
/// With [t] (a widget test) the pinned time moves on with the test's own pumps, so `await t.pump(Duration(seconds: 6))`
/// is six seconds later for the app too, with no real waiting. Without it the time stands still.
void pinNow(DateTime at, [WidgetTester? t]) {
  final base = at.millisecondsSinceEpoch;
  if (t == null) {
    Now.source = () => base;
  } else {
    final f0 = t.binding.clock.now().millisecondsSinceEpoch;
    Now.source = () => base + t.binding.clock.now().millisecondsSinceEpoch - f0;
  }
  addTearDown(Now.reset);
}
