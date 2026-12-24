// "I forgot to start" (Tengbo, 2026-12-11: testers "forgot to go back to the app and to start fasting"; picked
// "A · Planned time first"). When the app opens after the planned start of the next fast (the usual start time from
// setup, else the end of the last eating window) and nothing was started, Today keeps the planned time as its large number and the yellow button counts the
// fast from it, with a quiet "Start now instead" under it. Inline on Today, never a popup; only until the fast it would
// have been reaches its goal; never a start later than now.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/fmt.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder k(String key) => find.byKey(ValueKey(key));

/// Today [lateH] hours after the planned start of the next fast: a 16 hour fast that ended (8 + [lateH]) hours ago.
Future<Store> late(WidgetTester t, {double lateH = 1 + 40 / 60, bool zh = false, double w = 412, Map<String, dynamic> more = const {}}) async {
  final now = DateTime.now().millisecondsSinceEpoch, end = now - ((8 + lateH) * H).round();
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      'planId': '16',
      if (zh) 'lang': 'zh',
      'fasts': [
        {'id': 'a', 'start': end - 16 * H, 'end': end, 'goalH': 16, 'plan': '16'},
      ],
      ...more,
    }),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(Size(w, w < 400 ? 780 : 915));
  await t.pumpWidget(App(store: s));
  await settle(t);
  return s;
}

/// The large number, as its digits are laid out one by one.
String digits(WidgetTester t) => t.widgetList<Text>(find.descendant(of: k('digits'), matching: find.byType(Text))).map((x) => x.data).join();

String actLabel(WidgetTester t) => t.widgetList<Text>(find.descendant(of: k('act'), matching: find.byType(Text))).map((x) => x.data).join();

