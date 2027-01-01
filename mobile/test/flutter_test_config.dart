// Runs before every test file (flutter_test's hook).
import 'dart:async';

import 'package:fasting_app/native/lock.dart';
import 'package:fasting_app/ui/aurora.dart';
import 'package:fasting_app/ui/term_art.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // no Face ID on the test machine: a call to the phone would wait forever inside a widget test, so About you opens as on
  // a phone with no passcode (tests that check the lock swap in their own answer)
  unlock = (r) async => Unlock.none;
  // chance picks the nights with an aurora, and no test may hang on chance: only its own file turns it on
  QbAurora.sky = false;
  // 轻伴's Friends paints its 节气 picture from files that a widget test's pretend clock would never finish opening: the
  // painting is laid out and checked without them (its own file checks that every picture is there)
  TermPics.read = false;
  await testMain();
}
