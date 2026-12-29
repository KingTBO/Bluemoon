// Bluemoon's Days since 0.340.0 (Tengbo, 2026-12-29: "let's update everything that we have done for 轻伴 with the today
// page and days page and bring it to bluemoon", and for the weight: "Bluemoon follow the same with the 轻伴 on the weight
// card"). It is 轻伴's page of 0.332 (test/qingban_days_test.dart holds its sums, colours and limits) in English, in
// Instrument Sans, on the same sky as Today. What is Bluemoon's own is held here: no 农历 and nothing of the season, the
// words, pounds, its row to import on the first-day card, the widget's steps on Android, and Reduce Motion, Care mode and
// three phones in both languages.
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/screens/days.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'me_test.dart' show step, k, r;
import 'qingban_days_test.dart' as qb;
import 'qingban_days_test.dart' show txt, see, tapTile;
import 'qingban_first_day_test.dart' show rows, tapKey;

/// Every word on the page: nothing cut short, nothing past the page's margins.
void uncut(WidgetTester t, double w, String what) {
  for (final e in find.descendant(of: k('daysScroll'), matching: find.byType(RichText)).evaluate()) {
    final p = e.renderObject! as RenderParagraph;
    if (p.size.isEmpty) continue;
    final box = MatrixUtils.transformRect(p.getTransformTo(null), Offset.zero & p.size);
    if (box.bottom < 0 || box.top > 932) continue;
    expect(p.didExceedMaxLines, isFalse, reason: '$what: cut: ${p.text.toPlainText()}');
    expect(box.left >= 8 && box.right <= w - 8, isTrue, reason: '$what: at the edge: ${p.text.toPlainText()} $box');
  }
}

