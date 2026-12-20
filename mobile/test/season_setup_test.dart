// 轻伴's 「节后轻断季」 in setup (Tengbo, 2026-12-10): the questions on cream paper, the opening page with the 窗花
// "月与梅" that turns and follows a finger, the season's four reasons, the one line on the plan step, and the hand-over
// from the paper moon to the real moon. Only in 轻伴, only while the season's look is on; in dark mode the page is the
// everyday black with the 窗花 in the colour of cream paper ("乙 夜里的白窗花").
import 'dart:convert';

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/setup.dart';
import 'package:fasting_app/screens/today.dart' show TodayScreen;
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/spring_look.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'account_test.dart' show FakeSupabase, signedIn;
import 'setup_test.dart' show step, setup, cta, tapCta;

Finder k(String s) => find.byKey(ValueKey(s));
Rect r(WidgetTester t, String s) => t.getRect(k(s));

/// A new person on day [day] of the season (null = today's real date), signed in already unless [signed] is false.
Future<Store> open(WidgetTester t,
    {int? day = 1, bool china = true, bool festive = true, bool dark = false, bool signed = true, bool reduce = false, Size size = const Size(412, 915)}) async {
  if (china) {
    editionOverride = Edition.china;
    CloudCfg.cnForTests = ('https://cn.example.com', 'k');
  }
  Cloud.client = FakeSupabase().client;
  final now = DateTime.now().millisecondsSinceEpoch;
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({'v': 1, 'lang': china ? 'zh' : 'en', 'theme': dark ? 'dark' : 'light'}),
    if (signed) 'lightly:auth': jsonEncode({...signedIn, 'email': '', 'phone': '8613800138000'}),
    if (day != null) Store.springPreviewKey: addDays(dayKey(now), 1 - day),
    if (!festive) Store.festiveOffKey: true,
    Store.consentKey: 'yes', // asked once on the first welcome (0.271.0); china_edition_test.dart has that card
  });
  deviceZoneName = 'Asia/Shanghai';
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: reduce);
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(size);
  await t.pumpWidget(App(store: s));
  await step(t);
  return s;
}

Color cutColor(WidgetTester t) => (t.widget<CustomPaint>(k('obCut')).painter as dynamic).color as Color;
Color floor(WidgetTester t) => t.widget<ColoredBox>(k('setupFloor')).color;

/// From the opening page to the plan step, answering 把作息调回来 and 新的一年，养个好习惯.
Future<void> toPlan(WidgetTester t) async {
  await tapCta(t, '开始');
  await t.tap(k('why-rhythm'));
  await step(t, 400);
  await t.tap(k('why-habit'));
  await step(t, 600);
  await tapCta(t, '继续');
  expect(setup(t).flow[setup(t).step], 'sky');
  await step(t, 3500);
  await tapCta(t, '暂时不用');
  expect(setup(t).flow[setup(t).step], 'plan');
}

Future<void> toSummary(WidgetTester t) async {
  await toPlan(t);
  await tapCta(t, '继续');
  await t.tap(k('sex-f')); // 轻伴 asks 性别 on the health step (0.276.0)
  await step(t, 300);
  await t.tap(k('safe-none'));
  await step(t, 600);
  await tapCta(t, '继续');
  while (setup(t).flow[setup(t).step] != 'summary') {
    await tapCta(t, '跳过');
  }
  await step(t, 4000);
}

