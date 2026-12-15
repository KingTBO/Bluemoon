// Prayer times on the phone (0.188.0, step 4 of 7), the web app's Prayer times sheet (0.120.0 to 0.121.0): the next prayer
// with its countdown, the day's sun path and six times; the method and Asr; matching a mosque by a few minutes (Fajr only
// earlier, Maghrib only later, so iftar is never early); reminders half an hour before dawn and at any of the five
// prayers; this month's suhoor and iftar; the prayers named on Today's arc; a Prayer times row in Me.
// Run with TZ=Europe/Oslo (as CI does). Ramadan 1448 = 8 February to 8 March 2027 (29 days), so 20 February is day 13.
import 'dart:convert';
import 'dart:math' as math;

import 'package:fasting_app/core/ramadan.dart' show ramadanOn;
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/native/notify.dart';
import 'package:fasting_app/screens/prayer_sheet.dart' show sunPathY, sunPathHz;
import 'package:fasting_app/screens/today.dart';
import 'package:fasting_app/state/ram.dart';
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

int at(int m, int d, int h, [int min = 0]) => DateTime(2027, m, d, h, min).millisecondsSinceEpoch;

Future<Store> store({Map<String, dynamic> more = const {}}) async {
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      'ramOn': true,
      'why': ['ramadan'],
      'ramNext': '2027-02-08',
      'place': {'key': 'zone'},
      ...more,
    }),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  return s;
}

Future<Store> today(WidgetTester t, int now, {Map<String, dynamic> more = const {}, Size size = const Size(412, 915)}) async {
  TodayScreen.clock = () => now;
  final s = await store(more: more);
  await t.binding.setSurfaceSize(size);
  await t.pumpWidget(App(store: s));
  await settle(t);
  return s;
}

