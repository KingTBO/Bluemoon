/// The app's clock (0.236.3): the one place that says what time it is for fasts, days, seasons and the sky.
///
/// Everything that asks "what day is it" or "how far is the fast" reads [Now], so a test can pin it to one moment
/// (`test/support/clock.dart`) and give the same answer on any day at any hour: the first of a month, a minute after
/// midnight, 元宵 night. Before this, 31 test files read the real clock, and every test that failed on CI in two weeks
/// failed for that reason alone.
///
/// Measuring how long something takes in real time (a fade, a cooldown, a sign-in token's life, the second hand's
/// next tick) keeps `DateTime.now()`: those are about the phone's real seconds, not about the fast.
abstract final class Now {
  static int _real() => DateTime.now().millisecondsSinceEpoch;

  /// Where the time comes from; tests set it, everything else leaves it alone.
  static int Function() source = _real;

  /// Now, in milliseconds since the epoch.
  static int ms() => source();

  /// Now, as the phone's local time.
  static DateTime dt() => DateTime.fromMillisecondsSinceEpoch(source());

  /// Back to the real clock.
  static void reset() => source = _real;
}
