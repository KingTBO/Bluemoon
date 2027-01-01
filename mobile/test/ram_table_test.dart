// Ramadan's family table (0.190.0, step 6 of 7; Tengbo picked "A · Lanterns", 2026-12-09): in Ramadan mode a group's sky
// becomes a night of lanterns, one per person, each lit at that person's own iftar; rows say one word each; Cheer shows only
// in a friend's last two hours before iftar; a parent can add child seats (no phone, no account) that the group sees as a
// nickname and today's word. Never anyone else's place or iftar time. Plus the alignment audit on three phone sizes in
// English and 中文. Run with TZ=Europe/Oslo (as CI does). Ramadan 1448 starts 8 February 2027, so 20 February is day 13.
import 'dart:convert';

import 'package:fasting_app/core/ramadan.dart' show ramadanOn;
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/friends.dart';
import 'package:fasting_app/screens/today.dart';
import 'package:fasting_app/state/friends.dart';
import 'package:fasting_app/state/ram.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/crown.dart';
import 'package:fasting_app/ui/fmt.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/screens/friends_sheets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'friends_ui_test.dart' show FakeFriends, openFriends, settle;
import 'me_test.dart' show seeded, step, k, near, sizes, tapK;

int at(int m, int d, int h, [int min = 0]) => DateTime(2027, m, d, h, min).millisecondsSinceEpoch;

/// Today's Ramadan rows: Tengbo (you) and Arjun fasting, Maya's iftar done, Lena resting; Arjun is in his last two hours,
/// Maya has two child seats.
const _ram = {
  'u1': {'ramadan': true, 'goal_hours': null, 'near_iftar': false},
  'u2': {
    'ramadan': true,
    'goal_hours': null,
    'near_iftar': false,
    'kids': [
      {'n': 'Zayd', 'w': 'full'},
      {'n': 'Amina', 'w': 'none'},
    ],
  },
  'u3': {'ramadan': true, 'goal_hours': null, 'near_iftar': true},
  'u4': {'ramadan': false, 'near_iftar': false},
};

