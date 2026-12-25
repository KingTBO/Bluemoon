// Custom up to 72 hours (0.252.0, Tengbo picked "乙 · 自定义最长到 72 小时", 2026-12-13), step by step since 0.273.0: 24 to 36
// hours after a 24 hour fast that reached its goal, over 36 after a 36 hour one, never in Care mode; the wheel shows 72
// with the hours not open yet grey; 14 days after a fast that ran 36 hours or more (or after feeling unwell)
// Custom stops at 23 again, and a goal over 36 hours comes at most once in 30 days (Custom stops at 36 in between). Every
// custom goal of 24 hours or more starts only after its check on Today (five lines over 36 hours), never from the Lock
// Screen or a widget; raised past its check during a fast, the new goal waits for the check. A fast over 36 hours gets a
// quiet "Feeling OK?" at 36, 48 and 60 hours, and "Eating again" adds a line after 48 hours.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/native/live.dart';
import 'package:fasting_app/native/notify.dart';
import 'package:fasting_app/native/push.dart';
import 'package:fasting_app/screens/eat_again.dart';
import 'package:fasting_app/screens/today.dart';
import 'package:fasting_app/screens/today_sheets.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/clock.dart';

final now0 = DateTime(2026, 12, 15, 14, 0).millisecondsSinceEpoch;

Fast done(int daysAgo, double h, {double? goal}) {
  final end = now0 - daysAgo * D;
  return Fast(id: 'f$daysAgo-$h', start: end - (h * H).round(), end: end, goalH: goal ?? h, plan: (goal ?? h) >= 24 ? 'custom' : '16');
}

List<Fast> sixteens() => [for (var i = 40; i < 50; i++) done(i, 16.1, goal: 16)];
const before = Profile(fastedBefore: true);

Map<String, dynamic> fj(Fast f) => {'id': f.id, 'start': f.start, 'end': f.end, 'goalH': f.goalH, 'plan': f.plan};

