// Ramadan mode is switched off for the launch (Tengbo, 2026-12-15: "we will drop Ramadan ... But we shall still include
// that on the onboarding so we can have a understanding about that"). Off: nobody is in Ramadan mode and Me shows no
// row, but a person's own choice is kept for when it comes back, and setup still keeps the answer.
import 'dart:convert';

import 'package:fasting_app/core/ramadan.dart' show ramadanOn;
import 'package:fasting_app/state/ram.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'account_test.dart' show open;
import 'me_test.dart' show k;

void main() {
  test('off by default', () => expect(ramadanOn, isFalse));

  testWidgets('a person who picked Ramadan: no Ramadan mode and no row in Me, but the choice is kept', (t) async {
    final (s, _) = await open(t, extra: {'ramOn': true, 'why': ['ramadan']});
    expect(s.ramOn, isFalse);
    expect(s.ramMode(DateTime(2027, 2, 20, 12).millisecondsSinceEpoch), isFalse, reason: 'not even inside Ramadan 2027');
    expect(k('sw-ramon'), findsNothing);
    expect(s.why, contains('ramadan'));
    expect(jsonDecode(jsonEncode(s.toJson()))['ramOn'], isTrue, reason: 'kept for when Ramadan mode comes back');
  });

  test('setup still keeps the Ramadan answer', () {
    // the answer is what tells us how many people want it
    final s = Store()..finishSetup(why: ['ramadan'], fastedBefore: true, safe: ['none'], plan: '16', customH: 16, start: '20:00');
    expect(s.why, ['ramadan']);
    expect(s.ramOn, isFalse);
    expect(s.toJson()['ramOn'], isTrue);
  });
}
