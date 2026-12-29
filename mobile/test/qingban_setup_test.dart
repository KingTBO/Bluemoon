// 轻伴's own setup (0.278.0; Tengbo, 2026-12-20, plan B for the China launch: "onboarding现在最大最大最大的问题 就是他的
// 布局和颜色 … 整体不居中 很奇怪", the plan page "极度地拥挤", "可以像一个scaler一样 滑动来调整时间"): one question a page,
// everything centred on his layout, the plan as three pages (断过食吗, 多久, 几点) and the starting point as three
// (生日, 体重, 目标), with a ruler to slide. What the answers mean did not change: 13+11 for someone new, 18+6 and
// 20+4 open as 进阶 with their line, Care mode's cap, the calm line under 12 hours, weight only for 减重 and a
// skipped starting point keeps nothing. Bluemoon has the same pages since 0.312.0, in English, with its import and
// without 性别 and the takeout page (setup_test.dart).
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/screens/setup.dart' show cnHang;
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/ruler.dart';
import 'package:fasting_app/ui/wheel.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'season_setup_test.dart' show open;
import 'setup_test.dart' show step, setup, tapCta, fresh, expectNoRing;

Finder k(String s) => find.byKey(ValueKey(s));
Rect r(WidgetTester t, String s) => t.getRect(k(s));
String at(WidgetTester t) => setup(t).flow[setup(t).step];
String words(WidgetTester t, String key) => t.widget<Text>(k(key)).data!;
Ruler ruler(WidgetTester t, String key) => t.widget<Ruler>(k(key));

/// Sets a ruler the way a finger would: through its own report.
Future<void> set(WidgetTester t, String key, int v) async {
  ruler(t, key).onChanged(v);
  await step(t, 400);
}

/// 开始, the reasons [why], no place: lands on 断过食吗.
Future<void> toBefore(WidgetTester t, {List<String> why = const ['snack']}) async {
  await tapCta(t, '开始');
  for (final w in why) {
    await t.tap(k('why-$w'));
    await step(t, 300);
  }
  await tapCta(t, '继续');
  await step(t, 3500);
  await tapCta(t, '暂时不用');
  expect(at(t), 'before');
}

/// 继续 until the page [to].
Future<void> on(WidgetTester t, String to) async {
  for (var i = 0; i < 12 && at(t) != to; i++) {
    await tapCta(t, '继续');
  }
  expect(at(t), to);
}

/// The last page: 打开轻伴, and the moon's flight to Today.
Future<void> openApp(WidgetTester t) async {
  expect(at(t), 'summary');
  await step(t, 4000);
  await t.tap(k('obDone'));
  await step(t, 4500);
}

Future<void> health(WidgetTester t, {String sex = 'f', String safe = 'none'}) async {
  await t.tap(k('sex-$sex'));
  await step(t, 300);
  await t.tap(k('safe-$safe'));
  await step(t, 600);
}