void main() {
  // the words are measured in the app's own letters: the tests' font draws every letter as wide as it is tall
  setUpAll(() async {
    final f = FontLoader(kFont)
      ..addFont(rootBundle.load('assets/fonts/InstrumentSans-Regular.ttf'));
    await f.load();
  });
  final widgets0 = DaysFirst.widgets;
  tearDown(() {
    editionOverride = null;
    newDaysOn = true;
    newDaysAll = true;
    DaysFirst.widgets = widgets0;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
  });

  testWidgets('the top: a greeting, the day with Bluemoon and the date, the hours and the fasts on the sky', (t) async {
    final s = await qb.openDays(t, china: false, name: 'Maya');
    expect(isChina, isFalse);
    expect(newDays, isTrue);
    expect(txt(t, 'daysHello'), 'Good evening, Maya');
    expect(txt(t, 'daysHelloSub'), 'Day 30 with Bluemoon · Dec 26');
    expect(find.text('Total fasted'), findsOneWidget);
    expect(find.text('Fasts'), findsOneWidget);
    expect(find.descendant(of: k('stFasts'), matching: find.text('${s.fasts.length}')), findsOneWidget);
    expect(k('daysSky'), findsOneWidget);
    expect(k('stAvg'), findsNothing, reason: 'the page before');
    expect(find.textContaining('streak'), findsNothing, reason: 'the days in a row stay on Today');
  });

  testWidgets('nothing of 轻伴\'s own: no 农历, no season', (t) async {
    for (final at in [qb.at0, DateTime(2027, 2, 20, 13, 10)]) {
      for (final lang in ['en', 'zh']) {
        await qb.openDays(t, at: at, china: false, lang: lang);
        expect(k('lunar'), findsNothing);
        expect(k('calLunar'), findsNothing);
        expect(find.textContaining('农历'), findsNothing);
        expect(find.textContaining('轻伴'), lang == 'zh' ? anything : findsNothing);
        expect(k('springCal'), findsNothing);
        expect(find.textContaining('节后'), findsNothing);
      }
    }
  });

  testWidgets('fat burning, the average and the weight open where they stand, in English', (t) async {
    await qb.openDays(t, china: false, reduce: true);
    for (final (id, name) in [('burn', 'Fat burning'), ('avg', 'Average fast'), ('weight', 'Weight')]) {
      expect(find.descendant(of: k('tile-$id'), matching: find.text(name)), findsOneWidget);
      await tapTile(t, id);
      expect(k('tileMore-$id'), findsOneWidget);
      uncut(t, 393, id);
      await tapTile(t, id);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('the weight in pounds, as 轻伴\'s: kept when asked, and no word that judges it', (t) async {
    final s = await qb.openDays(t, china: false, reduce: true, body: {...qb.weight, 'unit': 'lb'});
    await tapTile(t, 'weight');
    expect(find.textContaining('lb'), findsWidgets);
    expect(dayKey(s.weights.last.t), isNot('2026-12-26'), reason: 'nothing kept today yet');
    await tapKey(t, 'scaleAdd');
    await tapKey(t, 'scaleSave');
    expect(dayKey(s.weights.last.t), '2026-12-26');
    for (final w in ['lost', 'to go', 'goal', 'trend', 'since']) {
      expect(find.descendant(of: k('tile-weight'), matching: find.textContaining(w)), findsNothing, reason: w);
    }
    await step(t, 5000); // the cloud save's own timer
  });

  testWidgets('Care mode: no fat burning, no weight, no cheat day, no stages', (t) async {
    await qb.openDays(t, china: false, care: true);
    expect(k('tile-avg'), findsOneWidget);
    expect(k('tile-burn'), findsNothing);
    expect(k('tile-weight'), findsNothing);
    expect(find.text('Cheat day'), findsNothing);
    expect(k('ddStages-d26'), findsNothing);
  });

  testWidgets('the chosen day: large, with its weekday, and its fast as a line of time that opens to be edited', (t) async {
    await qb.openDays(t, china: false);
    expect(txt(t, 'calDay'), '26');
    expect(txt(t, 'calWeekday'), 'Saturday · Today');
    await see(t, 'day-2026-12-22');
    await t.tap(k('day-2026-12-22'));
    await step(t, 800);
    expect(txt(t, 'calDay'), '22');
    await see(t, 'dd-d22');
    expect(find.text('Goal reached · goal 16 h · +2 h'), findsOneWidget);
    expect(find.descendant(of: k('ddStages-d22'), matching: find.text('Fat burning speeds up')), findsOneWidget);
    await t.tap(k('dd-d22'));
    await step(t, 900);
    expect(find.text('Edit fast'), findsOneWidget);
  });

  testWidgets('an early end is said kindly, and a day without a fast offers to add one', (t) async {
    await qb.openDays(t, china: false);
    await see(t, 'day-2026-12-24');
    await t.tap(k('day-2026-12-24'));
    await step(t, 800);
    await see(t, 'dd-d24');
    expect(find.text('Ended early · goal 16 h'), findsOneWidget);
    expect(k('ddMark-d24'), findsNothing);
    await see(t, 'day-2026-12-23');
    await t.tap(k('day-2026-12-23'));
    await step(t, 800);
    await see(t, 'dayNote');
    expect(txt(t, 'dayNote'), 'No fast on this day');
    expect(k('addDay'), findsOneWidget);
  });

  testWidgets('while a fast runs today has nothing to add', (t) async {
    final now = DateTime(2026, 12, 27, 10, 5).millisecondsSinceEpoch;
    await qb.openDays(t, at: DateTime(2026, 12, 27, 10, 5), china: false, cur: {'start': now - 5 * H, 'goalH': 16, 'planId': '16'});
    await see(t, 'dayNote');
    expect(txt(t, 'dayNote'), 'Fasting now. It’s logged when it ends.');
    expect(k('addDay'), findsNothing);
  });

  testWidgets('New Year, 00:20: yesterday\'s fast is in last month and last year, one arrow back', (t) async {
    final end = DateTime(2026, 12, 31, 12).millisecondsSinceEpoch;
    await qb.openDays(t, at: DateTime(2027, 1, 1, 0, 20), china: false, fasts: [
      {'id': 'y', 'start': end - 16 * H, 'end': end, 'goalH': 16, 'plan': '16'},
    ]);
    expect(txt(t, 'calDay'), '1');
    await see(t, 'calPrev');
    await t.tap(k('calPrev'));
    await step(t, 1000);
    await see(t, 'day-2026-12-31');
    await t.tap(k('day-2026-12-31'));
    await step(t, 800);
    expect(txt(t, 'calDay'), '31');
    await see(t, 'dd-y');
    expect(find.text('Goal reached · goal 16 h'), findsOneWidget);
  });

  group('before a first fast', () {
    testWidgets('one card in place of the made-up week, with Bluemoon\'s own row to import', (t) async {
      DaysFirst.widgets = () => true;
      await qb.openDays(t, fasts: const [], china: false, signed: false, name: null);
      expect(k('firstUse'), findsNothing);
      expect(find.text('Example'), findsNothing);
      expect(txt(t, 'daysHello'), 'Good evening');
      expect(find.text('Take a look around'), findsOneWidget);
      expect(txt(t, 'firstLead'), 'Ready now, no fast needed.');
      expect(rows(t), ['orb', 'sky', 'widget', 'body', 'friends', 'account', 'import']);
      await tapKey(t, 'goToday');
      expect(k('todayPull').hitTestable(), findsOneWidget);
    });

    testWidgets('the row to import opens it; once a fast runs Start goes and the row stays', (t) async {
      final now = qb.at0.millisecondsSinceEpoch;
      await qb.openDays(t, fasts: const [], china: false, cur: {'start': now - 2 * H, 'goalH': 16, 'planId': '16'});
      expect(txt(t, 'firstLead'), 'Try these while you fast.');
      expect(k('goToday'), findsNothing);
      await tapKey(t, 'firstRow_import');
      expect(k('impChoose'), findsOneWidget);
    });

    testWidgets('it leaves once a fast is finished, an early end too', (t) async {
      await qb.openDays(t, china: false, fasts: [qb.month().firstWhere((f) => f['id'] == 'd24')]);
      expect(k('firstLook'), findsNothing);
      expect(k('daysTotals'), findsOneWidget);
    });

    test('the widget\'s steps by the phone', () {
      final a = DaysFirst.widgetSteps(0, zh: false, android: true), i = DaysFirst.widgetSteps(26, zh: false);
      expect(a.join(), isNot(contains('Edit')));
      expect(a.join(), contains('Bluemoon'));
      expect(i.join(), contains('Edit'));
      expect(i.join(), contains('Bluemoon'));
      expect(DaysFirst.widgetSteps(17, zh: false).join(), isNot(contains('Edit')));
      expect(DaysFirst.widgetSteps(0, android: true).join(), contains('轻伴'));
    });
  });

  for (final lang in ['en', 'zh']) {
    for (final size in const [Size(360, 780), Size(412, 915), Size(430, 932)]) {
      for (final at in [qb.at0, qb.noon0]) {
        testWidgets('$lang ${size.width.toInt()}, ${at == qb.at0 ? 'night' : 'day'}: 16 points at the sides, nothing cut, a day is 44 points', (t) async {
          final w = size.width;
          await qb.openDays(t, at: at, china: false, lang: lang, size: size, reduce: true, name: 'Maximiliana');
          uncut(t, w, 'top');
          for (final id in ['burn', 'avg', 'weight']) {
            await see(t, 'tile-$id');
            final b = r(t, 'tile-$id');
            expect(b.left, greaterThanOrEqualTo(16 - .5), reason: id);
            expect(b.right, lessThanOrEqualTo(w - 16 + .5), reason: id);
            expect(b.height, greaterThanOrEqualTo(44));
          }
          await see(t, 'day-2026-12-26');
          final d = r(t, 'day-2026-12-26');
          expect(d.height, greaterThanOrEqualTo(44 - .01));
          expect(d.width, greaterThanOrEqualTo(44 - .01));
          uncut(t, w, 'calendar');
          await see(t, 'dd-d26');
          uncut(t, w, 'the day');
          // the empty page too
          await qb.openDays(t, at: at, china: false, lang: lang, size: size, reduce: true, fasts: const [], signed: false);
          uncut(t, w, 'first day');
          for (final id in rows(t)) {
            expect(r(t, 'firstRow_$id').height, greaterThanOrEqualTo(44), reason: id);
          }
          expect(t.takeException(), isNull);
        });
      }
    }
  }
}
