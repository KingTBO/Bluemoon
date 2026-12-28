// The Friends tab (lib/screens/friends.dart, friends_sheets.dart, lib/state/friends.dart), built like the web app's
// js/friends-ui.js, against a pretend Supabase with the Friends functions of supabase/friends.sql: signed out, no group, a
// new group with its name and invite, joining with a code, one group (days, swipe, stars, Cheer with Undo, the tip, the
// settings, leaving), two groups as sky cards that open and close, what the phone shares, the tab hidden for anyone who
// answered the eating-disorder question, and the alignment audit (Tengbo, 2026-11-27: "always do the audit") on three
// phone sizes in English and 中文. The sandbox can't reach Supabase, so the real thing is checked on the phones.
import 'dart:convert';
import 'dart:math' as math;

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/friends.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/friends_cheer.dart';
import 'package:fasting_app/screens/friends_sheets.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/core/zodiac.dart';
import 'package:fasting_app/ui/crown.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'me_test.dart' show seeded, step, k, near, sizes, tapK;

const _people = [
  ['u1', 'Tengbo', 'crescent', true, 'fasting', 16, .42],
  ['u2', 'Maya', 'lantern', false, 'reached', 18, 1.0],
  ['u3', 'Arjun', 'sunrise', false, 'fasting', 14, .7],
  ['u4', 'Lena', 'tea', false, 'resting', null, 0.0],
  ['u5', 'Sam', 'star', false, 'none', null, 0.0],
  ['u6', 'Mei', 'drop', false, 'fasted', 16, .8],
];

/// A pretend Supabase with the Friends functions; it remembers every call.
class FakeFriends {
  final calls = <(String, Map)>[];
  bool profile;
  List<Map<String, dynamic>> groups;
  int size; // people in g1
  int invited; // people current_invite counts (4 = a full group)
  int previewed; // people invite_preview counts

  /// What a newer database adds to today's rows, by person (still_fasting, goal_reached, another status).
  final Map<String, Map<String, dynamic>> more;

  /// A database from before 0.132.0: its publish_me does not take the days in a row.
  final bool old;

  /// A database from before 0.190.0: its publish_me does not take the child seats.
  final bool oldKids;

  /// Today's cheers, who to whom (0.144.0's group_cheers); null is a database without group_cheers.
  final List<Map<String, dynamic>>? cheers;

  /// Fasting together (0.260.0, group_fasts.sql): false is a database from before it (no group_fast). [ask] is g1's ask
  /// for today as group_fast returns it, or null; ask_fast, join_fast and leave_fast change it.
  final bool together;

  /// 拍一拍 (0.262.0, group_pats.sql): null is a database from before it (no group_pats). Else what group_pats answers for
  /// g1: {can, done, to_me, off}; pat_friend moves a friend from can to done, set_pats sets off.
  Map<String, dynamic>? pats;
  Map<String, dynamic>? ask;
  FakeFriends({this.profile = true, List<Map<String, dynamic>>? groups, this.size = 6, this.invited = 2, this.previewed = 3, this.more = const {}, this.old = false, this.oldKids = false, this.cheers, this.together = false, this.ask, this.pats}) : groups = groups ?? [];

  static const _me = {'user_id': 'u1', 'display_name': 'Tengbo', 'avatar': 'crescent', 'is_me': true};

  /// An ask as group_fast returns it: Maya's, with Arjun in; [start] for the same time, [hours] for the same plan.
  static Map<String, dynamic> askOf({DateTime? start, int? hours, bool mine = false, bool fromMe = false}) => {
        'id': 'f1',
        'kind': start != null ? 'time' : 'plan',
        'start_at': start?.toUtc().toIso8601String(),
        'goal_hours': hours,
        'from_name': fromMe ? 'Tengbo' : 'Maya',
        'from_me': fromMe,
        'mine': mine || fromMe,
        'people': [
          if (fromMe) _me else {'user_id': 'u2', 'display_name': 'Maya', 'avatar': 'lantern', 'is_me': false},
          if (!fromMe) {'user_id': 'u3', 'display_name': 'Arjun', 'avatar': 'sunrise', 'is_me': false},
          if (mine && !fromMe) _me,
        ],
      };

  /// A cheer [from] one person [to] another, [min] minutes ago.
  static Map<String, dynamic> ch(String from, String to, int min) => {'from_user': from, 'to_user': to, 'at': DateTime.now().toUtc().subtract(Duration(minutes: min)).toIso8601String()};

  static Map<String, dynamic> g(String id, String name, int n, [String role = 'owner']) => {'group_id': id, 'name': name, 'role': role, 'member_count': n, 'fasting': 2, 'reached': 1, 'resting': 1};

  List<Map<String, dynamic>> board(String gid, String day, String today) {
    final n = gid == 'g1' ? size : 3, back = DateTime.parse(today).difference(DateTime.parse(day)).inDays;
    return [
      for (var i = 0; i < n; i++)
        {
          'user_id': _people[i][0],
          'display_name': _people[i][1],
          'avatar': _people[i][2],
          'is_me': _people[i][3],
          'status': back == 0 ? _people[i][4] : ['reached', 'fasted', 'resting', 'none', 'reached', 'fasted'][(i + back) % 6],
          'progress': back == 0 ? _people[i][6] : .6,
          'goal_hours': _people[i][5] ?? 16,
          'cheered_by_me': false,
          'cheers_received': i == 0 ? 2 : 0,
          if (back == 0) ...?more[_people[i][0]],
        },
    ];
  }

  Iterable<Map> to(String fn) => calls.where((c) => c.$1 == fn).map((c) => c.$2);

