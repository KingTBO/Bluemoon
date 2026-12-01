// Today, built like the web app: start a fast, the timer counts, the plan sheet follows the unlock rules, the end is a hold,
// and the end summary asks how it felt.
import 'dart:convert';
import 'dart:io';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/days.dart' as days;
import 'package:fasting_app/main.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The moon keeps a gentle animation running, so tests step time on instead of waiting for everything to settle.
Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<Store> open(WidgetTester t, [String? saved]) async {
  // these tests start after setup (test/setup_test.dart covers setup itself)
  final j = saved == null ? <String, dynamic>{'v': 1} : jsonDecode(saved) as Map<String, dynamic>;
  j.putIfAbsent('onboarded', () => true);
  SharedPreferences.setMockInitialValues({'lightly:v1': jsonEncode(j)});
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(const Size(412, 915));
  await t.pumpWidget(App(store: s));
  await settle(t, 300);
  return s;
}

void main() {
  testWidgets('start, then hold to end, then the summary', (t) async {
    final s = await open(t);
    expect(find.text('First fast'), findsOneWidget);
    expect(find.text('16-hour plan', findRichText: true), findsNothing); // shown with its dot: "·  16-hour plan"
    expect(find.text('·  16-hour plan'), findsOneWidget);
    await t.tap(find.text('Start fast'));
    await settle(t, 300);
    expect(s.cur, isNotNull);
    expect(find.text('Time left'), findsOneWidget);
    expect(find.text('Hold to end fast'), findsOneWidget);
    // pretend it started 17 hours ago, so the end is a finished fast
    s.cur!.start -= 17 * H;
    s.save();
    await settle(t, 1100);
    final g = await t.startGesture(t.getCenter(find.text('Hold to end fast')));
    await settle(t, 600);
    expect(find.text('Keep holding…'), findsOneWidget);
    await settle(t, 1000);
    await g.up();
    await settle(t, 1500);
    expect(s.cur, isNull);
    expect(s.fasts.length, 1);
    expect(find.text('Fast saved'), findsOneWidget);
    expect(find.text('How did it feel?'), findsOneWidget);
    await t.tap(find.text('Easy'));
    await settle(t, 300);
    expect(s.fasts.single.feel, 'easy');
    await settle(t, 4000); // the toast leaves
  });

  testWidgets('a first-timer sees the ladder in the plan sheet', (t) async {
    await open(t);
    await t.tap(find.text('16h'));
    await settle(t);
    expect(find.text('Your plan'), findsOneWidget);
    expect(find.text('Advanced'), findsNWidgets(2)); // 18:6 and 20:4 carry a warning for first-timers
    await t.ensureVisible(find.text('More plans'));
    await settle(t, 300);
    await t.tap(find.text('More plans'));
    await settle(t);
    expect(find.text('0 of 3 fasts of 20 h or more'), findsOneWidget); // 23:1
  });

  testWidgets('during a fast, "Your body now" opens the stages', (t) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await open(t, '{"cur":{"start":${now - 6 * H},"goalH":16,"planId":"16"},"fasts":[]}');
    await settle(t, 1000);
    expect(find.text('settling'), findsOneWidget);
    await t.tap(find.text('settling'));
    await settle(t);
    expect(find.text('What is happening now'), findsOneWidget);
  });

  testWidgets('中文', (t) async {
    await open(t, '{"lang":"zh"}');
    expect(find.text('开始断食'), findsOneWidget);
    expect(find.text('首次断食'), findsOneWidget);
    expect(find.byType(CupertinoApp), findsOneWidget);
  });

  test('the icon font ships with the app (a missing font shows every icon as a box)', () {
    final lock = File('pubspec.lock').readAsStringSync();
    expect(lock.contains('cupertino_icons:'), isTrue, reason: 'add cupertino_icons to pubspec.yaml dependencies');
    expect(RegExp(r'^  cupertino_icons:', multiLine: true).hasMatch(File('pubspec.yaml').readAsStringSync()), isTrue);
  });

  test('the moon shader and its surface are bundled', () {
    final y = File('pubspec.yaml').readAsStringSync();
    for (final f in ['shaders/orb.frag', 'assets/moon_albedo.png', 'assets/moon_height.png']) {
      expect(y.contains('- $f'), isTrue, reason: '$f must be listed in pubspec.yaml');
      expect(File(f).existsSync(), isTrue, reason: '$f is missing');
    }
  });

  testWidgets('the streak card says it holds the cheat days, and opens Your streak: the week, then the cheat days', (t) async {
    // two finished fasts (yesterday and the day before), two cheat days in the bank, and a fast running now
    final n = DateTime.now().millisecondsSinceEpoch, y = DateTime.now();
    int at(int back, int h) => DateTime(y.year, y.month, y.day - back, h).millisecondsSinceEpoch;
    final s = await open(t, jsonEncode({
      'v': 1,
      'startedAt': n - 30 * D,
      'fasts': [
        {'id': 'a', 'start': at(2, 4) - 16 * H, 'end': at(2, 4), 'goalH': 16, 'plan': '16'},
        {'id': 'b', 'start': at(1, 4) - 16 * H, 'end': at(1, 4), 'goalH': 16, 'plan': '16'},
      ],
      'flex': {'bank': 2, 'used': <String>[]},
      'cur': {'start': n - 3 * H, 'goalH': 16, 'plan': '16'},
    }));
    expect(find.descendant(of: find.byKey(const ValueKey('streak')), matching: find.text('2 cheat days left')), findsOneWidget);
    expect(find.byKey(const ValueKey('streakChev')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('streak')));
    await settle(t, 800);
    expect(find.text('Your streak'), findsOneWidget);
    expect(find.textContaining('A day counts when you reach your goal.'), findsOneWidget);
    // seven days, today last, each with its weekday letter
    final week = find.byKey(const ValueKey('stWeek'));
    expect(find.descendant(of: week, matching: find.byType(CustomPaint)), findsNWidgets(7));
    expect(find.descendant(of: week, matching: find.text('MTWTFSS'[y.weekday - 1])), findsWidgets);
    for (final w in ['Goal reached', 'Not reached', 'Cheat day']) {
      expect(find.text(w), findsOneWidget, reason: w);
    }
    // then the cheat days, held back while a fast runs
    expect(find.byKey(const ValueKey('stCheatHead')), findsOneWidget);
    expect(find.text('2 left'), findsOneWidget);
    expect(find.text('A day off that keeps your streak. You’re fasting now. End the fast first.'), findsOneWidget);
    expect(find.text('Hold to use a cheat day'), findsOneWidget);
    expect(s.flex.used, isEmpty);
  });

  testWidgets('with none left the card says so', (t) async {
    // this week's refill already given (mon = this Monday), and none left
    final n = DateTime.now().millisecondsSinceEpoch;
    await open(t, jsonEncode({'v': 1, 'startedAt': n - 30 * D, 'flex': {'bank': 0, 'mon': mondayOf(n), 'used': <String>[]}}));
    expect(find.text('No cheat days left'), findsOneWidget);
    expect(find.byKey(const ValueKey('streakChev')), findsOneWidget);
  });

  // Tengbo, 1 Dec 2026: "a new one every Monday" confused: in the first week none arrives. The sheet now gives the day.
  test('the next cheat day arrives on the first Monday a full week after the start, then every Monday', () {
    int at(int y, int m, int d, [int h = 0, int mi = 0]) => DateTime(y, m, d, h, mi).millisecondsSinceEpoch;
    // set up Thursday 26 Nov 2026: Monday 30 Nov is too early, Monday 7 Dec is the first
    final start = at(2026, 11, 26, 17, 45);
    var f = flexRefill(days.Flex(bank: 1), start, at(2026, 12, 1, 12));
    expect(f.bank, 1);
    expect(flexNext(f, start, at(2026, 12, 1, 12)), '2026-12-07');
    f = flexRefill(f, start, at(2026, 12, 7, 0, 1));
    expect(f.bank, 2, reason: 'it arrives that Monday');
    expect(flexNext(f, start, at(2026, 12, 7, 0, 1)), '2026-12-14');
    // set up on a Monday at midnight: the next Monday is exactly a week later, and it counts
    final mon = at(2026, 11, 23);
    f = flexRefill(days.Flex(bank: 1), mon, at(2026, 11, 24));
    expect(flexNext(f, mon, at(2026, 11, 24)), '2026-11-30');
    expect(flexRefill(f, mon, at(2026, 11, 30, 9)).bank, 2);
    // long after the start: simply next Monday
    f = flexRefill(days.Flex(bank: 0, mon: '2026-11-30'), at(2026, 1, 5), at(2026, 12, 3));
    expect(flexNext(f, at(2026, 1, 5), at(2026, 12, 3)), '2026-12-07');
  });

  testWidgets('the cheat day sheets say when the next one arrives, unless the bank is full', (t) async {
    final n = DateTime.now().millisecondsSinceEpoch;
    final s = await open(t, jsonEncode({'v': 1, 'startedAt': n - 30 * D, 'flex': {'bank': 1, 'mon': mondayOf(n), 'used': <String>[]}}));
    await t.tap(find.byKey(const ValueKey('streak')));
    await settle(t, 800);
    final next = keyToMs(addDays(mondayOf(n), 7)), d = DateTime.fromMillisecondsSinceEpoch(next);
    expect(d.weekday, DateTime.monday);
    final row = find.byKey(const ValueKey('cheatNext'));
    expect(row, findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('New one arrives')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.textContaining('Mon, ')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.textContaining(' ${d.day}')), findsOneWidget);
    expect(find.text('A day off that keeps your streak. A new one arrives each Monday after your first week. You can keep two.'), findsOneWidget);
    expect(s.flexNextKey(n), addDays(mondayOf(n), 7));
    Navigator.of(t.element(row)).pop();
    await settle(t, 800);
    // a full bank: nothing more can arrive, so no date
    s.flex.bank = 2;
    await t.tap(find.byKey(const ValueKey('streak')));
    await settle(t, 800);
    expect(find.text('2 left'), findsOneWidget);
    expect(find.byKey(const ValueKey('cheatNext')), findsNothing);
  });

  testWidgets('in Care mode the card only shows the week: no cheat days, no chevron', (t) async {
    final n = DateTime.now().millisecondsSinceEpoch, y = DateTime.now();
    final end = DateTime(y.year, y.month, y.day - 1, 4).millisecondsSinceEpoch;
    await open(t, jsonEncode({
      'v': 1,
      'startedAt': n - 30 * D,
      'profile': {'fastedBefore': true, 'safety': true},
      'fasts': [
        {'id': 'a', 'start': end - 14 * H, 'end': end, 'goalH': 14, 'plan': 'custom'},
      ],
    }));
    expect(find.byKey(const ValueKey('streak')), findsOneWidget);
    expect(find.text('This week'), findsOneWidget);
    expect(find.byKey(const ValueKey('streakSub')), findsNothing);
    expect(find.byKey(const ValueKey('streakChev')), findsNothing);
  });

  testWidgets('a birthday: Today greets quietly, and the day keeps the streak', (t) async {
    final n = DateTime.now(), md = '${'${n.month}'.padLeft(2, '0')}-${'${n.day}'.padLeft(2, '0')}';
    final s = await open(t, jsonEncode({'v': 1, 'bday': '1990-$md', 'bdayAt': n.millisecondsSinceEpoch - 40 * D}));
    expect(s.birthday(n.millisecondsSinceEpoch), isTrue);
    expect(find.text('Happy birthday'), findsOneWidget);
    expect(find.text('Today is a free day. Your streak is safe.'), findsOneWidget);
    expect(find.text('Start fast'), findsOneWidget); // fasting is still there for anyone who wants to
    // no greeting while a fast runs
    await t.tap(find.text('Start fast'));
    await settle(t, 300);
    expect(find.text('Happy birthday'), findsNothing);
    expect(find.text('Today is a free day. Your streak is safe.'), findsNothing);
    await settle(t, 6000); // the start's own timers
  });

  testWidgets('a birthday kept without its year by an older test build gets the year its age points to', (t) async {
    final n = DateTime.now(), md = '${'${n.month}'.padLeft(2, '0')}-${'${n.day}'.padLeft(2, '0')}';
    final b = {'age': 30, 'kg': 80, 'unit': 'kg', 'at': n.millisecondsSinceEpoch - 40 * D, 'ageAt': n.millisecondsSinceEpoch - 40 * D, 'bday': md, 'bdayAt': n.millisecondsSinceEpoch - 40 * D};
    final s = await open(t, jsonEncode({'v': 1, 'body': b}));
    expect(s.bday, '${n.year - 31}-$md'); // 30 forty days ago, and today is the birthday
    expect(s.body!.containsKey('bday'), isFalse);
    expect(s.birthday(n.millisecondsSinceEpoch), isTrue);
  });
}
