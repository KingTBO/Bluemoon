// Ramadan Today on the phone (0.186.0, step 2 of 7), design B from the web app (0.114.1 to 0.119.0) on the prayer engine:
// dawn starts the day's fast by itself and sunset keeps it; days that pass with the app closed mark themselves kept;
// "I'm not fasting today" keeps only the date; the night shows when suhoor ends and counts down only in its last two
// hours; tonight's real moon; "Break the fast" for two hours after sunset; on the evening of day 29, "Is Eid tomorrow?".
// Run with TZ=Europe/Oslo (as CI does). Ramadan 1448 = 8 February to 8 March 2027 (29 days), so 20 February is day 13.
import 'dart:convert';
import 'dart:math' as math;

import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/ramadan.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/today.dart';
import 'package:fasting_app/state/ram.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/fmt.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:fasting_app/ui/today_parts.dart';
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
      'place': {'key': 'zone'},
      ...more,
    }),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  return s;
}

Future<Store> today(WidgetTester t, int now, {Map<String, dynamic> more = const {}, void Function(Store s)? before}) async {
  TodayScreen.clock = () => now;
  final s = await store(more: more);
  before?.call(s);
  await t.binding.setSurfaceSize(const Size(412, 915));
  await t.pumpWidget(App(store: s));
  await settle(t);
  return s;
}

String readK(WidgetTester t) => t.widget<Text>(k('readK')).data!;
String act(WidgetTester t) => (t.widget<Semantics>(find.ancestor(of: k('act'), matching: find.byType(Semantics)).first).properties.label)!;
bool actShown(WidgetTester t) => t.widget<Visibility>(find.ancestor(of: k('act'), matching: find.byType(Visibility)).first).visible;