/// Friends at [now] in Ramadan mode, with one group.
Future<Store> openRam(WidgetTester t, int now, {FakeFriends? fake, String lang = 'en', Size size = const Size(412, 915), Map<String, Map<String, dynamic>> more = _ram, Map<String, dynamic> extra = const {}}) {
  Friends.clock = () => now;
  TodayScreen.clock = () => now;
  return openFriends(
    t,
    fake: fake ?? FakeFriends(groups: [FakeFriends.g('g1', 'Family', 6)], more: more),
    lang: lang,
    size: size,
    extra: {'ramNext': '2027-02-08', ...extra},
    prefs: {'lightly:friends': jsonEncode({'tip': 1})},
  );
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

  group('the words and the rules', () {
    test('one word for each person, and an older database still reads', () {
      expect(frRamWord({'status': 'fasting', 'ramadan': true}, false), 'Fasting');
      expect(frRamWord({'status': 'reached', 'ramadan': true}, false), 'Iftar done');
      expect(frRamWord({'status': 'resting'}, false), 'Resting today');
      expect(frRamWord({'status': 'reached', 'ramadan': true}, true), '已开斋');
      expect(frRamWord({'status': 'fasting', 'ramadan': true}, true), '斋戒中');
      // an everyday fast in a Ramadan group keeps its own line
      expect(frRamWord({'status': 'fasting', 'ramadan': false, 'goal_hours': 16, 'progress': .5}, false), frRowText({'status': 'fasting', 'goal_hours': 16, 'progress': .5}, false));
      // no 'ramadan' field: a fast without hours is a Ramadan one
      expect(frIsRam({'status': 'fasting', 'goal_hours': null}), isTrue);
      expect(frIsRam({'status': 'fasting', 'goal_hours': 16}), isFalse);
      expect(frIsRam({'status': 'resting'}), isFalse);
      expect(frLit({'status': 'reached'}), isTrue);
      expect(frLit({'status': 'fasting'}), isFalse);
    });

    test('Cheer only in the last two hours, never after iftar; a database that cannot say lets it through', () {
      expect(frRamCheerable({'status': 'fasting', 'near_iftar': true}), isTrue);
      expect(frRamCheerable({'status': 'fasting', 'near_iftar': false}), isFalse);
      expect(frRamCheerable({'status': 'fasting'}), isTrue);
      expect(frRamCheerable({'status': 'reached', 'near_iftar': true}), isFalse);
    });

    test('child seats from the board: nickname and word only, anything else is dropped', () {
      expect(frKids({
        'kids': [
          {'n': 'Zayd', 'w': 'full'},
          {'n': 'Amina', 'w': 'half'},
          {'n': 'X', 'w': 'maybe'},
          {'n': 3, 'w': 'full'},
          'Omar',
        ],
      }), [(name: 'Zayd', word: 'full'), (name: 'Amina', word: 'half')]);
      expect(frKids({'kids': null}), isEmpty);
      expect(frKids({}), isEmpty);
      expect([for (final w in ['full', 'half', 'none', '']) frKidWord(w, false)], ['Full day', 'Half day', 'Not today', 'Not marked today']);
      expect([for (final w in ['full', 'half', 'none', '']) frKidWord(w, true)], ['整天', '半天', '今天不斋', '今天还没标记']);
    });

    test('the payload carries the seats only when given', () {
      final p = frPayload(fasts: const [], flexUsed: const [], off: const [], now: at(2, 20, 12));
      expect(p.containsKey('p_kids'), isFalse);
      final q = frPayload(fasts: const [], flexUsed: const [], off: const [], now: at(2, 20, 12), kids: [{'n': 'Zayd', 'w': 'full'}]);
      expect(q['p_kids'], [{'n': 'Zayd', 'w': 'full'}]);
    });
  });

  group('child seats on the phone', () {
    Future<Store> store({Map<String, dynamic> extra = const {}}) async {
      SharedPreferences.setMockInitialValues({'lightly:v1': seeded(extra: {'ramNext': '2027-02-08', ...extra})});
      deviceZoneName = 'Europe/Oslo';
      final s = Store();
      await s.load();
      return s;
    }

    test('add, change, mark each day, remove; at most four; kept on the phone', () async {
      final s = await store(), d13 = at(2, 20, 9), d14 = at(2, 21, 9);
      s.ramKidAdd('  Zayd   ibn  Ali ', 'half', d13);
      expect(s.ramKids.single['n'], 'Zayd ibn Ali');
      s.ramKidAdd('   ', 'full', d13);
      expect(s.ramKids, hasLength(1), reason: 'an empty nickname is no seat');
      for (final n in ['Amina', 'Omar', 'Noor', 'Five']) {
        s.ramKidAdd(n, 'full', d13 + n.length);
      }
      expect(s.ramKids, hasLength(RamKids.max));
      final id = s.ramKids.first['id']!;
      expect(s.ramKidWord(s.ramKids.first, d13), 'half');
      // the next day nothing is marked until the parent marks it
      expect(s.ramKidWord(s.ramKids.first, d14), '');
      expect(s.ramKidsOut(d14), isEmpty);
      s.ramKidSet(id, d14, word: 'full');
      expect(s.ramKidsOut(d14), [{'n': 'Zayd ibn Ali', 'w': 'full'}]);
      s.ramKidSet(id, d14, name: 'Zayd');
      expect(s.ramKids.first['n'], 'Zayd');
      // outside Ramadan the groups see none
      expect(s.ramKidsOut(at(3, 20, 9)), isEmpty);
      s.ramKidDrop(id);
      expect(s.ramKids, hasLength(3));
      final again = Store();
      await again.load();
      expect(again.ramKids.map((k) => k['n']), ['Amina', 'Omar', 'Noor']);
    });

    test('Care mode has no Ramadan mode, so no seats go out', () async {
      final s = await store(extra: {'profile': {'fastedBefore': true, 'safety': true}}), d13 = at(2, 20, 9);
      s.ramKidAdd('Zayd', 'full', d13);
      expect(s.care, isTrue);
      expect(s.ramKidsOut(d13), isEmpty);
    });
  });

  testWidgets('the board is a night of lanterns, each lit at that person’s own iftar, with one word per row', (t) async {
    final now = at(2, 20, 15, 30);
    final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Family', 6)], more: _ram);
    final s = await openRam(t, now, fake: fake);
    expect(find.text('Ramadan · day 13'), findsOneWidget);
    expect(find.text('Each lamp lights at that person’s own iftar'), findsOneWidget);
    expect(find.text('Sagittarius'), findsNothing);
    expect(find.text('Aquarius'), findsNothing, reason: 'no star sign in Ramadan');
    expect(k('frSign'), findsNothing);
    // lanterns: Maya's lit, Lena's resting, yours and Arjun's still dark
    expect(k('frLamp-u2-lit'), findsOneWidget);
    expect(k('frLamp-u4-rest'), findsOneWidget);
    expect(k('frLamp-u1-dark'), findsOneWidget);
    expect(k('frLamp-u3-dark'), findsOneWidget);
    // Maya's children: Zayd's small lantern lit with her iftar, Amina resting; seats left for the rest of the ten places
    expect(k('frKidLamp-Zayd-lit'), findsOneWidget);
    expect(k('frKidLamp-Amina-rest'), findsOneWidget);
    near(t.getRect(k('frKidLamp-Zayd-lit')).center.dx, t.getRect(k('frLamp-u2-lit')).center.dx, 'Zayd hangs on his mother’s string');
    expect(t.getRect(k('frKidLamp-Zayd-lit')).top, greaterThan(t.getRect(k('frLamp-u2-lit')).bottom));
    expect(find.byType(Crown), findsNothing, reason: 'no crown in Ramadan: nothing is a score');
    // rows: one word each, your own iftar time on your own row only
    final iftar = clockMs(s.ramTimesAt(now).iftar);
    expect(find.text('Fasting · iftar $iftar · 2 cheers'), findsOneWidget);
    expect(find.text('Today · 2 fasting · 1 iftar done · 1 fasted · 1 resting'), findsOneWidget);
    expect(find.text('Iftar done'), findsOneWidget);
    expect(find.text('Resting today'), findsOneWidget);
    expect(find.text('Fasting'), findsOneWidget, reason: 'Arjun: the word, no hours, no time');
    expect(find.textContaining(iftar), findsOneWidget, reason: 'nobody else’s iftar time is shown');
    expect(k('frRowLamp-u2'), findsOneWidget);
    // the children's rows under Maya's
    expect(find.text('Zayd'), findsWidgets);
    expect(find.text('Full day'), findsOneWidget);
    expect(find.text('Not today'), findsOneWidget);
    // Cheer: Arjun is in his last two hours, Maya has broken her fast
    expect(k('frCheer-u3'), findsOneWidget);
    expect(k('frCheer-u2'), findsNothing);
    expect(k('frCheer-u1'), findsNothing);
    // a lantern opens the same card, with the word
    await tapK(t, 'frStar-u2', 600);
    expect(k('frSel'), findsOneWidget);
    expect(find.descendant(of: k('frSel'), matching: find.text('Iftar done')), findsOneWidget);
    expect(k('frSelCheer'), findsNothing);
    await tapK(t, 'frStar-u3', 600);
    expect(k('frSelCheer'), findsOneWidget);
    // you share no days in a row in Ramadan, and no seats until you add one
    expect(fake.to('publish_me').last['p_streak'], 0);
    expect(fake.to('publish_me').last['p_kids'], isEmpty);
    expect(t.takeException(), isNull);
    await settle(t);
  });

  testWidgets('a parent adds a child seat: nickname, today’s word, shared as just that', (t) async {
    final now = at(2, 20, 15, 30);
    final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Family', 6)], more: _ram);
    final s = await openRam(t, now, fake: fake);
    await t.ensureVisible(k('frAddKid'));
    await step(t, 300);
    await tapK(t, 'frAddKid', 1000);
    expect(find.text('Add a child'), findsWidgets);
    expect(find.textContaining('For a child without a phone.'), findsOneWidget);
    await t.enterText(k('kidName'), '  Yusuf ');
    await step(t, 200);
    await t.tap(find.descendant(of: k('kidWord'), matching: find.text('Half day')));
    await step(t, 300);
    await tapK(t, 'kidSave', 1000);
    expect(s.ramKids.single['n'], 'Yusuf');
    expect(s.ramKids.single['w'], 'half');
    await step(t, 2000); // the share waits a moment after a change
    expect(fake.to('publish_me').last['p_kids'], [{'n': 'Yusuf', 'w': 'half'}], reason: 'the nickname and the word, nothing else');
    // your own seat: under your row, and a small lantern on the sky (dark until your iftar)
    final id = s.ramKids.single['id']!;
    expect(k('frKid-$id'), findsOneWidget);
    expect(k('frKidLamp-Yusuf-dark'), findsOneWidget);
    // change it to "not today", then remove it
    await t.ensureVisible(k('frKid-$id'));
    await step(t, 300);
    await tapK(t, 'frKid-$id', 1000);
    await t.tap(find.descendant(of: k('kidWord'), matching: find.text('Not today')));
    await step(t, 300);
    await tapK(t, 'kidSave', 1000);
    expect(s.ramKidWord(s.ramKids.single, now), 'none');
    expect(k('frKidLamp-Yusuf-rest'), findsOneWidget);
    await tapK(t, 'frKid-$id', 1000);
    await t.ensureVisible(k('kidDrop'));
    await tapK(t, 'kidDrop', 1000);
    expect(s.ramKids, isEmpty);
    expect(k('frKid-$id'), findsNothing);
    await step(t, 2000);
    expect(fake.to('publish_me').last['p_kids'], isEmpty, reason: 'an empty list takes the seat off every board');
    expect(t.takeException(), isNull);
    await settle(t);
  });

  testWidgets('a database from before the family table still gets the day, and the seats stay on the phone', (t) async {
    final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Family', 6)], more: _ram, oldKids: true);
    await openRam(t, at(2, 20, 15, 30), fake: fake, extra: {
      'ramKids': [
        {'id': 'k1', 'n': 'Yusuf', 'w': 'full', 'd': '2027-02-20'},
      ],
    });
    final sent = fake.to('publish_me').toList();
    expect(sent.length, 2, reason: 'refused with the seats, then sent again without them');
    expect(sent[0]['p_kids'], [{'n': 'Yusuf', 'w': 'full'}]);
    expect(sent[1].containsKey('p_kids'), isFalse);
    expect(sent[1]['p_streak'], 0);
    await settle(t);
  });

  testWidgets('four seats at most, and Save waits for a nickname', (t) async {
    final now = at(2, 20, 15, 30);
    final s = await openRam(t, now, extra: {
      'ramKids': [
        for (final n in ['A', 'B', 'C']) {'id': 'k$n', 'n': n, 'w': 'full', 'd': '2027-02-20'},
      ],
    });
    expect(s.ramKids, hasLength(3));
    await t.ensureVisible(k('frAddKid'));
    await tapK(t, 'frAddKid', 1000);
    await tapK(t, 'kidSave', 600);
    expect(s.ramKids, hasLength(3), reason: 'no nickname, no seat');
    await t.enterText(k('kidName'), 'D');
    await step(t, 200);
    await tapK(t, 'kidSave', 1000);
    expect(s.ramKids, hasLength(4));
    expect(k('frAddKid'), findsNothing);
    await step(t, 4500); // the backup waits a few seconds after a change
    await settle(t);
  });

  testWidgets('after iftar your lantern is lit, and on odd nights of the last ten the caption says so', (t) async {
    final now = at(2, 28, 21); // 28 February is day 21; night 22 starts at its sunset
    await openRam(t, now, more: {
      ..._ram,
      'u1': {'ramadan': true, 'goal_hours': null, 'status': 'reached'},
    });
    expect(find.text('Ramadan · day 21'), findsOneWidget);
    expect(find.text('✦ Tonight is night 22'), findsNothing);
    expect(k('frLamp-u1-lit'), findsOneWidget);
    expect(find.text('Iftar done · 2 cheers'), findsOneWidget, reason: 'your own row: no iftar time once it has passed');
    expect(find.text('Iftar done'), findsOneWidget);
    await settle(t);
    await openRam(t, at(3, 1, 21));
    expect(find.text('Ramadan · day 22'), findsOneWidget);
    expect(find.text('✦ Tonight is night 23'), findsOneWidget);
    await settle(t);
  });

  testWidgets('outside Ramadan the group keeps its star sign, and no seats', (t) async {
    final now = at(3, 20, 15);
    await openRam(t, now);
    expect(find.text('Pisces'), findsOneWidget);
    expect(k('frLamp-u2-lit'), findsNothing);
    expect(k('frAddKid'), findsNothing);
    expect(find.text('Zayd'), findsNothing);
    await settle(t);
  });

  for (final lang in ['en', 'zh']) {
    for (final sz in sizes) {
      testWidgets('the family table is aligned: $lang ${sz.width.toInt()}x${sz.height.toInt()}', (t) async {
        final now = at(2, 20, 15, 30);
        final s = await openRam(t, now, lang: lang, size: sz, extra: {
          'ramKids': [
            {'id': 'k1', 'n': 'Yusuf', 'w': 'half', 'd': '2027-02-20'},
          ],
        });
        final sky = t.getRect(k('frSky'));
        near(sky.center.dx, sz.width / 2, 'sky centred');
        expect(sky.width, lessThanOrEqualTo(358.5));
        // every lantern and its name stay inside the sky
        for (final f in [find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('frLamp-')), find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('frKidLamp-'))]) {
          for (final e in f.evaluate()) {
            final r = t.getRect(find.byWidget(e.widget));
            expect(r.left, greaterThanOrEqualTo(sky.left), reason: '${e.widget.key} inside the sky');
            expect(r.right, lessThanOrEqualTo(sky.right), reason: '${e.widget.key} inside the sky');
            expect(r.bottom, lessThanOrEqualTo(sky.bottom), reason: '${e.widget.key} inside the sky');
          }
        }
        for (final u in ['u1', 'u2', 'u4']) {
          near(t.getRect(k('frRow-$u')).left, 16, 'row $u left');
          near(t.getRect(k('frRowLamp-$u')).right, sz.width - 16 - 16, 'lamp $u on the card’s inner margin');
        }
        await t.ensureVisible(k('frKid-k1'));
        await step(t, 300);
        final kid = t.getRect(k('frKid-k1'));
        near(kid.left, 16, 'child row left');
        near(kid.right, sz.width - 16, 'child row right');
        expect(kid.height, greaterThanOrEqualTo(44), reason: 'child row tap target');
        await t.ensureVisible(k('frAddKid'));
        await step(t, 300);
        final add = t.getRect(find.descendant(of: k('frAddKid'), matching: find.byType(Container)).first);
        near(add.left, 16, 'Add a child left');
        near(add.right, sz.width - 16, 'Add a child right');
        expect(add.height, greaterThanOrEqualTo(44));
        expect(t.takeException(), isNull, reason: 'board overflow');
        // the seat sheet
        await tapK(t, 'frKid-k1', 1200);
        for (final key in ['kidWord', 'kidSave', 'kidDrop']) {
          await t.ensureVisible(k(key));
          await step(t, 200);
          // a button's key holds its 16-point margins; the button is the box inside
          final r = key == 'kidWord' ? t.getRect(k(key)) : t.getRect(find.descendant(of: k(key), matching: find.byType(Container)).first);
          if (key != 'kidWord') expect(r.height, greaterThanOrEqualTo(44), reason: '$key tap target');
          near(r.left, 16, '$key left');
          near(r.right, sz.width - 16, '$key right');
        }
        expect(t.takeException(), isNull, reason: 'sheet overflow');
        expect(s.ramKids, hasLength(1));
        await settle(t);
      });
    }
  }
}