void main() {
  testWidgets('opened late: the planned time stays the large number, the yellow button counts from it', (t) async {
    final s = await late(t);
    final planned = s.nextPlanned()!;
    expect(s.missedStart(DateTime.now().millisecondsSinceEpoch), planned);
    expect(t.widget<Text>(k('readK')).data, 'Planned start');
    expect(digits(t), clockMs(planned));
    // the card's quiet line is one line, so without its full stop (0.311.0)
    expect(t.widget<Text>(k('tip')).data, 'From ${clockMs(planned)}, you finish at ${clockMs(planned + 16 * H)}');
    expect(actLabel(t), 'Start from ${clockMs(planned)}');
    expect(k('startNow'), findsOneWidget);
    expect(find.text('Start now instead'), findsOneWidget);
    await t.tap(k('act'));
    await settle(t);
    expect(s.cur, isNotNull);
    expect(s.cur!.start, planned, reason: 'counted from the planned start');
    expect(find.textContaining('Fast counted from ${clockMs(planned)}'), findsOneWidget);
    expect(k('startNow'), findsNothing, reason: 'gone once the fast runs');
    await settle(t, 4000); // the toast and the hint's wait
  });

  testWidgets('Start now instead counts from now', (t) async {
    final s = await late(t);
    final before = DateTime.now().millisecondsSinceEpoch;
    await t.tap(k('startNow'));
    await settle(t);
    expect(s.cur, isNotNull);
    expect(s.cur!.start, greaterThanOrEqualTo(before - 1000));
    await settle(t, 4000);
  });

  testWidgets('only until the fast it would have been reaches its goal', (t) async {
    await late(t, lateH: 16.2);
    expect(t.widget<Text>(k('readK')).data, 'Ready');
    expect(k('startNow'), findsNothing);
    expect(actLabel(t), 'Start fast');
  });

  testWidgets('not in the eating window, nor on a cheat day or a break', (t) async {
    await late(t, lateH: -2);
    expect(t.widget<Text>(k('readK')).data, 'Next fast · in 2 h');
    expect(k('startNow'), findsNothing);
    final today = dayKey(DateTime.now().millisecondsSinceEpoch);
    await late(t, more: {
      'flex': {'bank': 0, 'used': [today]},
    });
    expect(k('startNow'), findsNothing);
    await late(t, more: {
      'off': [
        {'id': 'o1', 'kind': 'travel', 'start': DateTime.now().millisecondsSinceEpoch - H, 'days': 3},
      ],
    });
    expect(k('startNow'), findsNothing);
  });

  testWidgets('a long plan keeps its own checks: no offer', (t) async {
    final s = await late(t);
    s.planId = '24';
    expect(s.missedStart(DateTime.now().millisecondsSinceEpoch), isNull);
  });

  testWidgets('中文', (t) async {
    final s = await late(t, zh: true);
    final p = clockMs(s.nextPlanned()!);
    expect(t.widget<Text>(k('readK')).data, '计划开始');
    expect(actLabel(t), '从 $p 开始');
    expect(find.text('改为现在开始'), findsOneWidget);
    expect(t.widget<Text>(k('tip')).data, '从 $p 算起，${clockMs(s.nextPlanned()! + 16 * H)} 结束');
  });

  // The usual start from setup (Tengbo, 2026-12-11: "base on when they set up, when do they usually stop eating"):
  // the planned start is that clock time, not the end of the plan's eating window.
  group('the usual start time decides the planned start', () {
    String hm(int ms) => clockMs(ms);
    Store mk(int end, double goalH, String? usual, {String plan = '16'}) => Store()
      ..usualStart = usual
      ..fasts.add(Fast.fromJson({'id': 'a', 'start': end - (goalH * H).round(), 'end': end, 'goalH': goalH, 'plan': plan}));
    int at(int d, int h, [int m = 0]) => DateTime(2026, 12, 10 + d, h, m).millisecondsSinceEpoch;

    test('a 16:8 fast that ended at 13:00 with a usual 20:00 start: 20:00 the same day', () {
      final s = mk(at(0, 13), 16, '20:00');
      expect(hm(s.nextPlanned()!), '20:00');
      expect(s.nextPlanned(), at(0, 20));
    });
    test('ended late, at 15:30: still 20:00, sooner than the 8 hour window', () {
      expect(mk(at(0, 15, 30), 16, '20:00').nextPlanned(), at(0, 20));
    });
    test('ended at 19:00, less than 2 hours before it: the next day at 20:00', () {
      expect(mk(at(0, 19), 16, '20:00').nextPlanned(), at(1, 20));
    });
    test('ended at 21:00, after it: the next day at 20:00', () {
      expect(mk(at(0, 21), 16, '20:00').nextPlanned(), at(1, 20));
    });
    test('a usual start after midnight: 00:30 follows a fast that ended at 18:00', () {
      expect(mk(at(0, 18), 16, '00:30').nextPlanned(), at(1, 0, 30));
    });
    test("no usual start: the plan's eating window, as before", () {
      expect(mk(at(0, 13), 16, null).nextPlanned(), at(0, 21));
    });
    test('a Ramadan fast keeps its own window', () {
      expect(mk(at(0, 17), 13, '20:00', plan: 'ramadan').nextPlanned(), at(0, 17) + 11 * H);
    });
  });

  testWidgets("Today: the usual start has passed while the plan's window still runs: Start from the usual time", (t) async {
    final now = DateTime.now().millisecondsSinceEpoch, u = DateTime.fromMillisecondsSinceEpoch(now - H);
    final usual = '${u.hour.toString().padLeft(2, '0')}:${u.minute.toString().padLeft(2, '0')}';
    // a 16 hour fast that ended 5 hours ago: its 8 hour window has 3 hours to go, the usual start was an hour ago
    final s = await late(t, lateH: -3, more: {'prefs': {'usualStart': usual}});
    final planned = s.nextPlanned()!;
    expect(clockMs(planned), usual);
    expect(t.widget<Text>(k('readK')).data, 'Planned start');
    expect(actLabel(t), 'Start from $usual');
    expect(k('startNow'), findsOneWidget);
  });

  testWidgets('Today: before the usual start the eating window counts to it', (t) async {
    final now = DateTime.now().millisecondsSinceEpoch, u = DateTime.fromMillisecondsSinceEpoch(now + 2 * H);
    final usual = '${u.hour.toString().padLeft(2, '0')}:${u.minute.toString().padLeft(2, '0')}';
    // the fast ended 3 hours ago: the plan's window would end in 5 hours, the usual start comes in 2
    final s = await late(t, lateH: -5, more: {'prefs': {'usualStart': usual}});
    expect(clockMs(s.nextPlanned()!), usual);
    expect(t.widget<Text>(k('readK')).data, 'Next fast · in 2 h');
    expect(find.text(usual), findsWidgets);
    expect(k('startNow'), findsNothing);
  });

  for (final w in [360.0, 412.0, 430.0]) {
    testWidgets('Start now instead: 44 pt to tap, 16 pt margins, under the button, $w pt', (t) async {
      for (final zh in [false, true]) {
        await late(t, w: w, zh: zh);
        final now = t.getRect(k('startNow')), act = t.getRect(k('act'));
        expect(now.height, greaterThanOrEqualTo(44));
        expect(now.left, greaterThanOrEqualTo(16));
        expect(now.right, lessThanOrEqualTo(w - 16));
        expect(now.top, greaterThanOrEqualTo(act.bottom), reason: 'under the yellow button');
        expect((now.center.dx - act.center.dx).abs(), lessThan(1));
        expect(t.takeException(), isNull);
      }
    });
  }
  // A cheat day closes Start (Tengbo, 2026-12-17: "用了就不应该再断食了呀", Bluemoon the same: "他们要先取消 弹性日 才能再断食").
  group('a cheat day closes Start while it is on', () {
    int at(int d, int h, [int m = 0]) => DateTime(2026, 12, 10 + d, h, m).millisecondsSinceEpoch;
    Store mk(List<String> used) => Store()
      ..fasts.add(Fast.fromJson({'id': 'a', 'start': at(0, 12) - 16 * H, 'end': at(0, 12), 'goalH': 16, 'plan': '16'}))
      ..flex.used = used;
    test('set ahead for tomorrow: closed from the moment it is used (Tengbo: "我用了之后 开始断食的这个键 就应该不能被按了")', () {
      final s = mk([dayKey(at(1, 12))]);
      expect(s.cheatSpan(dayKey(at(1, 12)))?.a, at(0, 20));
      expect(s.cheatNow(at(0, 15)), isTrue, reason: 'used at 15:00, before tonight\'s 20:00 start');
      expect(s.cheatNow(at(0, 20)), isTrue);
      expect(s.cheatNow(at(1, 19, 59)), isTrue, reason: 'the cheat day runs until tomorrow night');
    });
    test('today\'s cheat day: closed until fasting starts again, then open', () {
      final s = mk([dayKey(at(1, 12))]);
      expect(s.cheatNow(at(1, 10)), isTrue);
      expect(s.cheatNow(at(1, 20)), isFalse);
    });
    test('a cheat day with no planned fast leading into it holds the whole day', () {
      final s = Store()..flex.used = [dayKey(at(0, 9))];
      expect(s.cheatNow(at(0, 9)), isTrue);
      expect(s.cheatNow(at(0, 23, 59)), isTrue);
      expect(s.cheatNow(at(1, 0, 1)), isFalse);
    });
    test('no cheat day, or a fast running: Start is never closed by it', () {
      expect(mk([]).cheatNow(at(0, 21)), isFalse);
      final s = mk([dayKey(at(1, 12))])..start(planById('16', 16), at(0, 20));
      expect(s.cheatNow(at(0, 21)), isFalse);
    });
  });
}
