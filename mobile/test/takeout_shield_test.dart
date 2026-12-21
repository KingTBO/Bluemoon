// 轻伴's 断食时挡外卖 (0.275.0; Tengbo, 2026-12-20: free, the whole fast, no limit on how many apps, to open one she ends
// the fast; the paid time windows come later): the row in Me, its sheet, and that the global Bluemoon carries none of it.
// Since 0.280.0 also her 15 minutes a week (Tengbo, 2026-12-21, after testers called that rule "too harsh"; the rules
// alone are in takeout_pass_test.dart): the row, the question, the shield back early, and what the phone is told.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/core/takeout_pass.dart';
import 'package:fasting_app/native/takeout_shield.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_test.dart' show open;
import 'me_test.dart' show step, k;
import 'support/clock.dart';

const H = 3600000, M = 60000, D = 24 * H;

/// Wednesday 23 December 2026, noon; its week began on Monday the 21st.
final wed = DateTime(2026, 12, 23, 12);

/// A fast three hours in on [wed] (or none), with its history, all on the pinned days.
Map<String, dynamic> day({bool fasting = true, String plan = '16', Map<String, dynamic> more = const {}}) {
  final n = wed.millisecondsSinceEpoch;
  return {
    'lang': 'zh',
    'cur': fasting ? {'start': n - 3 * H, 'goalH': 16, 'planId': plan} : null,
    'fasts': [
      for (var i = 1; i <= 3; i++) {'id': 'f$i', 'start': n - i * D - 17 * H, 'end': n - i * D - H, 'goalH': 16, 'plan': '16'},
    ],
    'startedAt': n - 40 * D,
    ...more,
  };
}