Future<Store> store(List<Fast> fasts, {String planId = 'custom', int customH = 60, Map<String, dynamic> extra = const {}}) async {
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      'lang': 'en',
      'profile': {'fastedBefore': true, 'safety': false},
      'planId': planId,
      'customH': customH,
      'place': {'key': 'here', 'lat': 59.9, 'lon': 10.8, 'zone': 'Europe/Oslo'},
      'fasts': [for (final f in fasts) fj(f)],
      'startedAt': now0 - 60 * D,
      ...extra,
    }),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  return s;
}

Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('how far Custom goes', () {
    test('23 hours, then 36 after a 24 hour fast, then 72 after a 36 hour fast (0.273.0)', () {
      expect(customMaxNow(before, sixteens(), now0), 23);
      expect(customMaxNow(before, [...sixteens(), done(40, 20, goal: 24)], now0), 23, reason: 'a 24 hour fast ended early does not count');
      expect(customMaxNow(before, [...sixteens(), done(40, 24.1, goal: 24)], now0), 36);
      expect(customMaxNow(before, [...sixteens(), done(40, 30, goal: 36)], now0), 23, reason: 'a 36 hour fast ended early at 30 h counts for neither');
      expect(customMaxNow(before, [...sixteens(), done(20, 36.2, goal: 36)], now0), 72);
    });

    test('the wheel shows 72 hours, and says why an hour is grey', () {
      final f = sixteens();
      expect(customWheelTop(before, f), 72);
      expect(customWheelTop(const Profile(fastedBefore: true, safety: true), f), 16, reason: 'Care mode keeps its own short wheel');
      expect(customLock(before, f, now0, 23), isNull);
      expect(customLock(before, f, now0, 24)!.k, 'd24');
      expect(customLock(before, f, now0, 36)!.k, 'd24');
      expect(customLock(before, f, now0, 37)!.k, 'd36');
      final first = [done(3, 16.1, goal: 16)];
      expect(customLock(const Profile(), first, now0, 20)!.k, 'base', reason: 'a first-timer: three fasts of 13 hours first');
      final day = [...f, done(40, 24.1, goal: 24)];
      expect(customLock(before, day, now0, 30), isNull);
      expect(customLock(before, day, now0, 40)!.k, 'd36');
      final rest = [...f, done(5, 36.1, goal: 36)];
      expect(customLock(before, rest, now0, 30), (k: 'rest', until: now0 + 9 * D));
      final gap = [...f, done(40, 36.1, goal: 36), done(20, 50, goal: 50)];
      expect(customLock(before, gap, now0, 30), isNull);
      expect(customLock(before, gap, now0, 48), (k: 'gap', until: now0 + 10 * D));
    });

    test('never in Care mode', () {
      expect(customMaxNow(const Profile(fastedBefore: true, safety: true), [...sixteens(), done(20, 36.2, goal: 36)], now0), 16);
    });

    test('14 days of rest after a fast that ran 36 hours or more, and after feeling unwell', () {
      final f = [...sixteens(), done(5, 36.1, goal: 36)];
      final r = customRange(before, f, now0);
      expect(r.max, 23);
      expect(r.until, now0 - 5 * D + 14 * D);
      expect(customMaxNow(before, f, now0 + 9 * D + 1), 72, reason: 'the rest is over');
      final f2 = [...sixteens(), done(30, 36.1, goal: 36)];
      expect(customRange(before, f2, now0, unwell: now0 - 2 * D), (max: 23, until: now0 + 12 * D));
    });

    test('a goal over 36 hours at most once in 30 days', () {
      final f = [...sixteens(), done(40, 36.1, goal: 36), done(20, 50, goal: 50)];
      expect(customRange(before, f, now0), (max: 36, until: now0 + 10 * D));
      expect(customMaxNow(before, f, now0 + 10 * D + 1), 72);
    });

    test('the plan keeps up to 72 hours, labelled in hours', () {
      final p = planById('custom', 60);
      expect((p.fast, p.eat, planLabel(p), p.longGoal), (60, -36, '60h', true));
      expect(planById('custom', 99).fast, 72);
      expect(planById('custom', 30, 23).fast, 23, reason: 'the frozen web app stops at 23');
      expect(planById('custom', 20).longGoal, isFalse);
      expect(longTier(23), 0);
      expect(longTier(24), 1);
      expect(longTier(36), 1);
      expect(longTier(37), 2);
    });
  });

  group('in the app', () {
    setUp(() {
      Notify.i.reset();
      Push.i.reset();
    });

    test('a custom goal past its check never starts from the Lock Screen or a widget', () async {
      pinNow(DateTime.fromMillisecondsSinceEpoch(now0));
      final s = await store([...sixteens(), done(20, 36.2, goal: 36)], customH: 30);
      expect(LiveFast.startFromLink(s, now0), isFalse);
      expect(s.cur, isNull);
      s.setCustom(20, now0);
      expect(LiveFast.startFromLink(s, now0, quiet: true), isTrue);
    });

    test('raised past its check during a fast, the new goal waits for the check', () async {
      pinNow(DateTime.fromMillisecondsSinceEpoch(now0));
      final s = await store([...sixteens(), done(20, 36.2, goal: 36)], customH: 20, extra: {
        'cur': {'start': now0 - 10 * H, 'goalH': 20, 'planId': 'custom'},
      });
      s.setCustom(30, now0);
      expect(s.customWaits(), isTrue);
      expect(s.cur!.goalH, 20);
      s.setCustom(22, now0);
      expect(s.customWaits(), isFalse);
      expect(s.cur!.goalH, 22);
    });

    test('after a finished long custom fast the plan goes back to the everyday plan while it rests', () async {
      pinNow(DateTime.fromMillisecondsSinceEpoch(now0));
      final s = await store([...sixteens(), done(40, 36.2, goal: 36), done(1, 60.1, goal: 60)], customH: 60);
      s.normalisePlan();
      expect(s.planId, isNot('custom'));
      expect(s.customH, 23);
    });

    test('a fast over 36 hours: a quiet "Feeling OK?" at 36 and 48 hours, before its 60 hour goal; none in Care mode', () async {
      pinNow(DateTime.fromMillisecondsSinceEpoch(now0));
      final start = now0 - 2 * H;
      final s = await store([...sixteens(), done(20, 36.2, goal: 36)], extra: {
        'cur': {'start': start, 'goalH': 60, 'planId': 'custom'},
      });
      final w = Notify.want(s, Notify.i, now0, false).where((x) => x.id >= Notify.idLong && x.id < Notify.idLong + 3).toList();
      expect([for (final x in w) (x.id, x.at)], [(Notify.idLong, start + 36 * H), (Notify.idLong + 1, start + 48 * H)]);
      expect(w.every((x) => x.quiet && x.sound == null), isTrue);
      expect(w.first.title, '36 hours in. Feeling OK?');
      expect(w.first.body, 'If you feel dizzy or unwell, end your fast and eat something light.');
      expect(Notify.want(s, Notify.i, now0, true).firstWhere((x) => x.id == Notify.idLong + 1).title, '已断食 48 小时，感觉还好吗？');
      s.cur!.goalH = 36;
      expect(Notify.want(s, Notify.i, now0, false).where((x) => x.id >= Notify.idLong && x.id < Notify.idLong + 3), isEmpty, reason: 'only over 36 hours');
    });
  });

  group('screens', () {
    Future<Store> open(WidgetTester t, List<Fast> fasts, {int customH = 60, String planId = 'custom', bool zh = false}) async {
      pinNow(DateTime.fromMillisecondsSinceEpoch(now0), t);
      final s = await store(fasts, customH: customH, planId: planId, extra: {'lang': zh ? 'zh' : 'en', 'hints': {'plan': 1, 'sky': 1, 'body': 1, 'moon': 1, 'pull': 1, 'start': 1}});
      await t.binding.setSurfaceSize(const Size(412, 915));
      await t.pumpWidget(App(store: s));
      await settle(t, 800);
      return s;
    }

    TodayState today(WidgetTester t) => t.state<TodayState>(find.byType(TodayScreen));
    Future<void> more(WidgetTester t) async {
      if (find.text('Custom').evaluate().isNotEmpty) return; // "More plans" stays open from before
      await t.ensureVisible(find.text('More plans'));
      await t.tap(find.text('More plans'));
      await settle(t);
    }

    testWidgets('the plan sheet says how far Custom goes, and why it is shorter while resting', (t) async {
      final s = await open(t, [...sixteens(), done(20, 36.2, goal: 36)]);
      planSheet(today(t).context, s, today(t));
      await settle(t);
      await more(t);
      expect(find.text('Choose 10 to 72 hours. From 24 h, a short check first.'), findsOneWidget);
      expect(find.text('60h'), findsWidgets); // the plan chip on Today and the Custom row
      await t.pumpWidget(const SizedBox());
      final s2 = await open(t, [...sixteens(), done(5, 36.2, goal: 36)], planId: '16', customH: 16);
      planSheet(today(t).context, s2, today(t));
      await settle(t);
      await more(t);
      expect(find.textContaining('Choose 10 to 23 hours. Longer again'), findsOneWidget);
    });

    testWidgets('the wheel runs to 72; a grey hour says what opens it and is never saved', (t) async {
      final s = await open(t, sixteens(), customH: 20);
      planSheet(today(t).context, s, today(t));
      await settle(t);
      await more(t);
      await t.ensureVisible(find.byKey(const ValueKey('cH')));
      await t.tap(find.byKey(const ValueKey('cH')));
      await settle(t);
      expect(find.text('72'), findsNothing, reason: 'far down the wheel, not drawn yet');
      await t.drag(find.byKey(const ValueKey('customWheel')), const Offset(0, -420));
      await settle(t, 2000);
      expect(find.byKey(const ValueKey('customLocked')), findsOneWidget);
      expect(find.text('Finish one 24-hour fast first, then you can pick 24 to 36 hours.'), findsOneWidget);
      expect(s.customH, 23, reason: 'the last open hour is kept');
      expect(s.plan.fast, 23);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('after a 24 hour fast the wheel opens to 36, and 37 says a 36 hour fast comes first', (t) async {
      final s = await open(t, [...sixteens(), done(40, 24.1, goal: 24)], customH: 30);
      planSheet(today(t).context, s, today(t));
      await settle(t);
      await more(t);
      await t.ensureVisible(find.byKey(const ValueKey('cH')));
      await t.tap(find.byKey(const ValueKey('cH')));
      await settle(t);
      await t.drag(find.byKey(const ValueKey('customWheel')), const Offset(0, -420));
      await settle(t, 2000);
      expect(find.text('Finish one 36-hour fast first, then you can pick more than 36 hours.'), findsOneWidget);
      expect(s.customH, 36);
      await t.pumpWidget(const SizedBox());
    });

    test('the grey hour lines in 中文', () {
      expect(customLockLine((k: 'd24', until: 0), true), '先完成一次 24 小时断食，才能选 24 到 36 小时。');
      expect(customLockLine((k: 'd36', until: 0), true), '先完成一次 36 小时断食，才能选 36 小时以上。');
      expect(customLockLine((k: 'base', until: 0), true), '先完成 3 次 13 小时以上的断食，才能选到 23 小时。');
    });

    testWidgets('Start with a 60 hour custom goal opens the five-line check first', (t) async {
      final s = await open(t, [...sixteens(), done(20, 36.2, goal: 36)]);
      await t.tap(find.text('Start fast'));
      await settle(t);
      expect(s.cur, isNull);
      expect(find.text('Before a 60-hour fast'), findsOneWidget);
      final lines = longChecks(60, false);
      expect(lines.length, 5);
      for (final x in lines) {
        expect(find.text(x), findsOneWidget);
      }
      for (final x in lines) {
        await t.ensureVisible(find.text(x));
        await t.tap(find.text(x));
        await settle(t, 300);
      }
      await t.ensureVisible(find.text('Start 60-hour fast'));
      await settle(t, 300);
      await t.tap(find.text('Start 60-hour fast'));
      await settle(t);
      expect(s.cur?.goalH, 60);
      expect(s.cur?.planId, 'custom');
      await settle(t, 4000); // the toast leaves
    });

    testWidgets('with 48 saved, tapping Custom during a fast opens the wheel, not the check, so 17 can be picked', (t) async {
      // Tengbo, 2026-12-14: "他现在就是默认48小时 如果打开 我想选择17小时 一开始都不行 要先开始48小时 才能再选"
      pinNow(DateTime.fromMillisecondsSinceEpoch(now0), t);
      final s = await store([...sixteens(), done(20, 36.2, goal: 36)], planId: '16', customH: 48, extra: {
        'cur': {'start': now0 - 3 * H, 'goalH': 16, 'planId': '16'},
        'hints': {'plan': 1, 'sky': 1, 'body': 1, 'moon': 1, 'pull': 1, 'start': 1},
      });
      await t.binding.setSurfaceSize(const Size(412, 915));
      await t.pumpWidget(App(store: s));
      await settle(t, 800);
      planSheet(today(t).context, s, today(t));
      await settle(t);
      await more(t);
      await t.ensureVisible(find.text('Custom'));
      await t.tap(find.text('Custom'));
      await settle(t);
      expect(find.text('Before a 48-hour fast'), findsNothing, reason: 'no check just for opening Custom');
      expect(find.byKey(const ValueKey('cH')), findsOneWidget, reason: 'the wheel is open');
      expect(find.byKey(const ValueKey('customCheck')), findsOneWidget, reason: '48 still offers its check');
      expect(s.cur!.goalH, 16, reason: 'the goal waits until a number is chosen');
      s.setCustom(17, now0); // what the wheel does on 17
      await settle(t);
      expect(s.cur!.goalH, 17);
      expect(s.cur!.planId, 'custom');
      expect(find.byKey(const ValueKey('customCheck')), findsNothing);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('with 48 saved and no fast, Custom opens the wheel and 17 can be picked before starting', (t) async {
      final s = await open(t, [...sixteens(), done(20, 36.2, goal: 36)], planId: '16', customH: 48);
      planSheet(today(t).context, s, today(t));
      await settle(t);
      await more(t);
      await t.ensureVisible(find.text('Custom'));
      await t.tap(find.text('Custom'));
      await settle(t);
      expect(find.text('Before a 48-hour fast'), findsNothing);
      expect(find.byKey(const ValueKey('cH')), findsOneWidget);
      s.setCustom(17, now0);
      expect(s.planId, 'custom');
      expect(s.customH, 17);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('Eating again adds a line after two days', (t) async {
      pinNow(DateTime.fromMillisecondsSinceEpoch(now0), t);
      for (final h in [30.0, 60.0]) {
        await t.pumpWidget(CupertinoApp(home: CupertinoPageScaffold(child: SingleChildScrollView(child: EatAgainCard(h: h)))));
        expect(find.text(eatAgainLongLine[0]), h >= 48 ? findsOneWidget : findsNothing);
      }
    });
  });
}