void main() {
  // Ramadan mode is switched off for the launch (0.269.0); these tests keep it working for when it comes back
  setUpAll(() => ramadanOn = true);
  tearDownAll(() => ramadanOn = false);
  tearDown(() => TodayScreen.clock = Now.ms);

  group('the rules', () {
    test('the sun path stays inside its card in every season, Oslo winter too (Tengbo, 10 Dec 2026)', () async {
      final s = await store();
      for (final day in [DateTime(2026, 12, 10, 12), DateTime(2027, 2, 20, 12), DateTime(2027, 6, 21, 12), DateTime(2027, 9, 22, 12)]) {
        final d = s.prayDayAt(day.millisecondsSinceEpoch);
        final ys = [for (var i = 0; i <= 96; i++) sunPathY(d, i / 4)];
        final top = ys.reduce(math.min), bottom = ys.reduce(math.max);
        expect(top, closeTo(16, 1), reason: '$day: noon reaches the top');
        expect(bottom, lessThanOrEqualTo(sunPathHz + 32 + .01), reason: '$day: the night stays above the times (was ${bottom.round()})');
        expect(bottom, greaterThan(sunPathHz + 20), reason: '$day: the night still dips');
        // the sun crosses the line at sunrise and sunset
        final b0 = d.fajr - (d.hour(d.fajr) * H).round();
        expect(sunPathY(d, (d.sunrise - b0) / H), closeTo(sunPathHz, 1.5));
      }
    });

    test('Oslo follows Rabita with Hanafi Asr; Standard Asr is earlier', () async {
      final s = await store(), noon = at(2, 20, 13);
      expect(s.prayM, 'norway');
      final h = s.prayDayAt(noon).asr;
      s.praySet(() => s.prayAsr = 1, noon);
      expect(s.prayDayAt(noon).asr, lessThan(h - 30 * 60000), reason: 'standard Asr comes well before Hanafi Asr in February');
    });

    test('a mosque\'s minutes: Fajr only earlier, Maghrib only later, others both ways', () async {
      final s = await store(), noon = at(2, 20, 13), d0 = s.prayDayAt(noon);
      s.prayAdjSet('fajr', 5, noon);
      expect(s.prayAdjOf('fajr'), 0, reason: 'suhoor never ends later');
      s.prayAdjSet('fajr', -4, noon);
      expect(s.prayDayAt(noon).fajr, d0.fajr - 4 * 60000);
      s.prayAdjSet('maghrib', -3, noon);
      expect(s.prayAdjOf('maghrib'), 0, reason: 'iftar is never early');
      s.prayAdjSet('maghrib', 3, noon);
      expect(s.ramTimesAt(noon).iftar, d0.maghrib + 3 * 60000);
      s.prayAdjSet('asr', -20, noon);
      expect(s.prayAdjOf('asr'), -15, reason: 'up to 15 minutes');
      s.prayAdjSet('asr', 0, noon);
      expect(s.prayAdj.containsKey('asr'), isFalse);
    });

    test('today\'s fast follows a new dawn and iftar', () async {
      final s = await store(), noon = at(2, 20, 13);
      s.ramTick(noon);
      final d0 = s.ramTimesAt(noon);
      expect(s.cur!.start, d0.dawn);
      s.prayAdjSet('fajr', -10, noon);
      final d1 = s.ramTimesAt(noon);
      expect(d1.dawn, isNot(d0.dawn));
      expect(s.cur!.start, d1.dawn);
      expect(s.cur!.start + (s.cur!.goalH * H).round(), d1.iftar);
    });

    test('kept with the backup: Asr, reminders, minutes, before dawn', () async {
      final s = await store(), noon = at(2, 20, 13);
      s.praySet(() {
        s.prayAsr = 1;
        s.suhoorRem = true;
      }, noon);
      s.prayRemSet('isha', true, noon);
      s.prayRemSet('fajr', true, noon);
      s.prayAdjSet('isha', 5, noon);
      final j = s.toJson()['pray'] as Map;
      expect(j['asr'], 1);
      expect(j['rem'], ['fajr', 'isha'], reason: 'in prayer order');
      expect(j['adj'], {'isha': 5});
      expect(j['suhoor'], true);
      final s2 = await store(more: {'pray': j});
      expect(s2.prayAsr, 1);
      expect(s2.prayRem, ['fajr', 'isha']);
      expect(s2.prayAdj, {'isha': 5});
      expect(s2.suhoorRem, isTrue);
    });

    test('reminders: half an hour before dawn and the prayers picked, only in season', () async {
      final s = await store(
        more: {
          'pray': {
            'suhoor': true,
            'rem': ['asr'],
          },
        },
      );
      final noon = at(2, 20, 13), d = s.prayDayAt(noon + D);
      final w = Notify.want(s, Notify.i, noon, false);
      final sh = w.firstWhere((x) => x.id >= Notify.idSuhoor && x.id < Notify.idSuhoor + 3);
      expect(sh.at, d.fajr - 30 * 60000, reason: 'tomorrow, half an hour before Fajr');
      expect(sh.title, 'Suhoor ends at ${clockMs(d.fajr)}');
      expect(sh.quiet, isFalse, reason: 'chosen, so it rings at any hour');
      final asr = w.where((x) => x.title.startsWith('Asr'));
      expect(asr.length, 3, reason: 'today, tomorrow and the day after');
      expect(asr.first.body, 'Time for Asr.');
      expect(Notify.want(s, Notify.i, noon, true).firstWhere((x) => x.id >= Notify.idSuhoor && x.id < Notify.idSuhoor + 3).title, startsWith('封斋结束于'));
      expect(Notify.want(s, Notify.i, at(3, 20, 12), false), isEmpty, reason: 'after Ramadan');
    });
  });

  group('the sheet', () {
    testWidgets('Today names the prayers on the arc, and a tap opens Prayer times', (t) async {
      final s = await today(t, at(2, 20, 13));
      expect(k('prayArc'), findsOneWidget);
      await t.tap(k('prayArc'));
      await settle(t);
      expect(find.text('Prayer times'), findsOneWidget);
      final nx = s.prayNext(at(2, 20, 13));
      expect(nx.k, 'asr');
      expect(t.widget<Text>(k('prNext')).data, 'Asr');
      expect(t.widget<Text>(k('prCd')).data, hms(((nx.at - at(2, 20, 13)) / 1000).ceil()));
      expect(find.textContaining('Norway (Oslo mosques) · Asr Hanafi'), findsOneWidget);
      expect(k('prT-sunrise'), findsOneWidget);
    });

    testWidgets('picking a method and Standard Asr', (t) async {
      final s = await today(t, at(2, 20, 13));
      await t.tap(k('prayArc'));
      await settle(t);
      await t.ensureVisible(k('prMethod'));
      await settle(t, 300);
      await t.tap(k('prMethod'));
      await settle(t);
      expect(find.text('Official where you are'), findsOneWidget);
      await t.ensureVisible(find.text('Standard'));
      await settle(t, 300);
      await t.tap(find.text('Standard'));
      await settle(t);
      expect(s.prayAsr, 1);
      await t.ensureVisible(k('prm-mwl'));
      await settle(t, 300);
      await t.tap(k('prm-mwl'));
      await settle(t);
      expect(s.prayPick, 'mwl');
      await t.ensureVisible(k('prm-norway'));
      await settle(t, 300);
      await t.tap(k('prm-norway'));
      await settle(t);
      expect(s.prayPick, isNull, reason: 'the country\'s own method is not stored as a pick');
    });

    testWidgets('match your mosque', (t) async {
      final s = await today(t, at(2, 20, 13));
      await t.tap(k('prayArc'));
      await settle(t);
      await t.ensureVisible(k('prAdj'));
      await settle(t, 300);
      await t.tap(k('prAdj'));
      await settle(t);
      await t.tap(k('adj-maghrib-minus'));
      await settle(t);
      expect(s.prayAdjOf('maghrib'), 0);
      await t.tap(k('adj-maghrib-plus'));
      await settle(t, 400);
      await t.tap(k('adj-maghrib-plus'));
      await settle(t);
      expect(s.prayAdjOf('maghrib'), 2);
      expect(t.widget<Text>(k('adj-maghrib')).data, '+2 min');
      await t.ensureVisible(k('adjReset'));
      await settle(t, 300);
      await t.tap(k('adjReset'));
      await settle(t);
      expect(s.prayAdj, isEmpty);
    });

    testWidgets('this month: suhoor and iftar from the first day to the last, then any day', (t) async {
      final s = await today(t, at(2, 20, 13));
      await t.tap(k('prayArc'));
      await settle(t);
      await t.ensureVisible(k('prMonth'));
      await settle(t, 300);
      await t.tap(k('prMonth'));
      await settle(t);
      final a = s.prayDayAt(at(2, 8, 12)), z = s.prayDayAt(at(3, 8, 12));
      expect(find.text('${clockMs(a.maghrib)} → ${clockMs(z.maghrib)}'), findsOneWidget);
      expect(k('ptDay-13'), findsOneWidget, reason: 'opens on today');
      await t.tap(k('ptNext'));
      await settle(t);
      expect(k('ptDay-14'), findsOneWidget);
    });

    testWidgets('Me has Prayer times in season', (t) async {
      await today(t, at(2, 20, 13));
      await t.tap(k('tab3'));
      await settle(t);
      expect(k('me-pray'), findsOneWidget);
    });

    testWidgets('中文', (t) async {
      await today(t, at(2, 20, 13), more: {'lang': 'zh'});
      await t.tap(k('prayArc'));
      await settle(t);
      expect(find.text('礼拜时间'), findsOneWidget);
      expect(t.widget<Text>(k('prNext')).data, '晡礼');
    });

    // the alignment audit (CLAUDE.md): the card on the 16 pt margins, six equal columns, three phone sizes, English and 中文
    for (final sz in const [Size(412, 915), Size(360, 780), Size(430, 932)]) {
      for (final lang in const ['en', 'zh']) {
        testWidgets('aligned: $lang ${sz.width.toInt()}', (t) async {
          await today(t, at(2, 20, 13), more: {'lang': lang}, size: sz);
          await t.tap(k('prayArc'));
          await settle(t);
          Rect r(String key) => t.getRect(k(key));
          void near(double a, double b, String what) => expect((a - b).abs(), lessThanOrEqualTo(.5), reason: '$what: $a vs $b');
          near(r('prCard').left, 16, 'card left');
          near(r('prCard').right, sz.width - 16, 'card right');
          near(r('prT-fajr').width, r('prT-isha').width, 'equal columns');
          near(r('prMethod').left, 16, 'rows left');
          expect(r('prMethod').height, greaterThanOrEqualTo(44));
          expect(t.takeException(), isNull);
        });
      }
    }
  });
}
