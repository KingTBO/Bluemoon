// Ramadan's two group notifications (0.200.0, Tengbo's "Ok to deploy", 2026-12-10): "Wake the table" under the lanterns in
// the two hours before dawn wakes the group's friends who turned on "Wake me for suhoor" (once per group per night, the
// server keeps the count; supabase/functions/cheer-push, kind 'suhoor'); on Eid day "Send Eid Mubarak" reaches the
// person's groups (kind 'eid'), and the share sheet stays for someone without a group. Against a pretend Supabase. Run with
// TZ=Europe/Oslo (as CI does). Ramadan 1448 starts 8 February 2027; Eid is 9 March.
import 'dart:convert';

import 'package:fasting_app/core/ramadan.dart' show ramadanOn;
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/fasts.dart';
import 'package:fasting_app/screens/friends_sheets.dart';
import 'package:fasting_app/screens/ram_table.dart';
import 'package:fasting_app/screens/today.dart';
import 'package:fasting_app/state/friends.dart';
import 'package:fasting_app/state/ram.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'friends_ui_test.dart' show FakeFriends, settle;
import 'me_test.dart' show step, k, near, sizes;
import 'ram_table_test.dart' show at, openRam;

/// The pretend Supabase of Friends, plus the push function and who woke the group tonight.
class WakeFake extends FakeFriends {
  String status; // what the function answers: sent, already, not_ready
  String? woken; // suhoor_woken's answer
  final fn = <Map>[];
  final asked = <Map>[]; // suhoor_woken's questions
  WakeFake({this.status = 'sent', this.woken, int groups = 1})
    : super(groups: [FakeFriends.g('g1', 'Family', 6), if (groups > 1) FakeFriends.g('g2', 'Work', 3)].take(groups).toList());

  @override
  http.Client client() {
    final inner = super.client();
    http.Response j(Object? o) => http.Response(jsonEncode(o), 200, headers: {'content-type': 'application/json'});
    return MockClient((r) async {
      if (r.url.path == '/functions/v1/cheer-push') {
        fn.add(jsonDecode(r.body) as Map);
        return j({'status': status, if (status == 'already') 'by': 'Maya', if (status == 'sent') 'n': 3});
      }
      if (r.url.path == '/rest/v1/rpc/suhoor_woken') {
        asked.add(jsonDecode(r.body) as Map);
        return j(woken);
      }
      final c = http.Request(r.method, r.url)
        ..headers.addAll(r.headers)
        ..body = r.body;
      return http.Response.fromStream(await inner.send(c));
    });
  }
}

