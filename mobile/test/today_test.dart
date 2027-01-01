// Today, built like the web app: start a fast, the timer counts, the plan sheet follows the unlock rules, the end is a hold,
// and the end summary asks how it felt.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:io';

import 'package:fasting_app/native/live.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/days.dart' as days;
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/today_sheets.dart' show cheatSheet;
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/fmt.dart';
import 'package:fasting_app/ui/today_dial.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/clock.dart';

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
    // since 0.311.0 the plan is the card's large line, "16 hours", in place of "·  16-hour plan" beside the words
    expect(find.text('·  16-hour plan'), findsNothing);
    expect(t.widget<Text>(find.byKey(const ValueKey('qbRestBig'))).data, '16');
    expect(find.text('hours'), findsOneWidget);
    await t.tap(find.text('Start fast'));
    await settle(t, 300);
    expect(s.cur, isNotNull);
    expect(find.text('Left'), findsOneWidget); // the card's row: Start, Left, Finish (0.311.0; it was "Time left" over a countdown)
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
    // the stage is the card's large line since 0.311.0 (it was "Your body now: settling" under the countdown)
    expect(t.widget<Text>(find.byKey(const ValueKey('qbStage'))).data, 'Settling');
    await t.tap(find.byKey(const ValueKey('qbBody')));
    await settle(t);
    expect(find.text('Your body now'), findsNWidgets(2), reason: 'the card’s small line, and the sheet’s title');
    expect(find.byKey(const ValueKey('bodyHero')), findsOneWidget);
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
    for (final f in ['shaders/orb.frag', 'assets/moon_albedo.jpg', 'assets/moon_relief.jpg', 'assets/moon_albedo_hi.jpg', 'assets/moon_relief_hi.jpg', 'assets/sun.jpg', 'assets/sun_hi.jpg']) {
      expect(y.contains('- $f'), isTrue, reason: '$f must be listed in pubspec.yaml');
      expect(File(f).existsSync(), isTrue, reason: '$f is missing');
    }
  });

  testWidgets('the streak card says it holds the cheat days, and opens Your streak: the week, then the cheat days', (t) async {
    // two finished fasts (yesterday and the day before) and the cheat day in the bank. Since 0.311.0 the streak is the
    // lower row of Today's card when no fast runs, and steps aside while one does (轻伴's page, 0.287.0)
    // a Tuesday afternoon, so the test reads the same at any hour (in the small hours Today offers the planned start
    // of the evening before instead of "Start fast", and the test failed from midnight to the morning)
    pinNow(DateTime(2026, 12, 15, 14), t);
    final n = Now.ms(), y = Now.dt();
    int at(int back, int h) => DateTime(y.year, y.month, y.day - back, h).millisecondsSinceEpoch;
    final s = await open(t, jsonEncode({
      'v': 1,
      'startedAt': n - 30 * D,
      'fasts': [
        {'id': 'a', 'start': at(2, 4) - 16 * H, 'end': at(2, 4), 'goalH': 16, 'plan': '16'},
        {'id': 'b', 'start': at(1, 4) - 16 * H, 'end': at(1, 4), 'goalH': 16, 'plan': '16'},
      ],
      'flex': {'bank': 1, 'used': <String>[]},
    }));
    expect(find.descendant(of: find.byKey(const ValueKey('qbRest')), matching: find.byKey(const ValueKey('streak'))), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('streak')), matching: find.text('1 cheat day left')), findsOneWidget);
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
    // then the cheat days
    expect(find.byKey(const ValueKey('stCheatHead')), findsOneWidget);
    expect(find.text('1 left'), findsOneWidget);
    expect(find.textContaining('A day off that keeps your streak.'), findsOneWidget);
    expect(find.text('Hold to use a cheat day'), findsOneWidget);
    expect(s.flex.used, isEmpty);
    // while a fast runs the card is the fast's: no streak row on Today, and the cheat days are held back
    Navigator.of(t.element(find.text('Your streak'))).pop();
    await settle(t, 800);
    await t.tap(find.text('Start fast'));
    await settle(t, 800);
    expect(s.cur, isNotNull);
    expect(find.byKey(const ValueKey('streak')), findsNothing);
    cheatSheet(t.element(find.byKey(const ValueKey('qbCard'))), s);
    await settle(t, 800);
    expect(find.textContaining('You’re fasting now. End the fast first.'), findsOneWidget);
    Navigator.of(t.element(find.text('Hold to use a cheat day'))).pop();
    await settle(t, 6000);
  });

  testWidgets('with none left the card says so', (t) async {
    // this week's refill already given (mon = this Monday), and none left
    final n = DateTime.now().millisecondsSinceEpoch;
    await open(t, jsonEncode({'v': 1, 'startedAt': n - 30 * D, 'flex': {'bank': 0, 'mon': mondayOf(n), 'used': <String>[]}}));
    expect(find.text('No cheat days left'), findsOneWidget);
    expect(find.byKey(const ValueKey('streakChev')), findsOneWidget);
  });

  // Tengbo, 1 Dec 2026: "a new one every Monday" confused: in the first week none arrives. The sheet now gives the day.
  test('one cheat day at a time: a phone that banked two keeps one, and Monday never adds a second', () {
    int at(int y, int m, int d) => DateTime(y, m, d, 12).millisecondsSinceEpoch;
    expect(flexRefill(days.Flex(bank: 2, mon: '2026-11-30'), at(2026, 1, 5), at(2026, 12, 3)).bank, 1);
    final f = flexRefill(days.Flex(bank: 1, mon: '2026-11-23'), at(2026, 1, 5), at(2026, 12, 9));
    expect(f.bank, 1, reason: 'an unused one stays one');
    expect(f.mon, '2026-12-07');
  });

  test('the next cheat day arrives on the first Monday a full week after the start, then every Monday', () {
    int at(int y, int m, int d, [int h = 0, int mi = 0]) => DateTime(y, m, d, h, mi).millisecondsSinceEpoch;
    // set up Thursday 26 Nov 2026 and the first one used: Monday 30 Nov is too early, Monday 7 Dec is the first
    final start = at(2026, 11, 26, 17, 45);
    var f = flexRefill(days.Flex(bank: 0), start, at(2026, 12, 1, 12));
    expect(f.bank, 0);
    expect(flexNext(f, start, at(2026, 12, 1, 12)), '2026-12-07');
    f = flexRefill(f, start, at(2026, 12, 7, 0, 1));
    expect(f.bank, 1, reason: 'it arrives that Monday');
    expect(flexNext(f, start, at(2026, 12, 7, 0, 1)), '2026-12-14');
    // set up on a Monday at midnight: the next Monday is exactly a week later, and it counts
    final mon = at(2026, 11, 23);
    f = flexRefill(days.Flex(bank: 0), mon, at(2026, 11, 24));
    expect(flexNext(f, mon, at(2026, 11, 24)), '2026-11-30');
    expect(flexRefill(f, mon, at(2026, 11, 30, 9)).bank, 1);
    // long after the start: simply next Monday
    f = flexRefill(days.Flex(bank: 0, mon: '2026-11-30'), at(2026, 1, 5), at(2026, 12, 3));
    expect(flexNext(f, at(2026, 1, 5), at(2026, 12, 3)), '2026-12-07');
  });

  // Tengbo, 2026-12-09: "if users didn't use the cheat day, then we shouldn't say next available is when", and picked
  // "One at a time": the date shows only once the one cheat day has been used
  testWidgets('the cheat day sheets say when the next one arrives only once it has been used', (t) async {
    final n = DateTime.now().millisecondsSinceEpoch;
    final s = await open(t, jsonEncode({'v': 1, 'startedAt': n - 30 * D, 'flex': {'bank': 0, 'mon': mondayOf(n), 'used': <String>[]}}));
    await t.tap(find.byKey(const ValueKey('streak')));
    await settle(t, 800);
    final next = keyToMs(addDays(mondayOf(n), 7)), d = DateTime.fromMillisecondsSinceEpoch(next);
    expect(d.weekday, DateTime.monday);
    final row = find.byKey(const ValueKey('cheatNext'));
    expect(row, findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('New one arrives')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.textContaining('Mon, ')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.textContaining(' ${d.day}')), findsOneWidget);
    expect(find.text('A day off that keeps your streak. None left for now.'), findsOneWidget);
    expect(s.flexNextKey(n), addDays(mondayOf(n), 7));
    Navigator.of(t.element(row)).pop();
    await settle(t, 800);
    // not used: one dot, the rule, and no date
    s.flex.bank = 1;
    await t.tap(find.byKey(const ValueKey('streak')));
    await settle(t, 800);
    expect(find.text('1 left'), findsOneWidget);
    expect(find.text('A day off that keeps your streak. You get one at a time. Once it’s used, a new one arrives on a Monday.'), findsOneWidget);
    expect(find.byKey(const ValueKey('cheatNext')), findsNothing);
  });

  test('a cheat day can be set ahead for tomorrow once today is settled', () {
    int at(int y, int m, int d, [int h = 12]) => DateTime(y, m, d, h).millisecondsSinceEpoch;
    final now = at(2026, 12, 1, 20), tom = '2026-12-02';
    Fast f(int end, double h, [double goal = 16]) => Fast(id: 'x$end', start: end - (h * H).round(), end: end, goalH: goal);
    final done = [f(at(2026, 12, 1, 13), 16.4)], early = [f(at(2026, 12, 1, 13), 12)];
    days.Flex fx({int bank = 1, List<String> used = const []}) => days.Flex(bank: bank, mon: '2026-11-30', used: [...used]);
    String ahead(List<Fast> fasts, days.Flex flex, {List<String> free = const []}) => days.flexAheadBlock(flex: flex, fasts: fasts, free: free, now: now);
    // today reached its goal: tomorrow can take it
    expect(ahead(done, fx()), '');
    // nothing today, or a fast that ended early: today is the day to use it for
    expect(ahead(const [], fx()), 'window');
    expect(ahead(early, fx()), 'window');
    // a free day today settles today too
    expect(ahead(const [], fx(), free: ['2026-12-01']), '');
    // the limits stay: the bank, two in a week, a birthday tomorrow, one already set
    expect(ahead(done, fx(bank: 0)), 'bank');
    expect(ahead(done, fx(bank: 1, used: ['2026-11-28', '2026-11-30'])), 'week');
    expect(ahead(done, fx(), free: [tom]), 'free');
    expect(ahead(done, fx(bank: 0, used: [tom])), 'used');
  });

  testWidgets('with today already counted, the cheat day is set for tomorrow and can be taken back', (t) async {
    // a Wednesday afternoon, so the test reads the same at any hour
    pinNow(DateTime(2026, 12, 16, 15), t);
    final n = Now.ms(), y = Now.dt();
    final end = math.max(DateTime(y.year, y.month, y.day, 0, 5).millisecondsSinceEpoch, n - H), today = dayKey(n), tom = addDays(today, 1);
    final s = await open(t, jsonEncode({
      'v': 1,
      'startedAt': n - 30 * D,
      'flex': {'bank': 1, 'mon': mondayOf(n), 'used': <String>[]},
      'fasts': [
        {'id': 'a', 'start': end - 17 * H, 'end': end, 'goalH': 16, 'plan': '16'},
      ],
    }));
    expect(dayKey(end), today);
    await t.tap(find.byKey(const ValueKey('streak')));
    await settle(t, 800);
    // the button keeps its name; the line above it says which day it is for
    // (Tengbo, 2026-12-01: it is "from 8 tonight to 8 tomorrow night", the fast it skips, not a calendar day)
    final sp = s.cheatSpan(tom)!;
    final eve = dayKey(sp.a) == today && DateTime.fromMillisecondsSinceEpoch(sp.a).hour >= 18;
    expect(find.textContaining(eve ? 'It skips tonight’s fast, and you start again tomorrow night.' : 'It skips your next fast, and you start again a day later.'), findsOneWidget);
    expect(find.byKey(const ValueKey('cheatSet')), findsNothing);
    final g = await t.startGesture(t.getCenter(find.text('Hold to use a cheat day')));
    await settle(t, 1500);
    await g.up();
    await settle(t, 800);
    expect(s.flex.used, [tom]);
    expect(s.flex.bank, 0);
    expect(find.text('Cheat day set. Your streak holds.'), findsOneWidget);
    await settle(t, 3500);
    // used, so Start is closed at once, not only from tonight's start (Tengbo, 2026-12-17, his fast ended at 15:00 with
    // the next one due at 20:30: "我用了之后 开始断食的这个键 就应该不能被按了直接 如果说用户要去按 那这个键就会去提醒")
    expect(find.byKey(const ValueKey('actDim')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('act')));
    await settle(t, 800);
    expect(s.cur, isNull);
    expect(find.text('It’s your cheat day. To fast, tap Take back first.'), findsOneWidget);
    await settle(t, 6000);
    // Today's card says so, once (0.343.0; Tengbo, 2027-01-01, picked "乙 一张卡说完"): until when over the day's name,
    // with no bar over the moon, and the streak's row under it says what is left instead of the time again
    expect(t.widget<Text>(find.byKey(const ValueKey('readK'))).data, 'Until ${nearTxt(sp.b, n, false)}');
    expect(t.widget<Text>(find.byKey(const ValueKey('qbRestBig'))).data, 'Cheat day');
    expect(find.text('Your streak holds today'), findsOneWidget);
    expect(find.textContaining('Cheat day until'), findsNothing);
    expect(t.widget<Text>(find.byKey(const ValueKey('streakSub'))).data, 'No cheat days left');
    expect(find.text('Take back'), findsOneWidget);
    // the sheet shows when it ends, and the way back
    await t.tap(find.byKey(const ValueKey('streak')));
    await settle(t, 800);
    final row = find.byKey(const ValueKey('cheatSet'));
    // only when it ends: it starts the moment the button is held
    expect(find.descendant(of: row, matching: find.text('Cheat day ends')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.text(nearTxt(sp.b, n, false, cap: true))), findsOneWidget);
    expect(find.text('Cheat day from'), findsNothing);
    expect(find.text('Your streak holds. To fast after all, take it back first.'), findsOneWidget);
    expect(find.text('Hold to use a cheat day'), findsNothing);
    await t.ensureVisible(find.byKey(const ValueKey('cheatBack')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('cheatBack')));
    await settle(t, 800);
    expect(s.flex.used, isEmpty);
    expect(s.flex.bank, 1);
    expect(t.widget<Text>(find.byKey(const ValueKey('streakSub'))).data, '1 cheat day left');
  });

  testWidgets('a cheat day set ahead runs from tonight’s planned start to the same time tomorrow', (t) async {
    // Tengbo's own day: the fast ended Tue 13:43, so the next one was due at 21:43
    final end = DateTime(2026, 12, 1, 13, 43).millisecondsSinceEpoch, now = DateTime(2026, 12, 1, 16, 40).millisecondsSinceEpoch;
    final s = await open(t, jsonEncode({
      'v': 1,
      'startedAt': end - 30 * D,
      'fasts': [
        {'id': 'a', 'start': end - 16 * H, 'end': end, 'goalH': 16, 'plan': '16'},
      ],
    }));
    final sp = s.cheatSpan('2026-12-02')!;
    expect(sp.a, DateTime(2026, 12, 1, 21, 43).millisecondsSinceEpoch);
    expect(sp.b, DateTime(2026, 12, 2, 21, 43).millisecondsSinceEpoch);
    expect(s.cheatSpan('2026-12-03'), isNull, reason: 'no planned fast leads into that day');
    expect(nearTxt(sp.a, now, false, cap: true), 'Tonight 21:43');
    expect(nearTxt(sp.b, now, false), 'tomorrow 21:43');
    expect(nearTxt(sp.a, now, true), '今晚 21:43');
    expect(nearTxt(sp.b, now, true), '明晚 21:43');
    expect(nearTxt(sp.b, now + D, false), 'tonight 21:43', reason: 'on the cheat day itself');
    expect(nearTxt(DateTime(2026, 12, 3, 14).millisecondsSinceEpoch, now, false), 'Thu 14:00');
  });

  testWidgets('a cheat day closes Start until it is taken back (Tengbo, 2026-12-17), and a goal reached that day gives it back', (t) async {
    pinNow(DateTime(2026, 12, 16, 15), t);
    final n = Now.ms(), today = dayKey(n);
    final s = await open(t, jsonEncode({
      'v': 1,
      'startedAt': n - 30 * D,
      'flex': {'bank': 0, 'mon': mondayOf(n), 'used': [today]},
    }));
    // the page of every other day since 0.343.0: the day's name over "Day off" in the card, and no bar over the moon
    expect(find.text('Cheat day today'), findsNothing);
    expect(t.widget<Text>(find.byKey(const ValueKey('readK'))).data, 'Cheat day');
    expect(t.widget<Text>(find.byKey(const ValueKey('qbRestBig'))).data, 'Day off');
    // the card's quiet line: one line, so without its last full stop
    expect(find.text('Your streak holds today'), findsOneWidget);
    // "用了就不应该再断食了": Start says to take the cheat day back first, and nothing starts
    await t.tap(find.text('Start fast'));
    await settle(t, 800);
    expect(s.cur, isNull);
    expect(find.text('It’s your cheat day. To fast, tap Take back first.'), findsOneWidget);
    expect(LiveFast.startFromLink(s, n, quiet: true), isFalse, reason: 'nor from the Lock Screen or a widget');
    await settle(t, 6000);
    // taken back: Start opens again. The way there is the quiet word at the card's top right
    await t.tap(find.byKey(const ValueKey('qbRestAct')));
    await settle(t, 1000);
    await t.tap(find.byKey(const ValueKey('cheatBack')));
    await settle(t, 1000);
    expect(s.flex.used, isEmpty);
    await t.tap(find.text('Start fast'));
    await settle(t, 800);
    expect(s.cur, isNotNull);
    expect(find.byKey(const ValueKey('qbRestAct')), findsNothing, reason: 'a running fast shows as a fast');
    // a fast already running when the day became a cheat day: ending early keeps the cheat day, a goal gives it back
    s.flex.used = [today];
    // ended early on the cheat day: the cheat day still holds the day
    s.cur!.start = n - 2 * H;
    expect(isDone(s.end(n)!), isFalse);
    expect(s.flex.used, [today]);
    // a goal reached on the cheat day after all: it goes back to the bank
    s.start(planById('16', 16), n - 17 * H);
    expect(isDone(s.end(n)!), isTrue);
    expect(s.flex.used, isEmpty);
    expect(s.flex.bank, 1);
    await settle(t, 3500);
  });

  testWidgets('with its switch off a cheat day is the page before: the bar over the moon, the words on the sky', (t) async {
    QbToday.offCard = false;
    addTearDown(() => QbToday.offCard = true);
    pinNow(DateTime(2026, 12, 16, 15), t);
    final n = Now.ms(), today = dayKey(n);
    final s = await open(t, jsonEncode({
      'v': 1,
      'startedAt': n - 30 * D,
      'flex': {'bank': 0, 'mon': mondayOf(n), 'used': [today]},
    }));
    expect(find.text('Cheat day today'), findsOneWidget);
    expect(find.text('Take back'), findsOneWidget);
    expect(find.text('Your streak holds today.'), findsOneWidget);
    expect(find.byKey(const ValueKey('qbRest')), findsNothing);
    expect(find.byKey(const ValueKey('qbRestAct')), findsNothing);
    await t.tap(find.text('Cheat day today'));
    await settle(t, 1000);
    await t.tap(find.byKey(const ValueKey('cheatBack')));
    await settle(t, 1000);
    expect(s.flex.used, isEmpty);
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
    // the card's quiet line: one line, so without its last full stop (0.311.0)
    expect(find.text('Today is a free day. Your streak is safe'), findsOneWidget);
    expect(find.text('Start fast'), findsOneWidget); // fasting is still there for anyone who wants to
    // no greeting while a fast runs
    await t.tap(find.text('Start fast'));
    await settle(t, 300);
    expect(find.text('Happy birthday'), findsNothing);
    expect(find.textContaining('Today is a free day'), findsNothing);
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
