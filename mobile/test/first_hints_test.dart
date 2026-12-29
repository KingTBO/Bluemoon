// First-time hints on Today (Tengbo picked "A · Apple-style tips" from pictures, 2026-12-04): someone new meets five
// hints, one at a time, each until it is done and never again: Start fast glows; right after Start a label to pull up
// "Your body now"; on the next visit a label to pull the moon down; then a tip under the plan; then a tip under the
// sky pill with the day's sunrise and sunset. Care mode and Reduce Motion get the still version.
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/first_hints.dart';
import 'package:fasting_app/ui/today_parts.dart' show Glass;
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import 'me_test.dart' show k, step;
import 'today_pull_test.dart' show today;

/// Someone new: set up, no fasts yet.
Future<Store> fresh(WidgetTester t, {bool care = false, Map<String, dynamic> extra = const {}}) =>
    today(t, fasting: false, care: care, extra: {'fasts': [], ...extra});

/// A new visit: the app came back (or opened again) after the last hint was done.
Future<void> visit(WidgetTester t, Store s) async {
  s.visitAt = s.hintsAt + 1;
  await step(t, 1200);
}

Future<void> closeSheets(WidgetTester t) async {
  final nav = t.state<NavigatorState>(find.byType(Navigator).first);
  nav.popUntil((r) => r.isFirst);
  await step(t, 1200);
}