void main() {
  // Ramadan mode is switched off for the launch (0.269.0); these tests keep it working for when it comes back
  setUpAll(() => ramadanOn = true);
  tearDownAll(() => ramadanOn = false);
  setUp(() {
    Orb.flat = false;
    FrShare.region = () => 'NO';
  });
  tearDown(() {
    Cloud.client = http.Client.new;
    Friends.clock = Now.ms;
    TodayScreen.clock = Now.ms;
  });

  /// The dawn of 21 February 2027 in Oslo (day 14), read off the app's own prayer engine.
  Future<int> dawn21(WidgetTester t) async {
    final s = await openRam(t, at(2, 20, 12), fake: WakeFake());
    final d = s.ramTimesAt(at(2, 20, 12)).dawnNext;
    await settle(t);
    return d;
  }

  testWidgets('the window: the two hours before a Ramadan dawn, in Ramadan mode, never in Care mode', (t) async {
    final s = await openRam(t, at(2, 20, 12), fake: WakeFake());
    final dn = s.ramTimesAt(at(2, 20, 12)).dawnNext;
    expect(ramWakeWindow(s, at(2, 20, 12)), isNull, reason: 'not by day');
    expect(ramWakeWindow(s, dn - 2 * 3600000 - 60000), isNull, reason: 'not earlier than two hours before');
    final w = ramWakeWindow(s, dn - 40 * 60000)!;
    expect(w.night, '2027-02-21');
    expect(w.dawn, dn);
    expect(ramWakeWindow(s, dn + 60000), isNull, reason: 'not once dawn has come');
    // the night before the first day already counts, Eid morning does not
    final d1 = s.ramTimesAt(at(2, 7, 12)).dawnNext;
    expect(ramWakeWindow(s, d1 - 30 * 60000)?.night, '2027-02-08');
    final eid = s.ramTimesAt(at(3, 8, 12)).dawnNext;
    expect(ramWakeWindow(s, eid - 30 * 60000), isNull, reason: 'no suhoor on Eid');
    s.careKeys = ['diab'];
    s.profile = Profile(fastedBefore: true, safety: true);
    expect(ramWakeWindow(s, dn - 40 * 60000), isNull, reason: 'Care mode');
    await settle(t);
  });

  testWidgets('before dawn the family table offers Wake the table; a tap wakes it once and says so', (t) async {
    final dn = await dawn21(t);
    final fake = WakeFake();
    await openRam(t, dn - 45 * 60000, fake: fake);
    expect(k('wakeTable'), findsOneWidget);
    expect(find.text('Wake the table'), findsOneWidget);
    expect(find.text('Wakes friends who turned on Wake me for suhoor. Once a night.'), findsOneWidget);
    expect(fake.asked.single, {'p_gid': 'g1', 'p_night': '2027-02-21'});
    await t.tap(k('wakeTable'));
    await step(t, 600);
    expect(fake.fn.single, {'kind': 'suhoor', 'gid': 'g1', 'night': '2027-02-21'});
    expect(find.textContaining('You woke the table'), findsOneWidget);
    expect(k('wakeTable'), findsNothing, reason: 'once a night: no second tap');
    await settle(t);
  });

  testWidgets('someone else woke the table already: their name, and no button', (t) async {
    final dn = await dawn21(t);
    await openRam(t, dn - 30 * 60000, fake: WakeFake(woken: 'Maya'));
    await step(t, 400);
    expect(find.text('Maya woke the table'), findsOneWidget);
    expect(k('wakeTable'), findsNothing);
    await settle(t);
  });

  testWidgets('a tap that comes second hears who was first; a server not ready yet says to try again', (t) async {
    final dn = await dawn21(t);
    await openRam(t, dn - 30 * 60000, fake: WakeFake(status: 'already'));
    await t.tap(k('wakeTable'));
    await step(t, 600);
    expect(find.text('Maya woke the table'), findsOneWidget);
    await settle(t);
    await openRam(t, dn - 30 * 60000, fake: WakeFake(status: 'not_ready'));
    await t.tap(k('wakeTable'));
    await step(t, 600);
    expect(k('wakeTable'), findsOneWidget);
    expect(find.text('Couldn’t wake the table just now. Try again in a moment.'), findsOneWidget);
    await settle(t);
  });

  testWidgets('by day, outside Ramadan, and on another day of the week there is no Wake the table', (t) async {
    await openRam(t, at(2, 20, 12), fake: WakeFake());
    expect(k('wakeTable'), findsNothing);
    await settle(t);
    await openRam(t, at(4, 20, 4), fake: WakeFake());
    expect(k('wakeTable'), findsNothing);
    await settle(t);
  });

  for (final lang in ['en', 'zh']) {
    for (final sz in sizes) {
      testWidgets('Wake the table is aligned: $lang ${sz.width.toInt()}', (t) async {
        final dn = await dawn21(t);
        await openRam(t, dn - 45 * 60000, fake: WakeFake(), lang: lang, size: sz);
        final b = t.getRect(k('wakeTable'));
        near(b.left, 16, 'left margin');
        near(b.right, sz.width - 16, 'right margin');
        expect(b.height >= 44, isTrue);
        final n = t.getRect(k('wakeNote'));
        expect(n.left >= 16 && n.right <= sz.width - 16, isTrue);
        expect(t.takeException(), isNull);
        if (lang == 'zh') expect(find.text('叫醒大家'), findsOneWidget);
        await settle(t);
      });
    }
  }

  group('Eid Mubarak to the groups', () {
    Future<void> eid(WidgetTester t, WakeFake fake) async {
      await openRam(t, at(3, 9, 9), fake: fake);
      TodayScreen.clock = () => at(3, 9, 9);
      await t.tap(k('tab0'));
      await step(t, 1200);
      expect(k('eidMoment'), findsOneWidget);
    }

    testWidgets('signed in with one group: it goes to that group, and the button says so', (t) async {
      final fake = WakeFake();
      await eid(t, fake);
      await t.tap(k('eidSend'));
      await step(t, 600);
      expect(fake.fn.single, {'kind': 'eid', 'gid': 'g1', 'day': '2027-03-09'});
      expect(find.text('Sent to Family ✓'), findsOneWidget);
      await t.tap(k('eidSend'));
      await step(t, 400);
      expect(fake.fn.length, 1, reason: 'once');
      await settle(t);
    });

    testWidgets('two groups: both, and the button says your groups', (t) async {
      final fake = WakeFake(groups: 2);
      await eid(t, fake);
      await t.tap(k('eidSend'));
      await step(t, 800);
      expect(fake.fn.map((m) => m['gid']), ['g1', 'g2']);
      expect(find.text('Sent to your groups ✓'), findsOneWidget);
      await settle(t);
    });

    testWidgets('a server not ready yet falls back to the share sheet', (t) async {
      String? shared;
      final keep = FrShare.share;
      FrShare.share = (x) async => shared = x;
      addTearDown(() => FrShare.share = keep);
      await eid(t, WakeFake(status: 'not_ready'));
      await t.tap(k('eidSend'));
      await step(t, 600);
      expect(shared, 'Eid Mubarak! 🌙');
      expect(find.text('Send Eid Mubarak'), findsOneWidget);
      await settle(t);
    });
  });
}
