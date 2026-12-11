// 轻伴's 「节后轻断季」 on Today (Tengbo, 2026-12-10): the sky stays as it is; the one thing the season adds is the cream
// card 「节后轻断 · 第 N 天」 with a dot for each of its 21 days. It stands where the streak card is and opens what
// that card opens. Not in Care mode, not with 节日外观 off, never in Bluemoon.
import 'dart:convert';

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/season.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/today.dart' show TodayScreen;
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/state/season.dart';
import 'package:fasting_app/ui/spring_card.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'account_test.dart' show FakeSupabase, signedIn;
import 'me_test.dart' show seeded, step, k, r;

Future<Store> openToday(WidgetTester t,
    {int? day = 7, bool festive = true, bool china = true, bool care = false, bool dark = false, Size size = const Size(412, 915)}) async {
  if (china) {
    editionOverride = Edition.china;
    CloudCfg.cnForTests = ('https://cn.example.com', 'k');
  }
  Cloud.client = FakeSupabase().client;
  final now = DateTime.now().millisecondsSinceEpoch;
  SharedPreferences.setMockInitialValues({
    'lightly:v1': seeded(lang: china ? 'zh' : 'en', extra: {
      'ramOn': false,
      'theme': dark ? 'dark' : 'light',
      if (care) 'profile': {'fastedBefore': true, 'safety': true},
    }),
    'lightly:auth': jsonEncode({...signedIn, 'email': '', 'phone': '8613800138000'}),
    if (day != null) Store.springPreviewKey: addDays(dayKey(now), 1 - day),
    if (!festive) Store.festiveOffKey: true,
  });
  deviceZoneName = 'Asia/Shanghai';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(size);
  await t.pumpWidget(App(store: s));
  await step(t, 800);
  return s;
}

void main() {
  final clock = TodayScreen.clock;
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    TodayScreen.clock = clock;
  });

  testWidgets('the card says the day, lights the days that have a fast and rings today; the streak row gives it its place', (t) async {
    final s = await openToday(t);
    expect(k('springCard'), findsOneWidget);
    expect(t.widget<Text>(k('springCardDay')).data, '节后轻断 · 第 7 天');
    expect(t.widget<Text>(k('springCardNote')).data, '今晚元宵', reason: 'day 7 is 元宵');
    final card = t.widget<SpringCard>(k('springCard'));
    expect(card.days, 21);
    // the three fasts of the seeded days, each on the day it ended
    final want = {for (final f in s.fasts) springDayOf(dayKey(f.end!), preview: s.springPreview)}.whereType<int>().toSet();
    expect(want, isNotEmpty);
    expect(card.lit, want);
    expect(k('streak'), findsNothing, reason: 'one card in that place');
    expect(t.takeException(), isNull);
  });

  testWidgets('on another day the note is the length of the season', (t) async {
    await openToday(t, day: 9);
    expect(t.widget<Text>(k('springCardDay')).data, '节后轻断 · 第 9 天');
    expect(t.widget<Text>(k('springCardNote')).data, '共 21 天');
  });

  testWidgets('in the real season, 20 February 2027 is day 7 and 元宵', (t) async {
    TodayScreen.clock = () => DateTime(2027, 2, 20, 12).millisecondsSinceEpoch;
    await openToday(t, day: null);
    expect(t.widget<Text>(k('springCardDay')).data, '节后轻断 · 第 7 天');
    expect(t.widget<Text>(k('springCardNote')).data, '今晚元宵');
    expect(t.widget<SpringCard>(k('springCard')).lit, isEmpty, reason: 'the seeded fasts are not in February 2027');
  });

  testWidgets('a tap opens what the streak card opens', (t) async {
    await openToday(t);
    await t.tap(k('springCard'));
    await step(t, 800);
    expect(find.textContaining('弹性日'), findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets('the moon keeps its size: the card takes the streak row\'s place, nothing more', (t) async {
    await openToday(t, festive: false);
    final everyday = r(t, 'orb');
    expect(k('streak'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await openToday(t);
    final season = r(t, 'orb');
    expect(season.width, closeTo(everyday.width, 6));
  });

  testWidgets('not in Care mode, not with 节日外观 off, not outside the season, never in Bluemoon', (t) async {
    await openToday(t, care: true);
    expect(k('springCard'), findsNothing, reason: 'Care mode counts no days');
    await t.pumpWidget(const SizedBox());
    await openToday(t, festive: false);
    expect(k('springCard'), findsNothing);
    expect(k('streak'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await openToday(t, day: null);
    expect(k('springCard'), findsNothing);
    await t.pumpWidget(const SizedBox());
    editionOverride = null;
    CloudCfg.cnForTests = null;
    TodayScreen.clock = () => DateTime(2027, 2, 20, 12).millisecondsSinceEpoch;
    await openToday(t, china: false, day: 7);
    expect(k('springCard'), findsNothing);
    expect(k('streak'), findsOneWidget);
  });

  testWidgets('alignment on three phones, light and dark: 16 pt margins, the dots inside the card, above the button', (t) async {
    for (final size in const [Size(360, 780), Size(412, 915), Size(430, 932)]) {
      for (final dark in [false, true]) {
        await openToday(t, size: size, dark: dark);
        final c = r(t, 'springCard'), dots = r(t, 'springDots'), act = r(t, 'act');
        expect(c.left, closeTo(16, .5), reason: '$size');
        expect(c.right, closeTo(size.width - 16, .5), reason: '$size');
        expect(c.height, greaterThanOrEqualTo(62 - 1e-9), reason: 'at least 62 pt (its edges can carry float noise)');
        expect(dots.left, greaterThanOrEqualTo(c.left + 14 - .5));
        expect(dots.right, lessThanOrEqualTo(c.right - 14 + .5));
        expect(c.bottom, lessThanOrEqualTo(act.top - 8), reason: 'clear of the button at $size');
        expect(r(t, 'springCardNote').right, lessThanOrEqualTo(c.right - 14 + .5));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }
    }
  });

  group('元宵 night', () {
    testWidgets('from noon of 元宵 to noon the next day, with the moon up, in the season\'s look only', (t) async {
      final s = await openToday(t, day: null);
      int at(int d, int h) => DateTime(2027, 2, d, h).millisecondsSinceEpoch;
      expect(s.springLanternNight(at(20, 21), true), isTrue);
      expect(s.springLanternNight(at(21, 4), true), isTrue, reason: 'after midnight it is still 元宵 night');
      expect(s.springLanternNight(at(20, 21), false), isFalse, reason: 'not by day');
      expect(s.springLanternNight(at(21, 21), true), isFalse);
      expect(s.springLanternNight(at(19, 21), true), isFalse);
      s.setFestive(false);
      expect(s.springLanternNight(at(20, 21), true), isFalse, reason: '节日外观 off');
      editionOverride = null;
      s.setFestive(true);
      expect(s.springLanternNight(at(20, 21), true), isFalse, reason: 'never in Bluemoon');
    });

  });
}
