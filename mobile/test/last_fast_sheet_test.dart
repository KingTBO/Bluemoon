// "Your last fast": once a fast is over, Today's swipe up and its "Last fast" line open a quick look back (Tengbo,
// 2026-12-03, picked "A · Quick summary"). Only stages inside the plan, the flame only past 12 hours, counted no
// further than the goal; Care mode without stages; nothing for a Ramadan fast.
//
// Since 0.315.0 the stages are one line of time, in both apps (Tengbo, 2026-12-25, with the sheet on his phone: "我觉得
// 我们需要可以改进一下这个UI"; from three ways on real pages he picked "乙 一条时间线"): the hours on the sheet itself, the
// stages one under the other on a line that turns warm where fat burning sped up, that row saying for how long, once;
// ink where the yellow was, the season's paper in 轻伴, and "Edit times" one quiet line.
import 'dart:convert';

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/last_fast_sheet.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/body_signs.dart';
import 'package:fasting_app/ui/fmt.dart';
import 'package:fasting_app/ui/spring_look.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'qingban_today_test.dart' as qb show openFast, step;
import 'support/clock.dart';

Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder k(String key) => find.byKey(ValueKey(key));
final title = find.text('Your last fast');

/// Today in the eating window: a fast of [fastH] hours (goal [goalH]) that ended [agoH] hours ago, seen [at] (a
/// Tuesday afternoon unless a test says otherwise, so it reads the same on any day at any hour).
Future<Store> eating(WidgetTester t, {double fastH = 16.5, double goalH = 16, double agoH = 2.5, bool zh = false, bool care = false, String? plan, String? feel, bool reduce = false, DateTime? at}) async {
  pinNow(at ?? DateTime(2026, 12, 15, 14), t);
  final now = Now.ms(), end = now - (agoH * H).round();
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      if (zh) 'lang': 'zh',
      if (care) 'profile': {'fastedBefore': true, 'safety': true},
      'fasts': [
        {'id': 'old', 'start': end - 3 * 24 * H, 'end': end - 3 * 24 * H + 16 * H, 'goalH': 16, 'plan': '16'},
        {'id': 'a', 'start': end - (fastH * H).round(), 'end': end, 'goalH': goalH, 'plan': plan ?? '${goalH.round()}', 'feel': ?feel},
      ],
    }),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(const Size(412, 915));
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: reduce);
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await t.pumpWidget(App(store: s));
  await settle(t);
  return s;
}

/// Today's line under the timer speaks for 6 seconds before the "Last fast" line takes its place. The pinned clock
/// moves with the pumps, so this takes no real time (it waited 6.3 real seconds each time until 0.238.2).
Future<void> tipGoesQuiet(WidgetTester t) async {
  await settle(t, 7400);
}

Fast fast(double h, double goalH) => Fast(id: 'x', start: 0, end: (h * H).round(), goalH: goalH, plan: '${goalH.round()}');

