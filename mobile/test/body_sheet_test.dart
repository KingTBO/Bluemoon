// "Your body now": the rules of the stages, the sheet Bluemoon had until 0.313 (the fuel picture and the stages of this
// fast in one list; behind newStagesAll since the page per stage came in 0.314.0, test/stage_pages_test.dart), and the
// stage signs round Today's disc (under the old page's curve until 0.311.0; a Ramadan fast keeps that page, without
// signs).
// It stays information: nothing beyond the plan, nothing in Care mode, no numbers read off the picture.
import 'dart:convert';

import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/body_sheet.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/body_signs.dart';
import 'package:fasting_app/ui/fmt.dart';
import 'package:fasting_app/ui/today_dial.dart';
import 'package:fasting_app/ui/today_parts.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/clock.dart';

Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder k(String key) => find.byKey(ValueKey(key));

/// A time as the sheet says it: the clock alone today, with its day on another one ("tomorrow 00:17", "Last night
/// 23:10"). Every clock time a test reads goes through this, so the tests hold at any hour of the day.
String when(int ms, {bool zh = false, bool cap = false}) {
  final now = Now.ms();
  return dayKey(ms) == dayKey(now) ? clockMs(ms) : nearTxt(ms, now, zh, cap: cap);
}

/// Today during a fast that began [inH] hours ago with a goal of [goalH], seen [at] (a Tuesday afternoon unless a
/// test says otherwise, so the sheet's "tomorrow 00:17" and the stages read the same on any day at any hour).
Future<Store> fasting(WidgetTester t, double inH, {double goalH = 16, bool zh = false, bool care = false, bool reduce = false, String? plan, bool lit = false, int wait = 1000, Size size = const Size(412, 915), DateTime? at}) async {
  pinNow(at ?? DateTime(2026, 12, 15, 14), t);
  final now = Now.ms();
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      if (zh) 'lang': 'zh',
      if (care) 'profile': {'fastedBefore': true, 'safety': true},
      'cur': {'start': now - (inH * H).round(), 'goalH': goalH, 'planId': plan ?? '${goalH.round()}', 'nudged': true, if (lit) 'lit': true},
      'fasts': <Object>[],
    }),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(size);
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: reduce);
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await t.pumpWidget(App(store: s));
  await settle(t, wait);
  return s;
}

/// The stage signs round Today's disc (0.311.0): which, and done (1), now (2) or still ahead (0).
List<({String id, double t, int state})> signs(WidgetTester t) => (t.widget<CustomPaint>(k('qbDial')).painter as QbDial).stages;

/// Today's card names the stage now; a tap on it opens the sheet.
Future<void> openBody(WidgetTester t, String stage) async {
  expect(t.widget<Text>(k('qbStage')).data, stage);
  await t.tap(k('qbBody'));
}

