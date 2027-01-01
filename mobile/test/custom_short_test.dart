// Under 12 hours (Tengbo 2026-12-13: a fast under 12 hours does little): when the Custom wheel stands under 12 hours,
// one calm line under it says that is close to a normal night between dinner and breakfast and that most of the body's
// changes start after about 12 hours. Custom still goes down to 10. Never in Care mode, never on Today.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/today.dart';
import 'package:fasting_app/screens/today_sheets.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/clock.dart';

final now0 = DateTime(2026, 12, 15, 14, 0).millisecondsSinceEpoch;

Future<Store> store(int customH, {bool care = false, String lang = 'en'}) async {
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      'lang': lang,
      'profile': {'fastedBefore': true, 'safety': care},
      'planId': 'custom',
      'customH': customH,
      'place': {'key': 'here', 'lat': 59.9, 'lon': 10.8, 'zone': 'Europe/Oslo'},
      'fasts': [],
      'startedAt': now0 - 60 * D,
      'hints': {'plan': 1, 'sky': 1, 'body': 1, 'moon': 1, 'pull': 1, 'start': 1},
    }),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  return s;
}

Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Custom still starts at 10 hours; the line is for under 12', () {
    expect(customMin, 10);
    expect(shortUnder, 12);
    expect(planById('custom', 10).fast, 10);
  });

  Future<Store> open(WidgetTester t, int customH, {bool care = false, String lang = 'en'}) async {
    pinNow(DateTime.fromMillisecondsSinceEpoch(now0), t);
    final s = await store(customH, care: care, lang: lang);
    await t.binding.setSurfaceSize(const Size(412, 915));
    await t.pumpWidget(App(store: s));
    await settle(t, 800);
    final today = t.state<TodayState>(find.byType(TodayScreen));
    expect(find.byKey(const ValueKey('customShort')), findsNothing, reason: 'never on Today');
    planSheet(today.context, s, today);
    await settle(t);
    final more = find.text(lang == 'zh' ? '更多计划' : 'More plans');
    if (find.byKey(const ValueKey('cH')).evaluate().isEmpty && more.evaluate().isNotEmpty) {
      await t.ensureVisible(more.first);
      await t.tap(more.first);
      await settle(t);
    }
    return s;
  }

  testWidgets('11 hours shows the line under the wheel', (t) async {
    await open(t, 11);
    expect(find.byKey(const ValueKey('cH')), findsOneWidget);
    expect(find.text(shortLine[0]), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('in 中文 too', (t) async {
    await open(t, 10, lang: 'zh');
    expect(find.text(shortLine[1]), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('12 hours and up shows nothing', (t) async {
    await open(t, 12);
    expect(find.byKey(const ValueKey('cH')), findsOneWidget);
    expect(find.byKey(const ValueKey('customShort')), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Care mode never shows it', (t) async {
    await open(t, 10, care: true);
    expect(find.byKey(const ValueKey('cH')), findsOneWidget);
    expect(find.byKey(const ValueKey('customShort')), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
}