void main() {
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
  });

  group('the pages', () {
    testWidgets('轻伴 asks the plan on three pages; 减重 adds 生日, 体重 and 目标', (t) async {
      await open(t, festive: false);
      expect(setup(t).flow, ['welcome', 'why', 'sky', 'before', 'hours', 'start', 'safety', 'summary']);
      await toBefore(t, why: ['lose']);
      expect(setup(t).flow, ['welcome', 'why', 'sky', 'before', 'hours', 'start', 'safety', 'bday', 'weight', 'goal', 'summary']);
      expect(setup(t).flow, isNot(contains('import')), reason: '轻伴 has no Import');
      await step(t, 1000);
    });

    testWidgets('Bluemoon asks on the same pages since 0.312.0, and brings its import for someone who has fasted before', (t) async {
      await fresh(t, lang: 'en');
      expect(setup(t).flow, ['welcome', 'why', 'sky', 'before', 'hours', 'start', 'safety', 'summary']);
      await tapCta(t, 'Get started');
      await t.tap(k('why-lose'));
      await step(t, 300);
      await tapCta(t, 'Continue');
      await step(t, 3500);
      await tapCta(t, 'Not now');
      await t.tap(k('fasted-before'));
      await step(t, 300);
      expect(setup(t).flow, ['welcome', 'why', 'sky', 'before', 'hours', 'start', 'safety', 'bday', 'weight', 'goal', 'import', 'summary']);
      await tapCta(t, 'Continue');
      expect(find.byType(Ruler), findsOneWidget);
      await step(t, 1000);
    });
  });

  group('断过食吗 and 多久', () {
    testWidgets('someone new starts at 13+11, marked 推荐; someone who has fasted at 16+8', (t) async {
      await open(t, festive: false);
      await toBefore(t);
      expect(setup(t).ob.fasted, 'first');
      expect(find.descendant(of: k('fasted-first'), matching: find.text('那就从温和的 13+11 开始')), findsOneWidget);
      expect(find.descendant(of: k('fasted-before'), matching: find.text('那就从经典的 16+8 开始')), findsOneWidget);
      await on(t, 'hours');
      expect(setup(t).ob.plan, '13');
      expect(find.descendant(of: k('obRatio'), matching: find.text('13+11')), findsOneWidget);
      expect(find.descendant(of: k('obTag'), matching: find.text('推荐')), findsOneWidget);
      expect(ruler(t, 'obHours').value, 13);

      await t.tap(k('obBack'));
      await step(t);
      await t.tap(k('fasted-before'));
      await step(t, 300);
      await on(t, 'hours');
      expect(setup(t).ob.plan, '16', reason: 'the suggestion follows the answer until a plan is picked by hand');
      expect(find.descendant(of: k('obRatio'), matching: find.text('16+8')), findsOneWidget);
      expect(find.descendant(of: k('obTag'), matching: find.text('推荐')), findsOneWidget);
      expect(ruler(t, 'obHours').allowed, [for (var h = 10; h <= 23; h++) h], reason: 'Custom reaches 23 for someone who has fasted before');
      await step(t, 1000);
    });

    testWidgets('someone new may slide to 18 or 20: 进阶 with the line, never locked; 17 and 19 are not on the ruler', (t) async {
      final s = await open(t, festive: false);
      await toBefore(t);
      await on(t, 'hours');
      expect(ruler(t, 'obHours').allowed, [10, 11, 12, 13, 14, 15, 16, 18, 20]);
      await set(t, 'obHours', 18);
      expect(setup(t).ob.plan, '18');
      expect(find.descendant(of: k('obTag'), matching: find.text('进阶')), findsOneWidget);
      expect(words(t, 'obStepNote'), planStepNote(true), reason: 'the line stays (Tengbo, 2026-12-10)');
      await set(t, 'obHours', 20);
      expect(setup(t).ob.plan, '20');
      expect(k('obStepNote'), findsOneWidget);
      await set(t, 'obHours', 16);
      expect(setup(t).ob.plan, '16');
      expect(k('obStepNote'), findsNothing);
      expect(k('obTag'), findsNothing, reason: 'neither the suggestion nor a step up');

      await set(t, 'obHours', 18);
      await on(t, 'safety');
      await health(t);
      await on(t, 'summary');
      await openApp(t);
      expect(s.planId, '18', reason: 'her own choice is kept');
    });

    testWidgets('an hour without a plan is Custom; under 12 hours the calm line', (t) async {
      final s = await open(t, festive: false);
      await toBefore(t);
      await on(t, 'hours');
      await set(t, 'obHours', 11);
      expect(setup(t).ob.plan, 'custom');
      expect(setup(t).ob.customH, 11);
      expect(find.descendant(of: k('obRatio'), matching: find.text('11+13')), findsOneWidget);
      expect(words(t, 'obShort'), shortLine[1]);
      await set(t, 'obHours', 14);
      expect(k('obShort'), findsNothing);
      expect(setup(t).ob.customH, 14);
      await on(t, 'safety');
      await health(t);
      await on(t, 'summary');
      await openApp(t);
      expect(s.planId, 'custom');
      expect(s.customH, 14);
    });

    testWidgets('Care mode: back on 多久 the ruler ends at 13 and says long fasts stay closed', (t) async {
      final s = await open(t, festive: false);
      await toBefore(t);
      await on(t, 'hours');
      await set(t, 'obHours', 18);
      await on(t, 'safety');
      await health(t, safe: 'diab');
      expect(find.textContaining('关怀模式'), findsOneWidget);
      await t.tap(k('obBack'));
      await step(t);
      await t.tap(k('obBack'));
      await step(t);
      expect(at(t), 'hours');
      expect(ruler(t, 'obHours').allowed, [10, 11, 12, 13]);
      expect(ruler(t, 'obHours').value, 13);
      expect(words(t, 'obCareLine'), '长时间断食会一直对你关闭。');
      expect(k('obShort'), findsNothing, reason: 'never in Care mode');
      await on(t, 'summary');
      expect(setup(t).flow, isNot(contains('weight')));
      await openApp(t);
      expect(s.planId, '13');
      expect(s.profile.safety, isTrue);
    });
  });

  group('几点', () {
    testWidgets('a quarter of an hour a step; the page says when the fast ends and when she eats', (t) async {
      final s = await open(t, festive: false);
      await toBefore(t);
      await on(t, 'start');
      expect(find.text('晚上几点就不吃了？'), findsOneWidget, reason: 'she picked 戒掉夜宵');
      expect(words(t, 'obStart'), '20:00');
      expect(find.descendant(of: k('obUntil'), matching: find.text('断食到次日 09:00')), findsOneWidget);
      expect(words(t, 'obWin'), '进食 09:00 至 20:00。');
      final ru = ruler(t, 'obStartRuler');
      expect((ru.min, ru.max, ru.loop, ru.value), (0, 95, true, 80));
      await set(t, 'obStartRuler', 87);
      expect(words(t, 'obStart'), '21:45');
      expect(find.descendant(of: k('obUntil'), matching: find.text('断食到次日 10:45')), findsOneWidget);
      await set(t, 'obStartRuler', 2);
      expect(words(t, 'obStart'), '00:30');
      expect(find.descendant(of: k('obUntil'), matching: find.text('断食到 13:30')), findsOneWidget, reason: 'the same day');
      await set(t, 'obStartRuler', 78);
      await on(t, 'safety');
      await health(t);
      await on(t, 'summary');
      await openApp(t);
      expect(s.usualStart, '19:30');
    });
  });

  group('你的起点', () {
    Future<Store> toBday(WidgetTester t) async {
      final s = await open(t, festive: false);
      await toBefore(t, why: ['lose']);
      await on(t, 'safety');
      await health(t);
      await tapCta(t, '继续');
      expect(at(t), 'bday');
      return s;
    }

    testWidgets('生日: 继续 waits until the wheel has been turned', (t) async {
      await toBday(t);
      expect(words(t, 'obBdHint'), '转一转滚轮');
      expect(k('obAge'), findsNothing);
      final pale = t.widget<Text>(k('obBdY')).style!.color;
      await tapCta(t, '继续');
      expect(at(t), 'bday', reason: 'the wheel stands on a made-up date: nothing is set yet');
      t.widget<DateWheel>(k('obBdW')).onChanged(DateTime(1996, 5, 18));
      await step(t, 300);
      expect([words(t, 'obBdY'), words(t, 'obBdM'), words(t, 'obBdD')], ['1996', '5', '18']);
      expect(t.widget<Text>(k('obBdY')).style!.color, isNot(pale), reason: 'in full ink once it is hers');
      expect(k('obBdHint'), findsNothing);
      expect(find.descendant(of: k('obAge'), matching: find.textContaining('岁')), findsOneWidget);
      await tapCta(t, '继续');
      expect(at(t), 'weight');
      // the wheel is its own 180 pt high, so its band is under the middle row
      await t.tap(k('obBack'));
      await step(t);
      final box = r(t, 'obBdW'), band = t.getRect(find.descendant(of: k('obBdW'), matching: k('wheelBand')));
      expect(box.height, 180);
      expect(band.center.dy, closeTo(box.center.dy, .5));
      await step(t, 1000);
    });

    // Tengbo, 2026-12-21: "你看那个生日 那个 和其他的不是很aligned 因为其他的数据 居中放大 保持一致性"
    for (final size in const [Size(393, 852), Size(360, 780), Size(430, 932), Size(375, 667)]) {
      testWidgets('生日 is read like the hours and the weight: large, in the middle, at the same height (${size.width.toInt()}x${size.height.toInt()})', (t) async {
        await open(t, festive: false, size: size);
        await toBefore(t, why: ['lose']);
        await on(t, 'hours');
        final hour = r(t, 'obBigN').center.dy;
        await on(t, 'safety');
        await health(t);
        await tapCta(t, '继续');
        t.widget<DateWheel>(k('obBdW')).onChanged(DateTime(1988, 12, 28)); // the widest date
        await step(t, 300);
        final d = r(t, 'obBd'), y = t.getRect(k('obBdY'));
        expect((d.center.dx - size.width / 2).abs(), lessThanOrEqualTo(.5), reason: '$size: in the middle');
        expect(d.left, greaterThanOrEqualTo(16), reason: '$size: inside the margins');
        expect(d.right, lessThanOrEqualTo(size.width - 16), reason: '$size');
        expect(t.widget<Text>(k('obBdY')).style!.fontSize, 56);
        expect((y.center.dy - hour).abs(), lessThanOrEqualTo(1), reason: '$size: at the height of the hours on 多久');
        expect(d.bottom, lessThanOrEqualTo(r(t, 'obBdW').top), reason: '$size: above the wheel');
        expect(r(t, 'obBdW').bottom, lessThanOrEqualTo(r(t, 'obCta').top + .5), reason: '$size: the wheel above the button');
        await tapCta(t, '继续');
        expect(at(t), 'weight');
        expect(t.takeException(), isNull, reason: '$size');
      });
    }

    testWidgets('体重 in 斤 or 公斤 on the arc of the hours and the time; 目标 ends at today\'s weight, which means none', (t) async {
      final s = await toBday(t);
      t.widget<DateWheel>(k('obBdW')).onChanged(DateTime(1996, 5, 18));
      await step(t, 300);
      await tapCta(t, '继续');
      expect(at(t), 'weight');
      expect(words(t, 'obWt'), '140', reason: '70 kg in 斤');
      expect(find.descendant(of: k('obUnit'), matching: find.text('斤')), findsOneWidget);
      expect(find.descendant(of: k('obUnit'), matching: find.text('公斤')), findsOneWidget);
      expect(k('unit-lb'), findsNothing, reason: '轻伴 has 斤 and 公斤 only');
      // Tengbo, 2026-12-27: "所有需要用到尺子的都改成弧尺吧 就是体重那两个 都改掉"
      expect(ruler(t, 'obWtRuler-jin').shape, RulerShape.arcSlide);
      await set(t, 'obWtRuler-jin', 130);
      expect(words(t, 'obWt'), '130');
      expect(setup(t).ob.kg, 65);
      await t.tap(k('unit-kg'));
      await step(t, 400);
      expect(words(t, 'obWt'), '65');
      expect(ruler(t, 'obWtRuler-kg').value, 65);
      await t.tap(k('unit-jin'));
      await step(t, 400);

      await tapCta(t, '继续');
      expect(at(t), 'goal');
      expect(words(t, 'obGoal'), '不设');
      expect(find.descendant(of: k('obNow'), matching: find.text('现在 130 斤')), findsOneWidget);
      final g = ruler(t, 'obGoalRuler-130-jin');
      expect((g.min, g.max, g.value), (104, 130, 130), reason: 'at most about a fifth below today, never above it');
      expect(g.shape, RulerShape.arcSlide, reason: 'one kind of ruler in the whole setup');
      expect([for (final v in [130, 129, 126, 125, 120]) g.label(v)], ['不设', null, null, '125', '120'], reason: 'a number never stands under 不设');
      final top = r(t, 'obGoalRuler-130-jin').top;
      await set(t, 'obGoalRuler-130-jin', 120);
      expect(words(t, 'obGoal'), '120');
      expect(r(t, 'obGoalRuler-130-jin').top, top, reason: 'the ruler stays where it is when the words become a number');
      await tapCta(t, '继续');
      expect(at(t), 'summary');
      await openApp(t);
      expect(s.body!['kg'], 65);
      expect(s.body!['unit'], 'jin');
      expect(s.body!['goal'], 60);
      expect(s.bday, '1996-05-18');
    });

    testWidgets('跳过 on 生日 or 体重 leaves the whole starting point out and keeps nothing', (t) async {
      final s = await toBday(t);
      t.widget<DateWheel>(k('obBdW')).onChanged(DateTime(1996, 5, 18));
      await step(t, 300);
      await tapCta(t, '继续');
      expect(at(t), 'weight');
      await tapCta(t, '跳过');
      expect(at(t), 'summary');
      expect(setup(t).flow, isNot(contains('weight')));
      await openApp(t);
      expect(s.body, isNull);
      expect(s.bday, isNull, reason: 'a skipped starting point keeps nothing');
      expect(s.onboarded, isTrue);
    });
  });

  group('his layout on every page', () {
    for (final size in const [Size(360, 780), Size(393, 852), Size(412, 915), Size(430, 932), Size(375, 667)]) {
      for (final look in const [(true, false), (true, true), (false, false), (false, true)]) {
        final (festive, dark) = look;
        testWidgets('${size.width.toInt()}x${size.height.toInt()}, ${festive ? '节后轻断季' : 'every day'}${dark ? ', dark' : ''}', (t) async {
          await open(t, size: size, festive: festive, dark: dark);
          final w = size.width;
          double? btnTop;
          void page(String name, {List<String> rows = const [], String? full, String? number}) {
            expect(at(t), name);
            expect(t.takeException(), isNull, reason: '$name: nothing overflows');
            final foot = r(t, 'obCta');
            expect(foot.left, closeTo(24, .5), reason: name);
            expect(foot.right, closeTo(w - 24, .5), reason: name);
            final pill = t.getRect(find.descendant(of: k('obCta'), matching: find.byType(DecoratedBox)).first);
            expect(pill.width, closeTo(240, .5), reason: '$name: the button is 240 wide');
            expect(pill.center.dx, closeTo(w / 2, .5), reason: '$name: in the middle');
            expect(pill.height, greaterThanOrEqualTo(54), reason: name);
            btnTop ??= pill.top;
            expect(pill.top, closeTo(btnTop!, .5), reason: '$name: the button is at the same height on every page');
            expect(foot.bottom, lessThanOrEqualTo(size.height - 12 + .5), reason: name);
            final back = r(t, 'obBack');
            expect(back.height, greaterThanOrEqualTo(44), reason: '$name: Back is a tap target');
            expect(back.left, greaterThanOrEqualTo(16 - .5), reason: name);
            expect(setup(t).moonRect.center.dx, closeTo(w / 2, .5), reason: '$name: the moon is in the middle of the header');
            expect(setup(t).moonRect.width, closeTo(56, .5), reason: name);
            final h1 = t.getRect(find.descendant(of: k('scroll-$name'), matching: find.byWidgetPredicate((x) => x is Semantics && x.properties.header == true)).first);
            expect(h1.top, greaterThanOrEqualTo(back.bottom - 8), reason: '$name: the title is under the header');
            expect(h1.center.dx, closeTo(w / 2, .5), reason: '$name: the title is centred');
            for (final key in rows) {
              expect(r(t, key).left, closeTo(24, .5), reason: '$name $key');
              expect(r(t, key).right, closeTo(w - 24, .5), reason: '$name $key');
              expect(r(t, key).height, greaterThanOrEqualTo(48), reason: '$name $key: a tap target');
              expect(r(t, key).bottom, lessThanOrEqualTo(pill.top), reason: '$name $key: above the button');
            }
            if (full != null) {
              expect(r(t, full).left, 0, reason: '$name: the ruler runs from edge to edge');
              expect(r(t, full).right, w, reason: name);
              expect(r(t, full).bottom, lessThanOrEqualTo(pill.top + .5), reason: '$name: the ruler is above the button');
            }
            if (number != null) expect(r(t, number).center.dx, closeTo(w / 2, w * .12), reason: '$name: the number sits in the middle');
          }

          await tapCta(t, '开始');
          await t.tap(k('why-lose'));
          await step(t, 600);
          page('why', rows: festive ? ['why-lose', 'why-rhythm', 'why-snack', 'why-habit'] : ['why-lose', 'why-snack', 'why-balance']);
          await tapCta(t, '继续');
          await step(t, 3500);
          await tapCta(t, '暂时不用');
          page('before', rows: ['fasted-first', 'fasted-before']);
          await tapCta(t, '继续');
          page('hours', full: 'obHours', number: 'obBigN');
          // "这个应该写在一行里 这看起来很奇怪" (Tengbo, 2026-12-20): the title is one line on every phone
          expect(t.getSize(find.text('每天想断多久？')).height, lessThan(50), reason: 'hours: the title is on one line');
          await tapCta(t, '继续');
          page('start', full: 'obStartRuler', number: 'obStart');
          await tapCta(t, '继续');
          await health(t);
          page('safety', rows: ['safe-preg', 'safe-diab', 'safe-ed', 'safe-none']);
          expect(r(t, 'sex-f').left, closeTo(24, .5));
          expect(r(t, 'sex-m').right, closeTo(w - 24, .5));
          expect(r(t, 'sex-f').height, greaterThanOrEqualTo(44));
          await tapCta(t, '继续');
          t.widget<DateWheel>(k('obBdW')).onChanged(DateTime(1996, 5, 18));
          await step(t, 300);
          page('bday');
          expect(r(t, 'obBdW').bottom, lessThanOrEqualTo(r(t, 'obCta').top + .5));
          await tapCta(t, '继续');
          page('weight', full: 'obWtRuler-jin', number: 'obWt');
          expect(r(t, 'unit-jin').height, greaterThanOrEqualTo(44));
          expect((r(t, 'unit-jin').left + r(t, 'unit-kg').right) / 2, closeTo(w / 2, .5), reason: 'the two units are centred');
          await tapCta(t, '继续');
          page('goal', full: 'obGoalRuler-140-jin', number: 'obGoal');
          await step(t, 600);
        });
      }
    }

    testWidgets('the title block keeps its height: the choices start at the same height on 为什么 and 断过食吗', (t) async {
      await open(t, festive: false, size: const Size(393, 852));
      await tapCta(t, '开始');
      final first = r(t, 'why-lose').top;
      await t.tap(k('why-snack'));
      await step(t, 300);
      await tapCta(t, '继续');
      await step(t, 3500);
      await tapCta(t, '暂时不用');
      expect(r(t, 'fasted-first').top, closeTo(first, .5));
      await step(t, 1000);
    });

    testWidgets('a title is centred by its ink: the empty half of a last ？ is not counted', (t) async {
      // "这个你确定是居中吗？你和开 并在一起了" (Tengbo, 2026-12-20): a full-width ？ fills a square but sits in its left, so
      // a line ending in one is moved right by half of that empty part, and a line without one stays in the middle
      await open(t, festive: true, size: const Size(393, 852));
      await toBefore(t, why: const ['lose']);
      await step(t, 1200); // the page has come to rest
      const mid = 393 / 2, q = .44 * 34 / 2;
      expect(t.getCenter(find.text('以前断过食吗？')).dx, closeTo(mid + q, .6));
      expect(t.getCenter(find.text('没断过也没关系，我陪你慢慢来。')).dx, closeTo(mid + .58 * 15 / 2, .6), reason: 'the line under it too');
      await on(t, 'safety');
      await health(t);
      await tapCta(t, '继续');
      t.widget<DateWheel>(k('obBdW')).onChanged(DateTime(1996, 5, 18));
      await step(t, 300);
      await tapCta(t, '继续');
      expect(at(t), 'weight');
      await step(t, 1200);
      expect(t.getCenter(find.text('方便问一下')).dx, closeTo(mid, .6), reason: 'no mark at its end');
      expect(t.getCenter(find.text('你的体重吗？')).dx, closeTo(mid + q, .6));
      expect(cnHang('你的体重吗？'), .44);
      expect(cnHang('再多了解你一点'), 0);
      expect(cnHang(''), 0);
    });

    testWidgets('colours: ink buttons; red only on the checks and the ruler\'s mark in the season, none every other day', (t) async {
      await open(t, festive: true);
      Color btn() => (t.widget<DecoratedBox>(find.descendant(of: k('obCta'), matching: find.byType(DecoratedBox)).first).decoration as BoxDecoration).color!;
      expect(btn(), const Color(0xFF2E2D2A), reason: 'ink, not seal red');
      await toBefore(t);
      await on(t, 'hours');
      expect(btn(), const Color(0xFF2E2D2A));
      expect(ruler(t, 'obHours').mark, const Color(0xFFB7312C), reason: 'the mark is seal red');
      expect(ruler(t, 'obHours').ink, const Color(0xFF2E2D2A));
      await step(t, 1000);
    });

    testWidgets('every other day the pages are on the evening sky with a black button, and nothing is red or yellow', (t) async {
      await open(t, festive: false);
      Color btn() => (t.widget<DecoratedBox>(find.descendant(of: k('obCta'), matching: find.byType(DecoratedBox)).first).decoration as BoxDecoration).color!;
      expect(btn(), const Color(0xFF1C1C1E));
      await toBefore(t);
      await on(t, 'hours');
      expect(btn(), const Color(0xFF1C1C1E));
      expect(ruler(t, 'obHours').mark, const Color(0xFF1C1C1E));
      await step(t, 1000);
    });

    // 0.337.0 (Alicja in the team's Figma, 2026-12-29, and Tengbo: "你就按照她做的最新版来吧"): a choice that is not picked
    // is its ink outline and nothing else, and the evening sky by day has a fifth more white in it.
    BoxDecoration pill(WidgetTester t, String key) =>
        t.widget<AnimatedContainer>(find.descendant(of: k(key), matching: find.byType(AnimatedContainer)).first).decoration! as BoxDecoration;
    Finder sky(Color top) => find.byWidgetPredicate((w) => w is DecoratedBox && w.decoration is BoxDecoration && ((w.decoration as BoxDecoration).gradient as LinearGradient?)?.colors.first == top);

    for (final dark in [false, true]) {
      testWidgets('a choice that is not picked has no fill, only its outline${dark ? ', dark' : ''}', (t) async {
        await open(t, festive: false, dark: dark);
        final ink = dark ? const Color(0xFFFFFFFF) : const Color(0xFF1C1C1E);
        void off(String key) {
          final d = pill(t, key);
          expect(d.color!.a, 0, reason: '$key has no wash');
          expect((d.border! as Border).top.color, ink, reason: key);
          expect((d.border! as Border).top.width, 1.25);
        }

        await tapCta(t, '开始');
        expect(sky(dark ? const Color(0xFF201C48) : const Color(0xFFB1C3E0)), findsWidgets, reason: dark ? 'the deep evening as before' : 'the lighter evening');
        for (final w in ['lose', 'snack', 'balance']) {
          off('why-$w');
        }
        await t.tap(k('why-lose'));
        await step(t, 300);
        expect(pill(t, 'why-lose').color, ink, reason: 'a picked one is filled as before');
        await tapCta(t, '继续');
        await step(t, 3500);
        await tapCta(t, '暂时不用');
        off('fasted-before');
        await on(t, 'safety');
        off('sex-f');
        off('sex-m');
        await step(t, 1000);
      });
    }

    testWidgets('Bluemoon keeps its wash and its evening sky', (t) async {
      await fresh(t, lang: 'en');
      await tapCta(t, 'Get started');
      expect(pill(t, 'why-lose').color, const Color(0x4DFFFFFF));
      expect(sky(const Color(0xFF9DB4D8)), findsWidgets);
      expect(sky(const Color(0xFFB1C3E0)), findsNothing);
      await step(t, 1000);
    });

    testWidgets('Reduce Motion: the pages and the rulers work without anything gliding', (t) async {
      await open(t, festive: false, reduce: true);
      await toBefore(t);
      await on(t, 'hours');
      await set(t, 'obHours', 16);
      expect(t.state<RulerState>(k('obHours')).pos, 16);
      await on(t, 'start');
      expect(words(t, 'obStart'), '20:00');
      expect(t.takeException(), isNull);
    });
  });

  // Tengbo, 2026-12-21: "我有时候在摆弄那个弧尺的时候 很容易就swipe right 到上一步": on a page with a ruler a slide to the
  // right that begins beside the ruler no longer takes the page back; back there is a swipe from the left edge.
  group('a swipe back on a page with a ruler', () {
    Future<void> slide(WidgetTester t, Offset from, double dx) async {
      final g = await t.startGesture(from);
      for (var i = 0; i < 10; i++) {
        await g.moveBy(Offset(dx / 10, 0));
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await step(t, 900);
    }

    testWidgets('多久: the number stands at its hours when the page arrives, and never rolls', (t) async {
      // "已经写了16小时 但是 他还是会滚动一下 我觉得没必要了 直接就放在16就行" (Tengbo, 2026-12-21)
      await open(t, festive: false, size: const Size(393, 852));
      await tapCta(t, '开始');
      await t.tap(k('why-snack'));
      await step(t, 300);
      await tapCta(t, '继续');
      await step(t, 3500);
      await tapCta(t, '暂时不用');
      await t.tap(k('fasted-before'));
      await step(t, 300);
      await t.tap(find.text('继续'));
      for (var ms = 0; ms <= 1600; ms += 50) {
        await t.pump(const Duration(milliseconds: 50));
        if (at(t) != 'hours') continue;
        expect(t.widget(k('obBigN')), isA<Text>().having((x) => x.data, 'the number', '16'), reason: 'at $ms ms');
        expect(find.byType(ShaderMask), findsNothing, reason: 'no rolling digits at $ms ms');
      }
      expect(at(t), 'hours');
    });

    testWidgets('多久: a slide to the right over the number, the line or under the ruler stays on the page', (t) async {
      await open(t, festive: false, size: const Size(393, 852));
      await toBefore(t);
      await on(t, 'hours');
      final n = r(t, 'obBigN'), ru = r(t, 'obHours');
      for (final from in [n.center, Offset(120, n.bottom + 40), Offset(150, ru.bottom + 8), Offset(60, n.center.dy)]) {
        await slide(t, from, 260);
        expect(at(t), 'hours', reason: 'from $from');
      }
      // on the ruler itself the slide moves the mark
      final was = t.state<RulerState>(k('obHours')).pos;
      await slide(t, Offset(ru.center.dx - 60, ru.top + 40), 120);
      expect(at(t), 'hours');
      expect(t.state<RulerState>(k('obHours')).pos, isNot(was));
      // from the left edge it is the swipe back it always was
      await slide(t, Offset(6, n.center.dy), 260);
      expect(at(t), 'before');
    });

    testWidgets('几点, 体重 and 目标 the same; a page without a ruler still goes back from anywhere', (t) async {
      await open(t, festive: false, size: const Size(393, 852));
      await toBefore(t, why: ['lose']);
      await slide(t, const Offset(220, 300), 260);
      expect(at(t), 'sky', reason: '断过食吗 has no ruler');
      await tapCta(t, '暂时不用');
      await on(t, 'start');
      await slide(t, r(t, 'obStart').center, 260);
      expect(at(t), 'start');
      await on(t, 'safety');
      await health(t);
      await tapCta(t, '继续');
      t.widget<DateWheel>(k('obBdW')).onChanged(DateTime(1996, 5, 18));
      await step(t, 300);
      await tapCta(t, '继续');
      await slide(t, r(t, 'obWt').center, 260);
      expect(at(t), 'weight');
      await tapCta(t, '继续');
      await slide(t, r(t, 'obGoal').center, 260);
      expect(at(t), 'goal');
      await slide(t, Offset(6, r(t, 'obGoal').center.dy), 260);
      expect(at(t), 'weight');
    });
  });

  // The compass of your sky (Tengbo, 2026-12-21: "那个日出日落的时间线 … 可以更加动态一点 比如这个compass 但是日出和日落
  // 应该是E and W"): the sun rises in the east and sets in the west, with the noon sun on top.
  group('the compass on 你的天空', () {
    Future<Store> toSky(WidgetTester t, {bool festive = true, bool reduce = false, Size size = const Size(412, 915)}) async {
      final s = await open(t, festive: festive, reduce: reduce, size: size);
      await tapCta(t, '开始');
      await t.tap(k('why-snack'));
      await step(t, 300);
      await tapCta(t, '继续');
      await step(t, 3500);
      expect(at(t), 'sky');
      return s;
    }

    testWidgets('日出 on the east side, 日落 on the west, both inside the dial and the dial in the middle of the page', (t) async {
      for (final size in const [Size(412, 915), Size(360, 780), Size(430, 932)]) {
        await toSky(t, size: size);
        final dial = r(t, 'skyHero'), rise = r(t, 'skyRise'), set = r(t, 'skySet');
        expect(dial.center.dx, closeTo(size.width / 2, .5), reason: 'centred at $size');
        expect(dial.left, greaterThanOrEqualTo(16));
        expect(dial.width, dial.height);
        expect(find.descendant(of: k('skyHero'), matching: find.text('日出')), findsOneWidget);
        expect(find.descendant(of: k('skyHero'), matching: find.text('日落')), findsOneWidget);
        expect(words(t, 'skyRise'), matches(RegExp(r'^\d\d:\d\d$')));
        // Shanghai is north of the equator: the south is on top, so the east and the sunrise are on the left
        expect(rise.center.dx, lessThan(dial.center.dx));
        expect(set.center.dx, greaterThan(dial.center.dx));
        expect(dial.center.dx - rise.center.dx, closeTo(set.center.dx - dial.center.dx, .5), reason: 'the two times mirror each other');
        expect(rise.top, greaterThan(dial.center.dy), reason: 'under the middle, where the needle never goes');
        expect(rise.right, lessThan(set.left), reason: 'the two times do not touch at $size');
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('south of the equator the north is on top and the sunrise is on the right', (t) async {
      final s = await toSky(t);
      s.setPlace(const Place('pick', lat: -33.87, lon: 151.21, zone: 'Australia/Sydney', en: 'Sydney', zh: '悉尼'));
      setup(t).refresh(() {});
      await step(t, 4500); // past the backup's own wait after a change
      final dial = r(t, 'skyHero');
      expect(r(t, 'skyRise').center.dx, greaterThan(dial.center.dx));
      expect(r(t, 'skySet').center.dx, lessThan(dial.center.dx));
      expect(t.takeException(), isNull);
    });

    testWidgets('where the sun does not rise the dial stays, with no times', (t) async {
      final s = await toSky(t);
      s.setPlace(const Place('pick', lat: 78.22, lon: 15.65, zone: 'Arctic/Longyearbyen', en: 'Longyearbyen', zh: '朗伊尔城'));
      setup(t).refresh(() {});
      await step(t, 4500);
      final polar = sunTimes(placeInfo(s.place)).polar != null;
      if (polar) {
        expect(words(t, 'skyRise'), '–');
        expect(words(t, 'skySet'), '–');
      }
      expect(k('skyHero'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('Reduce Motion, the everyday look and dark mode draw it without a fault', (t) async {
      await toSky(t, reduce: true);
      expect(k('skyHero'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await toSky(t, festive: false);
      expect(k('skyHero'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  // 0.310.0 (Tengbo, 2026-12-24, of the last page on his phone: "最后月亮快结束的时候 会先有一圈黑色的外圈 然后再变白 …
  // 那个黑的能不能去掉", then "bluemoon也去掉"): the moon's small night was a little larger than the moon, so it stood
  // round the full moon as a dark ring until the sky came. Bluemoon's page: setup_test.dart, the whole flow.
  group('the last page has no dark ring round the moon', () {
    testWidgets('the night under the moon ends inside the moon’s edge, and is still behind it', (t) async {
      await open(t, festive: false);
      await toBefore(t);
      await on(t, 'safety');
      await health(t);
      await on(t, 'summary');
      expect(setup(t).kind, 'fin');
      expectNoRing(t);
      await step(t, 4000); // the page's own timers run out
    });
  });
}
