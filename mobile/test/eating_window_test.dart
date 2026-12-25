// The eating window has no countdown (Tengbo, 2026-12-03: "a clock countdown during the eating window feels quite
// pressure"; picked "B · Clock time, moon rests"). Today's large number is when the next fast starts, a clock time
// that stands still, and how long that is sits small beside "Next fast", in hours and minutes, never seconds. The moon
// or sun rests too: it stays as full as the last fast made it and does not drain as the window passes.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/fmt.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder k(String key) => find.byKey(ValueKey(key));

/// Today in the eating window: a fast of [fastH] hours with a goal of 16 that ended [agoH] hours ago (so 8 hours to eat).
Future<Store> eating(WidgetTester t, {double agoH = 2.5, bool zh = false, double fastH = 16}) async {
  final now = DateTime.now().millisecondsSinceEpoch, end = now - (agoH * H).round();
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      if (zh) 'lang': 'zh',
      'fasts': [
        {'id': 'a', 'start': end - (fastH * H).round(), 'end': end, 'goalH': 16, 'plan': '16'},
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
    // since 0.311.0 the card's small line says both: what the time is, and how long until then
    expect(t.widget<Text>(k('readK')).data, 'Next fast · in 5 h 30 m');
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
    expect(t.widget<Text>(k('readK')).data, '下次断食 · 5 小时 30 分后');
    expect(find.textContaining('5 小时 30 分后'), findsOneWidget);
    expect(find.textContaining('进食窗口还剩'), findsNothing);
  });

  testWidgets('the moon rests: it stays full after a finished fast, early and late in the window', (t) async {
    await eating(t);
    var orb = t.widget<Orb>(k('orb'));
    expect(orb.p, 1.0);
    expect(orb.wane, isFalse, reason: 'no light is taken away on Today');
    expect(orb.full, isFalse, reason: 'the glow of the goal belongs to the fast');
    expect(find.bySemanticsLabel('Last fast: 100%'), findsOneWidget);
    await eating(t, agoH: 7.2);
    orb = t.widget<Orb>(k('orb'));
    expect(orb.p, 1.0);
    expect(orb.wane, isFalse);
  });

  testWidgets('after a fast that ended early the moon keeps the part it reached', (t) async {
    await eating(t, fastH: 10, agoH: 1);
    expect(t.widget<Orb>(k('orb')).p, closeTo(10 / 16, .001));
    expect(find.bySemanticsLabel('Last fast: 63%'), findsOneWidget);
    await eating(t, fastH: 10, agoH: 6.5);
    expect(t.widget<Orb>(k('orb')).p, closeTo(10 / 16, .001));
  });

  // until 0.311.0 a running fast kept its large countdown with seconds on Today. The page is 轻伴's now (Tengbo,
  // 2026-12-24): the moon says how far, the card says the time once, in hours and minutes; the seconds are in the
  // pull-down close-up
  testWidgets('a running fast says its time once, in hours and minutes; nothing counts seconds on Today', (t) async {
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
    expect(k('digits'), findsNothing, reason: 'no large countdown');
    final mid = t.widgetList<Text>(find.descendant(of: k('qbMid'), matching: find.byType(Text))).map((x) => x.data).toList();
    expect(mid, ['Left', '13 h']);
    expect(find.textContaining(RegExp(r'\d:\d\d:\d\d')), findsNothing, reason: 'no seconds anywhere on Today');
    expect(k('readK'), findsNothing);
  });
}