void main() {
  const ch = MethodChannel('app.fasting/shield');
  final calls = <String>[];
  var phone = <String, Object>{'ok': true, 'auth': 'approved', 'on': false, 'count': 3};
  // what the phone was last told about the pass
  final passes = <Map<dynamic, dynamic>>[];

  setUp(() {
    calls.clear();
    passes.clear();
    phone = {'ok': true, 'auth': 'approved', 'on': false, 'count': 3};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
      calls.add(c.method);
      if (c.method == 'setOn') phone['on'] = c.arguments == true;
      if (c.method == 'auth') phone['auth'] = 'approved';
      if (c.method == 'pick') phone['count'] = 2;
      if (c.method == 'pass') passes.add(c.arguments as Map);
      final out = Map.of(phone);
      phone.remove('want'); // the phone says it once
      return out;
    });
  });
  tearDown(() {
    editionOverride = null;
    TakeoutShield.i.stop();
    TakeoutShield.i.take(null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, null);
  });

  test('Me says off, how many she picked, or that the permission is missing', () {
    final t = TakeoutShield.i;
    t.take({'ok': true, 'auth': 'approved', 'on': false, 'count': 3});
    expect(t.value(), '关闭');
    t.take({'ok': true, 'auth': 'approved', 'on': true, 'count': 3});
    expect(t.value(), '已选 3 个');
    t.take({'ok': true, 'auth': 'approved', 'on': true, 'count': 0});
    expect(t.value(), '还没选');
    t.take({'ok': true, 'auth': 'denied', 'on': true, 'count': 3});
    expect(t.value(), '没有权限');
    t.take({'ok': false});
    expect(t.ready, isFalse, reason: 'Bluemoon, Android and iOS 15 answer ok: false');
  });

  test('turning it on asks Apple first, then opens the list when nothing is picked yet', () async {
    final t = TakeoutShield.i;
    phone = {'ok': true, 'auth': 'notDetermined', 'on': false, 'count': 0};
    t.take(Map.of(phone));
    await t.setOn(true);
    expect(calls, ['auth', 'pick', 'setOn']);
    expect(t.on, isTrue);
    expect(t.count, 2);
    calls.clear();
    await t.setOn(false);
    expect(calls, ['setOn'], reason: 'off needs no permission and no list');
    expect(t.on, isFalse);
  });

  testWidgets('Apple\'s permission sheet is slow to come: the switch moves at once and says it is asking (Tengbo, 2026-12-20)', (t) async {
    editionOverride = Edition.china;
    await open(t);
    final wait = Completer<void>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
      calls.add(c.method);
      if (c.method == 'auth') {
        await wait.future;
        phone['auth'] = 'approved';
      }
      if (c.method == 'setOn') phone['on'] = c.arguments == true;
      return phone;
    });
    phone = {'ok': true, 'auth': 'notDetermined', 'on': false, 'count': 3};
    TakeoutShield.i.take(Map.of(phone));
    await step(t, 300);
    await t.ensureVisible(k('me-takeout'));
    await t.tap(k('me-takeout'));
    await step(t, 700);
    await t.tap(find.descendant(of: k('to-switch'), matching: find.byType(CupertinoSwitch)));
    await t.pump(const Duration(milliseconds: 50));
    expect(t.widget<CupertinoSwitch>(find.descendant(of: k('to-switch'), matching: find.byType(CupertinoSwitch))).value, isTrue, reason: 'on at once');
    expect(find.text('正在请求屏幕使用时间权限…'), findsOneWidget);
    await t.tap(find.descendant(of: k('to-switch'), matching: find.byType(CupertinoSwitch)));
    await t.pump(const Duration(milliseconds: 50));
    expect(calls.where((c) => c == 'auth').length, 1, reason: 'a second tap while waiting asks nothing again');
    wait.complete();
    await step(t, 300);
    expect(calls.last, 'setOn');
    expect(TakeoutShield.i.on, isTrue);
    expect(find.text('进食窗口不挡'), findsOneWidget);
  });

  testWidgets('轻伴: the row sits in Me\'s 断食 group and opens the sheet with the switch, the pick and the privacy line', (t) async {
    editionOverride = Edition.china;
    final (s, _) = await open(t);
    phone['on'] = true; // the phone's own answer: the sheet asks it again when it opens
    TakeoutShield.i.take(Map.of(phone));
    await step(t, 300);
    expect(k('me-takeout'), findsOneWidget);
    expect(find.descendant(of: k('grpFasting'), matching: k('me-takeout')), findsOneWidget);
    expect(find.text('断食时挡外卖'), findsOneWidget);
    expect(find.text('已选 3 个'), findsOneWidget);
    await t.ensureVisible(k('me-takeout'));
    await t.tap(k('me-takeout'));
    await step(t, 700);
    expect(find.text('断食一开始就挡住，到目标就放开。真有需要，每周可以放开 15 分钟。'), findsOneWidget);
    expect(k('to-switch'), findsOneWidget);
    expect(k('to-pick'), findsOneWidget);
    expect(k('to-privacy'), findsOneWidget);
    expect(t.getSize(k('to-pick')).height, greaterThanOrEqualTo(44));
    await t.tap(find.descendant(of: k('to-switch'), matching: find.byType(CupertinoSwitch)));
    await step(t, 300);
    expect(calls, contains('setOn'));
    expect(TakeoutShield.i.on, isFalse);
    expect(s.care, isFalse);
  });

  testWidgets('never in Care mode, and never in Bluemoon', (t) async {
    editionOverride = Edition.china;
    await open(t, extra: {'profile': {'fastedBefore': true, 'safety': true, 'care': ['earlier']}});
    TakeoutShield.i.take({'ok': true, 'auth': 'approved', 'on': true, 'count': 3});
    await step(t, 300);
    expect(k('me-takeout'), findsNothing, reason: 'Care mode');
  });

  testWidgets('Bluemoon has no row even if a phone answered', (t) async {
    await open(t);
    TakeoutShield.i.take({'ok': false});
    await step(t, 300);
    expect(k('me-takeout'), findsNothing);
  });

  testWidgets('her 15 minutes a week: the row in Me, the question, 10 minutes, and the shield back early keeps the rest', (t) async {
    editionOverride = Edition.china;
    pinNow(wed, t);
    phone['on'] = true;
    final (s, _) = await open(t, extra: day());
    TakeoutShield.i.start(s);
    await step(t, 300);
    expect(passes.last['until'], 0, reason: 'the phone hears the state once at the start, for the shield page\'s line');
    expect(passes.last['left'], 15);
    expect(passes.last['week'], '2026-12-21');
    await t.ensureVisible(k('me-takeout'));
    await t.tap(k('me-takeout'));
    await step(t, 700);
    expect(find.descendant(of: k('to-left'), matching: find.text('这周还能放开')), findsOneWidget);
    expect(find.descendant(of: k('to-left'), matching: find.text('周一重新算')), findsOneWidget);
    expect(find.descendant(of: k('to-left'), matching: find.text('15 分钟')), findsOneWidget);
    expect(t.getSize(k('to-left')).height, greaterThanOrEqualTo(44));
    expect(k('to-open'), findsNothing);

    await t.tap(k('to-left'));
    await step(t, 700);
    expect(find.text('要我放开一会儿吗？'), findsOneWidget);
    expect(find.text('真有需要的时候用。\n断食照常计时，到点我再帮你挡上。'), findsOneWidget);
    expect(find.descendant(of: k('tp-0'), matching: find.text('10 分钟')), findsOneWidget);
    expect(find.descendant(of: k('tp-1'), matching: find.text('剩下的 15 分钟')), findsOneWidget);
    expect(find.text('这周还剩 15 分钟，周一重新算。'), findsOneWidget);
    expect(find.descendant(of: k('tp-go'), matching: find.text('放开 10 分钟')), findsOneWidget, reason: '10 minutes is the first choice');
    for (final key in ['tp-0', 'tp-1', 'tp-go', 'tp-no']) {
      expect(t.getSize(k(key)).height, greaterThanOrEqualTo(44), reason: key);
    }
    for (final key in ['tp-0', 'tp-1']) {
      expect(t.getRect(k(key)).left, greaterThanOrEqualTo(16), reason: key);
      expect(t.getRect(k(key)).right, lessThanOrEqualTo(412 - 16), reason: key);
    }
    await t.tap(k('tp-1'));
    await step(t, 200);
    expect(find.descendant(of: k('tp-go'), matching: find.text('放开 15 分钟')), findsOneWidget);
    await t.tap(k('tp-0'));
    await step(t, 200);
    final asked = Now.ms();
    await t.tap(k('tp-go'));
    await step(t, 700);
    expect(find.text('要我放开一会儿吗？'), findsNothing, reason: 'the question closes; the fast is untouched');
    expect(s.cur, isNotNull);
    expect(passes.last['until'], asked + 10 * M);
    expect(passes.last['left'], 5);
    expect(passes.last['warnAt'], asked + 8 * M, reason: 'one quiet notification two minutes before');
    expect(passes.last['warn'], '还有 2 分钟，到点我再帮你挡上。');
    expect(find.descendant(of: k('to-open'), matching: find.text('外卖 App 开着')), findsOneWidget);
    expect(find.descendant(of: k('to-open'), matching: find.text('还剩 10 分钟')), findsOneWidget);
    expect(find.text('提前挡上，没用完的分钟留着这周再用。'), findsOneWidget);
    expect(k('to-left'), findsNothing);
    expect(t.getSize(k('to-shut')).height, greaterThanOrEqualTo(44));
    expect(t.getSize(k('to-shut')).width, greaterThanOrEqualTo(44));
    expect(t.getRect(k('to-shut')).right, lessThanOrEqualTo(412 - 16 - 16));

    // three minutes on, the row has counted down by itself
    await t.pump(Duration(milliseconds: asked + 3 * M - Now.ms()));
    await t.pump(const Duration(seconds: 20));
    expect(find.descendant(of: k('to-open'), matching: find.text('还剩 7 分钟')), findsOneWidget);
    await t.tap(k('to-shut'));
    await step(t, 300);
    expect(passes.last['until'], 0, reason: 'the shield is back now');
    expect(passes.last['left'], 11, reason: 'a started minute is used: 4 of the 10 are gone, 6 come back');
    expect(find.descendant(of: k('to-left'), matching: find.text('11 分钟')), findsOneWidget);
    expect(find.text('提前挡上，没用完的分钟留着这周再用。'), findsNothing);
    final kept = jsonDecode((await SharedPreferences.getInstance()).getString(TakeoutShield.passKey)!) as Map;
    expect(kept, {'week': '2026-12-21', 'used': 4, 'from': 0, 'until': 0}, reason: 'kept on the phone only');
    expect(jsonEncode(s.toJson()), isNot(contains('takeoutPass')), reason: 'never in the backup');
    TakeoutShield.i.stop();
  });

  testWidgets('at the goal the shield lets go by itself, the fast runs on, and an open pass gives its minutes back (Tengbo, 2026-12-21)', (t) async {
    editionOverride = Edition.china;
    pinNow(wed, t);
    phone['on'] = true;
    final n = wed.millisecondsSinceEpoch;
    // a 16 hour fast whose goal is five minutes away
    final (s, _) = await open(t, extra: day(more: {'cur': {'start': n - 16 * H + 5 * M, 'goalH': 16, 'planId': '16'}}));
    final goal = n + 5 * M;
    TakeoutShield.i.start(s);
    await step(t, 300);
    expect(TakeoutShield.i.reached, isFalse);
    expect(TakeoutShield.i.canAsk, isTrue);
    await t.ensureVisible(k('me-takeout'));
    await t.tap(k('me-takeout'));
    await step(t, 700);
    expect(find.text('断食一开始就挡住，到目标就放开。真有需要，每周可以放开 15 分钟。'), findsOneWidget);
    await t.tap(k('to-left'));
    await step(t, 700);
    await t.tap(k('tp-go'));
    await step(t, 700);
    expect(passes.last['until'], greaterThan(goal), reason: 'ten minutes, which would run past the goal');
    expect(k('to-open'), findsOneWidget);

    calls.clear();
    await t.pump(Duration(milliseconds: goal - Now.ms() + 1000));
    await t.pump(const Duration(seconds: 20));
    await step(t, 300);
    expect(calls, contains('status'), reason: 'at the goal\'s minute 轻伴 has the phone follow the fast again, which lets the shield go');
    expect(s.cur, isNotNull, reason: 'the fast runs on until she ends it');
    expect(TakeoutShield.i.reached, isTrue);
    expect(TakeoutShield.i.open, isFalse);
    expect(TakeoutShield.i.canAsk, isFalse, reason: 'nothing to ask for: the apps are open');
    expect(passes.last['until'], 0);
    expect(passes.last['left'], greaterThanOrEqualTo(9), reason: 'the pass ended at the goal: the minutes after it come back');
    expect(find.descendant(of: k('to-reached'), matching: find.text('已到目标')), findsOneWidget);
    expect(find.descendant(of: k('to-reached'), matching: find.text('外卖 App 已经放开')), findsOneWidget);
    expect(t.getSize(k('to-reached')).height, greaterThanOrEqualTo(44));
    expect(k('to-open'), findsNothing);
    expect(k('to-left'), findsNothing);
    expect(find.text('提前挡上，没用完的分钟留着这周再用。'), findsNothing);
    TakeoutShield.i.stop();
  });

  test('the goal on the phone: the app stops shielding at the goal, and Apple\'s timer lets go with 轻伴 closed', () {
    final app = File('ios/Runner/TakeoutShield.swift').readAsStringSync();
    expect(app, contains('!(goal > 0 && goal <= now)'), reason: 'past the goal a running fast is not shielded');
    expect(app, contains('DeviceActivityName("qingban.takeout.goal")'));
    expect(app, contains('[.year, .month, .day, .hour, .minute, .second]'), reason: 'a goal can be more than a day away');
    final mon = File('ios/TakeoutMonitor/TakeoutMonitorExtension.swift').readAsStringSync();
    expect(mon, contains('hasPrefix("qingban.takeout.goal") { lift() } else { back() }'));
    expect(mon, contains('guard goal > 0, now >= goal - 2000 else { return }'), reason: 'never before the goal, never without a fast');
    expect('clearAllSettings'.allMatches(mon).length, 1, reason: 'only the goal opens anything; the pass\'s timer only puts the shield back');
    expect(mon, contains('if goal > 0, now >= goal { return lift() }'), reason: 'a pass that ends after the goal does not shield again');
    final page = File('ios/TakeoutShield/ShieldConfigurationExtension.swift').readAsStringSync();
    expect(page, contains('到了目标，就会放开'));
  });

  testWidgets('the minutes run out by themselves: the shield is back, then one choice, then nothing more to ask this week', (t) async {
    editionOverride = Edition.china;
    pinNow(wed, t);
    phone['on'] = true;
    final (s, _) = await open(t, extra: day());
    final sh = TakeoutShield.i..start(s);
    await step(t, 300);
    expect(sh.canAsk, isTrue);
    expect(await sh.grant(10), isTrue);
    expect(sh.open, isTrue);
    expect(sh.canAsk, isFalse, reason: 'never two at once');
    expect(await sh.grant(5), isFalse);
    await t.pump(const Duration(minutes: 10, seconds: 1));
    await step(t, 100);
    expect(sh.open, isFalse);
    expect(sh.left, 5);
    expect(passes.last['until'], 0, reason: 'the app puts the shield back itself when it is open at that minute');
    expect(passes.last['left'], 5);

    await t.ensureVisible(k('me-takeout'));
    await t.tap(k('me-takeout'));
    await step(t, 700);
    await t.tap(k('to-left'));
    await step(t, 700);
    expect(k('tp-0'), findsNothing, reason: 'five left: nothing to choose');
    expect(find.text('这周还剩 5 分钟，周一重新算。'), findsOneWidget);
    final asked = Now.ms();
    await t.tap(find.descendant(of: k('tp-go'), matching: find.text('放开 5 分钟')));
    await step(t, 700);
    expect(passes.last['until'], asked + 5 * M);
    expect(passes.last['left'], 0);
    expect(passes.last['warnAt'], asked + 3 * M);
    await t.pump(const Duration(minutes: 5, seconds: 1));
    await step(t, 100);
    expect(find.descendant(of: k('to-left'), matching: find.text('0 分钟')), findsOneWidget);
    expect(sh.canAsk, isFalse);
    await t.tap(k('to-left'));
    await step(t, 700);
    expect(find.text('要我放开一会儿吗？'), findsNothing, reason: 'used up: the row says so and asks nothing');
    expect(find.text('周一重新算'), findsOneWidget);
    // Monday: all 15 again
    await t.pump(Duration(milliseconds: DateTime(2026, 12, 28, 0, 0, 1).millisecondsSinceEpoch - Now.ms()));
    await t.pump(const Duration(seconds: 20));
    expect(sh.left, 15);
    // the fast of Wednesday is long past its goal by then: the row says the apps are open (0.282.0), and the minutes
    // show again with the next fast
    expect(k('to-reached'), findsOneWidget);
    expect(k('to-left'), findsNothing);
    sh.stop();
  });

  testWidgets('a pass shorter than the warning gets no notification, and ending the fast gives the minutes not used back', (t) async {
    editionOverride = Edition.china;
    pinNow(wed, t);
    phone['on'] = true;
    final (s, _) = await open(t, extra: day());
    final sh = TakeoutShield.i..start(s);
    await step(t, 300);
    sh.pass = const TakeoutPass(week: '2026-12-21', used: 13);
    expect(sh.left, 2);
    expect(await sh.grant(2), isTrue);
    expect(passes.last['warnAt'], 0, reason: 'two minutes before a two-minute pass is its start');
    await t.pump(const Duration(minutes: 2, seconds: 1));
    expect(sh.left, 0);

    sh.pass = const TakeoutPass();
    expect(await sh.grant(15), isTrue);
    await t.pump(const Duration(minutes: 4));
    s.end(Now.ms());
    await step(t, 300);
    expect(sh.open, isFalse);
    expect(sh.pass, const TakeoutPass(week: '2026-12-21', used: 4));
    expect(passes.last['until'], 0);
    expect(passes.last['left'], 11);
    expect(sh.canAsk, isFalse, reason: 'no fast runs: nothing is shielded and nothing is asked');
    sh.stop();
  });

  testWidgets('前往轻伴 on the shield, then its notification: Today, and the question over it; never by itself', (t) async {
    editionOverride = Edition.china;
    pinNow(wed, t);
    phone['on'] = true;
    final (s, _) = await open(t, extra: day());
    final sh = TakeoutShield.i..start(s);
    await step(t, 600);
    expect(find.text('要我放开一会儿吗？'), findsNothing, reason: 'opening 轻伴 asks nothing');
    // she is on Me; the phone says she tapped the notification
    phone['want'] = true;
    await t.binding.defaultBinaryMessenger.handlePlatformMessage(ch.name, ch.codec.encodeMethodCall(const MethodCall('want')), (_) {});
    await step(t, 900);
    expect(find.text('要我放开一会儿吗？'), findsOneWidget);
    expect(k('tp-go'), findsOneWidget);
    await t.tap(k('tp-no'));
    await step(t, 700);
    expect(find.text('要我放开一会儿吗？'), findsNothing);
    expect(sh.left, 15, reason: '还是算了 takes nothing');
    expect(sh.open, isFalse);
    expect(passes.where((p) => p['until'] != 0), isEmpty);
    // the status that follows says nothing more: no second question
    await sh.refresh();
    await step(t, 600);
    expect(find.text('要我放开一会儿吗？'), findsNothing);
    sh.stop();
  });

  testWidgets('the notification asks nothing when there is nothing to ask: no fast, the switch off, Care mode, a Ramadan fast, the week used up', (t) async {
    editionOverride = Edition.china;
    pinNow(wed, t);
    Future<void> tapNote() async {
      phone['want'] = true;
      await t.binding.defaultBinaryMessenger.handlePlatformMessage(ch.name, ch.codec.encodeMethodCall(const MethodCall('want')), (_) {});
      await step(t, 900);
    }

    for (final (why, extra, on, used) in [
      ('no fast runs', day(fasting: false), true, 0),
      ('the switch is off', day(), false, 0),
      ('Care mode', day(more: {'profile': {'fastedBefore': true, 'safety': true, 'care': ['earlier']}}), true, 0),
      ('a Ramadan fast', day(plan: 'ramadan'), true, 0),
      ('the week is used up', day(), true, 15),
    ]) {
      phone = {'ok': true, 'auth': 'approved', 'on': on, 'count': 3};
      final (s, _) = await open(t, extra: extra, me: false);
      final sh = TakeoutShield.i..start(s);
      await step(t, 300);
      if (used > 0) sh.pass = TakeoutPass(week: '2026-12-21', used: used);
      expect(sh.canAsk, isFalse, reason: why);
      await tapNote();
      expect(find.text('要我放开一会儿吗？'), findsNothing, reason: why);
      expect(await sh.grant(10), isFalse, reason: why);
      sh.stop();
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('she tapped the notification while 轻伴 was closed: the first status carries it and Today asks once it is there', (t) async {
    editionOverride = Edition.china;
    pinNow(wed, t);
    phone = {'ok': true, 'auth': 'approved', 'on': true, 'count': 3, 'want': true};
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    final sh = TakeoutShield.i..start(s); // main() attaches it before the first screen
    await t.pump();
    expect(sh.wants, isFalse, reason: 'nothing is known about a fast yet');
    sh.stop();
    phone['want'] = true;
    final (s2, _) = await open(t, extra: day(), me: false);
    // as main() does: the store is loaded, then the shield, then the screens; here the screens came first, so ask again
    sh.start(s2);
    await step(t, 900);
    expect(find.text('要我放开一会儿吗？'), findsOneWidget);
    await t.tap(k('tp-no'));
    await step(t, 700);
    sh.stop();
  });

  test('Bluemoon and Android have no pass: nothing is asked and nothing is granted', () async {
    final sh = TakeoutShield.i;
    sh.take({'ok': false});
    expect(sh.canAsk, isFalse);
    expect(await sh.grant(10), isFalse);
    expect(passes, isEmpty);
  });

  test('the global build carries no Screen Time: the extension is embedded and entitled only by apply_brand for 轻伴', () {
    final pbx = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    expect(pbx, contains('/* TakeoutShield */ = {\n\t\t\tisa = PBXNativeTarget;'), reason: 'the target is in the project');
    final embed = RegExp(r'/\* Embed Foundation Extensions \*/ = \{[^}]*\};').firstMatch(pbx)![0]!;
    expect(embed, isNot(contains('TakeoutShield.appex')), reason: 'Bluemoon does not embed it');
    final runner = RegExp(r'97C146ED1CF9000F007C117D /\* Runner \*/ = \{.*?productType', dotAll: true).firstMatch(pbx)![0]!;
    expect(runner, isNot(contains('A1B2C3D4E5F6000000000081')), reason: 'Bluemoon does not build it');
    expect(File('ios/Runner/Runner.entitlements').readAsStringSync(), isNot(contains('family-controls')));
    expect(File('design/brand.json').readAsStringSync(), contains('"shield": true'));
    final brand = File('tool/apply_brand.dart').readAsStringSync();
    expect(brand, contains('A1B2C3D4E5F6000000000077 /* TakeoutShield.appex in Embed Foundation Extensions */'));
    expect(brand, contains('A1B2C3D4E5F6000000000081 /* PBXTargetDependency */'));
    expect(brand, contains('RunnerTests|LightlyLive|TakeoutShield'));
    // the page reads the fast's goal from an App Group only 轻伴 has (its first try on a phone showed no time)
    expect(brand, contains('<string>group.\$iosId</string>'));
    expect(File('ios/TakeoutShield/TakeoutShield.entitlements').readAsStringSync(), contains('group.app.bluemoon.fasting.cn'));
    expect(File('ios/Runner/Runner.entitlements').readAsStringSync(), isNot(contains('application-groups')));
    // the page's buttons (前往轻伴, 我再等等) live in a second extension, built into 轻伴 alone like the page
    expect(pbx, contains('/* TakeoutShieldAction */ = {\n\t\t\tisa = PBXNativeTarget;'));
    expect(embed, isNot(contains('TakeoutShieldAction.appex')));
    expect(runner, isNot(contains('A1B2C3D4E5F600000000009F')));
    expect(brand, contains('A1B2C3D4E5F6000000000095 /* TakeoutShieldAction.appex in Embed Foundation Extensions */'));
    expect(brand, contains('A1B2C3D4E5F600000000009F /* PBXTargetDependency */'));
    expect(brand, contains('TakeoutShieldAction|TakeoutShield'));
    expect(File('ios/TakeoutShieldAction/TakeoutShieldAction.entitlements').readAsStringSync(), contains('family-controls'));
    // the pass's timer (0.280.0) is a third extension, in 轻伴 alone like the other two
    expect(pbx, contains('/* TakeoutMonitor */ = {\n\t\t\tisa = PBXNativeTarget;'));
    expect(embed, isNot(contains('TakeoutMonitor.appex')));
    expect(runner, isNot(contains('A1B2C3D4E5F60000000000BF')));
    expect(brand, contains('A1B2C3D4E5F60000000000B5 /* TakeoutMonitor.appex in Embed Foundation Extensions */'));
    expect(brand, contains('A1B2C3D4E5F60000000000BF /* PBXTargetDependency */'));
    expect(brand, contains('TakeoutShield|TakeoutMonitor'));
    expect(pbx, contains('PRODUCT_BUNDLE_IDENTIFIER = app.bluemoon.fasting.TakeoutMonitor;'));
    final ent = File('ios/TakeoutMonitor/TakeoutMonitor.entitlements').readAsStringSync();
    expect(ent, contains('family-controls'));
    expect(ent, contains('group.app.bluemoon.fasting.cn'));
    expect(File('ios/TakeoutMonitor/Info.plist').readAsStringSync(), contains('com.apple.deviceactivity.monitor-extension'));
  });

  test('the pass on the phone: 轻伴 lifts the shield, Apple\'s timer only ever puts it back, and the page says what is left', () {
    final app = File('ios/Runner/TakeoutShield.swift').readAsStringSync();
    expect(app, contains('DeviceActivityName("qingban.takeout.pass")'));
    expect(app, contains('case "pass":'));
    expect(app, contains('"want": TakeoutShield.takeWant()'));
    final mon = File('ios/TakeoutMonitor/TakeoutMonitorExtension.swift').readAsStringSync();
    expect(mon, contains('DeviceActivityMonitor'));
    expect(mon, contains('store.shield.applications ='));
    expect(mon, isNot(contains('eventDidReachThreshold')), reason: 'by the clock, not by Apple\'s usage meter');
    final page = File('ios/TakeoutShield/ShieldConfigurationExtension.swift').readAsStringSync();
    expect(page, contains('真有需要，这周还能放开 \\(pass) 分钟'));
    expect(page, contains('这周的 \\(passWeekMin) 分钟用完了，周一再有\\n到了目标，就会放开'));
    expect(page, contains('static let passWeekMin = $passWeekMin'), reason: 'the page and the rules count the same week');
    // the page's own buttons still open nothing: the minutes are asked for in 轻伴
    final act = File('ios/TakeoutShieldAction/ShieldActionExtension.swift').readAsStringSync();
    expect(act, contains('"qingban.takeout.back"'));
    expect(act, isNot(contains('clearAllSettings')));
  });

  test('the shield page: 轻伴 logo, 前往轻伴 and 我再等等, and nothing that lets the app open', () {
    final page = File('ios/TakeoutShield/ShieldConfigurationExtension.swift').readAsStringSync();
    expect(page, contains('"ShieldLogo"'));
    expect(page, contains('text: "前往轻伴"'));
    expect(page, contains('text: "我再等等"'));
    expect(page, contains('backgroundBlurStyle: nil'));
    final act = File('ios/TakeoutShieldAction/ShieldActionExtension.swift').readAsStringSync();
    expect(act, isNot(contains('.defer')), reason: 'no button lifts or waits out the shield');
    expect(act, contains('done(.close)'));
    expect(File('ios/TakeoutShieldAction/Info.plist').readAsStringSync(), contains('com.apple.ManagedSettings.shield-action-service'));
  });
}