void main() {
  group('the rules', () {
    test('the fuel picture is three shares of one whole: the meal first, then the liver’s sugar, and fat growing', () {
      for (var h = 0.0; h <= 72; h += .5) {
        final f = fuelAt(h);
        expect(f.meal + f.sugar + f.fat, closeTo(1, 1e-9), reason: 'at $h h');
        expect(f.meal >= 0 && f.sugar >= 0 && f.fat >= 0, isTrue, reason: 'at $h h');
      }
      expect(fuelAt(1).meal, greaterThan(.7));
      expect(fuelAt(8).meal, lessThan(.02));
      expect(fuelAt(9).sugar, greaterThan(fuelAt(9).fat));
      expect(fuelAt(20).fat, greaterThan(fuelAt(12).fat));
      expect(fuelAt(12).fat, greaterThan(fuelAt(6).fat));
      expect(fuelAt(20).fat, greaterThan(fuelAt(20).sugar));
      // through the points measured in people: about half after a night, about 0.6 at 20 hours, about 0.75 at 44
      expect(fuelAt(12).fat, closeTo(.5, .04));
      expect(fuelAt(20.5).fat, closeTo(.61, .04));
      expect(fuelAt(44.5).fat, closeTo(.76, .04));
      for (var h = 4.0; h < 72; h += 1) {
        expect(fuelAt(h + 1).fat, greaterThanOrEqualTo(fuelAt(h).fat), reason: 'fat never falls back, at $h h');
      }
    });

    test('the clock under the picture: the start, the goal, and steps that keep clear of the goal', () {
      expect(fuelTicks(16, 16), [0, 4, 8, 12, 16]);
      expect(fuelTicks(13, 13), [0, 4, 8, 13]);
      expect(fuelTicks(10, 10), [0, 3, 6, 10]);
      expect(fuelTicks(18, 18), [0, 6, 12, 18]);
      expect(fuelTicks(20, 20), [0, 6, 12, 20]);
      expect(fuelTicks(24, 24), [0, 6, 12, 18, 24]);
      expect(fuelTicks(36, 36), [0, 12, 24, 36]);
      // past the goal the picture runs on to now, and the goal keeps its label
      expect(fuelTicks(16, 17.5), [0, 6, 12, 16]);
      for (final double g in [10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 22, 24, 30, 36]) {
        final tk = fuelTicks(g, g);
        expect(tk.first, 0);
        expect(tk.last, g);
        expect(tk.length, lessThanOrEqualTo(5));
        for (var i = 1; i < tk.length; i++) {
          expect((tk[i] - tk[i - 1]) / g, greaterThan(.14), reason: 'labels of $g h do not touch');
        }
      }
    });

    test('the signs on the curve: every stage after the first that begins before the goal, never one beyond it', () {
      expect(stageMarks(13.3, 16), [(id: 'settle', t: .25, state: 1), (id: 'sugar', t: .5, state: 1), (id: 'switch', t: .75, state: 2)]);
      expect(stageMarks(2, 16).map((m) => m.state), [0, 0, 0]);
      expect(stageMarks(2, 36).map((m) => m.id), ['settle', 'sugar', 'switch', 'fat', 'long']);
      expect(stageMarks(2, 12).map((m) => m.id), ['settle', 'sugar']);
      // past the goal and into a stage the plan never reached: no sign for it
      expect(stageMarks(19, 16).map((m) => m.state), [1, 1, 1]);
    });

    test('a sign keeps 19 from its point on the curve, and above the Start and Finish words at the ends', () {
      for (final double g in [10, 12, 13, 14, 16, 18, 20, 24, 36]) {
        for (final m in stageMarks(0, g)) {
          final at = TrackPainter.signAt(m.t), q = TrackPainter.pt(m.t);
          expect(at.dy + 14, lessThanOrEqualTo(69 + 1e-9), reason: '$g h, ${m.id}: the lit disc and its halo stay above the words');
          expect((at - q).distance, closeTo(19, .01), reason: '$g h, ${m.id}: clear of the marker for now');
          expect(at.dx, inInclusiveRange(16, 326));
        }
      }
      // in the middle of the curve it is straight under its point
      expect(TrackPainter.signAt(.5).dx, TrackPainter.pt(.5).dx);
    });
    test('the flame lights at 12 hours, grows to the goal (or a day), and never on a plan that does not reach it', () {
      expect(flameAt(11.9, 16), isNull);
      expect(flameAt(12, 16), 0);
      expect(flameAt(14, 16), closeTo(.5, 1e-9));
      expect(flameAt(16, 16), 1);
      expect(flameAt(20, 16), 1, reason: 'nothing more past the goal');
      expect(flameAt(18, 36), closeTo(.5, 1e-9), reason: 'full at a day on a long plan');
      expect(flameAt(13, 12), isNull, reason: 'a 12-hour plan never reaches it');
      expect(flameAt(12.5, 13), .5);
    });
  });

  // Bluemoon's sheet until 0.313: one list that opens stage by stage. It is still there behind newStagesAll
  // (core/edition.dart); since 0.314.0 Bluemoon opens a page per stage (test/stage_pages_test.dart).
  group('the sheet of before 0.314.0, behind newStagesAll', () {
    setUp(() => newStagesAll = false);
    tearDown(() => newStagesAll = true);

    testWidgets('the sheet: the stage now with since when, the fuel picture, then the stages on the person’s own clock', (t) async {
      final s = await fasting(t, 6);
      final start = s.cur!.start;
      expect(k('bodyUp'), findsOneWidget, reason: 'the line’s arrow points up: it is the handle of the sheet');
      await openBody(t, 'Settling');
      await settle(t);
      expect(find.text('Your body now'), findsNWidgets(2), reason: 'the card’s small line and the sheet’s title');
      expect(t.widget<Text>(k('bodyStage')).data, 'Settling');
      expect(find.text('Since about ${when(start + 4 * H)}'), findsOneWidget);
      expect(k('fuelPicture'), findsOneWidget);
      for (final w in ['Last meal', 'Fat', 'Stages of this fast', 'Digesting', 'Stored sugar', 'About ${when(start + 8 * H)}', 'About ${when(start + 12 * H)}', 'Fat burning speeds up']) {
        expect(find.text(w), findsOneWidget, reason: w);
      }
      expect(find.text('Sugar'), findsOneWidget);
      expect(find.text('${when(start + 4 * H, cap: true)} · Now'), findsOneWidget);
      expect(find.text('New fuel'), findsNothing, reason: 'it begins after the 16-hour goal');
      expect(find.textContaining('%'), findsNothing, reason: 'no numbers are read off the picture');
      // the stage the body is in is open, with how far into it and what comes next
      expect(k('bodyText1'), findsOneWidget);
      expect(k('bodyBar'), findsOneWidget);
      expect(find.text('2 h in this stage'), findsOneWidget);
      expect(find.text('Next about ${when(start + 8 * H)}'), findsOneWidget);
      // another stage opens instead, with what a person may notice where a source says
      await t.ensureVisible(find.text('Stored sugar'));
      await t.tap(find.text('Stored sugar'));
      await settle(t, 600);
      expect(k('bodyText1'), findsNothing);
      expect(k('bodyText2'), findsOneWidget);
      expect(find.text('You may notice'), findsOneWidget);
      expect(k('bodyBar'), findsNothing, reason: 'only the stage the body is in has a bar');
      expect(find.textContaining('Natalucci'), findsOneWidget, reason: 'every claim keeps its source');
    });

    testWidgets('a seal round Today’s moon opens the sheet on its own stage (0.311.0); the card opens it on the stage now', (t) async {
      await fasting(t, 9); // digest, settle done; stored sugar now; the switch still ahead
      expect(signs(t).map((g) => (g.id, g.state)), [('digest', 1), ('settle', 1), ('sugar', 2), ('switch', 0)]);
      await t.tap(k('qbSeal_digest'));
      await settle(t);
      expect(t.widget<Text>(k('bodyStage')).data, 'Stored sugar', reason: 'the head still says where the body is');
      expect(k('bodyText0'), findsOneWidget, reason: 'the stage that was tapped stands open');
      expect(k('bodyText2'), findsNothing);
      expect(k('bodyBar'), findsNothing, reason: 'only the stage the body is in has a bar');
      await t.tap(find.bySemanticsLabel('Close'));
      await settle(t);
      await t.tap(k('qbSeal_switch'));
      await settle(t);
      expect(k('bodyText3'), findsOneWidget, reason: 'a stage ahead, inside the plan');
      expect(t.getRect(k('bodyText3')).bottom, lessThanOrEqualTo(915), reason: 'the list came up to show it');
      await t.tapAt(const Offset(200, 30)); // beside the sheet: its Close may have gone up with the list
      await settle(t);
      expect(k('sheetFrame'), findsNothing);
      await openBody(t, 'Stored sugar');
      await settle(t);
      expect(k('bodyText2'), findsOneWidget);
      expect(k('bodyBar'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    // at 22:00 the goal falls after midnight, so the sheet says it with its day ("tomorrow 00:30"): both, on purpose
    for (final at in [DateTime(2026, 12, 15, 14), DateTime(2026, 12, 15, 22)]) {
      testWidgets('a stage that the goal cuts short counts up to the goal, not past it (${at.hour}:00)', (t) async {
        final s = await fasting(t, 13.5, at: at);
        await openBody(t, 'Fat burning speeds up');
        await settle(t);
        expect(t.widget<Text>(k('bodyStage')).data, 'Fat burning speeds up');
        expect(find.text('Goal ${when(s.cur!.start + 16 * H)}'), findsOneWidget);
        expect(find.textContaining('Next about'), findsNothing);
        final bar = t.widget<FractionallySizedBox>(find.descendant(of: k('bodyBar'), matching: find.byType(FractionallySizedBox)));
        expect(bar.widthFactor, closeTo(1.5 / 4, .01));
      });
    }

    testWidgets('past the goal the picture runs on to now, and a stage reached beyond the plan is listed', (t) async {
      final s = await fasting(t, 19);
      // past the goal the card names the stage the fast has reached, over "Goal reached. End whenever you like"
      expect(t.widget<Text>(k('qbStage')).data, 'New fuel');
      expect(t.widget<Text>(k('qbSub')).data, 'Goal reached. End whenever you like');
      nowSheet(t.element(k('todayPull')), s);
      await settle(t);
      expect(t.widget<Text>(k('bodyStage')).data, 'New fuel');
      expect(find.text('New fuel'), findsNWidgets(3), reason: 'Today’s card, the sheet’s head and its list');
      expect(k('bodyBar'), findsNothing, reason: 'nothing counts on past the goal');
      expect(FuelPainter.lastNow, closeTo(1, .001));
      expect(find.text('Long fast'), findsNothing);
    });

    testWidgets('the picture draws in up to now; with Reduce Motion it is simply there', (t) async {
      await fasting(t, 8);
      await openBody(t, 'Stored sugar');
      await t.pump();
      await t.pump(const Duration(milliseconds: 60));
      expect(FuelPainter.lastNow, lessThan(.4));
      await settle(t, 1500);
      expect(FuelPainter.lastNow, closeTo(.5, .01));
      await t.tap(find.bySemanticsLabel('Close'));
      await settle(t);

      FuelPainter.lastNow = -1;
      await fasting(t, 8, reduce: true);
      await openBody(t, 'Stored sugar');
      await t.pump();
      await t.pump(const Duration(milliseconds: 60));
      expect(FuelPainter.lastNow, closeTo(.5, .01));
    });

    // The build of 2026-12-03 ran at 19:46 UTC, when "Next about tomorrow 00:00" was 36 points too wide for its row.
    testWidgets('the two labels under the stage bar go one under the other when they do not fit side by side', (t) async {
      await fasting(t, 8, size: const Size(320, 860)); // a narrow phone: too narrow for both at any hour
      await openBody(t, 'Stored sugar');
      await settle(t, 1500);
      final ends = find.descendant(of: k('bodyBarEnds'), matching: find.byType(Text));
      expect(ends, findsNWidgets(2));
      final a = t.getRect(ends.first), b = t.getRect(ends.last), box = t.getRect(k('bodyBarEnds'));
      expect(b.top, greaterThanOrEqualTo(a.bottom), reason: 'the second label sits under the first');
      expect(a.left, box.left);
      expect(b.left, box.left);
      expect(b.right, lessThanOrEqualTo(box.right + .01), reason: 'nothing runs past the edge');
      expect(t.takeException(), isNull);
    });

    testWidgets('the sheet says nothing of autophagy, in English or 中文, and no longer names the study behind that note (0.305.1)', (t) async {
      await fasting(t, 6);
      await openBody(t, 'Settling');
      await settle(t);
      expect(k('bodyHero'), findsOneWidget);
      expect(find.textContaining('autophagy'), findsNothing);
      expect(find.textContaining('animal studies'), findsNothing);
      expect(find.textContaining('Bagherniya'), findsNothing);
      expect(find.textContaining('General information, not medical advice. Sources: Anton'), findsOneWidget, reason: 'the foot and its other sources stand');
      await t.pumpWidget(const SizedBox());
      await fasting(t, 6, zh: true);
      await openBody(t, '回落平稳');
      await settle(t);
      expect(k('bodyHero'), findsOneWidget);
      expect(find.textContaining('自噬'), findsNothing);
      expect(find.textContaining('动物研究'), findsNothing);
      expect(find.textContaining('Bagherniya'), findsNothing);
      expect(find.textContaining('仅为一般知识，不是医疗建议。来源：Anton'), findsOneWidget);
    });

    testWidgets('中文', (t) async {
      final s = await fasting(t, 6, zh: true);
      await openBody(t, '回落平稳');
      await settle(t);
      expect(find.text('身体此刻'), findsNWidgets(2), reason: 'the card’s small line and the sheet’s title');
      for (final w in ['这次断食的阶段', '上一餐', '脂肪', '约 ${when(s.cur!.start + 4 * H, zh: true)} 开始', '${when(s.cur!.start + 4 * H, zh: true, cap: true)} · 现在', '此阶段已 2 小时']) {
        expect(find.text(w), findsOneWidget, reason: w);
      }
    });
  });

  testWidgets('Today’s disc carries the signs, the stage now lit; none in Care mode', (t) async {
    await fasting(t, 13.3);
    expect(signs(t).map((g) => (g.id, g.state)), [('digest', 1), ('settle', 1), ('sugar', 1), ('switch', 2)]);
    expect(t.widgetList<CustomPaint>(find.byType(CustomPaint)).map((w) => w.painter).whereType<TrackPainter>(), isEmpty, reason: 'the curve of the page before is gone');
    await fasting(t, 2, goalH: 36, plan: '36');
    expect(signs(t).map((g) => g.id), ['digest', 'settle', 'sugar', 'switch', 'fat', 'long']);
    expect(signs(t).map((g) => g.state), [2, 0, 0, 0, 0, 0]);
    await fasting(t, 13.3, care: true);
    expect(signs(t), isEmpty);
    expect(k('bodyUp'), findsNothing);
    expect(k('qbStage'), findsOneWidget, reason: 'Care mode: the hours fasted, no stage');
    expect(t.widget<Text>(k('qbStage')).data, '13 h 18 m');
    // Ramadan: a Ramadan fast lives only in Ramadan mode, so its page is checked in test/ramadan_today_test.dart
    // ("by day": the curve of the page before, no signs, no flame)
  });

  testWidgets('the 12-hour moment: the flame lights once, with a warm light that fades; it is simply there after', (t) async {
    final s = await fasting(t, 13.3, wait: 0);
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 400));
    expect(k('bodyFlame'), findsOneWidget);
    expect(t.widget<Flame>(k('bodyFlame')).glow, greaterThan(.5), reason: 'the warm light round the flame swells');
    expect(s.cur!.lit, isTrue);
    final saved = jsonDecode((await SharedPreferences.getInstance()).getString('lightly:v1')!) as Map;
    expect((saved['cur'] as Map)['lit'], isTrue, reason: 'once per fast, also after the app closes');
    await settle(t, 1200);
    expect(t.widget<Flame>(k('bodyFlame')).glow, 0);
    expect(t.widget<Flame>(k('bodyFlame')).scale, 1);
    expect(t.widget<Text>(k('qbStage')).data, 'Fat burning speeds up');

    // opened again later in the same fast: no second moment
    await fasting(t, 14, lit: true, wait: 0);
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 400));
    expect(t.widget<Flame>(k('bodyFlame')).glow, 0);
    expect(t.widget<Flame>(k('bodyFlame')).scale, 1);
  });

  testWidgets('with Reduce Motion the flame is simply there; no flame before 12 hours, on a 12-hour plan, in Care mode or past the goal', (t) async {
    final s = await fasting(t, 13.3, reduce: true, wait: 0);
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 400));
    expect(t.widget<Flame>(k('bodyFlame')).glow, 0);
    expect(t.widget<Flame>(k('bodyFlame')).scale, 1);
    expect(s.cur!.lit, isTrue);

    await fasting(t, 11.5);
    expect(k('bodyFlame'), findsNothing);
    await fasting(t, 12.5, goalH: 12, plan: '12');
    expect(k('bodyFlame'), findsNothing);
    await fasting(t, 13.3, care: true);
    expect(k('bodyFlame'), findsNothing);
    final late = await fasting(t, 17, wait: 0);
    await t.pump(const Duration(milliseconds: 500));
    expect(k('bodyFlame'), findsNothing, reason: 'no flame and no moment after the goal');
    expect(late.cur!.lit, isTrue);
  });

  testWidgets('the flame sits on the fuel picture’s dot for now once lit', (t) async {
    await fasting(t, 13.3);
    await openBody(t, 'Fat burning speeds up');
    await settle(t);
    expect(t.widget<CustomPaint>(k('fuelPicture')).painter, isA<FuelPainter>().having((p) => p.flame, 'flame', isTrue));
    await t.tap(find.bySemanticsLabel('Close'));
    await settle(t);
    await fasting(t, 9);
    await openBody(t, 'Stored sugar');
    await settle(t);
    expect((t.widget<CustomPaint>(k('fuelPicture')).painter as FuelPainter).flame, isFalse);
  });
}