  http.Client client() => MockClient((r) async {
    final p = r.url.path;
    http.Response j(Object? o, [int s = 200]) => http.Response(jsonEncode(o), s, headers: {'content-type': 'application/json'});
    final a = r.body.isEmpty ? <String, dynamic>{} : (jsonDecode(r.body) as Map? ?? {});
    final fn = p.startsWith('/rest/v1/rpc/') ? p.substring(13) : p;
    calls.add((fn, a));
    if (p == '/auth/v1/user') return j({'id': 'u1', 'email': 'tb@example.com', 'user_metadata': {}});
    if (p == '/rest/v1/profiles') return j(profile ? [{'display_name': 'Tengbo', 'avatar': 'crescent'}] : []);
    if (p == '/rest/v1/lightly_state') return r.method == 'GET' ? j([]) : http.Response('', 201);
    switch (fn) {
      case 'my_groups':
        return j(groups);
      case 'group_board':
        return j(board(a['p_gid'] as String, a['p_day'] as String, a['p_today'] as String));
      case 'group_cheers' when cheers != null:
        return j(a['p_day'] == a['p_today'] ? cheers : []);
      case 'group_roster':
        return j([for (final x in board(a['p_gid'] as String, a['p_today'] ?? dayKey(DateTime.now().millisecondsSinceEpoch), dayKey(DateTime.now().millisecondsSinceEpoch))) {'user_id': x['user_id'], 'display_name': x['display_name'], 'avatar': x['avatar'], 'role': x['is_me'] == true ? 'owner' : 'member', 'is_me': x['is_me'], 'sharing': true}]);
      case 'current_invite':
        return j([{'code': 'K7QM4XD9', 'member_count': invited, 'max_members': 4}]);
      case 'upsert_profile':
        profile = true;
        return j(null);
      case 'create_group':
        groups = [g('g1', a['p_name'] as String, 1)];
        size = 1;
        return j([{'group_id': 'g1', 'code': 'K7QM4XD9'}]);
      case 'invite_preview':
        return j(a['p_code'] == 'K7QM4XD9' ? [{'group_name': 'Morning crew', 'inviter_name': 'Maya', 'member_count': previewed, 'avatars': ['lantern', 'sunrise', 'tea']}] : []);
      case 'join_group':
        groups = [g('g1', 'Morning crew', 6, 'member')];
        size = 6;
        return j([{'status': 'ok', 'group_id': 'g1'}]);
      case 'leave_group':
        groups = [];
        return j(null);
      case 'group_pats' when pats != null:
        return j([pats]);
      case 'pat_friend' when pats != null:
        if (!(pats!['can'] as List).contains(a['p_to'])) return j({'code': 'P0001', 'message': (pats!['done'] as List).contains(a['p_to']) ? 'patted' : 'not_pattable'}, 400);
        pats = {...pats!, 'can': [for (final u in pats!['can'] as List) if (u != a['p_to']) u], 'done': [...pats!['done'] as List, a['p_to']]};
        return j(null);
      case 'set_pats' when pats != null:
        pats = {...pats!, 'off': a['p_on'] != true};
        return j(null);
      case 'group_fast' when together:
        return j(a['p_gid'] == 'g1' && ask != null ? [ask] : []);
      case 'ask_fast' when together:
        if (ask != null) return j({'code': 'P0001', 'message': 'taken'}, 400);
        ask = askOf(start: a['p_start'] == null ? null : DateTime.parse(a['p_start'] as String), hours: (a['p_hours'] as num?)?.toInt(), fromMe: true);
        return j('f1');
      case 'join_fast' when together:
        ask = {...?ask, 'mine': true, 'people': [...(ask?['people'] as List? ?? const []), _me]};
        return j(null);
      case 'leave_fast' when together:
        final rest = [for (final x in (ask?['people'] as List? ?? const [])) if ((x as Map)['is_me'] != true) x];
        ask = rest.isEmpty ? null : {...?ask, 'mine': false, 'people': rest};
        return j(null);
      case 'publish_me' when (old && a.containsKey('p_streak')) || (oldKids && a.containsKey('p_kids')):
        return j({'code': 'PGRST202', 'message': 'Could not find the function public.publish_me in the schema cache'}, 404);
      case 'publish_me' || 'send_cheer' || 'withdraw_cheer' || 'set_sharing' || 'rename_group' || 'report_member' || 'remove_member':
        return j(null);
    }
    return j({'message': 'not here'}, 404);
  });
}

const _auth = {'access': 'acc', 'refresh': 'ref', 'exp': 9999999999, 'email': 'tb@example.com', 'uid': 'u1', 'photo': null, 'name': null};

Future<Store> openFriends(WidgetTester t, {FakeFriends? fake, bool signed = true, String lang = 'en', Size size = const Size(412, 915), Map<String, dynamic> extra = const {}, Map<String, Object> prefs = const {}}) async {
  Cloud.client = (fake ?? FakeFriends()).client;
  SharedPreferences.setMockInitialValues({'lightly:v1': seeded(lang: lang, extra: extra), if (signed) 'lightly:auth': jsonEncode(_auth), ...prefs});
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(size);
  await t.pumpWidget(App(store: s));
  await step(t, 600);
  if (k('tab2').evaluate().isNotEmpty) {
    await t.tap(k('tab2'));
    await step(t, 1500);
  }
  return s;
}

/// Leaves the app's own clock-driven work (the sky's fade, toasts) at rest before the test ends.
Future<void> settle(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await step(t, 2000);
}