void main() {
  final clock = TodayScreen.clock;
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    TodayScreen.clock = clock;
  });

  group('the opening page', () {
    testWidgets('paper, the name in brush writing, the 窗花, the title, the dates and one sentence', (t) async {
      await open(t);
      expect(setup(t).springOn, isTrue);
      expect(floor(t), const Color(0xFFFBF6EC));
      expect(k('obCut'), findsOneWidget);
      expect(cutColor(t), SpringColors.seal);
      expect(t.widget<Text>(k('obBrand')).data, '轻伴');
      expect(t.widget<Text>(k('obBrand')).style!.fontFamily, 'QingbanBrush');
      expect(t.widget<Text>(k('obSpringTitle')).data, '节后轻断季');
      expect(t.widget<Text>(k('obSpringTitle')).style!.fontFamily, 'QingbanSong');
      expect(find.text('过年吃得丰盛，慢慢回到节奏。'), findsOneWidget);
      expect(cta('开始'), findsOneWidget);
      expect(find.text('拖一拖月亮。'), findsNothing, reason: 'the 窗花 stands where the everyday moon is');
      expect(setup(t).springCut.inner, closeTo(1, .01), reason: 'the whole 月与梅');
      await step(t, 2000);
    });

    testWidgets('in the real season the dates read 2 月 14 日 至 惊蛰 · 21 天', (t) async {
      TodayScreen.clock = () => DateTime(2027, 2, 14, 12).millisecondsSinceEpoch;
      await open(t, day: null);
      expect(t.widget<Text>(k('obSpringDates')).data, '2 月 14 日 至 惊蛰 · 21 天');
      await step(t, 1000);
    });

    testWidgets('the ring turns slowly by itself and follows a finger; the hint leaves once it has been turned', (t) async {
      await open(t);
      final a0 = setup(t).springCut.angle;
      await step(t, 1000);
      final a1 = setup(t).springCut.angle;
      expect(a1, isNot(closeTo(a0, .5)), reason: 'it turns on its own');
      expect(t.widget<AnimatedOpacity>(k('obSpinHint')).opacity, greaterThan(0));
      final box = r(t, 'obCutTouch');
      final g = await t.startGesture(box.center + Offset(box.width * .4, 0));
      await t.pump(const Duration(milliseconds: 16));
      final b0 = setup(t).springCut.angle;
      await g.moveTo(box.center + Offset(0, box.width * .4)); // a quarter turn clockwise
      await t.pump(const Duration(milliseconds: 16));
      var d = setup(t).springCut.angle - b0;
      if (d < 0) d += 360;
      expect(d, closeTo(90, 3), reason: 'the ring is under the finger');
      await g.up();
      await step(t, 600);
      expect(setup(t).spun, isTrue);
      expect(t.widget<AnimatedOpacity>(k('obSpinHint')).opacity, 0);
      expect(setup(t).step, 0, reason: 'turning it answers nothing');
      await step(t, 1500);
    });

    testWidgets('not signed in: 开始 and the quiet sign-in line on the same paper, no 手机号登录 button (先用后登, 0.271.0)', (t) async {
      await open(t, signed: false);
      expect(k('obPhone'), findsNothing);
      expect(cta('开始'), findsOneWidget);
      expect(k('obSignIn'), findsOneWidget);
      expect(k('obCut'), findsOneWidget);
      expect(k('obSpringTitle'), findsOneWidget);
      final b = r(t, 'obSignIn');
      expect(b.height, greaterThanOrEqualTo(44));
      await step(t, 1000);
    });
  });

  group('the questions on paper', () {
    testWidgets('开始 folds the 窗花 into the paper moon in the header; the four reasons of the season', (t) async {
      await open(t);
      await tapCta(t, '开始');
      await step(t, 1500);
      expect(setup(t).flow[setup(t).step], 'why');
      expect(setup(t).springCut.inner, lessThan(.02), reason: 'only the paper moon and its ring are left');
      expect(setup(t).moonRect.width, closeTo(56, .5));
      expect(k('obCorner'), findsWidgets, reason: 'the 角花 at the top right');
      for (final (key, words) in const [('lose', '年后减重'), ('rhythm', '把作息调回来'), ('snack', '戒掉夜宵和零食'), ('habit', '新的一年，养个好习惯')]) {
        expect(find.descendant(of: k('why-$key'), matching: find.text(words)), findsOneWidget);
      }
      expect(k('why-balance'), findsNothing);
      expect(find.text('让肠胃歇一歇'), findsNothing, reason: 'Tengbo took it out');
      await t.tap(k('why-rhythm'));
      await step(t, 600);
      expect(find.text('一天一天，稳稳的节奏。'), findsOneWidget);
      await step(t, 1000);
    });

    testWidgets('the plan step says the one line, and the paper moon has grown', (t) async {
      await open(t);
      await tapCta(t, '开始');
      await step(t, 1200);
      final w1 = setup(t).springCut.wax;
      await t.tap(k('why-rhythm'));
      await step(t, 400);
      await tapCta(t, '继续');
      await step(t, 3500);
      await tapCta(t, '暂时不用');
      expect(setup(t).flow[setup(t).step], 'plan');
      expect(find.descendant(of: k('obSpringPlan'), matching: find.text('过年吃得丰盛，先从 13+11 或 16+8 慢慢回到节奏。')), findsOneWidget);
      expect(setup(t).springCut.wax, greaterThan(w1 + .1), reason: 'the crescent waxes with every step');
      expect(setup(t).ob.plan, '13', reason: 'a first-timer still starts at 13+11');
      final line = r(t, 'obSpringPlan');
      expect(line.left, closeTo(16, .5));
      expect(line.right, closeTo(412 - 16, .5));
      await step(t, 1000);
    });

    testWidgets('the last step: the ring stays behind and fades, the middle becomes the real moon on a plain sky, then Today', (t) async {
      final s = await open(t);
      await toSummary(t);
      final c = setup(t).springCut;
      expect(c.ring, lessThan(.02), reason: 'the ring does not come along');
      expect(c.paper, lessThan(.02), reason: 'the red paper is gone');
      expect(c.orb, greaterThan(.98), reason: 'the real moon or sun');
      expect(setup(t).skyOn, isTrue);
      expect(find.descendant(of: find.byType(SetupScreen), matching: find.textContaining('节后轻断')), findsNothing, reason: 'no banner on the last screen (Today behind it has its card)');
      final m = setup(t).moonRect;
      final disc = TodayScreen.orbSpot.currentContext!.findRenderObject() as RenderBox;
      final d = disc.localToGlobal(Offset.zero) & disc.size;
      expect(m.left, closeTo(d.left, .5));
      expect(m.top, closeTo(d.top, .5));
      expect(m.width, closeTo(d.width, .5));
      await t.tap(k('obDone'));
      await step(t, 2500);
      expect(s.onboarded, isTrue);
      expect(s.why, ['rhythm', 'habit']);
      expect(s.planId, '13');
      expect(find.byType(SetupScreen), findsNothing);
      await step(t, 2000);
    });

    testWidgets('Reduce Motion: nothing turns, and the last step still ends on the real moon', (t) async {
      await open(t, reduce: true);
      final a0 = setup(t).springCut.angle;
      await step(t, 1000);
      expect(setup(t).springCut.angle, a0);
      expect(t.widget<AnimatedOpacity>(k('obSpinHint')).opacity, 0, reason: 'nothing to turn, so no hint');
      await toSummary(t);
      expect(setup(t).springCut.angle, a0);
      expect(setup(t).springCut.orb, 1);
      expect(setup(t).springCut.paper, 0);
    });
  });

  group('dark mode ("乙 夜里的白窗花")', () {
    testWidgets('the everyday black page, the 窗花 in the colour of cream paper, the button still seal red', (t) async {
      await open(t, dark: true);
      expect(floor(t), const Color(0xFF000000));
      expect(cutColor(t), const Color(0xFFD8CFBE));
      expect(t.widget<Text>(k('obSpringTitle')).style!.color, const Color(0xFFE6DCCB));
      await tapCta(t, '开始');
      await step(t, 1200);
      expect(cutColor(t), const Color(0xFFD8CFBE));
      expect(t.takeException(), isNull);
      await step(t, 1000);
    });
  });

  group('only in the season, only in 轻伴', () {
    testWidgets('outside the season 轻伴 has its everyday setup', (t) async {
      await open(t, day: null);
      expect(setup(t).springOn, isFalse);
      expect(k('obCut'), findsNothing);
      expect(find.text('拖一拖月亮。'), findsOneWidget);
      await tapCta(t, '开始');
      expect(k('why-balance'), findsOneWidget);
      expect(k('why-habit'), findsNothing);
      await step(t, 1500);
    });

    testWidgets('with 节日外观 off the setup is the everyday one', (t) async {
      await open(t, festive: false);
      expect(setup(t).springOn, isFalse);
      expect(k('obCut'), findsNothing);
      await step(t, 1000);
    });

    testWidgets('Bluemoon never has it, not even on a day inside the season', (t) async {
      TodayScreen.clock = () => DateTime(2027, 2, 20, 12).millisecondsSinceEpoch;
      await open(t, china: false, day: 7, signed: false);
      expect(setup(t).springOn, isFalse);
      expect(k('obCut'), findsNothing);
      expect(find.text('Drag the moon.'), findsOneWidget);
      await step(t, 1000);
    });
  });

  group('alignment', () {
    for (final size in const [Size(360, 780), Size(412, 915), Size(430, 932), Size(375, 667)]) {
      for (final dark in [false, true]) {
        testWidgets('the opening page and the steps at ${size.width.toInt()}x${size.height.toInt()}${dark ? ', dark' : ''}', (t) async {
          await open(t, size: size, dark: dark);
          final w = size.width;
          final cutBox = setup(t).moonRect, title = r(t, 'obSpringTitle'), brand = r(t, 'obBrand'), btn = t.getRect(k('obCta'));
          expect(cutBox.center.dx, closeTo(w / 2, .5), reason: 'the 窗花 is centred');
          expect(cutBox.left, greaterThanOrEqualTo(16));
          expect(brand.center.dx, closeTo(w / 2, .5));
          expect(title.center.dx, closeTo(w / 2, .5));
          expect(title.left, greaterThanOrEqualTo(16 - .5));
          expect(title.right, lessThanOrEqualTo(w - 16 + .5));
          expect(title.top, greaterThanOrEqualTo(cutBox.bottom - 1), reason: 'the title is clear of the 窗花');
          expect(r(t, 'obSpringLine').bottom, lessThanOrEqualTo(btn.top), reason: 'the sentence is above the button');
          expect(btn.left, closeTo(16, .5));
          expect(btn.right, closeTo(w - 16, .5));
          expect(btn.bottom, lessThanOrEqualTo(size.height - 20 + .5));
          expect(t.takeException(), isNull);
          await toPlan(t);
          await step(t, 1200);
          final hm = setup(t).moonRect;
          expect(hm.center.dx, closeTo(w / 2, .5));
          expect(hm.width, closeTo(56, .5));
          for (final key in ['plan-13', 'plan-16']) {
            expect(r(t, key).left, greaterThanOrEqualTo(16 - .5));
            expect(r(t, key).right, lessThanOrEqualTo(w - 16 + .5));
          }
          expect(t.takeException(), isNull);
        });
      }
    }
  });
}
