// Eid and after (0.196.0, Ramadan mode step 7; Tengbo picked "A · The moment", 2026-12-10): on Eid day, until sunset,
// Today is the moment (new crescent, "Eid Mubarak", the month in three numbers, What's next?, Send Eid Mubarak); the
// After Ramadan sheet keeps one answer per season; Me has the row through Shawwal. Run with TZ=Europe/Oslo.
// Ramadan 1448 = 8 February to 8 March 2027 (29 days), so Eid is 9 March; Shawwal 1448 runs to 7 April.
import 'dart:convert';

import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/ramadan.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/native/sounds.dart';
import 'package:fasting_app/screens/days.dart' show DayDisc;
import 'package:fasting_app/screens/friends_sheets.dart' show FrShare;
import 'package:fasting_app/screens/ram_eid.dart';
import 'package:fasting_app/screens/today.dart';
import 'package:fasting_app/state/ram.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settle(WidgetTester t, [int ms = 1600]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder k(String key) => find.byKey(ValueKey(key));

int at(int m, int d, int h, [int min = 0]) => DateTime(2027, m, d, h, min).millisecondsSinceEpoch;

Future<Store> store({Map<String, dynamic> more = const {}, Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      'ramOn': true,
      'why': ['ramadan'],
      'place': {'key': 'zone'},
      'ramNext': '2027-02-08',
      ...more,
    }),
    ...prefs,
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  return s;
}