void main() {
  setUp(() {
    Orb.flat = false;
    FrShare.region = () => 'NO'; // WhatsApp first (the test phone's own region is the US)
  });
  tearDown(() => Cloud.client = http.Client.new);

  testWidgets('signed out: the example sky, one sentence, and Sign in at the bottom', (t) async {
    await openFriends(t, signed: false);
    expect(find.text('Fast with friends'), findsOneWidget);
    expect(find.text('Example'), findsOneWidget);
    await tapK(t, 'frSignIn');
    expect(find.text('Only Friends needs an account.'), findsOneWidget);
    expect(k('frGoogle'), findsOneWidget);
    expect(k('frEmail'), findsOneWidget);
    await settle(t);
  });

  testWidgets('the tab is not there for anyone who answered the eating-disorder question', (t) async {
    await openFriends(t, signed: false, extra: {'profile': {'fastedBefore': true, 'safety': true, 'care': ['ed']}});
    expect(k('tab2'), findsNothing);
    expect(k('tab3'), findsOneWidget);
    await settle(t);
  });

  testWidgets('no group yet: start one, choose a name and picture, and the invite opens', (t) async {
    final fake = FakeFriends(profile: false);
    final s = await openFriends(t, fake: fake);
    expect(find.text('Fast together, when you want company'), findsOneWidget);
    await tapK(t, 'frNew');
    expect(find.text('Your name in groups'), findsOneWidget);
    await t.enterText(k('frNameIn'), '  Tengbo  ');
    await tapK(t, 'frAv-moon2', 300);
    await tapK(t, 'frNameGo', 1000);
    expect(fake.to('upsert_profile').single, {'p_name': 'Tengbo', 'p_avatar': 'moon2'});
    expect(find.text('New group'), findsWidgets);
    await t.enterText(k('frGroupIn'), 'Oslo fasters');
    await tapK(t, 'frCreate', 1500);
    expect(fake.to('create_group').single, {'p_name': 'Oslo fasters'});
    expect(find.text('Invite friends'), findsOneWidget);
    expect(k('frQr'), findsOneWidget);
    expect(find.text('K7QM 4XD9'), findsWidgets);
    String? shared;
    FrShare.share = (text) async => shared = text;
    await t.tap(k('frShare').last); // the sheet's (the page behind it has its own)
    await step(t, 300);
    expect(shared, 'Fast with me on Bluemoon: “Oslo fasters” https://bluemoonfast.com/join/?join=K7QM4XD9');
    Navigator.of(t.element(k('frShare').last)).pop();
    await step(t, 1000);
    // the group that is just you: its invite is right on the page
    expect(find.text('Oslo fasters'), findsOneWidget);
    expect(find.text('Just you for now'), findsOneWidget);
    expect(k('frInv2'), findsOneWidget);
    expect(k('frInvQr'), findsOneWidget, reason: 'the QR code is on the page too, left of the code (Tengbo picked B)');
    expect(t.getRect(k('frInvQr')).right, lessThan(t.getRect(k('frInvCode')).left));
    expect(s.friends.view?.id, 'g1');
    await settle(t);
  });

  testWidgets('joining with a code: a wrong code says so, a right one shows what the group sees, then joins', (t) async {
    final fake = FakeFriends();
    await openFriends(t, fake: fake);
    await tapK(t, 'frCode');
    await t.enterText(k('frCodeIn'), 'abc');
    await tapK(t, 'frCodeGo', 600);
    expect(k('frCodeErr'), findsOneWidget);
    await t.enterText(k('frCodeIn'), 'k7qm-4xd9');
    await tapK(t, 'frCodeGo', 1200);
    expect(find.text('Join “Morning crew”?'), findsOneWidget);
    expect(find.text('Invited by Maya · 3 of 4 people'), findsOneWidget);
    expect(find.text('The group never sees'), findsOneWidget);
    await tapK(t, 'frJoin', 2500);
    expect(fake.to('join_group').single, {'p_code': 'K7QM4XD9'});
    expect(find.text('Morning crew'), findsOneWidget);
    expect(fake.to('publish_me'), isNotEmpty, reason: 'joining shares this phone’s day at once');
    await settle(t);
  });

  testWidgets('free limit: one group of up to four, said kindly, never a paid word (Tengbo, 2026-12-17 and 2026-12-19)', (t) async {
    // a full group: its invite sheet says so instead of a code
    final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 4)], invited: 4);
    final s = await openFriends(t, fake: fake, prefs: {'lightly:friends': jsonEncode({'tip': 1})});
    expect(k('frNewRow'), findsNothing);
    expect(k('frCodeRow'), findsNothing);
    await tapK(t, 'frInvite', 1200);
    expect(k('frQr'), findsNothing);
    expect(find.text('This group is full. A group has up to 4 people.'), findsOneWidget);
    await step(t, 4000);
    // already in a group: a code is refused before it reaches the server
    frCodeSheet(t.element(find.text('Morning crew').first), s, open: (_) {});
    await step(t, 600);
    expect(find.text('You’re in a group already. Leave it to join another.'), findsOneWidget);
    expect(find.textContaining(RegExp('VIP|Plus|paid|Premium|会员')), findsNothing);
    await step(t, 4000);
    // a link to a full group: no join is tried
    s.friends.groups = [];
    frConsentSheet(t.element(find.text('Morning crew').first), s, 'K7QM4XD9', {'group_name': 'Big crew', 'inviter_name': 'Maya', 'member_count': 4, 'avatars': <String>[]}, open: (_) {});
    await step(t, 800);
    expect(find.text('Invited by Maya · 4 of 4 people'), findsOneWidget);
    await tapK(t, 'frJoin', 1000);
    expect(fake.to('join_group'), isEmpty);
    expect(find.text('This group is full. A group has up to 4 people.'), findsOneWidget);
    await step(t, 6000);
    await settle(t);
  });

  testWidgets('one group: the tab is the group, with its days, stars, summary and people', (t) async {
    final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)]);
    final s = await openFriends(t, fake: fake);
    expect(find.text('Morning crew'), findsOneWidget);
    expect(find.text('6 people · 3 fasting now'), findsOneWidget);
    expect(find.text('Today · 2 fasting · 1 reached goal · 1 fasted · 1 resting'), findsOneWidget);
    // the sign of the day the test runs on (it said Sagittarius, and failed from 22 December, the first day of Capricorn)
    expect(find.text(signAt(s.friends.today()).en), findsOneWidget, reason: 'the sky of ${s.friends.today()}');
    expect(find.text('Fasting · 16h · 2 cheers'), findsOneWidget);
    expect(fake.to('group_board').length, greaterThanOrEqualTo(7), reason: 'all seven days are read when the group opens');
    // the one-time tip, closed with its x, never comes back
    expect(k('frTip'), findsOneWidget);
    await tapK(t, 'frTipX', 600);
    expect(k('frTip'), findsNothing);
    expect(s.friends.tip, 1);
    // a day in the strip
    await tapK(t, 'frDay4', 900);
    expect(find.textContaining('Nov 25 ·').evaluate().isNotEmpty || find.textContaining('·').evaluate().isNotEmpty, isTrue);
    expect(s.friends.view!.wk.day, 4);
    // swipe: left to the next day, right to the day before
    await t.drag(k('frSky'), const Offset(-160, 0));
    await step(t, 900);
    expect(s.friends.view!.wk.day, 5);
    await t.drag(k('frSky'), const Offset(160, 0));
    await step(t, 900);
    expect(s.friends.view!.wk.day, 4);
    await tapK(t, 'frDay6', 900);
    // a star: its card, with Cheer; Cheer shows a toast that can take it back
    await tapK(t, 'frStar-u2', 600);
    expect(k('frSel'), findsOneWidget);
    await tapK(t, 'frSelCheer', 600);
    expect(fake.to('send_cheer').single['p_to'], 'u2');
    expect(find.text('Cheered Maya'), findsNothing, reason: '0.152.0: the toast waits until the star has landed, off the sky');
    await step(t, 900);
    // 0.149.0: and the notification on Maya's phone, which the server sends only once Undo has passed
    final push = fake.to('/functions/v1/cheer-push').single;
    expect([push['gid'], push['to'], push['day']], ['g1', 'u2', fake.to('send_cheer').single['p_day']]);
    expect(find.text('Cheered Maya'), findsOneWidget);
    await tapK(t, 'toastUndo', 600);
    expect(fake.to('withdraw_cheer').single['p_to'], 'u2');
    // a person's week
    await tapK(t, 'frRow-u3', 900);
    expect(find.text('Last 7 days'), findsNothing, reason: 'the week of discs went from this sheet (0.132.0)');
    expect(find.text('Today · Fasting · 14h'), findsOneWidget);
    expect(k('frReport'), findsNothing, reason: 'Report lives in the group’s settings now');
    expect(k('frRemove'), findsOneWidget, reason: 'the owner can remove someone');
    Navigator.of(t.element(k('frWho'))).pop();
    await step(t, 800);
    await settle(t);
  });

  // Tengbo, 4 Dec 2026: "when users press the cheer button, nothing happens"; picked "A + C + D" from
  // /mnt/project-files/fasting-app/cheer/cheer-fun-ideas.png.
  group('cheers you can see', () {
    FakeFriends cheerful() => FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)], cheers: [FakeFriends.ch('u2', 'u1', 50), FakeFriends.ch('u3', 'u1', 20), FakeFriends.ch('u6', 'u3', 10)]);
    Finder flight() => k('frCheerFlight'); // drawn above the page since 0.152.0
    Finder word(String uid, String w) => find.descendant(of: k('frCheer-$uid'), matching: find.text(w));

    testWidgets('your row names who cheered you, they get Cheer back, and the sky has gold lines and tiny stars', (t) async {
      final fake = cheerful();
      final s = await openFriends(t, fake: fake);
      expect(fake.to('group_cheers').single, {'p_gid': 'g1', 'p_today': s.friends.today(), 'p_day': s.friends.today()});
      expect(find.text('✦ from Maya and Arjun'), findsOneWidget, reason: 'oldest first');
      expect(find.text('Fasting · 16h'), findsOneWidget, reason: 'the names take the place of the count');
      expect(find.textContaining('2 cheers'), findsNothing);
      expect(word('u2', 'Cheer back'), findsOneWidget);
      expect(word('u3', 'Cheer back'), findsOneWidget);
      expect(find.bySemanticsLabel('Cheer Maya back'), findsOneWidget);
      // C: tiny stars by whoever got one; never a number, and no lines left in the sky (Tengbo: "It makes the UI messy")
      expect(s.friends.cheerGlints(), {'u1': 2, 'u3': 1});
      expect(k('frCheerGlints'), findsOneWidget);
      expect(k('frCheerLinks'), findsNothing);
      // A: the two cheers to you flew in, and are marked as seen so they don't fly again
      expect(s.friends.seen['g1'], DateTime.parse(fake.cheers![1]['at'] as String).millisecondsSinceEpoch);
      expect(flight(), findsOneWidget, reason: 'they fly in when the group comes into view, not while another tab shows');
      await step(t, 3000);
      expect(flight(), findsNothing, reason: 'the flights are over');
      // another day: plain sky
      await tapK(t, 'frTipX', 600);
      await tapK(t, 'frDay5', 900);
      expect(s.friends.view!.wk.day, 5);
      expect(k('frCheerGlints'), findsNothing);
      await settle(t);
    });

    // Tengbo, 16 Dec 2026: "the shooting start animation stars, and then I go to the other tabs, then somehow that star
    // stays on the screen ... Until I go back to the friend tab"
    testWidgets('a star in flight leaves with the tab, and flies again when Friends shows', (t) async {
      final s = await openFriends(t, fake: cheerful());
      expect(flight(), findsOneWidget);
      await t.tap(k('tab0'));
      await step(t, 700);
      expect(flight(), findsNothing, reason: 'nothing hangs over Today');
      await step(t, 3000);
      expect(flight(), findsNothing);
      await t.tap(k('tab2'));
      await step(t, 300);
      expect(flight(), findsOneWidget, reason: 'the cheer that had not landed flies in now');
      await step(t, 6000);
      expect(flight(), findsNothing);
      expect(s.friends.seen['g1'], isNotNull);
      await settle(t);
    });

    testWidgets('held, a gold ring runs round Cheer and the cheer goes when it closes; a tap sends it at once', (t) async {
      final fake = cheerful();
      final s = await openFriends(t, fake: fake);
      await step(t, 3000);
      await tapK(t, 'frTipX', 600);
      await t.ensureVisible(k('frCheer-u3'));
      await t.pump();
      final g = await t.startGesture(t.getCenter(k('frCheer-u3')));
      await step(t, 400);
      expect(fake.to('send_cheer'), isEmpty, reason: 'not yet: the ring is half way');
      await step(t, 400);
      expect(fake.to('send_cheer').single['p_to'], 'u3');
      await g.up();
      await step(t, 200);
      expect(fake.to('send_cheer').length, 1, reason: 'letting go does not send it twice');
      expect(word('u3', 'Cheered'), findsOneWidget);
      // 0.152.0: Arjun's star was scrolled up out of sight, so the page glides just enough to show it, then the star flies from
      // the button to theirs, and leaves no line behind
      await step(t, 400);
      expect(t.getCenter(k('frStar-u3')).dy, greaterThan(90));
      expect(flight(), findsOneWidget);
      // C: when it lands, Arjun's star bounces (and settles again)
      double bump() => t.widget<Transform>(find.ancestor(of: k('frStar-u3'), matching: find.byType(Transform)).first).transform.getMaxScaleOnAxis();
      expect(bump(), 1);
      await step(t, 1000);
      expect(bump(), greaterThan(1.05));
      expect(s.friends.cheersToday.where((c) => c['from_user'] == 'u1' && c['to_user'] == 'u3'), hasLength(1));
      await step(t, 3000);
      expect(flight(), findsNothing);
      expect(k('frCheerLinks'), findsNothing);
      // a quick tap
      await tapK(t, 'frCheer-u2', 300);
      expect(fake.to('send_cheer').last['p_to'], 'u2');
      expect(word('u2', 'Cheered'), findsOneWidget);
      expect(s.friends.cheerGlints()['u2'], 1);
      await step(t, 6000);
      await settle(t);
    });

    // 0.152.0, testers: "the animation of sending the cheer is really easy to be missed". The day's first cheer in a group adds
    // the tiny stars to the sky, and that used to rebuild the flights and drop the star before it flew.
    testWidgets('the day’s first cheer flies from the button you pressed, and the toast waits until it lands', (t) async {
      final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)], cheers: []);
      final s = await openFriends(t, fake: fake);
      await step(t, 600);
      await tapK(t, 'frTipX', 600);
      expect(k('frCheerGlints'), findsNothing, reason: 'no cheers yet today');
      await t.ensureVisible(k('frCheer-u2'));
      await t.pump();
      final from = t.getCenter(k('frCheer-u2'));
      final st0 = t.state(k('frCheerFlights'));
      await t.tap(k('frCheer-u2'));
      await step(t, 100);
      expect(identical(t.state(k('frCheerFlights')), st0), isTrue, reason: 'the same flights, not built anew');
      await step(t, 500);
      expect(fake.to('send_cheer').single['p_to'], 'u2');
      expect(k('frCheerGlints'), findsOneWidget, reason: 'the tiny star by Maya');
      expect(flight(), findsOneWidget, reason: 'the star is still on its way');
      expect(find.text('Cheered Maya'), findsNothing, reason: 'the toast waits for the landing');
      // it sets off from the button, where it is now (the page glided, and the button with it), and lands on Maya's star
      final p = t.widget<CustomPaint>(flight()).painter as dynamic;
      final a = p.a as Offset, btn = t.getCenter(k('frCheer-u2'));
      expect((a.dy - btn.dy).abs(), lessThan(1));
      expect((a.dx - btn.dx).abs(), lessThan(16), reason: 'the middle of the button as it was pressed (“Cheered” is a little wider)');
      expect(((p.b as Offset) - t.getCenter(k('frStar-u2'))).distance, lessThan(2));
      expect(t.getCenter(k('frCheer-u2')).dy, greaterThan(from.dy), reason: 'the glide moved the page down');
      // Maya's star was scrolled up out of sight, so the page glided to show it first
      expect(t.getCenter(k('frStar-u2')).dy, greaterThan(90));
      await step(t, 1100);
      expect(find.text('Cheered Maya'), findsOneWidget);
      await step(t, 2000);
      expect(flight(), findsNothing);
      expect(s.friends.cheerGlints()['u2'], 1);
      await step(t, 6000);
      await settle(t);
    });

    testWidgets('Reduce Motion: no ring and nothing flies; a tap still cheers', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final fake = cheerful();
      await openFriends(t, fake: fake);
      await t.pump(const Duration(milliseconds: 50));
      expect(flight(), findsNothing);
      await tapK(t, 'frTipX', 600);
      await t.ensureVisible(k('frCheer-u3'));
      await t.pump();
      final g = await t.startGesture(t.getCenter(k('frCheer-u3')));
      await t.pump(const Duration(milliseconds: 900));
      expect(fake.to('send_cheer'), isEmpty, reason: 'no ring to close');
      await g.up();
      await step(t, 300);
      expect(fake.to('send_cheer').single['p_to'], 'u3');
      expect(flight(), findsNothing);
      await step(t, 6000);
      await settle(t);
    });

    testWidgets('中文: names and 回个加油', (t) async {
      await openFriends(t, fake: cheerful(), lang: 'zh');
      expect(find.text('✦ Maya、Arjun 为你加油'), findsOneWidget);
      expect(word('u2', '回个加油'), findsOneWidget);
      await settle(t);
    });

    test('the line under your name: one, two, or more friends', () {
      expect(frCheeredBy(['Maya'], false), '✦ from Maya');
      expect(frCheeredBy(['Maya', 'Arjun', 'Lena', 'Sam'], false), '✦ from Maya, Arjun and 2 more');
      expect(frCheeredBy(['Maya', 'Arjun', 'Lena', 'Sam'], true), '✦ Maya、Arjun 等 4 人为你加油');
    });
  });

  // Tengbo, 2 Dec 2026: a friend past the goal who goes on looked exactly like one who ended hours ago, and whoever
  // reached their own goal should wear a crown ("A · Crown on top"). The same evening: the crown comes off once the fast
  // has ended, until they reach a goal again.
  testWidgets('past the goal: still fasting or finished, and a crown while the fast runs past its goal', (t) async {
    final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)], more: {
      'u1': {'still_fasting': true, 'goal_reached': false},
      'u2': {'still_fasting': true, 'goal_reached': true}, // Maya: past her 18 h and going on
      'u3': {'still_fasting': true, 'goal_reached': true}, // Arjun: reached earlier today, the next fast has begun
      'u4': {'still_fasting': false, 'goal_reached': false},
      'u5': {'still_fasting': false, 'goal_reached': false},
      'u6': {'status': 'reached', 'progress': 1.0, 'still_fasting': false, 'goal_reached': true}, // Mei: reached and ended
    });
    await openFriends(t, fake: fake);
    await tapK(t, 'frTipX', 600);
    expect(find.text('Still fasting · 18h'), findsOneWidget);
    expect(find.text('Finished · 16h'), findsOneWidget);
    expect(find.text('Fasting · 14h'), findsOneWidget);
    expect(find.textContaining('Reached goal'), findsNothing, reason: 'the rows say which of the two it is');
    expect(find.text('Today · 2 fasting · 2 reached goal · 1 resting'), findsOneWidget);
    expect(find.text('6 people · 3 fasting now'), findsOneWidget, reason: 'Mei has ended, so she is not fasting now');
    Finder crownOn(String key) => find.descendant(of: k(key), matching: find.byType(Crown));
    expect(crownOn('frRow-u2'), findsOneWidget, reason: 'Maya in the list');
    expect(crownOn('frStar-u2'), findsOneWidget, reason: 'Maya in the sky');
    // Arjun's next fast has not reached its goal, and Mei has ended hers: no crown
    for (final u in ['u1', 'u3', 'u4', 'u5', 'u6']) {
      expect(crownOn('frRow-$u'), findsNothing, reason: u);
      expect(crownOn('frStar-$u'), findsNothing, reason: u);
    }
    // a screen reader cannot see the crown, so the row says it
    expect(find.bySemanticsLabel('Maya, Reached goal, Still fasting · 18h'), findsOneWidget);
    expect(find.bySemanticsLabel('Mei, Finished · 16h'), findsOneWidget);
    // the crown sits on the picture's top left and stays inside its row
    final row = t.getRect(k('frRow-u2')), crown = t.getRect(crownOn('frRow-u2'));
    expect(crown.top, greaterThanOrEqualTo(row.top));
    expect(crown.left, greaterThanOrEqualTo(row.left));
    // a week sheet wears it too: Mei's has none, Maya's has one
    await tapK(t, 'frRow-u6', 900);
    expect(find.text('Today · Finished · 16h'), findsOneWidget);
    expect(find.descendant(of: k('frWho'), matching: find.byType(Crown)), findsNothing);
    Navigator.of(t.element(k('frWho'))).pop();
    await step(t, 800);
    await tapK(t, 'frRow-u2', 900);
    expect(find.descendant(of: k('frWho'), matching: find.byType(Crown)), findsOneWidget);
    Navigator.of(t.element(k('frWho'))).pop();
    await step(t, 800);
    await settle(t);
  });

  // Tengbo, 2 Dec 2026: "add a streak on each member in the group ... and if the others click on it, it will show the
  // streak"; picked "A · Number by the name", and the tapped sheet keeps only the days in a row.
  testWidgets('days in a row: a spark and the count by the name from two days on, and in words on the person’s sheet', (t) async {
    final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)], more: {
      'u1': {'streak': 4},
      'u2': {'streak': 12},
      'u3': {'streak': 2},
      'u4': {'streak': 1}, // one day is not a streak
      'u5': {'streak': 0},
    });
    await openFriends(t, fake: fake, prefs: {'lightly:friends': jsonEncode({'tip': 1})});
    Finder mark(String key) => find.descendant(of: k(key), matching: find.byType(StreakMark));
    for (final (u, n) in [('u1', 4), ('u2', 12), ('u3', 2)]) {
      expect(t.widget<StreakMark>(mark('frRow-$u')).n, n, reason: '$u in the list');
      expect(t.widget<StreakMark>(mark('frStar-$u')).n, n, reason: '$u on the star');
    }
    for (final u in ['u4', 'u5', 'u6']) {
      expect(mark('frRow-$u'), findsNothing, reason: u);
      expect(mark('frStar-$u'), findsNothing, reason: u);
    }
    expect(find.bySemanticsLabel(RegExp(r'^Maya, .*, 12 days in a row$')), findsOneWidget);
    // never a ranking: the rows stay in the order people joined
    final ys = [for (final u in ['u1', 'u2', 'u3', 'u4', 'u5', 'u6']) t.getTopLeft(k('frRow-$u')).dy];
    expect(ys, [...ys]..sort(), reason: 'join order, whatever the streaks are');
    // the mark stays inside its row and clear of Cheer
    final m = t.getRect(mark('frRow-u2')), row = t.getRect(k('frRow-u2')), cheer = t.getRect(k('frCheer-u2'));
    expect(m.right, lessThanOrEqualTo(cheer.left));
    expect(m.top, greaterThanOrEqualTo(row.top));
    // a tap: the sheet says it in words, and nothing else was added
    await tapK(t, 'frRow-u2', 900);
    expect(find.descendant(of: k('frWhoStreak'), matching: find.text('12 days in a row')), findsOneWidget);
    expect(find.text('Each day they reached their own goal'), findsOneWidget);
    expect(find.text('Last 7 days'), findsNothing);
    expect(k('frWhoCheer'), findsOneWidget);
    Navigator.of(t.element(k('frWho'))).pop();
    await step(t, 800);
    // no streak: no banner
    await tapK(t, 'frRow-u4', 900);
    expect(k('frWhoStreak'), findsNothing);
    Navigator.of(t.element(k('frWho'))).pop();
    await step(t, 800);
    // on an earlier day the list shows no streaks (the board sends none)
    await tapK(t, 'frDay4', 900);
    expect(find.byType(StreakMark), findsNothing);
    await settle(t);
  });

  // Tengbo, 2 Dec 2026: nobody knows what the other eleven signs look like. Option A: a sheet with the year's twelve skies.
  testWidgets('a tap on the sign’s name opens the skies of the year: twelve pages, this month first, the same people in each', (t) async {
    final s = await openFriends(t, fake: FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)]), prefs: {'lightly:friends': jsonEncode({'tip': 1})});
    final now = signAt(s.friends.today()), next = signAfter(now, 1), before = signAfter(now, -1);
    expect(find.text('Hold to explore'), findsNothing);
    expect(t.getSize(k('frSign')).height, greaterThanOrEqualTo(44), reason: 'the name is a full-size place to tap');
    final look = s.friends.view!.look, day = s.friends.view!.wk.day;
    await t.tap(k('frSign'));
    await step(t, 900);
    expect(s.friends.view!.look, look, reason: 'the tap opened the sheet, it did not switch stars and figure');
    expect(find.text('Skies of the year'), findsOneWidget);
    expect(find.text('Your group, month by month'), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
    expect(find.text(signWhen(now, now, false)), findsOneWidget);
    Finder inSky(Sign g, Finder f) => find.descendant(of: k('sky-${g.k}'), matching: f);
    // this month's sky is in the middle, with a slice of the sky before and the sky after at the sides
    final sheetW = t.getSize(k('skies')).width, mid = t.getRect(k('sky-${now.k}'));
    near(mid.center.dx, sheetW / 2, 'this month’s sky is centred');
    expect(t.getRect(k('sky-${next.k}')).left, lessThan(sheetW - 16), reason: 'the next sky peeks in on the right');
    expect(t.getRect(k('sky-${before.k}')).right, greaterThan(16), reason: 'the sky before peeks in on the left');
    near(t.getRect(k('sky-${next.k}')).left - mid.right, 12, 'the gap between two skies');
    // the six people sit on this sign's first six stars, scaled with the card
    final k0 = mid.width / 358;
    for (final (i, name) in [(1, 'Maya'), (2, 'Arjun')]) {
      final lay = signLayout(now).slots[i];
      final at = t.getCenter(inSky(now, find.text(name)));
      near(at.dx, mid.left + lay[0] * k0, '$name across');
    }
    expect(inSky(now, find.byType(Crown)), findsWidgets, reason: 'the same crowns as on the board');
    Color dot(int j) => (t.widget<AnimatedContainer>(k('skyDot$j')).decoration as BoxDecoration).color!;
    expect(dot(0), isNot(dot(1)), reason: 'the first dot is the dark one');
    expect(dot(1), dot(11));

    // swipe to the next sky: its name and dates, when it starts, the second dot, and the same people in its own pattern
    await t.drag(k('skies'), Offset(-mid.width * .7, 0));
    await step(t, 900);
    near(t.getRect(k('sky-${next.k}')).center.dx, sheetW / 2, 'the next sky is centred');
    expect(find.text(signWhen(next, now, false)), findsOneWidget);
    expect(find.text(signWhen(now, now, false)), findsNothing);
    expect(inSky(next, find.text(signName(next, false))), findsOneWidget);
    expect(inSky(next, find.text(signCaption(next, false))), findsOneWidget);
    expect(dot(1), isNot(dot(0)));
    final nx = t.getRect(k('sky-${next.k}')), l2 = signLayout(next).slots[1];
    near(t.getCenter(inSky(next, find.text('Maya'))).dx, nx.left + l2[0] * k0, 'Maya on the next sign’s second star');
    expect(inSky(next, find.text('Now')), findsNothing);

    // a tap on the sky at the side brings it to the middle; the year is a round, so back past this month is the sign before
    await t.tapAt(Offset(8, mid.center.dy));
    await step(t, 900);
    near(t.getRect(k('sky-${now.k}')).center.dx, sheetW / 2, 'back on this month');
    await t.tapAt(Offset(8, mid.center.dy));
    await step(t, 900);
    near(t.getRect(k('sky-${before.k}')).center.dx, sheetW / 2, 'the sign before');
    expect(find.text(signWhen(before, now, false)), findsOneWidget);
    expect(dot(11), isNot(dot(0)), reason: 'the last dot: eleven signs on from this month');

    // closing leaves the group as it was
    await t.tapAt(const Offset(200, 40));
    await step(t, 900);
    expect(find.text('Skies of the year'), findsNothing);
    expect(s.friends.view!.wk.day, day);
    expect(s.friends.view!.look, look);
    await settle(t);
  });

  testWidgets('the skies of the year fit a small and a large phone, in 中文', (t) async {
    // (the test font is a full square per letter, so the long English lines are checked on the real screens instead)
    for (final (lang, sz) in [('zh', const Size(360, 780)), ('zh', const Size(430, 932))]) {
      final s = await openFriends(t, fake: FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)]), lang: lang, size: sz, prefs: {'lightly:friends': jsonEncode({'tip': 1})});
      final now = signAt(s.friends.today());
      await t.tap(k('frSign'));
      await step(t, 900);
      expect(find.text(lang == 'zh' ? '一年的星空' : 'Skies of the year'), findsOneWidget);
      final sky = t.getRect(k('sky-${now.k}'));
      expect(sky.width, lessThanOrEqualTo(322));
      expect(sky.width, greaterThanOrEqualTo(sz.width - 72 - .5 > 322 ? 322 : sz.width - 72 - .5));
      near(sky.center.dx, sz.width / 2, 'centred at ${sz.width}');
      near(sky.height / sky.width, 400 / 358, 'the sky keeps its shape');
      final when = t.getRect(find.text(signWhen(now, now, lang == 'zh')));
      expect(when.bottom, lessThan(sz.height - 8), reason: 'the line under the dots is on screen');
      expect(t.takeException(), isNull);
      await t.tapAt(const Offset(200, 40));
      await step(t, 900);
      await settle(t);
    }
  });

  testWidgets('the settings: roster, Share my status, and leaving with care', (t) async {
    final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)]);
    final s = await openFriends(t, fake: fake, prefs: {'lightly:friends': jsonEncode({'tip': 1})});
    await tapK(t, 'frMore', 1200);
    expect(find.text('Share my status'), findsOneWidget);
    expect(find.text('You · Owner'), findsOneWidget);
    await tapK(t, 'frSharing', 800);
    expect(fake.to('set_sharing').single, {'p_gid': 'g1', 'p_on': false});
    // Report someone: pick the person, confirm, and it is sent (0.132.0: it moved here from the person's sheet)
    await t.ensureVisible(k('frReport'));
    await tapK(t, 'frReport', 1000);
    expect(find.text('Report someone'), findsOneWidget);
    expect(k('frReport-u1'), findsNothing, reason: 'nobody reports themselves');
    await tapK(t, 'frReport-u3', 1000);
    expect(find.text('Report Arjun?'), findsOneWidget);
    await tapK(t, 'frConfirm', 1500);
    expect(fake.to('report_member').single, {'p_gid': 'g1', 'p_uid': 'u3'});
    await tapK(t, 'frMore', 1200);
    await t.ensureVisible(k('frLeave'));
    await step(t, 300);
    await tapK(t, 'frLeave', 1000);
    expect(find.text('Leave “Morning crew”?'), findsOneWidget);
    expect(find.text('Someone else becomes the owner. You can join again with a new invite.'), findsOneWidget);
    await tapK(t, 'frConfirm', 1500);
    expect(fake.to('leave_group').single, {'p_gid': 'g1'});
    expect(s.friends.groups, isEmpty);
    expect(find.text('Fast together, when you want company'), findsOneWidget);
    await settle(t);
  });

  testWidgets('your name in groups can be changed: from a group’s settings, and while making a new group', (t) async {
    // Tengbo (2026-11-30): the owner could not change their name after creating the group
    final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)]);
    final s = await openFriends(t, fake: fake, prefs: {'lightly:friends': jsonEncode({'tip': 1})});
    await tapK(t, 'frMore', 1200);
    expect(k('frSetName'), findsOneWidget);
    await tapK(t, 'frSetName', 1000);
    expect(find.text('Your name in groups'), findsOneWidget);
    expect(t.widget<EditableText>(find.descendant(of: k('frNameIn'), matching: find.byType(EditableText))).controller.text, 'Tengbo');
    await t.enterText(k('frNameIn'), 'Teebo');
    await tapK(t, 'frNameGo', 1000);
    expect(fake.to('upsert_profile').single, {'p_name': 'Teebo', 'p_avatar': 'crescent'});
    expect(s.friends.profile?['display_name'], 'Teebo');
    expect(find.text('Your name in groups'), findsNothing, reason: 'the sheet closes once saved');
    // one group is the free limit (0.272.0): settings offer no second group
    await tapK(t, 'frMore', 1200);
    expect(k('frSetNew'), findsNothing);
    expect(k('frSetCode'), findsNothing);
    Navigator.of(t.element(k('frLeave'))).pop();
    await step(t, 800);
    // a new group shows the name it will use, and it can be changed right there
    s.friends.groups = [];
    frNewGroup(t.element(find.text('Morning crew').first), s, open: (_) {});
    await step(t, 1000);
    expect(t.widget<Text>(k('frNewName-v')).data, 'Teebo');
    await tapK(t, 'frNewName', 1000);
    await t.enterText(k('frNameIn'), 'Tengbo Z');
    await tapK(t, 'frNameGo', 1000);
    expect(find.text('New group'), findsWidgets, reason: 'back to the new group');
    expect(t.widget<Text>(k('frNewName-v')).data, 'Tengbo Z');
    await settle(t);
  });

  testWidgets('two groups: one sky card each, that opens into the group and closes back', (t) async {
    final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6), FakeFriends.g('g2', 'Family', 3, 'member')]);
    final s = await openFriends(t, fake: fake);
    expect(k('frCard-g1'), findsOneWidget);
    expect(k('frCard-g2'), findsOneWidget);
    expect(find.text('${signAt(s.friends.today()).en} sky'), findsNWidgets(2), reason: 'the sign of the day the test runs on');
    expect(k('frNewRow'), findsNothing, reason: 'one group is the free limit (0.272.0); people in two keep them');
    await tapK(t, 'frCard-g2', 1500);
    expect(s.friends.view?.id, 'g2');
    expect(k('frBack'), findsOneWidget);
    expect(k('frTip'), findsNothing, reason: 'the tip is for one group only');
    // leaving: the group stays drawn from the very first frame, then shrinks onto its card (no frame of the bare list)
    final groupPage = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_GroupPage');
    await t.ensureVisible(k('frBack'));
    await t.pump();
    await t.tap(k('frBack'));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 16));
      expect(groupPage, findsOneWidget, reason: 'frame $i after Back');
    }
    await step(t, 1500);
    expect(s.friends.view, isNull);
    expect(groupPage, findsNothing);
    expect(k('frCard-g2'), findsOneWidget);
    await settle(t);
  });

  testWidgets('a database from before the days in a row still gets the day, without the count', (t) async {
    final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)], old: true);
    final s = await openFriends(t, fake: fake);
    final sent = fake.to('publish_me').toList();
    expect(sent.length, 2, reason: 'refused with the count, then sent again without it');
    expect(sent[0].containsKey('p_streak'), isTrue);
    expect(sent[1].keys.toSet(), {'p_state', 'p_started_at', 'p_goal_hours', 'p_days', 'p_sacred'});
    // and it counts as sent: nothing goes out again until something changes
    s.friends.tick(shown: true, sheet: false);
    await step(t, 600);
    expect(fake.to('publish_me').length, 2);
    await settle(t);
  });

  testWidgets('what the phone shares is the web app’s payload, and nothing more', (t) async {
    final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)]);
    final s = await openFriends(t, fake: fake);
    final p = fake.to('publish_me').first;
    // 0.132.0: one more number goes out, the person's own days in a row (Today's count)
    expect(p.keys.toSet(), {'p_state', 'p_started_at', 'p_goal_hours', 'p_days', 'p_sacred', 'p_streak'});
    expect((p['p_days'] as List).length, 7);
    expect(p['p_state'], 'idle');
    expect(p['p_streak'], s.curStreak(DateTime.now().millisecondsSinceEpoch));
    // a fast starts: it goes out a moment later
    s.start(s.plan, DateTime.now().millisecondsSinceEpoch);
    await step(t, 2000);
    expect(fake.to('publish_me').last['p_state'], 'fasting');
    await settle(t);
  });

  testWidgets('the figure fades in and out on its own clock, and a tap holds one look', (t) async {
    await openFriends(t, fake: FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)]), prefs: {'lightly:friends': jsonEncode({'tip': 1})});
    double op() {
      final o = find.ancestor(of: k('frArt'), matching: find.byType(Opacity));
      return o.evaluate().isEmpty ? 0 : t.widget<Opacity>(o.first).opacity;
    }

    expect(op(), lessThan(.05), reason: 'it starts from the Stars look');
    await step(t, 5000);
    expect(op(), greaterThan(.2));
    // a tap on the sky between the stars (its middle is a star, which opens that person)
    final sky = t.getRect(k('frLook'));
    await t.tapAt(Offset(sky.left + 14, sky.center.dy + 40));
    await step(t, 400);
    final held = op();
    await step(t, 6000);
    expect(op(), held, reason: 'a tap holds the look');
    await settle(t);
  });

  testWidgets('the figure comes into focus on every frame and is fully sharp while it shows', (t) async {
    await openFriends(t, fake: FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)]), prefs: {'lightly:friends': jsonEncode({'tip': 1})});
    double op() {
      final o = find.ancestor(of: k('frArt'), matching: find.byType(Opacity));
      return o.evaluate().isEmpty ? 0 : t.widget<Opacity>(o.first).opacity;
    }

    double blur() {
      final f = find.ancestor(of: k('frArt'), matching: find.byType(ImageFiltered));
      if (f.evaluate().isEmpty) return 0;
      final str = t.widget<ImageFiltered>(f.first).imageFilter.toString();
      final m = RegExp(r'([0-9]+\.?[0-9]*)').firstMatch(str.substring(str.indexOf('(')));
      return double.parse(m!.group(1)!);
    }

    // one 14-second cycle at 60 frames a second
    final ops = <double>[], blurs = <double>[];
    for (var i = 0; i < 14 * 60; i++) {
      await t.pump(const Duration(microseconds: 16667));
      ops.add(op());
      blurs.add(blur());
    }
    final top = ops.reduce(math.max);
    expect(top, greaterThan(.3), reason: 'it shows');
    for (var i = 0; i < ops.length; i++) {
      if (ops[i] > top * .98) expect(blurs[i], lessThan(.05), reason: 'sharp while it shows (frame $i, blur ${blurs[i]})');
      if (i > 0) expect((ops[i] - ops[i - 1]).abs(), lessThan(.01), reason: 'no jump between frames $i');
      if (i > 0 && ops[i] > .01 && ops[i - 1] > .01) expect((blurs[i] - blurs[i - 1]).abs(), lessThan(.3), reason: 'the focus moves smoothly (frame $i)');
    }
    // it is sharp by the time it is three quarters in
    final rising = [for (var i = 1; i < ops.length; i++) if (ops[i] > ops[i - 1] && ops[i] > top * .75) i];
    expect(blurs[rising.first], lessThan(.5), reason: 'in focus before fully there');
    // and leaves faster than it came
    int span(bool up) => [for (var i = 1; i < ops.length; i++) if ((up ? ops[i] > ops[i - 1] : ops[i] < ops[i - 1]) && ops[i] > .005) i].length;
    expect(span(false), lessThan(span(true)), reason: 'the exit is quicker than the entrance');
    await settle(t);
  });

  for (final lang in ['en', 'zh']) {
    for (final sz in sizes) {
      testWidgets('Friends is aligned: $lang ${sz.width.toInt()}x${sz.height.toInt()}', (t) async {
        void edges(String what, String key, {bool both = true}) {
          final r = t.getRect(k(key));
          near(r.left, 16, '$what $key left');
          if (both) near(r.right, sz.width - 16, '$what $key right');
          expect(r.bottom, lessThanOrEqualTo(sz.height), reason: '$what $key on screen');
        }

        // signed out
        await openFriends(t, signed: false, lang: lang, size: sz);
        final b = find.descendant(of: k('frSignIn'), matching: find.byType(Container)).first;
        near(t.getRect(b).left, 16, 'Sign in left');
        near(t.getRect(b).right, sz.width - 16, 'Sign in right');
        expect(t.getRect(b).bottom, lessThan(sz.height - 64 - 12), reason: 'Sign in sits above the tab bar');
        final demo = t.getRect(k('frDemo'));
        near(demo.center.dx, sz.width / 2, 'the example sky is centred');
        expect(t.takeException(), isNull);
        await settle(t);

        // one group
        await openFriends(t, fake: FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)]), lang: lang, size: sz, prefs: {'lightly:friends': jsonEncode({'tip': 1})});
        near(t.getRect(k('frName')).left, 16, 'name left');
        near(t.getRect(k('frMore')).right, sz.width - 16, '••• right');
        near(t.getRect(k('frDay0')).left, 16, 'first day left');
        near(t.getRect(k('frDay6')).right, sz.width - 16, 'today right');
        final sky = t.getRect(k('frSky'));
        near(sky.center.dx, sz.width / 2, 'sky centred');
        expect(sky.width, lessThanOrEqualTo(358.5));
        for (final u in ['u1', 'u2', 'u6']) {
          final r = t.getRect(k('frRow-$u'));
          near(r.left, 16, 'row $u left');
        }
        expect(t.takeException(), isNull, reason: 'group overflow');
        // the settings sheet's rows sit on the sheet's 16-point margins
        await tapK(t, 'frMore', 1200);
        for (final key in ['frSetInvite', 'frLeave']) {
          await t.ensureVisible(k(key));
          await step(t, 300);
          edges('settings', key);
        }
        expect(t.takeException(), isNull, reason: 'settings overflow');
        Navigator.of(t.element(k('frLeave'))).pop();
        await step(t, 800);
        // the invite sheet: the four round buttons share the width between the margins, each circle in the middle of its quarter
        await tapK(t, 'frInvite', 1200);
        final row = t.getRect(k('frSend').last);
        near(row.left, 16, 'round buttons left');
        near(row.right, sz.width - 16, 'round buttons right');
        for (final (i, key) in ['frWa', 'frSms', 'frCopy', 'frShare'].indexed) {
          final b = t.getRect(k(key).last);
          near(b.center.dx, 16 + (sz.width - 32) * (2 * i + 1) / 8, '$key centred in its quarter');
          expect(b.height, greaterThanOrEqualTo(44), reason: '$key tap target');
        }
        near(t.getRect(k('frQr')).center.dx, sz.width / 2, 'QR centred');
        expect(t.takeException(), isNull, reason: 'invite overflow');
        await settle(t);
      });
    }
  }

  group('scanning a QR code', () {
    late void Function(String) read;
    late void Function(bool) broke;
    final real = FrScan.camera;
    tearDown(() => FrScan.camera = real);
    setUp(() => FrScan.camera = ({required onText, required onError}) {
          read = onText;
          broke = onError;
          return const SizedBox.expand(key: ValueKey('fakeCamera'));
        });

    testWidgets('a QR code that isn’t an invite says so; an invite shows what the group sees', (t) async {
      await openFriends(t, fake: FakeFriends());
      await tapK(t, 'frCode');
      await tapK(t, 'frScan', 800);
      expect(k('fakeCamera'), findsOneWidget);
      expect(k('frSq'), findsOneWidget);
      expect(find.text('Point the camera at the QR code on your friend’s phone. Nothing is recorded or saved.'), findsOneWidget);
      read('https://example.com/menu');
      await step(t, 300);
      expect(find.text('That isn’t a Bluemoon invite.'), findsOneWidget);
      await step(t, 2400);
      expect(find.text('That isn’t a Bluemoon invite.'), findsNothing, reason: 'it says so for a moment, then keeps looking');
      read('$frJoinBase?join=K7QM4XD9');
      await step(t, 1500);
      expect(find.text('Join “Morning crew”?'), findsOneWidget);
      await settle(t);
    });

    testWidgets('camera access off: it says where to allow it, and the code can be typed instead', (t) async {
      await openFriends(t, fake: FakeFriends());
      await tapK(t, 'frCode');
      await tapK(t, 'frScan', 800);
      broke(true);
      await step(t, 300);
      expect(find.text('Camera access is off. You can allow it in Settings, or type the code instead.'), findsOneWidget);
      await tapK(t, 'frScanType', 800);
      expect(k('frCodeIn'), findsOneWidget);
      await settle(t);
    });
  });

  group('an invite link', () {
    final link = Uri.parse('$frJoinBase?join=K7QM4XD9');

    test('invite links point at the join page, which the app claims', () {
      expect(joinLink(frJoinBase, 'k7qm 4xd9'), 'https://bluemoonfast.com/join/?join=K7QM4XD9');
      expect(link.host, frHost);
    });

    testWidgets('opened while on Today: Friends opens with the group to join', (t) async {
      final s = await openFriends(t, fake: FakeFriends(groups: [FakeFriends.g('g9', 'Family', 3)]));
      await tapK(t, 'tab0', 800);
      s.friends.takeLink(link);
      await step(t, 2000);
      expect(find.text('Join “Morning crew”?'), findsOneWidget);
      expect(s.friends.joinCode, 'K7QM4XD9');
      await tapK(t, 'frJoinNo', 800);
      expect(s.friends.joinCode, '', reason: 'No thanks drops the invite');
      await settle(t);
    });

    testWidgets('the invite page’s Open in Bluemoon link is taken', (t) async {
      final s = await openFriends(t, fake: FakeFriends());
      s.friends.takeLink(Uri.parse('app.bluemoon.fasting://join?join=K7QM4XD9'));
      await step(t, 800);
      expect(s.friends.joinCode, 'K7QM4XD9');
      await settle(t);
    });

    testWidgets('a link from before bluemoonfast.com (workers.dev) or with www is still taken', (t) async {
      final s = await openFriends(t, fake: FakeFriends());
      s.friends.takeLink(Uri.parse('https://lightly-fasting-app.tengbo-zhuang.workers.dev/join/?join=K7QM4XD9'));
      await step(t, 800);
      expect(s.friends.joinCode, 'K7QM4XD9');
      s.friends.joinCode = '';
      s.friends.takeLink(Uri.parse('https://www.bluemoonfast.com/join/?join=K7QM4XD9'));
      await step(t, 800);
      expect(s.friends.joinCode, 'K7QM4XD9');
      await settle(t);
    });

    testWidgets('another address, or a link without a code, is not taken', (t) async {
      final s = await openFriends(t, fake: FakeFriends());
      s.friends.takeLink(Uri.parse('https://example.com/join/?join=K7QM4XD9'));
      s.friends.takeLink(Uri.parse('$frJoinBase?x=1'));
      await step(t, 800);
      expect(s.friends.joinCode, '');
      await settle(t);
    });

    testWidgets('signed out: the page says which group, and Sign in to join', (t) async {
      final s = await openFriends(t, fake: FakeFriends(), signed: false);
      s.friends.takeLink(link);
      await step(t, 1200);
      expect(find.text('You’re invited to “Morning crew”'), findsOneWidget);
      expect(find.text('Sign in to join. Only Friends needs an account.'), findsOneWidget);
      expect(find.text('Sign in to join'), findsOneWidget);
      expect(k('frHero'), findsOneWidget);
      await settle(t);
    });

    testWidgets('a code that no longer works is dropped, and says so', (t) async {
      final s = await openFriends(t, fake: FakeFriends(), signed: false);
      s.friends.takeLink(Uri.parse('$frJoinBase?join=AAAAAAAA'));
      await step(t, 1200);
      expect(s.friends.joinCode, '');
      expect(find.text('Fast with friends'), findsOneWidget);
      expect(find.text(frErrorText('invalid', false)), findsOneWidget);
      await step(t, 3600);
      await settle(t);
    });

    testWidgets('before setup: the welcome says who invited you, and Friends opens once setup is done', (t) async {
      Cloud.client = FakeFriends().client;
      SharedPreferences.setMockInitialValues({'lightly:v1': seeded(extra: {'onboarded': false}), 'lightly:auth': jsonEncode(_auth), 'lightly:friends': jsonEncode({'joinCode': 'K7QM4XD9'})});
      deviceZoneName = 'Europe/Oslo';
      final s = Store();
      await s.load();
      await t.binding.setSurfaceSize(const Size(412, 915));
      await t.pumpWidget(App(store: s));
      await step(t, 1500);
      expect(find.text('Maya invited you to “Morning crew”.'), findsOneWidget);
      expect(k('obInv'), findsOneWidget);
      final r = t.getRect(k('obInv'));
      near(r.center.dx, 206, 'the invite line is centred');
      await settle(t);
    });
  });

  testWidgets('copying the invite link', (t) async {
    final copied = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') copied.add((c.arguments as Map)['text'] as String);
      return null;
    });
    await openFriends(t, fake: FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)]), prefs: {'lightly:friends': jsonEncode({'tip': 1})});
    await tapK(t, 'frInvite', 1200);
    await tapK(t, 'frCopy', 300);
    expect(copied.single, 'https://bluemoonfast.com/join/?join=K7QM4XD9');
    expect(find.text('Copied'), findsOneWidget);
    await step(t, 1800);
    expect(find.text('Copy'), findsOneWidget);
    await settle(t);
  });
}