void main() {
  test('the stages passed: reached and inside the plan, never beyond it', () {
    List<String> ids(Fast f) => [for (final i in stagesPassed(f)) body[i].id];
    expect(ids(fast(16.5, 16)), ['digest', 'settle', 'sugar', 'switch']);
    expect(ids(fast(20, 16)), ['digest', 'settle', 'sugar', 'switch'], reason: 'a longer fast than planned earns no more stages');
    expect(ids(fast(10, 16)), ['digest', 'settle', 'sugar'], reason: 'ended early: the stages it reached');
    expect(ids(fast(12, 12)), ['digest', 'settle', 'sugar'], reason: 'a 12 hour plan ends where fat burning speeds up');
    expect(ids(fast(20, 20)), ['digest', 'settle', 'sugar', 'switch', 'fat']);
    expect(ids(fast(1, 16)), ['digest']);
  });

  test('how long fat burning sped up: from 12 hours to the end, no further than the goal', () {
    expect(flameSpell(fast(16.5, 16)), 4);
    expect(flameSpell(fast(14.5, 16)), 2.5);
    expect(flameSpell(fast(11, 16)), isNull);
    expect(flameSpell(fast(13, 12)), isNull, reason: 'a 12 hour plan never lights the flame');
    expect(flameSpell(fast(12, 16)), isNull);
  });

  // until 0.311.0 the line waited for Today's tip to go quiet; in the card of the new Today (轻伴's, 0.289.0) the last
  // fast is the quiet line from the start
  testWidgets('the eating window shows the "Last fast" line in its card at once; a tap opens the summary', (t) async {
    await eating(t);
    expect(k('lastLine'), findsOneWidget);
    await tipGoesQuiet(t);
    expect(k('lastLine'), findsOneWidget);
    expect(find.text('16 h 30 m'), findsOneWidget);
    expect(k('lastUp'), findsOneWidget);
    await t.tap(k('lastLine'));
    await settle(t, 900);
    expect(title, findsOneWidget);
    expect(find.text('Your 16 h goal, reached'), findsOneWidget);
    for (final n in ['Digesting', 'Settling', 'Stored sugar', 'Fat burning speeds up']) {
      expect(find.text(n), findsOneWidget, reason: n);
    }
    expect(find.text('New fuel'), findsNothing);
    // how long fat burning sped up is said once, in its own row; the sentence under the stages is gone
    expect(t.widget<Text>(k('lastSpell')).data, 'For 4 h of this fast');
    expect(find.textContaining('Fat burning sped up'), findsNothing);
    expect(find.byType(Flame), findsOneWidget);
    expect(find.textContaining('calor'), findsNothing);
  });

  testWidgets('the stages go down one line of time: one under the other, each with its sign in full ink, its name and its clock time', (t) async {
    final s = await eating(t);
    await t.tap(k('lastLine'));
    await settle(t, 900);
    final f = s.lastFast!, ink = Palette(false).label;
    final card = t.getRect(k('lastStages'));
    expect(card.left, 16);
    expect(card.right, 412 - 16);
    for (var i = 0; i < 4; i++) {
      final row = t.getRect(k('lastStage$i'));
      if (i > 0) expect(row.top, t.getRect(k('lastStage${i - 1}')).bottom, reason: 'stage $i stands right under the one before: the line has no gap');
      expect(row.left, t.getRect(k('lastStage0')).left);
      expect(find.descendant(of: k('lastStage$i'), matching: find.text(clockMs(f.start + body[i].from * H))), findsOneWidget, reason: 'stage $i says when the fast came to it');
      // every stage shown was passed, so none is grey (grey read as not reached: Tengbo, 2026-12-05) and none wears the old gold ring
      final circle = t.widget<Container>(find.descendant(of: k('lastStage$i'), matching: find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).shape == BoxShape.circle)));
      expect((circle.decoration as BoxDecoration).border, isNull);
      expect(t.getSize(find.byWidget(circle)), const Size(lastSign, lastSign));
      if (i < 3) expect(t.widget<StageSign>(find.descendant(of: k('lastStage$i'), matching: find.byType(StageSign))).color, ink, reason: 'stage $i in full ink');
    }
    expect(find.descendant(of: k('lastStage3'), matching: find.byType(Flame)), findsOneWidget, reason: 'the flame keeps its orange');
    expect(find.descendant(of: k('lastStage3'), matching: k('lastSpell')), findsOneWidget, reason: 'and its row says for how long');
    // the name never runs into the time, and the time stands inside the card
    for (var i = 0; i < 4; i++) {
      final name = t.getRect(find.descendant(of: k('lastStage$i'), matching: find.text(['Digesting', 'Settling', 'Stored sugar', 'Fat burning speeds up'][i])));
      final time = t.getRect(find.descendant(of: k('lastStage$i'), matching: find.text(clockMs(f.start + body[i].from * H))));
      expect(name.right, lessThanOrEqualTo(time.left - 8));
      expect(time.right, lessThanOrEqualTo(card.right - 16));
    }
  });

  testWidgets('the line turns warm where fat burning sped up and stays warm to the last stage; before it, it is grey', (t) async {
    await eating(t, fastH: 20.2, goalH: 20);
    await t.tap(k('lastLine'));
    await settle(t, 900);
    // the pieces of the line: two per row (above and below the sign), 2 points wide, see-through at the two ends
    List<Color?> line(int i) => [
          for (final c in t.widgetList<Container>(find.descendant(of: k('lastStage$i'), matching: find.byWidgetPredicate((w) => w is Container && w.constraints?.maxWidth == 2)))) c.color,
        ];
    const none = Color(0x00000000);
    final warm = line(3)[1]!, grey = line(0)[1]!;
    expect(warm, isNot(grey));
    expect(HSVColor.fromColor(warm).hue, inInclusiveRange(15, 45), reason: 'the body\'s orange');
    expect(line(0), [none, grey]);
    expect(line(1), [grey, grey]);
    expect(line(2), [grey, grey]);
    expect(line(3), [grey, warm], reason: 'warm from the flame on');
    expect(line(4), [warm, none], reason: 'New fuel is the last stage of a 20 hour plan: the line ends at it');
    expect(t.widget<Text>(k('lastSpell')).data, 'For 8 h of this fast', reason: 'counted no further than the goal');
  });

  testWidgets('ink where the yellow was, the hours on the sheet itself, and "Edit times" one quiet line', (t) async {
    await eating(t);
    await t.tap(k('lastLine'));
    await settle(t, 900);
    final pal = Palette(false);
    expect((t.widget<Container>(k('lastMark')).decoration as BoxDecoration).color, pal.label);
    expect(find.descendant(of: k('lastHero'), matching: find.byType(DecoratedBox)), findsOneWidget, reason: 'only the mark: no card round the hours');
    // "Edit times" has no fill and is still a full tap target
    final edit = find.descendant(of: k('lastEdit'), matching: find.byType(Container)).first;
    expect(t.widget<Container>(edit).decoration, isNull);
    expect(t.getSize(edit).height, greaterThanOrEqualTo(44));
    expect(t.widget<Text>(find.text('Edit times')).style!.color, pal.label2);
    // the sides line up: the hours with the small labels, the card and the answers 16 from the edge
    expect(t.getRect(k('lastHours')).left, t.getRect(find.text('Stages you passed')).left);
    expect(t.getRect(k('lastFeel')).left, 16);
  });

  for (final (w, h, cn) in [(360.0, 780.0, false), (360.0, 780.0, true), (375.0, 667.0, false), (430.0, 932.0, true)]) {
    testWidgets('a 36 hour fast on a ${w.round()} x ${h.round()} phone, ${cn ? '轻伴 in 中文' : 'Bluemoon in English'}: six stages under the card about eating again, nothing overflows', (t) async {
      await qb.openFast(t, inH: null, lastH: .5, goal: 36, fasts: 1, china: cn, season: false, size: Size(w, h));
      addTearDown(() {
        editionOverride = null;
        CloudCfg.cnForTests = null;
        Cloud.client = http.Client.new;
      });
      await t.tap(k('lastLine'));
      await qb.step(t, 900);
      expect(t.takeException(), isNull);
      expect(k('eatAgain'), findsOneWidget);
      for (var i = 0; i < 6; i++) {
        expect(k('lastStage$i'), findsOneWidget, reason: 'stage $i');
      }
      expect(t.widget<Text>(k('lastSpell')).data, cn ? '持续了 24 小时' : 'For 24 h of this fast');
      final card = t.getRect(k('lastStages'));
      expect(card.left, 16);
      expect(card.right, w - 16);
      // the longest name keeps clear of its time (the test's letters are wider than the app's, so here it may take two
      // lines; on a phone 360 points wide it is one, seen on real pages)
      final long = t.getRect(find.descendant(of: k('lastStage3'), matching: find.text(cn ? '脂肪燃烧加快' : 'Fat burning speeds up')));
      expect(long.right, lessThanOrEqualTo(t.getRect(find.descendant(of: k('lastStage3'), matching: find.byType(Text)).last).left - 8));
      expect(long.left, t.getRect(find.descendant(of: k('lastStage0'), matching: find.byType(Text)).first).left);
    });
  }

  group('轻伴', () {
    tearDown(() {
      editionOverride = null;
      CloudCfg.cnForTests = null;
      Cloud.client = http.Client.new;
    });
    Color frame(WidgetTester t) => ((t.widget<Container>(k('sheetFrame')).decoration as BoxDecoration).color)!;

    testWidgets('in 节后轻断季 the sheet is the paper, the mark and the warm line the seal\'s red, the hours in Song', (t) async {
      await qb.openFast(t, inH: null, lastH: .5, goal: 20);
      await t.tap(k('lastLine'));
      await qb.step(t, 900);
      expect(find.text('上次断食'), findsOneWidget);
      expect(frame(t), const Color(0xFFFBF6EC));
      expect((t.widget<Container>(k('lastMark')).decoration as BoxDecoration).color, SpringColors.seal);
      final hours = t.widget<Text>(k('lastHours')).textSpan as TextSpan;
      expect((hours.children!.first as TextSpan).style!.fontFamily, 'QingbanSong');
      // on paper the flame is the stage's own sign in seal red, as in 身体此刻; no orange stands on the paper
      expect(find.byType(Flame), findsNothing);
      expect(t.widget<StageSign>(find.descendant(of: k('lastStage3'), matching: find.byType(StageSign))).color, SpringColors.seal);
      expect(t.widget<Text>(k('lastSpell')).data, '持续了 8 小时');
      expect(t.widget<Text>(k('lastSpell')).style!.color, SpringColors.seal);
      expect(t.takeException(), isNull);
    });

    testWidgets('at night in the season it is the warm ink paper, with the night\'s reds', (t) async {
      await qb.openFast(t, inH: null, lastH: .5, goal: 20, at: DateTime(2027, 1, 10, 23));
      await t.tap(k('lastLine'));
      await qb.step(t, 900);
      expect(frame(t), SpringColors.nightPaper);
      expect((t.widget<Container>(k('lastMark')).decoration as BoxDecoration).color, SpringColors.nightSeal);
      expect(t.widget<Text>(k('lastSpell')).style!.color, SpringColors.nightSeal);
      expect(find.byType(Flame), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('on an everyday page it is the phone\'s own sheet in ink, in dark mode too', (t) async {
      await qb.openFast(t, inH: null, lastH: .5, goal: 20, season: false, dark: true);
      await t.tap(k('lastLine'));
      await qb.step(t, 900);
      final pal = Palette(true);
      expect(frame(t), pal.bg);
      expect((t.widget<Container>(k('lastMark')).decoration as BoxDecoration).color, pal.label);
      expect(t.widget<Text>(k('lastSpell')).data, '持续了 8 小时');
      expect(find.byType(Flame), findsOneWidget);
    });
  });

  testWidgets('a swipe up after the fast pulls the summary up, and the feel answer is saved', (t) async {
    final s = await eating(t, feel: 'ok');
    final g = await t.startGesture(const Offset(206, 600));
    await g.moveBy(const Offset(0, -30));
    for (var i = 0; i < 14; i++) {
      await g.moveBy(const Offset(0, -12));
      await t.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await settle(t, 900);
    expect(title, findsOneWidget);
    expect(find.text('Your body now'), findsNothing);
    // the test's screen lets a sheet be 552 points tall, so the question is a short scroll down
    await t.ensureVisible(find.text('Hard'));
    await settle(t, 300);
    await t.tap(find.text('Hard'));
    await settle(t, 500);
    expect(s.fasts.firstWhere((f) => f.id == 'a').feel, 'hard');
  });

  testWidgets('Reduce Motion: a clear swipe up opens it at its end', (t) async {
    await eating(t, reduce: true);
    final g = await t.startGesture(const Offset(206, 600));
    await g.moveBy(const Offset(0, -30));
    await g.moveBy(const Offset(0, -80));
    await t.pump(const Duration(milliseconds: 16));
    expect(title, findsNothing);
    await g.up();
    await settle(t, 900);
    expect(title, findsOneWidget);
  });

  testWidgets('ended early: "of your goal" and only the stages it reached, no flame', (t) async {
    await eating(t, fastH: 10);
    await tipGoesQuiet(t);
    expect(find.text('10 h'), findsOneWidget);
    await t.tap(k('lastLine'));
    await settle(t, 900);
    expect(find.text('of your 16 h goal'), findsOneWidget);
    expect(k('lastMark'), findsNothing, reason: 'no mark for a goal not reached, and nothing in its place');
    expect(find.text('Stored sugar'), findsOneWidget);
    expect(find.text('Fat burning speeds up'), findsNothing);
    expect(k('lastSpell'), findsNothing);
    expect(find.byType(Flame), findsNothing);
  });

  testWidgets('Care mode: the hours, the times and the feel, no stages and no flame', (t) async {
    await eating(t, care: true);
    await tipGoesQuiet(t);
    expect(k('lastLine'), findsOneWidget);
    await t.tap(k('lastLine'));
    await settle(t, 900);
    expect(title, findsOneWidget);
    expect(find.text('How did it feel?'), findsOneWidget);
    expect(find.text('Stages you passed'), findsNothing);
    expect(find.byType(Flame), findsNothing);
  });

  testWidgets('a Ramadan fast has no summary: no line, and a swipe up opens nothing', (t) async {
    await eating(t, plan: 'ramadan');
    await tipGoesQuiet(t);
    expect(k('lastLine'), findsNothing);
    final g = await t.startGesture(const Offset(206, 600));
    await g.moveBy(const Offset(0, -30));
    await g.moveBy(const Offset(0, -200));
    await t.pump(const Duration(milliseconds: 16));
    await g.up();
    await settle(t, 900);
    expect(title, findsNothing);
  });

  testWidgets('中文', (t) async {
    await eating(t, zh: true);
    await tipGoesQuiet(t);
    expect(find.text('上次断食：'), findsOneWidget);
    expect(find.text('16 小时 30 分'), findsOneWidget);
    await t.tap(k('lastLine'));
    await settle(t, 900);
    expect(find.text('上次断食'), findsOneWidget);
    expect(find.text('你的 16小时目标，达成了'), findsOneWidget);
    expect(find.text('这次经过的阶段'), findsOneWidget);
    expect(find.text('脂肪燃烧加快'), findsOneWidget);
    expect(t.widget<Text>(k('lastSpell')).data, '持续了 4 小时');
    expect(find.textContaining('这次断食中'), findsNothing);
    expect(find.text('感觉怎么样？'), findsOneWidget);
  });

  testWidgets('the times read the way people say them', (t) async {
    final s = await eating(t);
    await tipGoesQuiet(t);
    await t.tap(k('lastLine'));
    await settle(t, 900);
    final w = t.widget<Text>(k('lastWhen')).data!;
    expect(w, contains(' to '));
    // the fast's own end, not "now minus 2.5 hours": the minute can turn while the tip goes quiet
    expect(w, contains(clockMs(s.lastFast!.end!)));
  });
}
