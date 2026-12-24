// "Your last fast": once a fast is over, Today's swipe up and its "Last fast" line open a quick look back (Tengbo,
// 2026-12-03, picked "A · Quick summary"). Only stages inside the plan, the flame only past 12 hours, counted no
// further than the goal; Care mode without stages; nothing for a Ramadan fast.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/last_fast_sheet.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/body_signs.dart';
import 'package:fasting_app/ui/fmt.dart';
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
    expect(find.text('Fat burning sped up for 4 h of this fast.'), findsOneWidget);
    expect(find.byType(Flame), findsNWidgets(2));
    expect(find.textContaining('calor'), findsNothing);
  });

  testWidgets('every stage shown was passed, so each looks done (gold ring and sign), not grey', (t) async {
    await eating(t);
    await tipGoesQuiet(t);
    await t.tap(k('lastLine'));
    await settle(t, 900);
    for (var i = 0; i < 3; i++) {
      final box = t.widget<Container>(find.descendant(of: k('lastStage$i'), matching: find.byType(Container)).first);
      final d = box.decoration as BoxDecoration;
      expect(d.border, isNotNull, reason: 'stage $i has the done ring');
      expect(t.widget<StageSign>(find.descendant(of: k('lastStage$i'), matching: find.byType(StageSign))).color, const Color(0xFF7A5C00), reason: 'stage $i in done gold');
    }
    expect(find.descendant(of: k('lastStage3'), matching: find.byType(Flame)), findsOneWidget, reason: 'the flame keeps its orange');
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
    expect(find.text('这次断食中，脂肪燃烧加快了 4 小时。'), findsOneWidget);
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
