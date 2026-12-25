// 轻伴's 性别 (0.276.0; Tengbo, 2026-12-20: "轻伴 的onboarding上加一条 性别选项 因为现在有 经期这个东西了", picked
// "甲 放在健康那一步"): two choices, 女 / 男 (不想说 was taken out the same day), above the health answers on setup's health step, changed later in
// Me > 健康回答. Only 男 changes anything: no 怀孕或哺乳期 and no period row (Store.periodOk). This phone only, never in
// the backup. Bluemoon's health step stays as it was.
import 'dart:convert';

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/state/ram.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'me_test.dart' show seeded, tapK;
import 'season_setup_test.dart' show open, toPlan, toSafety;
import 'setup_test.dart' show step, setup, tapCta;

Finder k(String s) => find.byKey(ValueKey(s));

void main() {
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
  });

  group('setup', () {
    for (final festive in [true, false]) {
      testWidgets('轻伴 asks 性别 on the health step, 女 or 男 or neither; 男 drops 怀孕或哺乳期 (festive $festive)', (t) async {
        final s = await open(t, festive: festive);
        if (festive) {
          await toPlan(t);
        } else {
          await tapCta(t, '开始');
          await t.tap(k('why-snack'));
          await step(t, 600);
          await tapCta(t, '继续');
          await step(t, 3500);
          await tapCta(t, '暂时不用');
        }
        await toSafety(t);
        expect(find.text('再多了解你一点'), findsOneWidget);
        expect(find.text('性别（可不选）'), findsOneWidget);
        for (final x in ['sex-f', 'sex-m']) {
          expect(k(x), findsOneWidget);
          expect(t.getSize(k(x)).height, greaterThanOrEqualTo(44), reason: 'a tap target');
        }
        // "去掉不想说" (Tengbo, 2026-12-20): two choices, and not answering is leaving both empty
        expect(k('sex-x'), findsNothing);
        expect(find.text('不想说'), findsNothing);
        // the two sit side by side inside the page's 24 pt margins (轻伴's own layout, 0.278.0)
        expect(t.getRect(k('sex-f')).left, closeTo(24, .5));
        expect(t.getRect(k('sex-m')).right, closeTo(412 - 24, .5));
        expect(t.getRect(k('sex-f')).top, t.getRect(k('sex-m')).top);

        await t.tap(k('safe-preg'));
        await step(t, 300);
        expect(setup(t).ob.safe, ['preg']);

        await t.tap(k('sex-m'));
        await step(t, 300);
        expect(k('safe-preg'), findsNothing);
        expect(setup(t).ob.safe, isEmpty, reason: '男 takes a ticked 怀孕或哺乳期 away with it');
        await t.tap(k('sex-m'));
        await step(t, 300);
        expect(setup(t).ob.sex, isNull, reason: 'a second tap empties the answer');
        expect(k('safe-preg'), findsOneWidget);

        await t.tap(k('sex-f'));
        await step(t, 300);
        expect(k('safe-preg'), findsOneWidget);
        await t.tap(k('sex-m'));
        await step(t, 300);
        await t.tap(k('safe-none'));
        await step(t, 600);
        await tapCta(t, '继续');
        while (setup(t).flow[setup(t).step] != 'summary') {
          await tapCta(t, '跳过');
        }
        await step(t, 4000);
        await t.tap(k('obDone'));
        await step(t, 3000);
        expect(s.sex, 'm');
        expect(s.periodOk, isFalse);
        final p = await SharedPreferences.getInstance();
        expect(p.getString(Store.sexKey), 'm');
        expect(jsonEncode(s.cloudJson()).contains('qingban:sex'), isFalse);
        expect(s.cloudJson()['prefs'], isNot(contains('sex')), reason: 'this phone only, never in the backup');
        await step(t, 6000); // the backup's few seconds
      });
    }

    testWidgets('Bluemoon never asks: its health page has the same answers and no 性别', (t) async {
      await open(t, china: false, day: null);
      await tapCta(t, 'Get started');
      await t.tap(k('why-lose'));
      await step(t, 600);
      await tapCta(t, 'Continue');
      await step(t, 3500);
      await tapCta(t, 'Not now');
      for (var i = 0; i < 3; i++) {
        await tapCta(t, 'Continue'); // Fasted before?, How long each day?, the time
      }
      expect(setup(t).flow[setup(t).step], 'safety');
      expect(find.text('Is any of this true for you? Pick all that apply.'), findsOneWidget);
      expect(k('sex-f'), findsNothing);
      expect(k('sex-m'), findsNothing);
      expect(k('safe-preg'), findsOneWidget);
      // one answer is enough to go on: nothing waits for a question that is not asked
      await t.tap(k('safe-none'));
      await step(t, 600);
      await tapCta(t, 'Continue');
      expect(setup(t).flow[setup(t).step], 'bday');
      await step(t, 1000);
    });
  });

  group('the store', () {
    test('only 男 hides the period row; Bluemoon has none; junk is no answer; erasing forgets it', () async {
      editionOverride = Edition.china;
      SharedPreferences.setMockInitialValues({Store.sexKey: 'q'});
      final s = Store();
      await s.load();
      expect(s.sex, isNull);
      expect(s.periodOk, isTrue, reason: 'everyone set up before 0.276.0 still sees it');
      for (final (v, ok) in [('f', true), ('m', false)]) {
        s.setSex(v);
        expect(s.sex, v);
        expect(s.periodOk, ok, reason: v);
      }
      // 不想说 was a third choice until 0.278.0: it is no answer now, also when a phone kept it from then
      s.setSex('x');
      expect(s.sex, isNull);
      expect(s.periodOk, isTrue);
      SharedPreferences.setMockInitialValues({Store.sexKey: 'x'});
      final old = Store();
      await old.load();
      expect(old.sex, isNull);
      expect(old.periodOk, isTrue);
      SharedPreferences.setMockInitialValues({});
      await s.load();
      s.setSex('m');
      final p = await SharedPreferences.getInstance();
      expect(p.getString(Store.sexKey), 'm');
      await s.erase();
      expect(s.sex, isNull);
      expect(p.getString(Store.sexKey), isNull);
      editionOverride = Edition.global;
      expect(s.periodOk, isFalse);
    });
  });

  group('Me > 健康回答', () {
    Future<Store> openCare(WidgetTester t, {Map<String, dynamic> profile = const {'fastedBefore': true, 'safety': false}, String? sex}) async {
      editionOverride = Edition.china;
      SharedPreferences.setMockInitialValues({
        'lightly:v1': seeded(lang: 'zh', extra: {'ramOn': false, 'profile': profile}),
        Store.consentKey: 'yes',
        Store.sexKey: ?sex,
      });
      final s = Store();
      await s.load();
      await t.binding.setSurfaceSize(const Size(412, 915));
      await t.pumpWidget(App(store: s));
      await step(t, 600);
      await t.tap(k('tab3'));
      await step(t, 800);
      await tapK(t, 'me-care');
      return s;
    }

    testWidgets('性别 can be set and changed; 男 hides 怀孕或哺乳期', (t) async {
      final s = await openCare(t);
      expect(k('careSex'), findsOneWidget);
      expect(find.text('性别'), findsOneWidget);
      expect(k('care-preg'), findsOneWidget);
      await t.tap(find.descendant(of: k('careSex'), matching: find.text('男')));
      await step(t, 600);
      expect(s.sex, 'm');
      expect(k('care-preg'), findsNothing);
      expect(find.text('不想说'), findsNothing);
      await t.tap(find.descendant(of: k('careSex'), matching: find.text('男')));
      await step(t, 600);
      expect(s.sex, isNull, reason: 'a second tap on the picked one empties the answer');
      expect(k('care-preg'), findsOneWidget);
      final seg = t.getRect(k('careSex'));
      expect(seg.left, closeTo(16, .5));
      expect(seg.right, closeTo(412 - 16, .5));
    });

    testWidgets('a ticked 怀孕或哺乳期 stays in the list for 男, so it can still be eased', (t) async {
      await openCare(t, profile: {'fastedBefore': true, 'safety': true, 'care': ['preg']}, sex: 'm');
      expect(k('care-preg'), findsOneWidget);
    });

    testWidgets('Bluemoon has no 性别 there', (t) async {
      editionOverride = Edition.global;
      SharedPreferences.setMockInitialValues({'lightly:v1': seeded(extra: {'ramOn': false})});
      final s = Store();
      await s.load();
      await t.binding.setSurfaceSize(const Size(412, 915));
      await t.pumpWidget(App(store: s));
      await step(t, 600);
      await t.tap(k('tab3'));
      await step(t, 800);
      await tapK(t, 'me-care');
      expect(k('careSex'), findsNothing);
      expect(k('care-preg'), findsOneWidget);
    });
  });
}