void main() {
  testWidgets('someone new: Start glows, then the pull up, then one hint per visit, each until done, and never again', (t) async {
    final s = await fresh(t);
    expect(s.hintsOn, true, reason: 'no fasts: hints are on');
    expect(k('hintGlow'), findsOneWidget, reason: 'step 1: Start fast glows');
    for (final h in ['hintUp', 'hintDown', 'hintPlan', 'hintSky']) {
      expect(k(h), findsNothing, reason: 'one hint at a time ($h)');
    }
    // the glow sits just outside the button, inside the screen
    final b = t.getRect(k('act')), g = t.getRect(k('hintGlow'));
    expect(g.left, b.left - 8, reason: 'a clear gap: 6 pt of sky, then the 2 pt line');
    expect(g.right, b.right + 8);
    expect(g.left, greaterThan(0));
    // the line is the sky's text colour, not the button's yellow (yellow on yellow could not be seen)
    final ring = t.widget<DecoratedBox>(find.descendant(of: k('hintGlow'), matching: find.byType(DecoratedBox)).first);
    expect((ring.decoration as BoxDecoration).border!.top.color, isNot(const Color(0xFFFFD60A)));
    expect((ring.decoration as BoxDecoration).border!.top.width, 2);

    await t.tap(k('act'));
    await step(t, 600);
    expect(s.cur, isNotNull);
    expect(s.hintsDone, ['start']);
    expect(k('hintGlow'), findsNothing);
    expect(k('hintUp'), findsOneWidget, reason: 'step 2 comes right after Start, in the same visit');
    expect(t.widget<AnimatedOpacity>(find.ancestor(of: k('hintUp'), matching: find.byType(AnimatedOpacity)).first).opacity, 0, reason: 'it waits for "Fast started" at the top to go');
    await step(t, 4200);
    expect(t.widget<AnimatedOpacity>(find.ancestor(of: k('hintUp'), matching: find.byType(AnimatedOpacity)).first).opacity, 1);
    expect(find.text('See how your body is doing'), findsOneWidget);
    expect(k('pullDemo'), findsOneWidget, reason: 'the dot shows the way up');
    // the label sits above the button with room of its own, centred, and does not cover the streak card
    final up = t.getRect(find.descendant(of: k('hintUp'), matching: find.byType(Glass)));
    expect((up.center.dx - 393 / 2).abs(), lessThan(.5));
    expect(up.bottom, lessThanOrEqualTo(t.getRect(k('act')).top));

    // a tap on the label does what the pull does
    await t.tap(k('hintUp'));
    await step(t, 1200);
    expect(find.text('Your body now'), findsWidgets);
    expect(s.hintsDone, ['start', 'body']);
    await closeSheets(t);
    expect(k('hintUp'), findsNothing);
    expect(k('hintDown'), findsNothing, reason: 'step 3 waits for the next visit');

    await visit(t, s);
    expect(k('hintDown'), findsOneWidget, reason: 'step 3 on the next visit');
    expect(find.text('Pull down for the moon'), findsOneWidget, reason: 'it is night where this Today is');
    final dn = t.getRect(find.descendant(of: k('hintDown'), matching: find.byType(Glass)));
    expect((dn.center.dx - 393 / 2).abs(), lessThan(.5));
    expect(dn.top, greaterThan(t.getRect(k('navPlan')).bottom), reason: 'under the nav');
    await t.tap(k('hintDown'));
    await step(t, 1600);
    expect(k('moonCloseUp'), findsOneWidget, reason: 'a tap on the label opens the moon');
    expect(s.hintsDone, ['start', 'body', 'pull']);
    await closeSheets(t);
    expect(k('hintPlan'), findsNothing);

    await visit(t, s);
    expect(k('hintPlan'), findsOneWidget, reason: 'step 4: the plan');
    final tip = t.getRect(k('hintPlan')), chip = t.getRect(k('navPlan'));
    expect(tip.right, 393 - 16, reason: '16 pt from the edge, like the plan');
    expect(tip.top, greaterThan(chip.bottom));
    await t.tap(k('hintClose'));
    await step(t, 600);
    expect(k('hintPlan'), findsNothing, reason: 'the cross closes it for good');
    expect(s.hintsDone.last, 'plan');
    expect(k('hintSky'), findsNothing);

    // while the fast runs the pill says how long it has run, so the sky's hint waits for its end (0.340.0)
    await visit(t, s);
    expect(k('navFasted'), findsOneWidget);
    expect(k('hintSky'), findsNothing);
    s.cur = null;

    await visit(t, s);
    expect(k('hintSky'), findsOneWidget, reason: 'step 5: the sky pill');
    expect(t.getRect(k('hintSky')).left, 16);
    expect(find.textContaining('Sunrise '), findsWidgets);
    expect(find.textContaining('Today in Night town.'), findsOneWidget, reason: 'the city by name');
    await t.tap(k('hintSky'));
    await step(t, 1200);
    expect(find.text('Moon and sun'), findsOneWidget, reason: 'a tap on the tip opens the sky sheet');
    expect(s.hintsDone, Store.hintOrder);
    await closeSheets(t);

    await visit(t, s);
    for (final h in ['hintGlow', 'hintUp', 'hintDown', 'hintPlan', 'hintSky']) {
      expect(k(h), findsNothing, reason: 'all done: Today is as it always was ($h)');
    }
  });

  testWidgets('the Start glow flashes twice on the first open, then never again (Tengbo, 2026-12-05)', (t) async {
    final s = await fresh(t);
    expect(k('hintGlow'), findsOneWidget);
    expect(find.text('Your healthier life starts here'), findsOneWidget, reason: 'what Start fast is for, while it flashes');
    final words = t.getRect(find.descendant(of: k('hintWords'), matching: find.byType(Glass)));
    expect((words.center.dx - 393 / 2).abs(), lessThan(.5));
    expect(words.bottom, lessThanOrEqualTo(t.getRect(k('act')).top - 12), reason: 'clear of the ring, which sits 8 pt out');
    final disc = t.getRect(k('orb'));
    await step(t, 2000);
    expect(k('hintGlow'), findsNothing, reason: 'two flashes and a fade, about 2.7 s');
    expect(t.widget<AnimatedOpacity>(find.ancestor(of: k('hintWords'), matching: find.byType(AnimatedOpacity)).first).opacity, 0, reason: 'the words go with it');
    expect(t.getRect(k('orb')), disc, reason: 'nothing moves when they go');
    expect(s.hintsDone, isEmpty, reason: 'Start is still the step; only the ring went');
    expect(s.glowSeen, isTrue);
    expect(s.toJson()['hints']['glow'], isTrue, reason: 'kept, so a new launch does not flash it either');
    expect(k('hintUp'), findsNothing);
    // back on Today from another tab, or a new visit: no more flashing
    await t.tap(k('tab1'));
    await step(t, 800);
    await t.tap(k('tab0'));
    await step(t, 1200);
    expect(k('hintGlow'), findsNothing, reason: 'once is enough');
    await visit(t, s);
    expect(k('hintGlow'), findsNothing);
    expect(find.text('Your healthier life starts here'), findsNothing);
    // the steps after it carry on as before
    await t.tap(k('act'));
    await step(t, 4600);
    expect(k('hintUp'), findsOneWidget);
  });

  testWidgets('leaving Today before the flashes end: it flashes again when Today comes back', (t) async {
    final s = await fresh(t);
    await step(t, 300);
    await t.tap(k('tab1'));
    await step(t, 800);
    expect(s.glowSeen, isFalse);
    await t.tap(k('tab0'));
    await step(t, 600);
    expect(k('hintGlow'), findsOneWidget);
    await step(t, 2600);
    expect(s.glowSeen, isTrue);
  });

  testWidgets('a still ring (Care, Reduce Motion) stays 3 s, then goes', (t) async {
    await fresh(t, care: true);
    await step(t, 1800);
    expect(k('hintGlow'), findsOneWidget, reason: 'still there after the flashing one would have gone');
    await step(t, 1400);
    expect(k('hintGlow'), findsNothing);
  });

  testWidgets('someone who has fasted (a backup, an update) never sees them', (t) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final s = await today(t, fasting: false, extra: {
      'fasts': [
        {'id': 'a', 'start': now - 30 * 3600000, 'end': now - 14 * 3600000, 'goalH': 16, 'plan': '16'},
      ],
    });
    expect(s.hintsOn, false);
    expect(k('hintGlow'), findsNothing);
    await visit(t, s);
    expect(k('hintPlan'), findsNothing);
  });

  testWidgets('fasts arriving before the first Start (a backup restored) turn them off', (t) async {
    final s = await fresh(t);
    expect(k('hintGlow'), findsOneWidget);
    final now = DateTime.now().millisecondsSinceEpoch;
    s.applyJson({...s.toJson(), 'fasts': [
      {'id': 'a', 'start': now - 30 * 3600000, 'end': now - 14 * 3600000, 'goalH': 16, 'plan': '16'},
    ]});
    await step(t, 1200);
    expect(s.hintsOn, false);
    expect(k('hintGlow'), findsNothing);
  });

  testWidgets('pulling the moon down on one\'s own skips its hint', (t) async {
    final s = await fresh(t);
    await t.tap(k('act'));
    await step(t, 4600);
    await t.tap(k('hintUp'));
    await step(t, 1200);
    await closeSheets(t);
    // before the next visit, the person finds the moon by themselves
    await t.tap(k('orb'));
    await step(t, 1600);
    expect(k('moonCloseUp'), findsOneWidget);
    await closeSheets(t);
    expect(s.hintsDone, ['start', 'body', 'pull']);
    await visit(t, s);
    expect(k('hintDown'), findsNothing);
    expect(k('hintPlan'), findsOneWidget, reason: 'the next one instead');
  });

  testWidgets('Care mode: a still ring, and no pull up (Care has no "Your body now")', (t) async {
    final s = await fresh(t, care: true);
    final ring = t.widget<HintGlow>(find.ancestor(of: k('hintGlow'), matching: find.byType(HintGlow)));
    expect(ring.calm, true);
    await t.tap(k('act'));
    await step(t, 4600);
    expect(k('hintUp'), findsNothing);
    expect(s.hintsDone, ['start', 'body']);
    await visit(t, s);
    expect(k('hintDown'), findsOneWidget, reason: 'the moon is there in Care mode too');
  });

  testWidgets('Reduce Motion (whole app): the label stays, no dot, no light, the glow is still', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final s = await fresh(t);
    expect(t.widget<HintGlow>(find.ancestor(of: k('hintGlow'), matching: find.byType(HintGlow))).calm, true);
    await t.tap(k('act'));
    await step(t, 600);
    expect(t.widget<AnimatedOpacity>(find.ancestor(of: k('hintUp'), matching: find.byType(AnimatedOpacity)).first).opacity, 0);
    await step(t, 3200);
    expect(k('hintUp'), findsOneWidget);
    expect(k('pullDemo'), findsNothing);
    await t.tap(k('hintUp'));
    await step(t, 1200);
    await closeSheets(t);
    await visit(t, s);
    expect(k('hintDown'), findsOneWidget);
    expect(k('pullDemo'), findsNothing);
  });

  testWidgets('中文', (t) async {
    final s = await fresh(t, extra: {'lang': 'zh'});
    expect(find.text('更健康的生活，从这里开始'), findsOneWidget);
    await t.tap(k('act'));
    await step(t, 4600);
    expect(find.text('上拉看身体状况'), findsOneWidget);
    s.hintsDone = ['start', 'body'];
    await visit(t, s);
    expect(find.text('下拉看月亮'), findsOneWidget);
    s.hintsDone = ['start', 'body', 'pull'];
    await visit(t, s);
    expect(find.text('你的计划'), findsOneWidget);
    expect(find.text('随时点这里调整时长。'), findsOneWidget);
    s.hintsDone = ['start', 'body', 'pull', 'plan'];
    s.cur = null; // the pill names the place again
    await visit(t, s);
    expect(find.textContaining('日出 '), findsWidgets);
    expect(find.text('月亮和太阳，跟着夜城今天的天空走。'), findsOneWidget);
  });
}