Future<Store> open(WidgetTester t, int now, {Map<String, dynamic> more = const {}, bool zh = false, double w = 412}) async {
  TodayScreen.clock = () => now;
  final s = await store(more: {...more, if (zh) 'lang': 'zh'});
  await t.binding.setSurfaceSize(Size(w, 915));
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
    test('Eid is the day after the last day, and it follows the person\'s own month', () async {
      final s = await store();
      expect(s.ramEidOf(at(3, 9, 9))!.cal, '2027-02-08');
      expect(s.ramEidOf(at(3, 8, 9)), isNull, reason: 'day 29 is still Ramadan');
      expect(s.ramEidOf(at(3, 10, 9)), isNull, reason: 'only Eid day itself');
      s.ramEid('2027-02-08', false); // "Not yet, one more day": day 30 on 9 March
      expect(s.ramEidOf(at(3, 9, 9)), isNull);
      expect(s.ramEidOf(at(3, 10, 9))!.days, 30);
    });

    test('Today shows the moment until sunset, never with a fast running, in Care mode or with the mode off', () async {
      final s = await store();
      final set = s.prayDayAt(at(3, 9, 12)).maghrib;
      expect(s.ramEidNow(at(3, 9, 0, 30)), isTrue, reason: 'from the start of Eid day');
      expect(s.ramEidNow(set - 60000), isTrue);
      expect(s.ramEidNow(set), isFalse, reason: 'after sunset Today is the everyday one again');
      s.cur = CurFast(start: at(3, 9, 8), goalH: 16, planId: '16');
      expect(s.ramEidNow(at(3, 9, 12)), isFalse);
      s.cur = null;
      s.ramOn = false;
      expect(s.ramEidNow(at(3, 9, 12)), isFalse);
      final c = await store(more: {'profile': {'fastedBefore': true, 'safety': true}});
      expect(c.ramEidNow(at(3, 9, 12)), isFalse, reason: 'Care mode hides Ramadan mode');
    });

    test('Eid morning marks the days that passed with the app closed, then counts kept, to make up and the odd nights', () async {
      final s = await store(more: {'ramOff': ['2027-02-17', '2027-02-18']});
      expect(s.ramTick(at(3, 9, 9)), isTrue);
      final tl = s.ramTally(s.ramEidOf(at(3, 9, 9))!);
      expect(tl.kept, 27);
      expect(tl.owe, 2);
      expect(tl.nights, 5, reason: 'nights 21, 23, 25, 27 and 29');
      expect(s.fasts.where((f) => f.plan == 'ramadan').length, 27);
      expect(s.fasts.any((f) => dayKey(f.end!) == '2027-03-09'), isFalse, reason: 'never a fast on Eid');
    });

    test('Shawwal runs from Eid to its last day by the calendar (30 days in 1448)', () async {
      final s = await store();
      final ss = s.ramEidOf(at(3, 9, 9))!;
      expect(s.ramShawwalLast(ss), '2027-04-07');
      expect(s.ramShawwalOf(at(3, 9, 9))!.cal, '2027-02-08');
      expect(s.ramShawwalOf(at(4, 7, 20)), isNotNull);
      expect(s.ramShawwalOf(at(4, 8, 9)), isNull);
      expect(s.ramShawwalOf(at(3, 1, 9)), isNull, reason: 'still Ramadan');
      expect(ramShawwalLeft(s, at(4, 6, 9)), 2);
      expect(shawwalTable.length, ramadanTable.length);
    });

    test('the answer is kept per season; Monday and Thursday carries on; a preview takes its own away', () async {
      final s = await store();
      s.ramAfterSet('six', '2027-02-08');
      expect(s.ramAfterFor('2027-02-08'), 'six');
      expect(s.ramAfterFor('2028-01-28'), isNull, reason: 'next year asks again');
      s.ramAfterSet('mt', '2027-02-08');
      expect(s.ramAfterFor('2028-01-28'), 'mt');
      final back = Store();
      SharedPreferences.setMockInitialValues({'lightly:v1': jsonEncode(s.toJson())});
      await back.load();
      expect((back.ramAfter, back.ramAfterCal), ('mt', '2027-02-08'));

      final p = await store();
      final now = DateTime(2026, 12, 10, 12).millisecondsSinceEpoch;
      p.setRamPreview(31, now);
      expect(p.ramEidOf(now), isNotNull, reason: 'the test page can show Eid: the day after a 30-day preview');
      p.ramAfterSet('six', p.ramPreview!);
      // a preview pretends its days were kept, writing none, and its demo month has day 6 not fasted (0.221.0)
      final tl = p.ramTally(p.ramEidOf(now)!);
      expect((tl.kept, tl.owe), (29, 1));
      expect(p.fasts, isEmpty);
      p.setRamPreview(null, now);
      expect(p.ramAfter, isNull);
    });
  });

  group('Today on Eid', () {
    testWidgets('the moment: crescent, Eid Mubarak, the year, three numbers, one chime the first time', (t) async {
      Sounds.played.clear();
      final s = await open(t, at(3, 9, 9), more: {'ramOff': ['2027-02-17', '2027-02-18']});
      expect(k('eidMoment'), findsOneWidget);
      expect(k('eidCrescent'), findsOneWidget);
      expect(find.text('Eid Mubarak'), findsOneWidget);
      expect(find.text('Ramadan 1448 is complete.'), findsOneWidget);
      expect(find.descendant(of: k('eidStat-kept'), matching: find.text('27')), findsOneWidget);
      expect(find.descendant(of: k('eidStat-owe'), matching: find.text('2')), findsOneWidget);
      expect(find.descendant(of: k('eidStat-nights'), matching: find.text('5')), findsOneWidget);
      expect(k('act'), findsNothing, reason: 'no Start on Eid');
      expect(s.prefs!.getString(Store.eidSeenKey), '2027-02-08');
      final n = Sounds.played.length;
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(App(store: s));
      await settle(t);
      expect(Sounds.played.length, n, reason: 'the chime plays once per Eid');
    });

    testWidgets('after sunset Today is the everyday one again', (t) async {
      final s = await store();
      final set = s.prayDayAt(at(3, 9, 12)).maghrib;
      await open(t, set + 10 * 60000);
      expect(k('eidMoment'), findsNothing);
      expect(k('act'), findsOneWidget);
    });

    testWidgets('What\'s next? opens After Ramadan; Continue keeps the pick; Decide later keeps nothing', (t) async {
      final s = await open(t, at(3, 9, 9));
      await t.tap(k('eidNext'));
      await settle(t);
      expect(find.text('After Ramadan'), findsOneWidget);
      expect(find.text('Any six days until Apr 7, dawn to sunset. Days keeps count.'), findsOneWidget);
      expect(find.text('16:8, from tonight.'), findsOneWidget);
      await t.tap(k('afterLater'));
      await settle(t);
      expect(s.ramAfter, isNull);
      await t.tap(k('eidNext'));
      await settle(t);
      await t.tap(k('after-mt'));
      await t.pump();
      await t.tap(k('afterGo'));
      await settle(t);
      expect((s.ramAfter, s.ramAfterCal), ('mt', '2027-02-08'));
    });

    testWidgets('Send Eid Mubarak opens the share sheet with the greeting', (t) async {
      String? sent;
      final keep = FrShare.share;
      FrShare.share = (x) async => sent = x;
      addTearDown(() => FrShare.share = keep);
      await open(t, at(3, 9, 9));
      await t.tap(k('eidSend'));
      await t.pump();
      expect(sent, 'Eid Mubarak! 🌙');
    });

    testWidgets('中文, and on a 360 pt phone nothing clips and the button keeps 16 pt margins', (t) async {
      await open(t, at(3, 9, 9), zh: true, w: 360);
      expect(find.text('开斋节快乐'), findsOneWidget);
      expect(find.text('1448 年斋月圆满结束。'), findsOneWidget);
      expect(find.text('接下来？'), findsOneWidget);
      final r = t.getRect(find.descendant(of: k('eidNext'), matching: find.byType(Container)).first);
      expect(r.left, 16);
      expect(r.right, 344);
      expect(t.takeException(), isNull);
      for (final x in ['eidStat-kept', 'eidStat-owe', 'eidStat-nights', 'eidSend']) {
        final b = t.getRect(k(x));
        expect(b.left >= 16 && b.right <= 344, isTrue, reason: x);
      }
      expect(t.getRect(k('eidSend')).height >= 44, isTrue);
    });
  });

  group('Fast until sunset (A · A quiet second button)', () {
    const six = {'ramAfter': {'pick': 'six', 'cal': '2027-02-08'}};
    test('offered on a Shawwal day after Eid, from dawn until an hour before sunset, while fewer than six are kept', () async {
      final s = await store(more: six);
      expect(s.ramSunnaDay(at(3, 9, 12)), isNull, reason: 'never on Eid');
      final d = s.ramTimesAt(at(3, 12, 12));
      expect(s.ramSunnaDay(d.dawn - 60000), isNull, reason: 'not before dawn');
      expect(s.ramSunnaDay(d.iftar - H + 60000), isNull, reason: 'not in the last hour');
      final o = s.ramSunnaDay(at(3, 12, 12))!;
      expect((o.six, o.n), (true, 0));
      expect(s.ramSunnaDay(at(4, 8, 12)), isNull, reason: 'Shawwal is over');
      s.ramAfterSet('plan', '2027-02-08');
      expect(s.ramSunnaDay(at(3, 12, 12)), isNull);
      s.ramAfterSet('six', '2027-02-08');
      s.ramOn = false;
      expect(s.ramSunnaDay(at(3, 12, 12)), isNull);
    });

    test('Monday and Thursday: only on those days, in any month', () async {
      final s = await store(more: {'ramAfter': {'pick': 'mt', 'cal': '2027-02-08'}});
      expect(s.ramSunnaDay(at(3, 15, 12))!.six, isFalse, reason: 'a Monday');
      expect(s.ramSunnaDay(at(3, 11, 12)), isNotNull, reason: 'a Thursday');
      expect(s.ramSunnaDay(at(3, 12, 12)), isNull, reason: 'a Friday');
      expect(s.ramSunnaDay(DateTime(2027, 6, 14, 12).millisecondsSinceEpoch), isNotNull, reason: 'until you stop');
    });

    test('it runs from dawn and keeps itself at sunset; the day counts one of six and is not offered again', () async {
      final s = await store(more: six);
      final now = at(3, 12, 10), d = s.ramTimesAt(now);
      s.sunnaStart(now);
      expect((s.cur!.planId, s.cur!.start), ('sunna', d.dawn));
      expect(s.cur!.goalH, closeTo(d.goalH, 1e-9));
      s.ramTick(d.iftar + 30000);
      expect(s.cur, isNull);
      expect(s.ramChime, isTrue);
      expect(s.fasts.single.plan, 'sunna');
      expect(s.ramSixCount(s.ramShawwalOf(now)!), 1);
      expect(s.ramSunnaDay(at(3, 12, 12)), isNull, reason: 'one a day');
      expect(s.ramSunnaDay(at(3, 13, 12))!.n, 1);
      s.ramMade = {'2027-02-17': '2027-03-13'};
      expect(s.ramSixCount(s.ramShawwalOf(now)!), 2, reason: 'a day made up in Shawwal counts too');
    });

    test('an everyday fast running since the night is kept as it stood at dawn; one begun after dawn runs on to sunset', () async {
      final s = await store(more: six);
      final now = at(3, 12, 10), d = s.ramTimesAt(now);
      s.cur = CurFast(start: at(3, 11, 20), goalH: 16, planId: '16');
      s.sunnaStart(now);
      expect(s.fasts.single.end, d.dawn);
      expect(s.fasts.single.plan, '16');
      expect(s.cur!.start, d.dawn);
      final b = await store(more: six);
      b.cur = CurFast(start: d.dawn + H, goalH: 16, planId: '16');
      b.sunnaStart(now);
      expect(b.fasts, isEmpty);
      expect(b.cur!.start, d.dawn + H);
      expect(b.cur!.start + (b.cur!.goalH * H).round(), d.iftar);
    });

    testWidgets('Today: the quiet button under Start; a tap starts the sunset fast; 中文 on a 360 pt phone fits', (t) async {
      final s = await open(t, at(3, 12, 10), more: six);
      expect(k('sunnaGo'), findsOneWidget);
      expect(find.text('Fast until sunset · Shawwal 1 of 6'), findsOneWidget);
      expect(k('act'), findsOneWidget, reason: 'Start fast stays');
      await t.tap(k('sunnaGo'));
      await settle(t);
      expect(s.cur!.planId, 'sunna');
      expect(k('sunnaGo'), findsNothing);
      expect(find.text('Iftar in'), findsOneWidget);

      await open(t, at(3, 12, 10), more: six, zh: true, w: 360);
      expect(find.text('斋戒到日落 · 闪瓦勒月 1/6'), findsOneWidget);
      final r = t.getRect(k('sunnaGo'));
      expect(r.left >= 16 && r.right <= 344 && r.height >= 44, isTrue, reason: '$r');
      expect(t.takeException(), isNull);
    });

    testWidgets('Days counts the six, through Shawwal only', (t) async {
      final s0 = await store(more: six);
      final d = s0.ramTimesAt(at(3, 12, 12));
      final kept = {'id': 'f1', 'start': d.dawn, 'end': d.iftar, 'goalH': d.goalH, 'plan': 'sunna'};
      await open(t, at(3, 20, 12), more: {...six, 'fasts': [kept]});
      await t.tap(k('tab1'));
      await settle(t);
      expect(k('shawwalCard'), findsOneWidget);
      expect(find.text('1 of 6'), findsOneWidget);
      expect(find.text('Any day until Apr 7. Only you can see this.'), findsOneWidget);
      await open(t, at(4, 20, 12), more: {...six, 'fasts': [kept]});
      await t.tap(k('tab1'));
      await settle(t);
      expect(k('shawwalCard'), findsNothing);
    });
  });

  group('Days after Ramadan (Tengbo picked "B · Night-blue days", 10 Dec 2026)', () {
    Map<String, dynamic> ram(Store s0, int d) {
      final x = s0.ramTimesAt(at(3, d, 12));
      return {'id': 'r${x.iftar}', 'start': x.dawn, 'end': x.iftar, 'goalH': x.goalH, 'plan': 'ramadan'};
    }

    DayDisc disc(WidgetTester t, String day) =>
        t.widget<CustomPaint>(find.descendant(of: k('day-$day'), matching: find.byWidgetPredicate((w) => w is CustomPaint && w.painter is DayDisc))).painter as DayDisc;

    testWidgets('a day kept only by a Ramadan or sunset fast is night blue in the calendar; an everyday goal stays gold', (t) async {
      // the calendar opens on this month, so the fasts end today (ids that no cleanup touches)
      final now = DateTime.now().millisecondsSinceEpoch, today = dayKey(now);
      Map<String, dynamic> f(String plan) => {'id': 'x$plan', 'start': now - 9 * 3600000 - 60000, 'end': now - 60000, 'goalH': 9, 'plan': plan};
      await open(t, now, more: {'ramOn': false, 'fasts': [f('ramadan')]});
      await t.tap(k('tab1'));
      await settle(t);
      expect(disc(t, today).tint, const Color(0xFF1F2A5C));
      expect(find.text('Ramadan'), findsOneWidget, reason: 'the legend');
      expect(find.textContaining('everyday fasts'), findsOneWidget);
      await open(t, now, more: {'ramOn': false, 'fasts': [f('sunna')], 'theme': 'dark'});
      await t.tap(k('tab1'));
      await settle(t);
      expect(disc(t, today).tint, const Color(0xFF3A4C96), reason: 'a little lighter on a dark card');
      await open(t, now, more: {'ramOn': false, 'fasts': [f('16')..['goalH'] = 9]});
      await t.tap(k('tab1'));
      await settle(t);
      expect(disc(t, today).tint, isNot(const Color(0xFF1F2A5C)));
      expect(find.text('Ramadan'), findsNothing);
      expect(find.textContaining('everyday fasts'), findsNothing);
      expect(k('ramLine'), findsNothing);
    });

    testWidgets('the totals are everyday fasts, and the last Ramadan has its own line', (t) async {
      final s0 = await store();
      final every = {'id': 'f9', 'start': at(3, 14, 20), 'end': at(3, 15, 12), 'goalH': 16, 'plan': '16'};
      final more = {'ramOn': false, 'fasts': [ram(s0, 1), ram(s0, 2), every], 'ramOff': ['2027-02-16']};
      await open(t, at(3, 20, 12), more: more);
      await t.tap(k('tab1'));
      await settle(t);
      expect(find.text('Ramadan 1448 · 2 days kept, 1 to make up'), findsOneWidget);
      expect(find.descendant(of: k('stFasts'), matching: find.text('1', findRichText: true)), findsOneWidget, reason: 'one everyday fast');
      // 中文 on a narrow phone
      await open(t, at(3, 20, 12), more: more, zh: true, w: 360);
      await t.tap(k('tab1'));
      await settle(t);
      expect(find.text('1448 年斋月 · 守斋 2 天，待补 1 天'), findsOneWidget);
      final r = t.getRect(k('ramLine'));
      expect(r.height >= 44 && r.left >= 16 && r.right <= 344, isTrue, reason: '$r');
      expect(t.takeException(), isNull);
    });
  });

  group('Me', () {
    testWidgets('After Ramadan through Shawwal, gone after it unless Monday and Thursday carries on', (t) async {
      await open(t, at(3, 20, 12));
      await t.tap(k('tab3'));
      await settle(t);
      expect(k('me-after'), findsOneWidget);
      expect(find.text('Not decided'), findsOneWidget);
      await t.tap(k('me-after'));
      await settle(t);
      await t.tap(k('afterGo'));
      await settle(t);
      expect(find.text('Six days'), findsOneWidget);
    });

    testWidgets('after Shawwal the row stays only for Monday and Thursday', (t) async {
      await open(t, at(4, 20, 12), more: {'ramAfter': {'pick': 'six', 'cal': '2027-02-08'}});
      await t.tap(k('tab3'));
      await settle(t);
      expect(k('me-after'), findsNothing);
    });

    testWidgets('Monday and Thursday keeps the row after Shawwal, without the six days in its sheet', (t) async {
      await open(t, at(4, 20, 12), more: {'ramAfter': {'pick': 'mt', 'cal': '2027-02-08'}});
      await t.tap(k('tab3'));
      await settle(t);
      expect(find.text('Mon and Thu'), findsOneWidget);
      await t.tap(k('me-after'));
      await settle(t);
      expect(k('after-six'), findsNothing);
      expect(k('after-mt'), findsOneWidget);
    });
  });
}
