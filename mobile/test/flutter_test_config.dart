// Runs before every test file (flutter_test's hook).
import 'dart:async';

import 'package:fasting_app/native/lock.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // no Face ID on the test machine: a call to the phone would wait forever inside a widget test, so About you opens as on
  // a phone with no passcode (tests that check the lock swap in their own answer)
  unlock = (r) async => Unlock.none;
  await testMain();
}
