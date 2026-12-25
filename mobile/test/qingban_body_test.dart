// 轻伴's "身体此刻" (0.288.0; Tengbo, 2026-12-21: the stages were "还不够清晰", and "点那个印记的时候 弹窗可以看到完整信息 …
// 我们需要更多的information来back up"; picked "甲 一段一页"): a tap on any seal round Today's moon opens that stage's own
// page, with the hours it usually takes, when this fast comes to it, what the body does, what she may notice, what she
// can do. A swipe sideways turns the page. Never a stage beyond the plan, none in Care mode. Bluemoon has the same
// pages in English since 0.314.0 (test/stage_pages_test.dart). Since 0.290.1 no page shows a source (Tengbo, 2026-12-22: "那个出处 都去掉 … 总结 一句话"): one sentence
// at the foot says it is general knowledge, and the studies wait behind 参考资料.
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/screens/body_cn.dart';
import 'package:fasting_app/screens/body_sheet.dart';
import 'package:fasting_app/screens/friends_sky_cn.dart' show cnSong;
import 'package:fasting_app/ui/sky.dart';
import 'package:fasting_app/ui/spring_look.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'qingban_today_test.dart' show openFast, k, step, words;

Color frame(WidgetTester t) => ((t.widget<Container>(k('sheetFrame')).decoration as BoxDecoration).color)!;

