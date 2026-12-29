// Runs before every test file (flutter_test's hook).
import 'dart:async';

import 'package:fasting_app/native/lock.dart';
import 'package:fasting_app/ui/aurora.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // no Face ID on the test machine: a call to the phone would wait forever inside a widget test, so About you opens as on
  // a phone with no passcode (tests that check the lock swap in their own answer)
  unlock = (r) async => Unlock.none;
  // chance picks the nights with an aurora, and no test may hang on chance: only its own file turns it on
  QbAurora.sky = false;
  await testMain();
}
