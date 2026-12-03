// The eating window has no countdown (Tengbo, 2026-12-03: "a clock countdown during the eating window feels quite
// pressure"; picked "A · Clock time, moon drains"). Today's large number is when the next fast starts, a clock time
// that stands still, and how long that is sits small beside "Next fast", in hours and minutes, never seconds.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/fmt.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder k(String key) => find.byKey(ValueKey(key));

/// Today in the eating window: a 16 hour fast that ended [agoH] hours ago (so 8 hours to eat).
Future<Store> eating(WidgetTester t, {double agoH = 2.5, bool zh = false}) async {
  final now = DateTime.now().millisecondsSinceEpoch, end = now - (agoH * H).round();
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      if (zh) 'lang': 'zh',
      'fasts': [
        {'id': 'a', 'start': end - 16 * H, 'end': end, 'goalH': 16, 'plan': '16'},
      ],
    }),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(const Size(412, 915));
  await t.pumpWidget(App(store: s));
  await settle(t);
  return s;
}

/// The large number, as its digits are laid out one by one.
String digits(WidgetTester t) => t.widgetList<Text>(find.descendant(of: k('digits'), matching: find.byType(Text))).map((x) => x.data).join();

void main() {
  testWidgets('the large number is when the next fast starts, not a countdown', (t) async {
    final s = await eating(t);
    final next = s.lastFast!.end! + (Store.eatH(s.lastFast!) * H).round();
    expect(t.widget<Text>(k('readK')).data, 'Next fast');
    expect(find.textContaining('Eating window left'), findsNothing);
    expect(digits(t), clockMs(next));
    expect(digits(t).length, 5, reason: 'hours and minutes of the clock, no seconds');
    // how long that is: small, in hours and minutes
    expect(find.textContaining('in 5 h 30 m'), findsOneWidget);
    // it stands still while the seconds pass
    final before = digits(t);
    await settle(t, 3000);
    expect(digits(t), before);
  });

  testWidgets('the time to go rounds up, so it never says "in 0 m" while the window is open', (t) async {
    await eating(t, agoH: 7.995);
    expect(find.textContaining('in 1 m'), findsOneWidget);
  });

  testWidgets('中文', (t) async {
    await eating(t, zh: true);
    expect(t.widget<Text>(k('readK')).data, '下次断食');
    expect(find.textContaining('5 小时 30 分后'), findsOneWidget);
    expect(find.textContaining('进食窗口还剩'), findsNothing);
  });

  testWidgets('a running fast keeps its countdown, seconds and all', (t) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'lightly:v1': jsonEncode({
        'v': 1,
        'onboarded': true,
        'cur': {'start': now - 3 * H, 'goalH': 16, 'planId': '16'},
      }),
    });
    deviceZoneName = 'Europe/Oslo';
    final s = Store();
    await s.load();
    await t.binding.setSurfaceSize(const Size(412, 915));
    await t.pumpWidget(App(store: s));
    await settle(t);
    expect(digits(t).length, greaterThanOrEqualTo(7), reason: 'h:mm:ss');
    expect(t.widget<Text>(k('readK')).data, isNot('Next fast'));
  });
}
