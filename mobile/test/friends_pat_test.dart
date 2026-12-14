// 拍一拍 (0.262.0; Tengbo, 2026-12-14: "如果朋友很久没断食了 可以提醒他", then picked the gentle one: "改成拍一拍 … 今晚一起断食").
// A friend who has not fasted for three days gets a button on their row. One tap sends one notification, once a week,
// an invitation and never a reproach. The app itself never reminds anyone. Off in Me, and off by itself in Care mode.
import 'dart:convert';

import 'package:fasting_app/core/friends.dart';
import 'package:flutter_test/flutter_test.dart';

import 'friends_ui_test.dart' show FakeFriends, openFriends, settle;
import 'me_test.dart' show step, k;

final _tip = {'lightly:friends': jsonEncode({'tip': 1})};
Map<String, dynamic> _p({List<String> can = const ['u5'], List<String> done = const [], List<String> toMe = const [], bool off = false}) => {'can': can, 'done': done, 'to_me': toMe, 'off': off};
FakeFriends _fake([Map<String, dynamic>? pats]) => FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)], cheers: [], pats: pats);

void main() {
  test('the words', () {
    expect(frPattedBy([], false), '');
    expect(frPattedBy(['Maya'], false), 'Maya nudged you 👋');
    expect(frPattedBy(['Maya'], true), 'Maya 拍了拍你 👋');
    expect(frPattedBy(['Maya', 'Arjun'], false), 'Maya and Arjun nudged you 👋');
    expect(frPattedBy(['Maya', 'Arjun', 'Mei'], true), 'Maya等 3 人 拍了拍你 👋');
    for (final w in [frPattedBy(['Maya'], false), frPattedBy(['Maya'], true), frErrorText('patted', false), frErrorText('patted', true)]) {
      expect(w.toLowerCase(), isNot(contains('lazy')));
      expect(w, isNot(contains('偷懒')));
    }
  });

  testWidgets('a database from before it: no button anywhere', (t) async {
    final s = await openFriends(t, fake: _fake(), prefs: _tip);
    expect(s.friends.view!.pats, null);
    expect(find.text('Nudge'), findsNothing);
    await settle(t);
  });

  testWidgets('only the friend the server names gets Nudge; one tap sends it once', (t) async {
    final fake = _fake(_p());
    final s = await openFriends(t, fake: fake, prefs: _tip);
    await t.ensureVisible(k('frRow-u5'));
    await step(t, 600);
    expect(k('frPat-u5'), findsOneWidget);
    expect(find.text('Nudge'), findsOneWidget);
    for (final u in ['u1', 'u2', 'u3', 'u4', 'u6']) {
      expect(k('frPat-$u'), findsNothing, reason: 'fasting, resting or done: never nudged');
    }
    expect(t.getSize(k('frPat-u5')).height, greaterThanOrEqualTo(44));
    // nothing on the row counts days
    expect(find.textContaining('days'), findsNothing);
    await t.tap(k('frPat-u5'));
    await step(t, 1500);
    final a = fake.to('pat_friend').single;
    expect([a['p_gid'], a['p_to'], a['p_today']], ['g1', 'u5', s.friends.today()]);
    final push = fake.to('/functions/v1/cheer-push').where((c) => c['kind'] == 'pat').toList();
    expect(push.length, 1);
    expect([push.single['gid'], push.single['to']], ['g1', 'u5']);
    expect(find.text('You nudged Sam 👋'), findsOneWidget);
    expect(find.text('Nudged'), findsOneWidget);
    // a second tap does nothing more
    await t.tap(k('frPat-u5'));
    await step(t, 1200);
    expect(fake.to('pat_friend').length, 1);
    await step(t, 4000);
    await settle(t);
  });

  testWidgets('nudged this week already: the button rests', (t) async {
    final fake = _fake(_p(can: [], done: ['u5']));
    await openFriends(t, fake: fake, prefs: _tip);
    await t.ensureVisible(k('frRow-u5'));
    await step(t, 600);
    expect(find.text('Nudged'), findsOneWidget);
    await t.tap(k('frPat-u5'));
    await step(t, 1200);
    expect(fake.to('pat_friend'), isEmpty);
    await settle(t);
  });

  testWidgets('your own row says who nudged you, 中文 too; another day says nothing', (t) async {
    await openFriends(t, fake: _fake(_p(can: [], toMe: ['Maya'])), prefs: _tip, lang: 'zh');
    expect(find.textContaining('Maya 拍了拍你 👋', findRichText: true), findsOneWidget);
    await t.tap(k('frDay5'));
    await step(t, 900);
    expect(find.textContaining('拍了拍你', findRichText: true), findsNothing);
    expect(find.text('拍一拍'), findsNothing);
    await settle(t);
  });

  testWidgets('Care mode turns nudges to you off by itself, and Me has no switch', (t) async {
    final fake = _fake(_p(can: []));
    final s = await openFriends(t, fake: fake, prefs: _tip, extra: {'profile': {'fastedBefore': true, 'safety': true}, 'planId': '13'});
    expect(s.care, true);
    await step(t, 600);
    expect(fake.to('set_pats').last['p_on'], false);
    expect(fake.pats!['off'], true);
    await settle(t);
  });

  testWidgets('the switch in Me turns them off and on', (t) async {
    final fake = _fake(_p());
    final s = await openFriends(t, fake: fake, prefs: _tip);
    expect(s.friends.patsOn, true);
    expect(fake.to('set_pats'), isEmpty, reason: 'on by default, nothing to tell');
    await s.friends.setPats(false);
    expect(fake.to('set_pats').single['p_on'], false);
    expect(fake.pats!['off'], true);
    await s.friends.setPats(true);
    expect(fake.pats!['off'], false);
    await step(t, 600);
    await settle(t);
  });
}
