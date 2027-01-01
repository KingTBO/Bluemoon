// Moons on the phone (0.187.0, step 3 of 7), the web app's Moons (0.115.0): in Ramadan mode the Days tab becomes Moons,
// a month of evening moons with a ring for each day (gold = kept, gold with a dot = made up, dashed = not fasting),
// three counts, ✦ on the odd nights of the last ten, a "?" day 30 that asks about Eid, and the days to make up.
// Run with TZ=Europe/Oslo (as CI does). Ramadan 1448 = 8 February to 8 March 2027 (29 days), so 20 February is day 13.
import 'dart:convert';

import 'package:fasting_app/core/ramadan.dart' show ramadanOn;
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/today.dart';
import 'package:fasting_app/state/ram.dart';
import 'package:fasting_app/state/store.dart';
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

/// Opens the second tab at [now], with the days before it filled the way the app fills them.
Future<Store> moons(WidgetTester t, int now, {Map<String, dynamic> more = const {}, Size size = const Size(412, 915), void Function(Store s)? before}) async {
  TodayScreen.clock = () => now;
  final s = await store(more: more);
  s.ramNext = '2027-02-08'; // the app has been open since day 1
  s.ramTick(now);
  before?.call(s);
  await t.binding.setSurfaceSize(size);
  await t.pumpWidget(App(store: s));
  await settle(t);
  await t.tap(k('tab1'));
  await settle(t);
  return s;
}

String tile(WidgetTester t, String m) => t.widgetList<Text>(find.descendant(of: k('moTile-$m'), matching: find.byType(Text))).first.data!;

