// 轻伴's setup asks once whether to block takeout apps while fasting (0.281.0; Tengbo, 2026-12-21: "我在想要不要设置 让他们
// 选择要不要打开就是外卖锁这个东西 在onboarding里", picked "甲 单独问一页", then "可以直接在这个页面 弹窗一个几乎全屏的页面来
// 进行后续的操作？"): its own page after the health answers, 先不用 where it starts, Apple's permission and list over the
// page only after 好 and 继续, and the next page whatever she did there. Never in Care mode, never where the phone cannot
// shield, never in Bluemoon.
import 'dart:async';

import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/native/takeout_shield.dart';
import 'package:fasting_app/ui/ph.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'qingban_setup_test.dart' show k, r, at, toBefore, on, health, openApp;
import 'season_setup_test.dart' show open;
import 'setup_test.dart' show step, setup, tapCta, fresh;

void main() {
  const ch = MethodChannel('app.fasting/shield');
  final calls = <String>[];
  var phone = <String, Object>{};
  // what she does on Apple's two steps
  var allow = true, picks = 2;
  Completer<void>? apple;

  setUp(() {
    calls.clear();
    allow = true;
    picks = 2;
    apple = null;
    phone = {'ok': true, 'auth': 'notDetermined', 'on': false, 'count': 0};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
      calls.add(c.method);
      if (c.method == 'auth') {
        if (apple != null) await apple!.future;
        phone['auth'] = allow ? 'approved' : 'denied';
      }
      if (c.method == 'pick') phone['count'] = picks;
      if (c.method == 'setOn') phone['on'] = c.arguments == true;
      return phone;
    });
    TakeoutShield.i.take(Map.of(phone));
  });
  tearDown(() {
    editionOverride = null;
    TakeoutShield.i.take(null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, null);
  });

  /// 开始 to the takeout question, with the health answers that mean no Care mode.
  Future<void> toQuestion(WidgetTester t, {List<String> why = const ['snack']}) async {
    await toBefore(t, why: why);
    await on(t, 'safety');
    await health(t);
    await tapCta(t, '继续');
    expect(at(t), 'takeout');
  }

  testWidgets('it comes after the health answers, before the starting point, on an iPhone that can shield', (t) async {
    await open(t, festive: false);
    expect(setup(t).flow, ['welcome', 'why', 'sky', 'before', 'hours', 'start', 'safety', 'takeout', 'summary']);
    await toBefore(t, why: ['lose']);
    expect(setup(t).flow, ['welcome', 'why', 'sky', 'before', 'hours', 'start', 'safety', 'takeout', 'bday', 'weight', 'goal', 'summary']);
    await step(t, 1000);
  });

  testWidgets('not on a phone that cannot shield, and never in Bluemoon', (t) async {
    TakeoutShield.i.take({'ok': false});
    await open(t, festive: false);
    expect(setup(t).flow, isNot(contains('takeout')), reason: 'Android, the web and iOS 15 answer ok: false');
    await step(t, 1000);
    await t.pumpWidget(const SizedBox());
    editionOverride = null;
    TakeoutShield.i.take({'ok': true, 'auth': 'approved', 'on': false, 'count': 0});
    await fresh(t, lang: 'en');
    expect(setup(t).flow, ['welcome', 'why', 'sky', 'before', 'hours', 'start', 'safety', 'summary'], reason: 'the same pages as 轻伴 since 0.312.0, without this one');
    expect(setup(t).flow, isNot(contains('takeout')));
    await step(t, 1000);
  });

  testWidgets('never in Care mode: a health answer takes the page out, and nothing is asked', (t) async {
    await open(t, festive: false);
    await toBefore(t);
    await on(t, 'safety');
    await health(t, safe: 'diab');
    expect(setup(t).flow, isNot(contains('takeout')));
    await tapCta(t, '继续');
    expect(at(t), 'summary');
    expect(calls, isEmpty);
    await step(t, 1000);
  });

  testWidgets('the page: her words, two choices with their own pictures, 先不用 where it starts, and 继续 asks the phone nothing', (t) async {
    await open(t, festive: false);
    await toQuestion(t);
    expect(find.text('要我帮你挡住外卖吗？'), findsOneWidget);
    expect(find.text('断食一开始就挡住，到目标就放开。'), findsOneWidget);
    expect(find.text('真有需要，每周我给你放开 15 分钟。'), findsOneWidget);
    expect(find.descendant(of: k('takeout-yes'), matching: find.text('好，帮我挡住')), findsOneWidget);
    expect(find.descendant(of: k('takeout-yes'), matching: find.text('下一步选要挡的 App')), findsOneWidget);
    expect(find.descendant(of: k('takeout-no'), matching: find.text('先不用')), findsOneWidget);
    expect(find.descendant(of: k('takeout-no'), matching: find.text('以后可以在「我的」里打开')), findsOneWidget);
    expect(find.text('我看不到你选了哪些 App，也看不到你在里面做什么。'), findsOneWidget);
    expect(Ph.handWaving, isNot(Ph.moped), reason: 'one icon for one meaning');
    final sem = t.ensureSemantics();
    expect(t.getSemantics(k('takeout-no')), matchesSemantics(isButton: true, hasCheckedState: true, isChecked: true, isInMutuallyExclusiveGroup: true, hasTapAction: true, label: '先不用\n以后可以在「我的」里打开'));
    expect(t.getSemantics(k('takeout-yes')), matchesSemantics(isButton: true, hasCheckedState: true, isChecked: false, isInMutuallyExclusiveGroup: true, hasTapAction: true, label: '好，帮我挡住\n下一步选要挡的 App'));
    sem.dispose();
    await tapCta(t, '继续');
    expect(at(t), 'summary');
    expect(calls, isEmpty, reason: 'off by default: no permission, no list, no switch');
    expect(TakeoutShield.i.on, isFalse);
    await step(t, 1000);
  });

  testWidgets('好 then 继续: Apple\'s permission and its list come over this page, the line says it is asking, then the next page', (t) async {
    await open(t, festive: false);
    await toQuestion(t, why: ['lose']);
    await t.tap(k('takeout-yes'));
    await step(t, 300);
    expect(calls, isEmpty, reason: 'choosing asks nothing yet');
    apple = Completer<void>();
    await t.tap(find.descendant(of: k('obCta'), matching: find.text('继续')));
    await t.pump(const Duration(milliseconds: 100));
    expect(at(t), 'takeout', reason: 'she stays on the page while Apple asks');
    expect(find.text('正在请求屏幕使用时间权限…'), findsOneWidget);
    await t.tap(find.descendant(of: k('obCta'), matching: find.text('继续')), warnIfMissed: false);
    await t.tap(k('takeout-no'), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 100));
    expect(calls, ['auth'], reason: 'a second tap while waiting asks nothing again and changes nothing');
    apple!.complete();
    await step(t, 900);
    expect(calls, ['auth', 'pick', 'setOn']);
    expect(TakeoutShield.i.on, isTrue);
    expect(TakeoutShield.i.count, 2);
    expect(at(t), 'bday', reason: 'on to the next page by itself');
    // back on the page it shows what is true now, and 继续 asks nothing more
    await t.tap(k('obBack'));
    await step(t);
    expect(at(t), 'takeout');
    expect(find.text('正在请求屏幕使用时间权限…'), findsNothing);
    calls.clear();
    await tapCta(t, '继续');
    expect(at(t), 'bday');
    expect(calls, isEmpty);
    // and 先不用 after all turns it off again
    await t.tap(k('obBack'));
    await step(t);
    await t.tap(k('takeout-no'));
    await step(t, 300);
    await tapCta(t, '继续');
    expect(calls, ['setOn']);
    expect(TakeoutShield.i.on, isFalse);
    await step(t, 1000);
  });

  testWidgets('a no at Apple\'s permission, or an empty list, goes on all the same: the shield stays off and nothing asks again', (t) async {
    await open(t, festive: false);
    await toQuestion(t);
    allow = false;
    await t.tap(k('takeout-yes'));
    await step(t, 300);
    await tapCta(t, '继续');
    expect(calls, ['auth'], reason: 'no list after a no');
    expect(at(t), 'summary');
    expect(TakeoutShield.i.on, isFalse);
    await t.tap(k('obBack'));
    await step(t);
    expect(at(t), 'takeout');
    final sem = t.ensureSemantics();
    expect(t.getSemantics(k('takeout-no')), matchesSemantics(isButton: true, hasCheckedState: true, isChecked: true, isInMutuallyExclusiveGroup: true, hasTapAction: true, label: '先不用\n以后可以在「我的」里打开'));
    sem.dispose();
    // allowed, but she picked nothing in the list
    allow = true;
    picks = 0;
    calls.clear();
    await t.tap(k('takeout-yes'));
    await step(t, 300);
    await tapCta(t, '继续');
    expect(calls, ['auth', 'pick'], reason: 'nothing picked: the switch stays off');
    expect(at(t), 'summary');
    expect(TakeoutShield.i.on, isFalse);
    await step(t, 1000);
  });

  testWidgets('she said 好, then went back and gave a health answer: 打开轻伴 turns the shield off, because Care mode has none', (t) async {
    final s = await open(t, festive: false);
    await toQuestion(t);
    await t.tap(k('takeout-yes'));
    await step(t, 300);
    await tapCta(t, '继续');
    expect(TakeoutShield.i.on, isTrue);
    expect(at(t), 'summary');
    await t.tap(k('obBack'));
    await step(t);
    await t.tap(k('obBack'));
    await step(t);
    expect(at(t), 'safety');
    await t.tap(k('safe-ed'));
    await step(t, 600);
    expect(setup(t).flow, isNot(contains('takeout')));
    await tapCta(t, '继续');
    calls.clear();
    await openApp(t);
    expect(s.care, isTrue);
    expect(calls, contains('setOn'));
    expect(TakeoutShield.i.on, isFalse);
  });

  group('his layout on the takeout page', () {
    for (final size in const [Size(360, 780), Size(393, 852), Size(412, 915), Size(430, 932), Size(375, 667)]) {
      for (final look in const [(true, false), (true, true), (false, false), (false, true)]) {
        final (festive, dark) = look;
        testWidgets('${size.width.toInt()}x${size.height.toInt()}, ${festive ? '节后轻断季' : 'every day'}${dark ? ', dark' : ''}', (t) async {
          await open(t, size: size, festive: festive, dark: dark);
          final w = size.width;
          await toBefore(t);
          // the space under the title's words on a page with one line there
          final gap1 = r(t, 'fasted-first').top - t.getRect(find.text('没断过也没关系，我陪你慢慢来。')).bottom;
          await on(t, 'safety');
          await health(t);
          final before = t.getRect(find.descendant(of: k('obCta'), matching: find.byType(DecoratedBox)).first);
          await tapCta(t, '继续');
          expect(at(t), 'takeout');
          expect(t.takeException(), isNull, reason: 'nothing overflows');
          final pill = t.getRect(find.descendant(of: k('obCta'), matching: find.byType(DecoratedBox)).first);
          expect(pill.width, closeTo(240, .5));
          expect(pill.center.dx, closeTo(w / 2, .5));
          expect(pill.top, closeTo(before.top, .5), reason: 'the button is at the same height as on the page before');
          for (final key in ['takeout-yes', 'takeout-no']) {
            expect(r(t, key).left, closeTo(24, .5), reason: key);
            expect(r(t, key).right, closeTo(w - 24, .5), reason: key);
            expect(r(t, key).height, greaterThanOrEqualTo(48), reason: '$key: a tap target');
            expect(r(t, key).bottom, lessThanOrEqualTo(pill.top), reason: '$key: above the button');
          }
          final h1 = t.getRect(find.descendant(of: k('scroll-takeout'), matching: find.byWidgetPredicate((x) => x is Semantics && x.properties.header == true)).first);
          expect(h1.center.dx, closeTo(w / 2, .5), reason: 'the title is centred');
          expect(t.getSize(find.text('要我帮你挡住外卖吗？')).height, lessThan(50), reason: 'the title is on one line');
          // "它的布局及其的紧凑 每段之间的间隙和其他的布局都不一样" (Tengbo, 2026-12-21): two lines under the title here,
          // and the same space between them and the choices as on the other pages
          expect(r(t, 'takeout-yes').top - t.getRect(find.text('真有需要，每周我给你放开 15 分钟。')).bottom, closeTo(gap1, .5), reason: 'the space under the words is the same as on the page 以前断过食吗');
          expect(r(t, 'takeout-no').top - r(t, 'takeout-yes').bottom, closeTo(10, .5), reason: 'the choices are 10 apart, as everywhere');
          final note = r(t, 'obToNote');
          expect(note.center.dx, closeTo(w / 2, .5), reason: 'the privacy line is centred');
          expect(note.left, greaterThanOrEqualTo(24 - .5));
          expect(note.right, lessThanOrEqualTo(w - 24 + .5));
          expect(note.bottom, lessThanOrEqualTo(pill.top), reason: 'the privacy line is above the button');
          expect(note.top, greaterThanOrEqualTo(r(t, 'takeout-no').bottom), reason: 'and under the choices');
          await step(t, 600);
        });
      }
    }
  });
}
