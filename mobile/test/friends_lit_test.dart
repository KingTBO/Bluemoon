// The lit sky (0.259.0; Tengbo picked "A + B", 2026-12-14, and for 轻伴 "甲 · 朱线 + 红印「同辉」"): when everyone in the
// group who is not resting (at least two) reached their own goal (0.266.1), the group's lines turn gold, the line under the name says so and the
// day keeps a small dot. Nobody resting is counted, nothing says who fell short, and the moment comes once.
import 'dart:convert';

import 'package:fasting_app/core/friends.dart';
import 'package:fasting_app/screens/friends_sky.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'friends_ui_test.dart' show FakeFriends, openFriends, settle;
import 'me_test.dart' show step, k;

/// Everyone reached their goal: Tengbo, Arjun and Sam now, Maya and Mei earlier today; Lena rests.
const _all = {
  'u1': {'status': 'reached', 'progress': 1.0, 'still_fasting': true, 'goal_reached': true},
  'u3': {'status': 'reached', 'progress': 1.0, 'still_fasting': true, 'goal_reached': true},
  'u5': {'status': 'reached', 'progress': 1.0, 'still_fasting': true, 'goal_reached': true},
  'u6': {'status': 'fasted', 'progress': 1.0, 'goal_reached': true},
};

Map<String, dynamic> r(String s, [bool? goal]) => {'status': s, 'goal_reached': ?goal};

void main() {
  test('the rule: everyone not resting (two or more) reached their own goal', () {
    expect(frSkyLit(null), false);
    expect(frSkyLit([]), false);
    expect(frSkyLit([r('reached'), r('fasted', true)]), true);
    expect(frSkyLit([r('reached'), r('reached'), r('resting')]), true, reason: 'someone resting is not counted');
    expect(frSkyLit([r('reached'), r('reached'), r('none')]), false, reason: 'someone who has not fasted today keeps the sky as always (Tengbo, 2026-12-15)');
    expect(frSkyLit([r('reached'), r('reached'), r('resting'), r('none')]), false);
    expect(frSkyLit([r('reached'), r('resting')]), false, reason: 'one person alone does not light a group');
    expect(frSkyLit([r('reached'), r('fasting')]), false, reason: 'not while someone is still on the way');
    expect(frSkyLit([r('reached'), r('fasted', false)]), false);
    expect(frSkyLit([r('reached'), r('fasted')]), false, reason: 'an older database that cannot say: not lit');
    expect(frSkyLit([r('resting'), r('none')]), false);
  });

  testWidgets('a lit sky says so, keeps a dot under the day and plays its moment once', (t) async {
    final s = await openFriends(t, fake: FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)], more: _all, cheers: []), prefs: {'lightly:friends': jsonEncode({'tip': 1})});
    expect(find.textContaining('Sky lit tonight', findRichText: true), findsOneWidget);
    expect(find.descendant(of: k('frDay6'), matching: k('frLitDot')), findsOneWidget);
    expect(k('frLitDot'), findsOneWidget, reason: 'the other days of the week were not lit');
    expect(t.widget<FrSky>(k('frSky')).lit, true);
    expect(s.friends.litSeen['g1'], s.friends.today());
    final p = await SharedPreferences.getInstance();
    expect((jsonDecode(p.getString('lightly:friends')!) as Map)['lit'], {'g1': s.friends.today()});
    // another day of the week: its own sky, not lit, and the header goes back to the count alone
    await t.tap(k('frDay5'));
    await step(t, 900);
    expect(find.textContaining('Sky lit tonight', findRichText: true), findsNothing);
    expect(t.widget<FrSky>(k('frSky')).lit, false);
    await settle(t);
  });

  testWidgets('not lit while someone is still fasting towards their goal, and nothing says who', (t) async {
    await openFriends(t, fake: FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)], more: {..._all, 'u3': const {}}, cheers: []), prefs: {'lightly:friends': jsonEncode({'tip': 1})});
    expect(find.textContaining('Sky lit', findRichText: true), findsNothing);
    expect(k('frLitDot'), findsNothing);
    expect(t.widget<FrSky>(k('frSky')).lit, false);
    expect(find.textContaining('fasting now'), findsOneWidget);
    await settle(t);
  });

  testWidgets('中文, and Reduce Motion shows the lit sky without the drawing', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await openFriends(t, lang: 'zh', fake: FakeFriends(groups: [FakeFriends.g('g1', '晨练小队', 6)], more: _all, cheers: []), prefs: {'lightly:friends': jsonEncode({'tip': 1})});
    expect(find.textContaining('今夜星空点亮', findRichText: true), findsOneWidget);
    final sky = t.widget<FrSky>(k('frSky'));
    expect(sky.lit, true);
    expect(sky.litIn!.value, 1, reason: 'nothing is drawn in: the lines are simply there');
    await settle(t);
  });
}