void main() {
  // Ramadan mode is switched off for the launch (0.269.0); these tests keep it working for when it comes back
  setUpAll(() => ramadanOn = true);
  tearDownAll(() => ramadanOn = false);
  tearDown(() => TodayScreen.clock = Now.ms);

  group('the rules on the phone', () {
    test('dawn starts the day\'s fast by itself, from dawn to iftar', () async {
      final s = await store(), now = at(2, 20, 12);
      expect(s.ramMode(now), isTrue);
      expect(s.prayM, 'norway', reason: 'Oslo follows Rabita, the official Norwegian times');
      expect(s.ramTick(now), isTrue);
      final d = s.ramTimesAt(now);
      expect(s.cur!.planId, 'ramadan');
      expect(s.cur!.start, d.dawn);
      expect(s.cur!.goalH, closeTo(d.goalH, 1e-9));
      expect(s.ramTick(now), isFalse, reason: 'nothing more to do');
    });

    test('sunset keeps it: saved as dawn to iftar, with one chime when it happens with the app open', () async {
      final s = await store(), noon = at(2, 20, 12);
      s.ramTick(noon);
      final d = s.ramTimesAt(noon);
      s.ramTick(d.iftar + 30000);
      expect(s.cur, isNull);
      final f = s.ramKeptFast('2027-02-20')!;
      expect(f.start, d.dawn);
      expect(f.end, d.iftar);
      expect(s.ramMark('2027-02-20'), 'kept');
      expect(s.ramChime, isTrue);
      // no new fast in the evening
      s.ramChime = false;
      expect(s.ramTick(d.iftar + 2 * H), isFalse);
      expect(s.cur, isNull);
    });

    test('a fast kept while the app was closed is saved without a chime', () async {
      final s = await store(), noon = at(2, 20, 12);
      s.ramTick(noon);
      s.ramTick(at(2, 21, 1));
      expect(s.ramKept('2027-02-20'), isTrue);
      expect(s.ramChime, isFalse);
    });

    test('days that passed with the app closed mark themselves kept, once each', () async {
      final s = await store(more: {'ramNext': '2027-02-15'});
      s.ramTick(at(2, 20, 12));
      for (var d = 15; d < 20; d++) {
        expect(s.ramMark('2027-02-$d'), 'kept', reason: 'day $d');
      }
      expect(s.ramNext, '2027-02-20', reason: 'today waits for its sunset');
      // a day the person changes stays changed: the cursor has moved on
      s.ramOff = [...s.ramOff, '2027-02-16'];
      s.fasts = [for (final f in s.fasts) if (dayKey(f.end!) != '2027-02-16') f];
      s.ramTick(at(2, 20, 13));
      expect(s.ramMark('2027-02-16'), 'rest');
    });

    test('"I\'m not fasting today" keeps only the date; "I\'m fasting after all" brings the fast back from dawn', () async {
      final s = await store(), now = at(2, 20, 12);
      s.ramTick(now);
      s.ramOffGo(now);
      expect(s.cur, isNull);
      expect(s.ramOff, ['2027-02-20']);
      expect(s.ramOwed, ['2027-02-20']);
      expect(s.ramTick(now + H), isFalse, reason: 'dawn does not start it again');
      s.ramTick(s.ramTimesAt(now).iftar + 60000);
      expect(s.ramKept('2027-02-20'), isFalse, reason: 'sunset does not mark it kept');
      expect(s.ramMark('2027-02-20'), 'rest');
      s.ramBack(now + H);
      expect(s.ramOff, isEmpty);
      expect(s.cur!.start, s.ramTimesAt(now).dawn);
      final saved = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;
      expect(saved['ramOff'], isEmpty);
      expect(saved['ramNext'], '2027-02-21', reason: 'the day was looked at by its sunset');
    });

    test('an everyday fast running at dawn is saved as it stands; Ramadan starts from dawn', () async {
      final s = await store(), now = at(2, 20, 9);
      s.cur = CurFast(start: at(2, 19, 20), goalH: 16, planId: '16');
      s.ramTick(now);
      expect(s.cur!.planId, 'ramadan');
      expect(s.fasts.single.plan, '16');
      expect(s.fasts.single.end, now);
    });

    test('leaving the mode drops a running Ramadan fast: it never carries over', () async {
      final s = await store(), now = at(2, 20, 12);
      s.ramTick(now);
      s.ramOn = false;
      s.ramTick(now + 60000);
      expect(s.cur, isNull);
      expect(s.fasts, isEmpty);
    });

    test('only in season, never in Care mode', () async {
      final s = await store();
      expect(s.ramMode(DateTime(2026, 12, 9, 12).millisecondsSinceEpoch), isFalse);
      expect(s.ramTick(DateTime(2026, 12, 9, 12).millisecondsSinceEpoch), isFalse);
      expect(s.cur, isNull);
      final c = await store(more: {
        'profile': {'safety': true, 'care': ['preg']},
      });
      expect(c.ramMode(at(2, 20, 12)), isFalse);
    });

    test('Eid answered on day 29: a 29-day month, or a 30th day', () async {
      final s = await store();
      s.ramEid('2027-02-08', false);
      expect(s.ramSeasonOf('2027-03-09')!.n, 30);
      s.ramEid('2027-02-08', true);
      expect(s.ramSeasonOf('2027-03-09'), isNull);
      final saved = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;
      expect(saved['ramAdj'], {'shift': {}, 'eid': {'2027-02-08': 'eid'}});
    });

    test('Ramadan days hold the regular streak: it pauses, never breaks, and they never count toward it', () async {
      final fasts = [
        for (var d = 5; d <= 7; d++) {'id': 'e$d', 'start': at(2, d, 20) - 24 * H, 'end': at(2, d, 12), 'goalH': 16, 'plan': '16'},
      ];
      final s = await store(more: {'fasts': fasts, 'ramNext': '2027-02-08'});
      expect(s.curStreak(at(2, 7, 13)), 3);
      s.ramTick(at(2, 12, 12));
      expect(s.curStreak(at(2, 12, 12)), 3, reason: 'held through the Ramadan days so far');
    });

    test('the test page\'s preview pretends today is a day of Ramadan, and leaves nothing behind', () async {
      final s = await store(more: {'ramOn': false}), now = DateTime(2026, 12, 9, 12).millisecondsSinceEpoch;
      s.setRamPreview(13, now);
      expect(s.ramOn, isTrue);
      expect(s.ramSeasonOf(dayKey(now))!.n, 13);
      expect(s.ramMode(now), isTrue);
      s.ramTick(now);
      expect(s.cur!.planId, 'ramadan');
      s.ramTick(s.ramTimesAt(now).iftar + 60000);
      expect(s.ramKept(dayKey(now)), isTrue);
      s.setRamPreview(null, now);
      expect(s.ramMode(now), isFalse);
      expect(s.fasts, isEmpty);
      expect(s.ramPreview, isNull);
    });
  });

  group('Today', () {
    testWidgets('by day: "Iftar in", the next prayer, Fajr to iftar, no Start, no streak card', (t) async {
      final s = await today(t, at(2, 20, 12));
      final d = s.ramTimesAt(at(2, 20, 12));
      expect(readK(t), 'Iftar in');
      expect(find.text('Day 13'), findsOneWidget);
      expect(find.textContaining('Next: '), findsOneWidget);
      expect(act(t), 'I’m not fasting today');
      expect(k('streak'), findsNothing);
      expect(find.text('FAJR'), findsOneWidget);
      expect(find.text('IFTAR'), findsOneWidget);
      expect(find.text(clockMs(d.dawn)), findsOneWidget);
      expect(find.text(clockMs(d.iftar)), findsOneWidget);
      expect(find.text('Start fast'), findsNothing);
      // a Ramadan fast keeps the page with the curve (the everyday fast's dial and card came in 0.311.0), and the
      // curve carries no stage signs, the page no "Your body now" and no flame
      expect(s.cur?.planId, 'ramadan');
      expect(k('qbDial'), findsNothing);
      expect(k('qbCard'), findsNothing);
      expect(t.widgetList<CustomPaint>(find.byType(CustomPaint)).map((w) => w.painter).whereType<TrackPainter>().single.signs, isEmpty);
      expect(k('bodyUp'), findsNothing);
      expect(k('bodyFlame'), findsNothing);
    });

    testWidgets('"I\'m not fasting today": no reason asked; the day shows iftar and the way back', (t) async {
      final s = await today(t, at(2, 20, 12));
      await t.tap(k('act'));
      await settle(t);
      expect(find.text('Not fasting today?'), findsOneWidget);
      await t.tap(k('ramOffGo'));
      await settle(t);
      expect(s.ramOff, ['2027-02-20']);
      expect(readK(t), 'Iftar at');
      expect(find.text('Not fasting today. It joins your days to make up.'), findsOneWidget);
      expect(act(t), 'I’m fasting after all');
      await t.tap(k('act'));
      await settle(t);
      expect(s.cur?.planId, 'ramadan');
      expect(readK(t), 'Iftar in');
    });

    testWidgets('the night: when suhoor ends, tonight\'s real moon, nothing to start', (t) async {
      final s = await today(t, at(2, 20, 23), more: {'ramNext': '2027-02-20'});
      expect(readK(t), 'Suhoor ends at');
      expect(find.text('Night 14'), findsOneWidget);
      final orb = t.widget<Orb>(k('orb'));
      expect(orb.real, isTrue);
      expect(orb.p, closeTo((1 - math.cos(moonPhase(at(2, 20, 23)))) / 2, 1e-9));
      expect(actShown(t), isFalse);
      expect(s.ramKept('2027-02-20'), isTrue, reason: 'the day was kept at sunset');
      expect(find.text('Today’s fast is kept.'), findsOneWidget);
    });

    testWidgets('the last two hours of the night count down to dawn', (t) async {
      final dawn = (await store()).ramTimesAt(at(2, 21, 12)).dawn;
      await today(t, dawn - H);
      expect(readK(t), 'Fast begins in');
      expect(find.text('·  Fajr ${clockMs(dawn)}'), findsOneWidget);
    });

    testWidgets('"Break the fast" for two hours after sunset, then "Enjoy your iftar."', (t) async {
      final iftar = (await store()).ramTimesAt(at(2, 20, 12)).iftar;
      final s = await today(t, iftar + 10 * 60000, before: (s) => s.ramTick(at(2, 20, 12)));
      expect(readK(t), 'It’s time');
      expect(act(t), 'Break the fast');
      await t.tap(k('act'));
      await settle(t);
      expect(s.ramKeptFast('2027-02-20')!.more?['broke'], isNotNull);
      expect(find.text('Enjoy your iftar.'), findsOneWidget);
      expect(actShown(t), isFalse);
    });

    testWidgets('the evening of day 29 asks whether Eid is tomorrow', (t) async {
      final iftar = (await store()).ramTimesAt(at(3, 8, 12)).iftar;
      final s = await today(t, iftar + 3 * H, more: {'ramNext': '2027-03-09'});
      expect(find.text('Eid night?'), findsOneWidget);
      expect(act(t), 'Is Eid tomorrow?');
      await t.tap(k('act'));
      await settle(t);
      await t.tap(k('eidYes'));
      await settle(t);
      expect(s.ramAdj.eid, {'2027-02-08': 'eid'});
      expect(find.text('Eid night'), findsOneWidget);
    });

    // the alignment audit (CLAUDE.md): the same 16 pt margins and centring as Today's other states, three phone sizes,
    // English and 中文, by day and at night (where the button is hidden but keeps its room)
    for (final sz in const [Size(412, 915), Size(360, 780), Size(430, 932)]) {
      for (final lang in const ['en', 'zh']) {
        testWidgets('aligned: $lang ${sz.width.toInt()}, day and night', (t) async {
          for (final now in [at(2, 20, 13), at(2, 20, 23)]) {
            TodayScreen.clock = () => now;
            final s = await store(more: {'lang': lang});
            await t.binding.setSurfaceSize(sz);
            await t.pumpWidget(App(store: s));
            await settle(t);
            Rect r(String key) => t.getRect(k(key));
            void near(double a, double b, String what) => expect((a - b).abs(), lessThanOrEqualTo(.5), reason: '$what: $a vs $b');
            final w = sz.width;
            near(r('navSky').left, 16, 'sky pill left');
            near(r('navPlan').right, w - 16, 'day chip right');
            near(r('navSky').top, r('navPlan').top, 'pill tops');
            near(r('trackStart').left, 16, 'arc start left');
            near(r('trackEnd').right, w - 16, 'arc end right');
            near(r('act').left, 16, 'button left');
            near(r('act').right, w - 16, 'button right');
            near(r('orb').center.dx, w / 2, 'moon centre');
            near(r('digits').center.dx, w / 2, 'digits centre');
            expect(t.takeException(), isNull);
          }
        });
      }
    }

    testWidgets('中文', (t) async {
      await today(t, at(2, 20, 12), more: {'lang': 'zh'});
      expect(readK(t), '离开斋还有');
      expect(find.text('第 13 天'), findsOneWidget);
      expect(act(t), '今天不斋戒');
    });
  });
}

