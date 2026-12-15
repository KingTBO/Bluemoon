// Fasting together (0.260.0; Tengbo picked "A + B", 2026-12-14, then: "发起一起断食 可以是同一时间 也可以是同一计划"):
// one ask per group and day, at one time (each on their own plan) or on one plan (each at their own time). The ask is a
// pill at the top of today's sky; a tap says in full what it means. One notification at the start time for those who
// joined; the group's plan changes one fast only. Nothing says who did not join.
import 'dart:convert';

import 'package:fasting_app/core/dates.dart';
import 'package:fasting_app/core/friends.dart';
import 'package:fasting_app/native/notify.dart';
import 'package:fasting_app/state/friends.dart';
import 'package:fasting_app/ui/fmt.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'friends_ui_test.dart' show FakeFriends, openFriends, settle;
import 'me_test.dart' show step, k;

final _tip = {'lightly:friends': jsonEncode({'tip': 1})};
FakeFriends _fake({Map<String, dynamic>? ask, bool together = true}) => FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)], cheers: [], together: together, ask: ask);
DateTime _in3h() => DateTime.fromMillisecondsSinceEpoch(Friends.clock() + 3 * 3600000);

void main() {
  setUpAll(() => frTogetherOn = true);
  tearDownAll(() => frTogetherOn = false);
  test('the words and the rules', () {
    expect(togetherHours, [13, 16, 18, 20], reason: 'never 24 or 36 hours');
    final t = {'kind': 'time', 'from_name': 'Maya', 'people': [1, 2]}, p = {'kind': 'plan', 'goal_hours': 18, 'from_me': true, 'mine': true, 'people': [1]};
    expect(frAskTitle(t, false, time: '20:00'), 'Start together at 20:00');
    expect(frAskTitle(t, true, time: '20:00'), '20:00 一起开始');
    expect(frAskSub(t, false), 'Maya asked · 2 are in');
    expect(frAskTitle({...p, 'mine': false}, false), '18:6 together today');
    expect(frAskTitle(p, false), 'You’re in · 18:6');
    expect(frAskSub(p, false), 'You asked · 1 is in');
    expect(frAskSub(p, true), '你发起 · 1 人已加入');
    final at = DateTime(2026, 12, 14, 20).millisecondsSinceEpoch, a = {'kind': 'time', 'start_at': DateTime(2026, 12, 14, 20).toUtc().toIso8601String()};
    expect(frAskLive(a, at - 1), true);
    expect(frAskLive(a, at + 2 * 3600000 - 1), true);
    expect(frAskLive(a, at + 2 * 3600000), false, reason: 'two hours after the start it leaves');
    expect(frAskLive({'kind': 'plan'}, at + 20 * 3600000), true);
    expect(frAskLive(null, at), false);
  });

  testWidgets('off in this version: no pill, no ask loaded, a kept join forgotten, no notification', (t) async {
    frTogetherOn = false;
    try {
      final fake = _fake();
      final s = await openFriends(t, fake: fake, prefs: _tip);
      expect(s.friends.view!.askOff, true);
      expect(s.friends.view!.ask, isNull);
      expect(k('frTogether'), findsNothing);
      expect(k('frAsk'), findsNothing);
      s.friends.joined = {'gid': 'g', 'kind': 'time', 'at': DateTime.now().millisecondsSinceEpoch + 3600000, 'day': dayKey(DateTime.now().millisecondsSinceEpoch)};
      expect(s.friends.togetherAt(DateTime.now().millisecondsSinceEpoch), isNull);
      await settle(t);
    } finally {
      frTogetherOn = true;
    }
  });

  testWidgets('a database from before it: no pill, no line, nothing asked', (t) async {
    final s = await openFriends(t, fake: _fake(together: false), prefs: _tip);
    expect(s.friends.view!.askOff, true);
    expect(k('frTogether'), findsNothing);
    expect(k('frAsk'), findsNothing);
    await settle(t);
  });

  testWidgets('no ask: one quiet line in today’s sky only, and asking for the same time', (t) async {
    final fake = _fake();
    final s = await openFriends(t, fake: fake, prefs: _tip);
    expect(k('frTogether'), findsOneWidget);
    expect(find.text('Fast together'), findsOneWidget);
    final r = t.getRect(k('frTogether'));
    expect(r.height, greaterThanOrEqualTo(44));
    // another day has no line
    await t.tap(k('frDay5'));
    await step(t, 900);
    expect(k('frTogether'), findsNothing);
    await t.tap(k('frDay6'));
    await step(t, 900);
    await t.tap(k('frTogether'));
    await step(t, 1200);
    expect(find.text('Ask Morning crew to fast with you.'), findsOneWidget);
    expect(k('frAskWheel'), findsOneWidget);
    expect(find.text('They get one notification. No reminders after it.'), findsOneWidget);
    await t.tap(k('frAskSend'));
    await step(t, 1500);
    final a = fake.to('ask_fast').single;
    expect(a['p_kind'], 'time');
    expect(a['p_hours'], null);
    expect(DateTime.parse(a['p_start'] as String).millisecondsSinceEpoch, greaterThan(Friends.clock() - 60000), reason: 'never a start before now');
    expect(a['p_gid'], 'g1');
    final push = fake.to('/functions/v1/cheer-push').where((c) => c['kind'] == 'together');
    expect(push.length, 1, reason: 'one notification to the group');
    expect(push.single['id'], 'f1');
    // the asker is in: the pill says so, and this phone keeps the start for its one notification
    expect(k('frAsk'), findsOneWidget);
    expect(k('frAskLeave'), findsOneWidget);
    expect(find.textContaining('You asked · 1 is in'), findsOneWidget);
    expect(s.friends.joined?['kind'], 'time');
    expect(s.friends.togetherAt(Friends.clock() - 120000), isNotNull);
    await settle(t);
  });

  testWidgets('someone asked for a time: the pill, what it means in full, join and leave', (t) async {
    final at = _in3h(), fake = _fake(ask: FakeFriends.askOf(start: at));
    final s = await openFriends(t, fake: fake, prefs: _tip);
    final clock = clockMs(at.millisecondsSinceEpoch);
    expect(find.text('Start together at $clock'), findsOneWidget);
    expect(find.text('Maya asked · 2 are in'), findsOneWidget);
    expect(t.getSize(k('frAskJoin')).height, greaterThanOrEqualTo(44));
    expect(s.friends.joined, null);
    // the pill sits above every star: the sky grew by its band
    final pill = t.getRect(k('frAsk')), sky = t.getRect(k('frSky'));
    expect(pill.top, greaterThan(sky.top));
    expect(pill.left - sky.left, closeTo(sky.right - pill.right, .5));
    // the details
    await t.tap(k('frAskOpen'));
    await step(t, 1200);
    expect(find.text('Fast together tonight'), findsOneWidget);
    expect(find.text('Maya asked Morning crew.'), findsOneWidget);
    expect(find.text('2 of 6'), findsOneWidget);
    expect(find.textContaining('18:6 · ends'), findsOneWidget, reason: 'your own plan, with your own end');
    expect(find.text('You all start at the same time. Your plan and your goal stay your own.'), findsOneWidget);
    expect(find.text('The group sees what it already sees. Nothing more.'), findsOneWidget);
    await t.ensureVisible(k('frAskJoin2'));
    await step(t, 600);
    await t.tap(k('frAskJoin2'));
    await step(t, 1500);
    expect(fake.to('join_fast').single['p_id'], 'f1');
    expect(find.text('You’re in · $clock'), findsOneWidget);
    expect(find.text('Maya asked · 3 are in'), findsOneWidget);
    expect(s.planId, '18', reason: 'the same time never touches the plan');
    expect(s.friends.oncePlan(Friends.clock()), null);
    // one notification at the start, with the start's words; none once a fast runs
    final now = Friends.clock();
    final w = Notify.want(s, Notify.i, now, false).where((p) => p.id == Notify.idTogether).toList();
    expect(w.length, 1);
    expect(w.single.at, at.millisecondsSinceEpoch);
    expect(w.single.body, contains('Morning crew'));
    expect(Notify.want(s, Notify.i, at.millisecondsSinceEpoch + 1, false).where((p) => p.id == Notify.idTogether), isEmpty, reason: 'nothing after the start');
    // leaving
    await step(t, 3500);
    await t.tap(k('frAskLeave'));
    await step(t, 1500);
    expect(fake.to('leave_fast').length, 1);
    expect(k('frAskJoin'), findsOneWidget);
    expect(s.friends.joined, null);
    expect(Notify.want(s, Notify.i, Friends.clock(), false).where((p) => p.id == Notify.idTogether), isEmpty);
    await settle(t);
  });

  testWidgets('the same plan changes one fast only', (t) async {
    final fake = _fake(ask: FakeFriends.askOf(hours: 16));
    final s = await openFriends(t, fake: fake, prefs: _tip);
    expect(find.text('16:8 together today'), findsOneWidget);
    await t.tap(k('frAskOpen'));
    await step(t, 1200);
    expect(find.text('16:8 · 16 hours'), findsOneWidget);
    expect(find.text('16:8 · this fast only'), findsOneWidget);
    expect(find.text('It changes this one fast only. Your usual plan stays as it is.'), findsOneWidget);
    Navigator.of(t.element(k('frAskJoin2'))).pop();
    await step(t, 900);
    await t.tap(k('frAskJoin'));
    await step(t, 1500);
    final now = Friends.clock();
    expect(s.friends.oncePlan(now), '16');
    expect(s.plan.id, '16', reason: 'Today offers the group’s plan');
    expect(s.planId, '18', reason: 'the usual plan is not changed');
    expect(Notify.want(s, Notify.i, now, false).where((p) => p.id == Notify.idTogether), isEmpty, reason: 'no start time, no notification');
    s.start(s.plan, now);
    expect(s.cur!.goalH, 16);
    expect(s.friends.oncePlan(now), null);
    s.end(now + 60000);
    expect(s.plan.id, '18', reason: 'the next fast is on the usual plan again');
    await step(t, 5000);
    await settle(t);
  });

  testWidgets('picking your own plan after joining wins', (t) async {
    final s = await openFriends(t, fake: _fake(ask: FakeFriends.askOf(hours: 20, mine: true)), prefs: _tip);
    final now = Friends.clock();
    expect(s.plan.id, '20');
    s.choosePlan('13', now);
    expect(s.plan.id, '13');
    expect(s.friends.oncePlan(now), null);
    await step(t, 5000);
    await settle(t);
  });

  testWidgets('asking for the same plan', (t) async {
    final fake = _fake();
    await openFriends(t, fake: fake, prefs: _tip);
    await t.tap(k('frTogether'));
    await step(t, 1200);
    await t.tap(find.text('Same plan'));
    await step(t, 600);
    for (final h in togetherHours) {
      expect(t.getSize(k('frAskPlan$h')).height, greaterThanOrEqualTo(44));
    }
    expect(find.text('24 h'), findsNothing);
    await t.tap(k('frAskPlan13'));
    await step(t, 400);
    expect(find.textContaining('Everyone does 13:11 today'), findsOneWidget);
    await t.tap(k('frAskSend'));
    await step(t, 1500);
    final a = fake.to('ask_fast').single;
    expect([a['p_kind'], a['p_hours'], a['p_start']], ['plan', 13, null]);
    expect(find.text('You’re in · 13:11'), findsOneWidget);
    await settle(t);
  });

  testWidgets('Care mode keeps its own plan and can only ask up to 16:8', (t) async {
    final fake = _fake(ask: FakeFriends.askOf(hours: 20, mine: true));
    final s = await openFriends(t, fake: fake, prefs: _tip, extra: {'profile': {'fastedBefore': true, 'safety': true}, 'planId': '13'});
    expect(s.care, true);
    expect(s.friends.oncePlan(Friends.clock()), null);
    expect(s.plan.id, '13');
    await t.tap(k('frAskOpen'));
    await step(t, 1200);
    expect(find.text('Your own plan stays as it is: you fast along on it.'), findsOneWidget);
    expect(find.text('13:11 · your own plan'), findsOneWidget);
    await settle(t);
    fake.ask = null;
    await openFriends(t, fake: fake, prefs: _tip, extra: {'profile': {'fastedBefore': true, 'safety': true}, 'planId': '13'});
    await t.tap(k('frTogether'));
    await step(t, 1200);
    await t.tap(find.text('Same plan'));
    await step(t, 600);
    expect(k('frAskPlan13'), findsOneWidget);
    expect(k('frAskPlan16'), findsOneWidget);
    expect(k('frAskPlan18'), findsNothing);
    expect(k('frAskPlan20'), findsNothing);
    await settle(t);
  });

  testWidgets('中文, 360 pt: nothing clips', (t) async {
    final at = _in3h();
    await openFriends(t, fake: _fake(ask: FakeFriends.askOf(start: at)), prefs: _tip, lang: 'zh', size: const Size(360, 760));
    expect(find.text('${clockMs(at.millisecondsSinceEpoch)} 一起开始'), findsOneWidget);
    expect(find.text('Maya发起 · 2 人已加入'), findsOneWidget);
    expect(find.text('加入'), findsOneWidget);
    final pill = t.getRect(k('frAsk'));
    expect(pill.left, greaterThanOrEqualTo(16));
    expect(pill.right, lessThanOrEqualTo(344));
    await t.tap(k('frAskOpen'));
    await step(t, 1200);
    expect(find.text('今晚一起断食'), findsOneWidget);
    expect(t.takeException(), null);
    await settle(t);
  });
}