void main() {
  // Ramadan mode is switched off for the launch (0.269.0); these tests keep it working for when it comes back
  setUpAll(() => ramadanOn = true);
  tearDownAll(() => ramadanOn = false);
  tearDown(() => TodayScreen.clock = Now.ms);

  group('pretend days never pile up beside real fasts (Tengbo\'s Days, 10 Dec 2026)', () {
    int d26(int m, int d, int h, [int min = 0]) => DateTime(2026, m, d, h, min).millisecondsSinceEpoch;
    Map<String, dynamic> real(int m, int d) => {'id': 'f$m$d', 'start': d26(m, d - 1, 20), 'end': d26(m, d, 14), 'goalH': 18, 'plan': '18'};

    test('the preview fills nothing before the day it was switched on, even with an old ramNext', () async {
      final now = d26(12, 9, 20);
      final s = await store(more: {
        'ramNext': '2026-11-28', // left by the web app's preview
        'fasts': [for (var d = 28; d <= 30; d++) real(11, d), for (var d = 1; d <= 9; d++) real(12, d)],
      });
      s.setRamPreview(13, now);
      s.ramTick(now);
      final pretend = [for (final f in s.fasts) if (f.plan == 'ramadan') dayKey(f.end!)];
      expect(pretend, isEmpty, reason: 'today has a real fast too, so not even today is filled');
      expect(s.fasts.length, 12);
    });

    test('a day of a real Ramadan that an everyday fast already covers is not marked kept beside it', () async {
      final s = await store(more: {
        'ramNext': '2027-02-18',
        'fasts': [
          {'id': 'e1', 'start': at(2, 18, 4), 'end': at(2, 18, 20), 'goalH': 16, 'plan': '16'},
        ],
      });
      s.ramTick(at(2, 20, 12));
      expect(s.ramKept('2027-02-18'), isFalse);
      expect(s.ramKept('2027-02-19'), isTrue, reason: 'a day the app was closed still marks itself kept');
    });

    test('what a preview left behind goes once Ramadan mode is off, with tombstones; real seasons stay', () async {
      final now = d26(12, 10, 1, 19);
      final s = await store(more: {
        'ramOn': false,
        'ramNext': '2026-12-10',
        'fasts': [
          for (var d = 1; d <= 9; d++) real(12, d),
          for (var d = 1; d <= 9; d++) {'id': 'r${d26(12, d, 15, 17)}', 'start': d26(12, d, 6, 40), 'end': d26(12, d, 15, 17), 'goalH': 8.6, 'plan': 'ramadan'},
          {'id': 'r1', 'start': DateTime(2026, 3, 1, 5).millisecondsSinceEpoch, 'end': DateTime(2026, 3, 1, 18).millisecondsSinceEpoch, 'goalH': 13, 'plan': 'ramadan'},
        ],
      });
      expect(s.ramTick(now), isTrue);
      expect([for (final f in s.fasts) f.id], [for (var d = 1; d <= 9; d++) 'f12$d', 'r1'], reason: 'Ramadan 1447 (March 2026) is real and stays');
      expect(s.del, hasLength(9));
      expect(s.ramTick(now), isFalse, reason: 'once healed, nothing more to do');
    });

    test('turning Ramadan mode off in Me ends the preview and takes its pretend days away', () async {
      final s = await store(more: {'ramNext': null});
      final on = d26(12, 9, 20);
      s.setRamPreview(1, d26(12, 7, 20));
      s.ramTick(d26(12, 7, 20));
      s.ramTick(on);
      expect(s.fasts.where((f) => f.plan == 'ramadan'), hasLength(3), reason: 'days 1 to 3 kept, from the day it was switched on');
      s.ramSetOn(false, on);
      expect(s.ramPreview, isNull);
      expect(s.fasts.where((f) => f.plan == 'ramadan'), isEmpty);
    });
  });

  group('the preview\'s demo month (Tengbo, 11 Dec 2026: "demo data when its day 13, day 29")', () {
    int d26(int m, int d, int h, [int min = 0]) => DateTime(2026, m, d, h, min).millisecondsSinceEpoch;
    Map<String, dynamic> real(int m, int d) => {'id': 'f$m$d', 'start': d26(m, d - 1, 20), 'end': d26(m, d, 14), 'goalH': 18, 'plan': '18'};

    test('day 13: the twelve days before read as kept, day 6 as not fasting; nothing is written and nothing syncs', () async {
      final now = d26(12, 11, 12);
      final s = await store(more: {'fasts': [for (var d = 1; d <= 11; d++) real(12, d)]});
      s.setRamPreview(13, now);
      s.ramTick(now);
      final p = s.ramPreview!;
      expect(p, '2026-11-29');
      final marks = [for (var i = 0; i < 14; i++) s.ramMark(addDays(p, i))];
      expect(marks, [for (var n = 1; n <= 14; n++) n == 6 ? 'rest' : (n < 13 ? 'kept' : '')]);
      expect(s.ramOwed, ['2026-12-04']);
      expect(s.fasts.where((f) => f.plan == 'ramadan'), isEmpty, reason: 'no pretend fast beside the real ones');
      expect(s.fasts, hasLength(11));
      final j = s.cloudJson();
      expect(j['ramOff'], isEmpty, reason: 'the backup never gets the demo');
      expect((j['fasts'] as List).length, 11);
      // after a restart the demo is still there
      final back = Store();
      await back.load();
      expect(back.ramMark(addDays(p, 0)), 'kept');
      expect(back.ramMark(addDays(p, 5)), 'rest');
    });

    test('day 29 and Eid fill the month the same way; switching days and ending the preview leave nothing behind', () async {
      final now = d26(12, 11, 12);
      final s = await store();
      s.setRamPreview(13, now);
      s.setRamPreview(29, now);
      final p = s.ramPreview!;
      expect([for (var i = 0; i < 28; i++) s.ramMark(addDays(p, i))].where((m) => m == 'kept'), hasLength(27));
      expect(s.ramOff, [addDays(p, 5)], reason: 'only this month\'s day 6: the day 13 month left nothing');
      s.setRamPreview(1, now);
      expect(s.ramOff, isEmpty, reason: 'day 1 has nothing before it');
      expect(s.ramMark(s.ramPreview!), '');
      s.setRamPreview(31, now);
      final tl = s.ramTally(s.ramEidOf(now)!);
      expect((tl.kept, tl.owe), (29, 1));
      s.setRamPreview(null, now);
      expect(s.ramOff, isEmpty);
      expect(s.ramDemoTo, isNull);
      expect(s.fasts, isEmpty);
      final back = Store();
      await back.load();
      expect(back.ramDemoTo, isNull);
    });

    testWidgets('Moons on day 13 of the preview: 11 kept, 1 not fasting, today waiting', (t) async {
      final now = d26(12, 11, 12);
      TodayScreen.clock = () => now;
      final s = await store(more: {'ramNext': null});
      s.setRamPreview(13, now);
      s.ramTick(now);
      await t.binding.setSurfaceSize(const Size(412, 915));
      await t.pumpWidget(App(store: s));
      await settle(t);
      await t.tap(k('tab1'));
      await settle(t);
      expect(k('moons'), findsOneWidget);
      expect(tile(t, 'kept'), '11');
      expect(tile(t, 'rest'), '1');
      expect(t.takeException(), isNull);
      await t.binding.setSurfaceSize(null);
    });
  });

  group('your own fast keeps running behind the preview (Tengbo, 10 Dec 2026)', () {
    int d26(int m, int d, int h, [int min = 0]) => DateTime(2026, m, d, h, min).millisecondsSinceEpoch;

    test('the preview parks a running fast, Ramadan runs, and switching the preview off brings it back as it was', () async {
      final start = d26(12, 9, 20);
      final s = await store(more: {'ramNext': null, 'cur': {'start': start, 'goalH': 16, 'planId': '16'}});
      final night = d26(12, 10, 1, 48);
      s.setRamPreview(13, night);
      s.ramTick(night);
      expect(s.cur, isNull, reason: 'at night in Ramadan mode nothing runs on Today');
      expect(s.ramParked?.start, start);
      expect(s.fasts, isEmpty, reason: 'the fast is not saved or cut short');
      // it stays parked across a restart
      final again = Store();
      await again.load();
      expect(again.ramParked?.start, start);
      // dawn starts the pretend Ramadan day
      final day = d26(12, 10, 10);
      s.ramTick(day);
      expect(s.cur?.planId, 'ramadan');
      expect(s.ramParked?.start, start);
      // preview off: the Ramadan day goes, the fast is back from its own start
      s.setRamPreview(null, day + 60000);
      s.ramTick(day + 60000);
      expect(s.cur?.planId, '16');
      expect(s.cur?.start, start);
      expect(s.ramParked, isNull);
      expect(s.fasts, isEmpty);
    });

    test('turning Ramadan mode off in Me brings the parked fast back too', () async {
      final start = d26(12, 9, 20);
      final s = await store(more: {'ramNext': null, 'cur': {'start': start, 'goalH': 18, 'planId': '18'}});
      final day = d26(12, 10, 11);
      s.setRamPreview(1, day);
      s.ramTick(day);
      expect(s.cur?.planId, 'ramadan');
      s.ramSetOn(false, day + 60000);
      s.ramTick(day + 60000);
      expect((s.cur?.planId, s.cur?.start, s.cur?.goalH), ('18', start, 18.0));
    });

    test('in a real Ramadan the running fast is saved as it stands, as before', () async {
      final start = at(2, 19, 20);
      final s = await store(more: {'cur': {'start': start, 'goalH': 16, 'planId': '16'}});
      s.ramTick(at(2, 20, 10));
      expect(s.ramParked, isNull);
      expect(s.cur?.planId, 'ramadan');
      expect(s.fasts.single.start, start);
    });
  });

  group('the rules', () {
    test('the season, its year, and the day before it begins', () async {
      final s = await store();
      final ss = s.ramSeasonNow(at(2, 20, 12))!;
      expect((ss.start, ss.days, ss.n), ('2027-02-08', 29, 13));
      expect(s.ramYear(ss.cal), 1448);
      expect(s.ramSeasonNow(at(2, 7, 12))!.n, 0, reason: 'the eve shows the month about to begin');
      expect(s.ramSeasonNow(at(1, 20, 12)), isNull);
    });

    test('a day can be changed once its sunset has passed', () async {
      final s = await store(), noon = at(2, 20, 12);
      expect(s.ramSettable('2027-02-19', noon), isTrue);
      expect(s.ramSettable('2027-02-20', noon), isFalse, reason: 'today marks itself at sunset');
      expect(s.ramSettable('2027-02-21', noon), isFalse);
      expect(s.ramSettable('2027-02-20', s.ramTimesOf('2027-02-20').iftar + 1000), isTrue);
    });

    test('kept, not fasting, made up, and back', () async {
      final s = await store(more: {'ramNext': '2027-02-08'}), noon = at(2, 20, 12);
      s.ramTick(noon);
      const d = '2027-02-15';
      expect(s.ramMark(d), 'kept', reason: 'days that passed with the app closed are kept');
      s.ramSet(d, 'rest', noon);
      expect(s.ramMark(d), 'rest');
      expect(s.ramKeptFast(d), isNull, reason: 'its fast leaves the history');
      expect(s.ramOwed, [d]);
      s.ramSet(d, 'made', noon);
      expect(s.ramMark(d), 'made');
      expect(s.ramMade[d], '2027-02-20', reason: 'remembers the day it was made up');
      expect(s.ramOwed, isEmpty);
      s.ramSet(d, 'kept', noon);
      expect(s.ramMark(d), 'kept');
      expect(s.ramKeptFast(d), isNotNull, reason: 'dawn to iftar comes back');
      expect(s.ramOff, isEmpty);
      expect(s.ramMade, isEmpty);
    });

    test('marking today "not fasting" after sunset ends nothing that is running', () async {
      final s = await store(), noon = at(2, 20, 12);
      s.ramTick(noon);
      final eve = s.ramTimesOf('2027-02-20').iftar + 60000;
      s.ramTick(eve);
      s.ramSet('2027-02-20', 'rest', eve);
      expect(s.ramMark('2027-02-20'), 'rest');
      expect(s.cur, isNull);
    });

    test('made up from the list', () async {
      final s = await store(
        more: {
          'ramOff': ['2027-02-10', '2027-02-11'],
        },
      );
      expect(s.ramOwed, ['2027-02-10', '2027-02-11']);
      s.ramMadeUp('2027-02-10', at(3, 20, 12));
      expect(s.ramOwed, ['2027-02-11']);
      expect(s.ramMade['2027-02-10'], '2027-03-20');
      s.ramMadeUp('2027-02-12', at(3, 20, 12));
      expect(s.ramMade.containsKey('2027-02-12'), isFalse, reason: 'only days that were missed');
    });
  });

  group('the Moons tab', () {
    testWidgets('the Days tab becomes Moons in Ramadan, and back to Days after', (t) async {
      await moons(t, at(2, 20, 12));
      expect(find.text('Moons'), findsWidgets);
      expect(k('moons'), findsOneWidget);
      expect(find.text('Ramadan 1448 · Feb 8 to Mar 8'), findsOneWidget);
      // 8 to 19 February kept (12 days), today not yet
      expect(tile(t, 'kept'), '12');
      expect(tile(t, 'rest'), '0');
      expect(tile(t, 'made'), '0');
      // odd nights of the last ten (21, 23, 25, 27, 29)
      expect(find.text('✦'), findsNWidgets(5));
      expect(k('moDay30'), findsOneWidget, reason: '29 days so far: day 30 waits for the Eid question');

      TodayScreen.clock = () => at(3, 20, 12);
      await t.pumpWidget(App(store: await store()));
      await settle(t);
      expect(find.text('Days'), findsWidgets);
      expect(find.text('Moons'), findsNothing);
    });

    testWidgets('tap a day: Not fasting, then Made up', (t) async {
      final s = await moons(t, at(2, 20, 12));
      await t.tap(k('moDay-2027-02-15'));
      await settle(t);
      expect(find.text('Day 8 · Monday, February 15'), findsOneWidget);
      await t.tap(k('moSet-rest'));
      await settle(t);
      expect(s.ramMark('2027-02-15'), 'rest');
      await t.tap(find.text('Done'));
      await settle(t);
      expect(tile(t, 'kept'), '11');
      expect(tile(t, 'rest'), '1');
      expect(find.descendant(of: k('moOwed'), matching: find.text('1')), findsOneWidget);
      await t.tap(k('moOwed'));
      await settle(t);
      await t.tap(k('moMade-2027-02-15'));
      await settle(t);
      expect(s.ramMark('2027-02-15'), 'made');
      expect(k('moNone'), findsOneWidget);
    });

    testWidgets('today and the days ahead cannot be changed yet', (t) async {
      final s = await moons(t, at(2, 20, 12));
      await t.tap(k('moDay-2027-02-20'));
      await settle(t);
      expect(find.text('Today marks itself at sunset.'), findsOneWidget);
      expect(k('moSet-rest'), findsNothing);
      await t.tap(find.text('Done'));
      await settle(t);
      await t.tap(k('moDay-2027-02-25'));
      await settle(t);
      expect(find.text('This day hasn’t come yet.'), findsOneWidget);
      expect(s.ramMark('2027-02-25'), '');
    });

    testWidgets('day 30 asks about Eid', (t) async {
      final s = await moons(t, at(3, 7, 20));
      await t.tap(k('moDay30'));
      await settle(t);
      await t.tap(k('eidNo'));
      await settle(t);
      expect(s.ramAdj.eid, {'2027-02-08': 'no'});
      expect(k('moDay30'), findsNothing);
      expect(k('moDay-2027-03-09'), findsOneWidget, reason: 'a 30th day');
    });

    testWidgets('after Ramadan, Me keeps the days to make up', (t) async {
      TodayScreen.clock = () => at(3, 20, 12);
      final s = await store(
        more: {
          'ramOff': ['2027-02-10'],
        },
      );
      await t.binding.setSurfaceSize(const Size(412, 915));
      await t.pumpWidget(App(store: s));
      await settle(t);
      await t.tap(k('tab3'));
      await settle(t);
      expect(k('me-owed'), findsOneWidget);
      await t.tap(k('me-owed'));
      await settle(t);
      await t.tap(k('moMade-2027-02-10'));
      await settle(t);
      expect(s.ramOwed, isEmpty);
    });

    testWidgets('中文', (t) async {
      await moons(t, at(2, 20, 12), more: {'lang': 'zh'});
      expect(find.text('月相'), findsWidgets);
      expect(find.text('已完成'), findsOneWidget);
      expect(find.text('待补天数'), findsOneWidget);
    });

    // the alignment audit (CLAUDE.md): 16 pt margins, seven equal columns, three phone sizes, English and 中文
    for (final sz in const [Size(412, 915), Size(360, 780), Size(430, 932)]) {
      for (final lang in const ['en', 'zh']) {
        testWidgets('aligned: $lang ${sz.width.toInt()}', (t) async {
          await moons(t, at(2, 20, 12), more: {'lang': lang}, size: sz);
          Rect r(String key) => t.getRect(k(key));
          void near(double a, double b, String what) => expect((a - b).abs(), lessThanOrEqualTo(.5), reason: '$what: $a vs $b');
          final w = sz.width;
          near(r('moTitle').left, 16, 'title left');
          near(r('moTile-kept').left, 16, 'first count left');
          near(r('moTile-made').right, w - 16, 'last count right');
          near(r('moTile-kept').width, r('moTile-made').width, 'counts the same width');
          near(r('moCal').left, 16, 'calendar left');
          near(r('moCal').right, w - 16, 'calendar right');
          near(r('moOwed').left, 16, 'make-up row left');
          // 8 Feb 2027 is a Monday: day 1 sits in the first column, day 7 in the last, all the same width
          near(r('moDay-2027-02-08').left, r('moCal').left + 4, 'Monday column');
          near(r('moDay-2027-02-14').right, r('moCal').right - 4, 'Sunday column');
          near(r('moDay-2027-02-08').width, r('moDay-2027-02-14').width, 'equal columns');
          expect(r('moDay-2027-02-08').height, greaterThanOrEqualTo(44), reason: 'tap area');
          expect(t.takeException(), isNull);
        });
      }
    }
  });
}
