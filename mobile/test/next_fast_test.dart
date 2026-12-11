// "I forgot to start" (Tengbo, 2026-12-11: testers "forgot to go back to the app and to start fasting"; picked
// "A · Planned time first"). When the app opens after the planned start of the next fast (the end of the last eating
// window) and nothing was started, Today keeps the planned time as its large number and the yellow button counts the
// fast from it, with a quiet "Start now instead" under it. Inline on Today, never a popup; only until the fast it would
// have been reaches its goal; never a start later than now.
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

/// Today [lateH] hours after the planned start of the next fast: a 16 hour fast that ended (8 + [lateH]) hours ago.
Future<Store> late(WidgetTester t, {double lateH = 1 + 40 / 60, bool zh = false, double w = 412, Map<String, dynamic> more = const {}}) async {
  final now = DateTime.now().millisecondsSinceEpoch, end = now - ((8 + lateH) * H).round();
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      'planId': '16',
      if (zh) 'lang': 'zh',
      'fasts': [
        {'id': 'a', 'start': end - 16 * H, 'end': end, 'goalH': 16, 'plan': '16'},
      ],
      ...more,
    }),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(Size(w, w < 400 ? 780 : 915));
  await t.pumpWidget(App(store: s));
  await settle(t);
  return s;
}

/// The large number, as its digits are laid out one by one.
String digits(WidgetTester t) => t.widgetList<Text>(find.descendant(of: k('digits'), matching: find.byType(Text))).map((x) => x.data).join();

String actLabel(WidgetTester t) => t.widgetList<Text>(find.descendant(of: k('act'), matching: find.byType(Text))).map((x) => x.data).join();

void main() {
  testWidgets('opened late: the planned time stays the large number, the yellow button counts from it', (t) async {
    final s = await late(t);
    final planned = s.nextPlanned()!;
    expect(s.missedStart(DateTime.now().millisecondsSinceEpoch), planned);
    expect(t.widget<Text>(k('readK')).data, 'Planned start');
    expect(digits(t), clockMs(planned));
    expect(find.text('Count from ${clockMs(planned)} and you finish at ${clockMs(planned + 16 * H)}.'), findsOneWidget);
    expect(actLabel(t), 'Start from ${clockMs(planned)}');
    expect(k('startNow'), findsOneWidget);
    expect(find.text('Start now instead'), findsOneWidget);
    await t.tap(k('act'));
    await settle(t);
    expect(s.cur, isNotNull);
    expect(s.cur!.start, planned, reason: 'counted from the planned start');
    expect(find.textContaining('Fast counted from ${clockMs(planned)}'), findsOneWidget);
    expect(k('startNow'), findsNothing, reason: 'gone once the fast runs');
    await settle(t, 4000); // the toast and the hint's wait
  });

  testWidgets('Start now instead counts from now', (t) async {
    final s = await late(t);
    final before = DateTime.now().millisecondsSinceEpoch;
    await t.tap(k('startNow'));
    await settle(t);
    expect(s.cur, isNotNull);
    expect(s.cur!.start, greaterThanOrEqualTo(before - 1000));
    await settle(t, 4000);
  });

  testWidgets('only until the fast it would have been reaches its goal', (t) async {
    await late(t, lateH: 16.2);
    expect(t.widget<Text>(k('readK')).data, 'Ready');
    expect(k('startNow'), findsNothing);
    expect(actLabel(t), 'Start fast');
  });

  testWidgets('not in the eating window, nor on a cheat day or a break', (t) async {
    await late(t, lateH: -2);
    expect(t.widget<Text>(k('readK')).data, 'Next fast');
    expect(k('startNow'), findsNothing);
    final today = dayKey(DateTime.now().millisecondsSinceEpoch);
    await late(t, more: {
      'flex': {'bank': 0, 'used': [today]},
    });
    expect(k('startNow'), findsNothing);
    await late(t, more: {
      'off': [
        {'id': 'o1', 'kind': 'travel', 'start': DateTime.now().millisecondsSinceEpoch - H, 'days': 3},
      ],
    });
    expect(k('startNow'), findsNothing);
  });

  testWidgets('a long plan keeps its own checks: no offer', (t) async {
    final s = await late(t);
    s.planId = '24';
    expect(s.missedStart(DateTime.now().millisecondsSinceEpoch), isNull);
  });

  testWidgets('中文', (t) async {
    final s = await late(t, zh: true);
    final p = clockMs(s.nextPlanned()!);
    expect(t.widget<Text>(k('readK')).data, '计划开始');
    expect(actLabel(t), '从 $p 开始');
    expect(find.text('改为现在开始'), findsOneWidget);
    expect(find.text('从 $p 算起，${clockMs(s.nextPlanned()! + 16 * H)} 结束。'), findsOneWidget);
  });

  for (final w in [360.0, 412.0, 430.0]) {
    testWidgets('Start now instead: 44 pt to tap, 16 pt margins, under the button, $w pt', (t) async {
      for (final zh in [false, true]) {
        await late(t, w: w, zh: zh);
        final now = t.getRect(k('startNow')), act = t.getRect(k('act'));
        expect(now.height, greaterThanOrEqualTo(44));
        expect(now.left, greaterThanOrEqualTo(16));
        expect(now.right, lessThanOrEqualTo(w - 16));
        expect(now.top, greaterThanOrEqualTo(act.bottom), reason: 'under the yellow button');
        expect((now.center.dx - act.center.dx).abs(), lessThan(1));
        expect(t.takeException(), isNull);
      }
    });
  }
}