void main() {
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
  });

  testWidgets('a tap under the moon opens the stage now: its hours, this fast\'s own clock, the three parts and no source on the page', (t) async {
    await openFast(t); // 13.2 hours into 16, started 19:58 the evening before
    await t.tap(k('qbBody'));
    await step(t, 800);
    expect(k('cnPage3'), findsOneWidget);
    expect(find.descendant(of: k('cnChip'), matching: find.text('现在')), findsOneWidget);
    expect(words(t, 'cnHours'), '通常在断食的第 12 到 18 小时');
    expect(words(t, 'cnName'), '脂肪燃烧加快');
    expect(words(t, 'cnOwn'), '约 07:58 进入这一段，已经 1 小时 12 分');
    expect(k('bodyBar'), findsOneWidget);
    expect(find.text('目标 11:58'), findsOneWidget, reason: 'this stage ends at the goal in a 16-hour fast');
    for (final h in ['身体在做什么', '你可能会感觉到', '可以怎么做']) {
      expect(find.text(h), findsOneWidget);
    }
    // no source on the page (0.290.1): one sentence at the sheet's foot, and the studies only when she asks
    expect(k('cnSrc'), findsNothing);
    expect(find.textContaining('出处'), findsNothing);
    expect(words(t, 'cnNote'), '以上仅为一般知识，不涉及医疗建议。断食的阶段因人而异，请依据自己的身体状况来看。');
    expect(find.textContaining('Cahill'), findsNothing);
    // the row of seals: the four stages inside the plan, never one beyond it
    for (var i = 0; i < 4; i++) {
      expect(k('cnStep$i'), findsOneWidget);
    }
    expect(k('cnStep4'), findsNothing);
    expect(k('fuelPicture'), findsOneWidget, reason: 'the picture of where the energy comes from stays, below the page');
    expect(t.takeException(), isNull);
  });

  testWidgets('each seal round the moon takes a tap of its own and opens its page: one passed, one still ahead', (t) async {
    await openFast(t);
    for (final id in ['digest', 'settle', 'sugar', 'switch']) {
      final r = t.getRect(k('qbSeal_$id'));
      expect(r.width, closeTo(44, 1e-6), reason: '$id: a 44 pt target');
      expect(r.height, closeTo(44, 1e-6), reason: '$id: a 44 pt target');
      expect(r.left >= 0 && r.right <= 393, isTrue, reason: '$id inside the screen');
    }
    expect(t.getSemantics(k('qbSeal_sugar')).label, '动用储存的糖，已过，看这一段');
    await t.tap(k('qbSeal_sugar'));
    await step(t, 800);
    expect(k('cnPage2'), findsOneWidget);
    expect(find.descendant(of: k('cnChip'), matching: find.text('已过')), findsOneWidget);
    expect(words(t, 'cnOwn'), '03:58 到 07:58 前后，这一段已经走过');
    await t.tap(k('cnStep0'));
    await step(t, 600);
    expect(words(t, 'cnOwn'), '昨晚 19:58 到 23:58 前后，这一段已经走过', reason: 'the evening before is named');
    expect(k('bodyBar'), findsNothing, reason: 'only the stage now has a bar');
    await t.tap(k('cnClose'));
    await step(t, 800);
    expect(k('cnPage2'), findsNothing);
  });

  testWidgets('a stage still ahead says when this fast comes to it', (t) async {
    await openFast(t, inH: 9.5);
    await t.tap(k('qbSeal_switch'));
    await step(t, 800);
    expect(k('cnPage3'), findsOneWidget);
    expect(find.descendant(of: k('cnChip'), matching: find.text('还没到')), findsOneWidget);
    expect(words(t, 'cnOwn'), '大约 11:40 到这一段，还有 2 小时 30 分');
    expect(words(t, 'cnName'), '脂肪燃烧加快', reason: 'speeds up, never "starts"');
  });

  testWidgets('a swipe sideways turns the page, a tap on a seal in the row goes straight there, and the ends stay', (t) async {
    await openFast(t);
    await t.tap(k('qbBody'));
    await step(t, 800);
    final at = t.getTopLeft(k('cnPages')) + const Offset(200, 60);
    await t.dragFrom(at, const Offset(160, 0)); // to the right: the stage before
    await step(t, 600);
    expect(k('cnPage2'), findsOneWidget);
    expect(k('cnPage3'), findsNothing);
    await t.dragFrom(at, const Offset(-160, 0));
    await step(t, 600);
    expect(k('cnPage3'), findsOneWidget);
    await t.dragFrom(at, const Offset(-160, 0)); // the last one: nothing beyond the plan
    await step(t, 600);
    expect(k('cnPage3'), findsOneWidget);
    await t.tap(k('cnStep0'));
    await step(t, 600);
    expect(k('cnPage0'), findsOneWidget);
    expect(words(t, 'cnHours'), '通常在断食的第 0 到 4 小时');
    await t.dragFrom(at, const Offset(160, 0)); // the first one
    await step(t, 600);
    expect(k('cnPage0'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('never a stage beyond the plan; a long plan shows all six, each still 44 pt wide on a 360 pt phone', (t) async {
    await openFast(t, inH: 9.5, goal: 12);
    expect(k('qbSeal_switch'), findsNothing, reason: '12 hours: fat burning speeding up is not in this plan');
    await t.tap(k('qbBody'));
    await step(t, 800);
    expect(k('cnStep2'), findsOneWidget);
    expect(k('cnStep3'), findsNothing);
    await t.tap(k('cnClose'));
    await step(t, 800);
    await t.pumpWidget(const SizedBox());
    await openFast(t, inH: 30, goal: 36, size: const Size(360, 780));
    await t.tap(k('qbBody'));
    await step(t, 800);
    for (var i = 0; i < 6; i++) {
      expect(t.getSize(k('cnStep$i')).width, greaterThanOrEqualTo(44));
      expect(t.getSize(k('cnStep$i')).height, greaterThanOrEqualTo(44));
    }
    expect(k('cnPage5'), findsOneWidget);
    expect(words(t, 'cnHours'), '通常在断食的第 24 小时以后');
    expect(t.takeException(), isNull);
  });

  testWidgets('Care mode has no seals to tap and no sheet; in Bluemoon a seal opens the same page in English, "Your body now" (0.314.0)', (t) async {
    await openFast(t, care: true, goal: 13, inH: 9.5);
    expect(k('qbSeal_digest'), findsNothing);
    expect(k('qbSeal_sugar'), findsNothing);
    await t.tap(k('qbBody'), warnIfMissed: false);
    await step(t, 800);
    expect(k('sheetFrame'), findsNothing);
    await t.pumpWidget(const SizedBox());
    editionOverride = null;
    await openFast(t, china: false, season: false);
    expect(k('qbDial'), findsOneWidget);
    await t.tap(k('qbSeal_sugar'));
    await step(t, 900);
    // 轻伴's page for each stage is Bluemoon's too since 0.314.0 (test/stage_pages_test.dart)
    expect(k('cnPage2'), findsOneWidget, reason: 'the stage that was tapped is the one open: Stored sugar');
    expect(find.descendant(of: k('sheetFrame'), matching: find.text('Your body now')), findsOneWidget);
    expect(words(t, 'cnName'), 'Stored sugar');
    expect(k('bodyText2'), findsNothing, reason: 'the list of before is behind newStagesAll');
  });

  testWidgets('on the season\'s paper the sheet is paper too, the name in Song; outside the season it is the system\'s sheet', (t) async {
    await openFast(t);
    final sky = SkyScope.of(t.element(k('qbBody')));
    expect(sky.paper, isTrue);
    await t.tap(k('qbBody'));
    await step(t, 800);
    expect(frame(t), sky.dark ? SpringColors.nightPaper : const Color(0xFFFBF6EC));
    expect(t.widget<Text>(k('cnName')).style!.fontFamily, cnSong);
    await t.tap(k('cnClose'));
    await step(t, 800);
    await t.pumpWidget(const SizedBox());
    await openFast(t, season: false);
    await t.tap(k('qbBody'));
    await step(t, 800);
    expect(frame(t), const Palette(false).bg);
    expect(t.widget<Text>(k('cnName')).style!.fontFamily, isNot(cnSong));
    // the two papers, whatever the hour of the test
    const light = Palette(false);
    expect(CnBodyLook.of(SkyTheme.paperDay, light).bg, const Color(0xFFFBF6EC));
    expect(CnBodyLook.of(SkyTheme.paperNight, light).bg, SpringColors.nightPaper);
    expect(CnBodyLook.of(SkyTheme.paperNight, light).ink, SpringColors.nightInk, reason: 'at night the words are cream whatever the phone\'s own mode');
    expect(CnBodyLook.of(SkyTheme.paperNight, light).lit, SpringColors.nightSeal);
  });

  for (final (size, scale) in [(const Size(375, 667), 1.0), (const Size(360, 780), 1.0), (const Size(430, 932), 1.0), (const Size(393, 852), 1.35)]) {
    testWidgets('fits on ${size.width.round()}x${size.height.round()} at text size $scale: 16 pt margins, 44 pt close, nothing cut', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await openFast(t, size: size);
      await t.tap(k('qbBody'));
      await step(t, 800);
      for (var i = 0; i < 4; i++) {
        await t.tap(k('cnStep$i'));
        await step(t, 500);
        expect(t.takeException(), isNull, reason: 'page $i');
        expect(t.getRect(k('cnText')).left, 16);
        expect(t.getRect(k('cnText')).right, size.width - 16);
      }
      expect(t.getSize(k('cnClose')), const Size(44, 44));
      expect(t.getRect(k('sheetFrame')).height, lessThanOrEqualTo(size.height * .92 + .01));
    });
  }

  testWidgets('Reduce Motion: the page changes at once', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await openFast(t);
    await t.tap(k('qbBody'));
    await step(t, 800);
    await t.tap(k('cnStep1'));
    await t.pump();
    await t.pump();
    expect(k('cnPage1'), findsOneWidget);
    expect(k('cnPage3'), findsNothing);
  });

  testWidgets('the studies wait behind 参考资料 at the foot: a 44 pt row that unfolds the list and folds it again', (t) async {
    await openFast(t);
    await t.tap(k('qbBody'));
    await step(t, 800);
    expect(k('cnRefList'), findsNothing, reason: 'folded until she asks');
    await t.ensureVisible(k('cnRefs'));
    await step(t, 300);
    final r = t.getRect(k('cnRefs'));
    expect(r.height, greaterThanOrEqualTo(44));
    expect(r.width, greaterThanOrEqualTo(44));
    expect(r.left, closeTo(t.getRect(k('cnNote')).left - 16, .5), reason: 'the word 参考资料 starts where the sentence above it does');
    expect(t.getRect(k('cnNote')).bottom, lessThanOrEqualTo(r.top + 16.5), reason: 'under the sentence, not over it');
    await t.tap(k('cnRefs'));
    await step(t, 300);
    expect(words(t, 'cnRefList'), cnBodyRefs);
    for (final name in ['Anton', 'Cahill', 'Browning', 'Klein', 'Natalucci', 'Anderson', 'Finnell']) {
      expect(cnBodyRefs, contains(name), reason: '$name is still named');
    }
    await t.ensureVisible(k('cnRefs'));
    await step(t, 300);
    await t.tap(k('cnRefs'));
    await step(t, 300);
    expect(k('cnRefList'), findsNothing);
    // the pages themselves carry no source, whichever one is open
    await t.ensureVisible(k('cnStep0'));
    await step(t, 300);
    await t.tap(k('cnStep0'));
    await step(t, 600);
    expect(k('cnPage0'), findsOneWidget);
    expect(find.textContaining('出处'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('the sheet says nothing of 细胞自噬: the paragraph about it is gone, and so is the study that stood behind it (0.305.1)', (t) async {
    await openFast(t);
    await t.tap(k('qbBody'));
    await step(t, 800);
    expect(find.textContaining('自噬'), findsNothing);
    expect(find.textContaining('动物研究'), findsNothing);
    // the one sentence at the foot is still there, and the folded list under it
    await t.ensureVisible(k('cnNote'));
    await step(t, 300);
    expect(words(t, 'cnNote'), cnBodyNote);
    await t.ensureVisible(k('cnRefs'));
    await step(t, 300);
    await t.tap(k('cnRefs'));
    await step(t, 300);
    expect(find.textContaining('自噬'), findsNothing);
    expect(cnBodyRefs, isNot(contains('Bagherniya')), reason: 'no page rests on it, so it is not listed');
    expect(cnBodyNote, isNot(contains('自噬')));
    expect(t.takeException(), isNull);
  });

  test('every page still rests on a named study, kept with its words though the page no longer shows it', () {
    for (final e in cnStage.entries) {
      expect(e.value.src, isNotEmpty, reason: e.key);
      for (final part in e.value.src.split('；')) {
        final who = part.split(RegExp('[ ，]')).first;
        expect(cnBodyRefs, contains(who), reason: '${e.key}: $who is in the list behind 参考资料');
      }
    }
    expect(cnBodyNote, isNot(contains('出处')));
  });

  test('every stage has its page; the words keep the body rules', () {
    for (final b in body) {
      final tx = cnStage[b.id];
      expect(tx, isNotNull, reason: b.id);
      expect(tx!.what, isNotEmpty);
      expect(tx.feel, isNotEmpty);
      expect(tx.todo.length, greaterThanOrEqualTo(2));
      expect(tx.src, isNotEmpty);
      final all = '${tx.what}${tx.feel}${tx.todo.join()}';
      for (final no in ['卡路里', '千卡', '大卡', '开始燃', '燃烧开始', '自噬', '减重', '瘦']) {
        expect(all.contains(no), isFalse, reason: '${b.id}: "$no"');
      }
    }
    expect(cnStage['switch']!.what, contains('加快'));
    expect(cnStageHours(body[0]), '通常在断食的第 0 到 4 小时');
    expect(nowTx['switch']!.n[1], '脂肪燃烧加快');
  });
}
