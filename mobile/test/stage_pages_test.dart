// Bluemoon's page per stage (0.314.0; Tengbo, 2026-12-25, of the Today and setup that had come over from 轻伴 without
// it: "why the body stages are not updated tho?"). 轻伴's "身体此刻" of 0.288.0 (test/qingban_body_test.dart) is
// Bluemoon's "Your body now" too: a tap on a sign round Today's moon opens that stage's own page, with the hours it
// usually takes, this fast's own clock, what the body does, what a person may notice and what they can do, in English
// or 中文 by the app's language, on the phone's own sheet. The same limits as ever: never a stage beyond the plan, none
// in Care mode, "speeds up" and never "starts", no calories, one sentence at the foot and the studies behind Sources.
// The sheet of before is still there behind newStagesAll (test/body_sheet_test.dart).
import 'dart:io';

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/screens/body_cn.dart';
import 'package:fasting_app/screens/body_sheet.dart';
import 'package:fasting_app/screens/friends_sky_cn.dart' show cnSong;
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/body_signs.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'qingban_today_test.dart' show openFast, k, step, words;

Color frame(WidgetTester t) => ((t.widget<Container>(k('sheetFrame')).decoration as BoxDecoration).color)!;

/// Bluemoon's Today, 13.2 hours into a 16-hour fast that began at 19:58 the evening before (09:10 on 10 January 2027).
Future<Store> bluemoon(WidgetTester t, {double inH = 13.2, int goal = 16, bool care = false, bool dark = false, Size size = const Size(393, 852)}) =>
    openFast(t, china: false, season: false, inH: inH, goal: goal, care: care, dark: dark, size: size);

/// Bluemoon speaks both: the app's language set to 中文, as Me does it. The wait lets the backup that follows any
/// change go out (four seconds after it), so no timer is left when the test ends.
Future<void> toZh(WidgetTester t, Store s) async {
  s.setLang('zh');
  await step(t, 4300);
}

/// Instrument Sans as the app ships it.
Future<void> realFont() async {
  final fl = FontLoader('Instrument Sans');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    fl.addFont(File('assets/fonts/InstrumentSans-$w.ttf').readAsBytes().then((b) => ByteData.view(b.buffer)));
  }
  await fl.load();
}

void main() {
  tearDown(() {
    editionOverride = null;
    newStagesAll = true;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
  });

  testWidgets('a tap under the moon opens the stage now, in English: its hours, this fast\'s own clock and the three parts', (t) async {
    await bluemoon(t);
    expect(isChina, isFalse);
    await t.tap(k('qbBody'));
    await step(t, 800);
    expect(find.descendant(of: k('sheetFrame'), matching: find.text('Your body now')), findsOneWidget);
    expect(k('cnPage3'), findsOneWidget);
    expect(find.descendant(of: k('cnChip'), matching: find.text('Now')), findsOneWidget);
    expect(words(t, 'cnHours'), 'Usually hours 12 to 18 of a fast');
    expect(words(t, 'cnName'), 'Fat burning speeds up');
    expect(words(t, 'cnOwn'), 'Since about 07:58 · 1 h 12 m so far');
    expect(k('bodyBar'), findsOneWidget);
    expect(find.text('Goal 11:58'), findsOneWidget, reason: 'this stage ends at the goal in a 16-hour fast');
    for (final h in ['What your body is doing', 'You may notice', 'What you can do']) {
      expect(find.text(h), findsOneWidget, reason: h);
    }
    expect(find.text(enStage['switch']!.what), findsOneWidget);
    expect(find.text(enStage['switch']!.feel), findsOneWidget);
    for (final d in enStage['switch']!.todo) {
      expect(find.text(d), findsOneWidget, reason: d);
    }
    // one sentence at the foot; the studies only when asked for
    expect(words(t, 'cnNote'), enBodyNote);
    expect(find.textContaining('Cahill'), findsNothing);
    // the row of signs: the four stages inside the plan, never one beyond it
    for (var i = 0; i < 4; i++) {
      expect(k('cnStep$i'), findsOneWidget);
    }
    expect(k('cnStep4'), findsNothing);
    expect(t.getSemantics(k('cnStep3')).label, 'Fat burning speeds up, now, 07:58');
    expect(t.getSemantics(k('cnStep0')).label, 'Digesting, passed, last night 19:58');
    expect(k('fuelPicture'), findsOneWidget, reason: 'the picture of where the energy comes from stays, below the page');
    for (final w in ['Where your energy comes from', 'Last meal', 'Sugar', 'Fat']) {
      expect(find.text(w), findsOneWidget, reason: w);
    }
    // nothing of 轻伴's own tongue on an English page
    expect(find.textContaining(RegExp('[\u4e00-\u9fff]')), findsNothing);
    // and the list of before is gone
    expect(k('bodyHero').evaluate().length, 1, reason: 'the fuel card keeps its key');
    expect(find.text('Stages of this fast'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('each sign round the moon opens its own page: one passed, one from the evening before', (t) async {
    await bluemoon(t);
    expect(t.getSemantics(k('qbSeal_sugar')).label, 'Stored sugar, passed, open this stage');
    await t.tap(k('qbSeal_sugar'));
    await step(t, 800);
    expect(k('cnPage2'), findsOneWidget);
    expect(find.descendant(of: k('cnChip'), matching: find.text('Passed')), findsOneWidget);
    expect(words(t, 'cnHours'), 'Usually hours 8 to 12 of a fast');
    expect(words(t, 'cnOwn'), '03:58 to about 07:58 · behind you');
    expect(k('bodyBar'), findsNothing, reason: 'only the stage now has a bar');
    await t.tap(k('cnStep0'));
    await step(t, 600);
    expect(words(t, 'cnName'), 'Digesting');
    expect(words(t, 'cnOwn'), 'last night 19:58 to about 23:58 · behind you', reason: 'the evening before is named');
    expect(t.takeException(), isNull);
  });

  testWidgets('a stage still ahead says when this fast comes to it; a swipe sideways turns the page and the ends stay', (t) async {
    await bluemoon(t, inH: 9.5, goal: 16);
    await t.tap(k('qbBody'));
    await step(t, 800);
    expect(k('cnPage2'), findsOneWidget);
    await t.drag(k('cnPages'), const Offset(-120, 0));
    await step(t, 600);
    expect(k('cnPage3'), findsOneWidget);
    expect(find.descendant(of: k('cnChip'), matching: find.text('Not yet')), findsOneWidget);
    expect(words(t, 'cnOwn'), 'About 11:40 · in 2 h 30 m');
    await t.drag(k('cnPages'), const Offset(-120, 0));
    await step(t, 600);
    expect(k('cnPage3'), findsOneWidget, reason: 'the last stage of the plan: nothing beyond it to turn to');
    for (var i = 0; i < 4; i++) {
      await t.drag(k('cnPages'), const Offset(120, 0));
      await step(t, 600);
    }
    expect(k('cnPage0'), findsOneWidget, reason: 'and the first one stays');
    expect(t.takeException(), isNull);
  });

  testWidgets('never a stage beyond the plan; a long plan shows all six, each still 44 pt wide on a 360 pt phone', (t) async {
    await bluemoon(t, inH: 9.5, goal: 13);
    await t.tap(k('qbBody'));
    await step(t, 800);
    expect(k('cnStep3'), findsOneWidget, reason: 'a 13-hour plan reaches the stage from 12 hours');
    expect(k('cnStep4'), findsNothing);
    await t.tap(k('cnClose'));
    await step(t, 800);
    await t.pumpWidget(const SizedBox());
    await bluemoon(t, inH: 20, goal: 36, size: const Size(360, 780));
    await t.tap(k('qbBody'));
    await step(t, 800);
    for (var i = 0; i < 6; i++) {
      expect(t.getSize(k('cnStep$i')).width, greaterThanOrEqualTo(44), reason: 'stage $i');
    }
    expect(words(t, 'cnName'), 'New fuel');
    await t.tap(k('cnStep5'));
    await step(t, 600);
    expect(words(t, 'cnName'), 'Long fast');
    expect(words(t, 'cnHours'), 'Usually after hour 24 of a fast');
    expect(t.takeException(), isNull);
  });

  testWidgets('Care mode has no signs to tap and no sheet', (t) async {
    await bluemoon(t, care: true, goal: 13, inH: 9.5);
    expect(k('qbSeal_digest'), findsNothing);
    expect(k('qbSeal_sugar'), findsNothing);
    await t.tap(k('qbBody'), warnIfMissed: false);
    await step(t, 800);
    expect(k('sheetFrame'), findsNothing);
  });

  for (final dark in [false, true]) {
    testWidgets('the sheet is the phone\'s own, with the body\'s warm orange for what is lit (${dark ? 'dark' : 'light'}); no paper, no Song', (t) async {
      await bluemoon(t, dark: dark);
      await t.tap(k('qbBody'));
      await step(t, 800);
      final pal = Palette(dark), fc = FuelColors(dark);
      expect(frame(t), pal.bg);
      expect(t.widget<Text>(k('cnName')).style!.fontFamily, isNot(cnSong));
      expect(t.widget<Text>(k('cnName')).style!.color, pal.label);
      expect((t.widget<Container>(k('cnChip')).decoration as BoxDecoration).color, fc.fat, reason: 'the chip of the stage now');
      expect((t.widget<Container>(k('cnText')).decoration as BoxDecoration).color, pal.card);
      final look = t.widget<CnNowSheet>(find.byType(CnNowSheet)).look;
      expect(look.paper, isFalse);
      expect(look.lit, fc.fat);
    });
  }

  for (final (size, scale, lang) in [
    (const Size(375, 667), 1.0, 'en'),
    (const Size(360, 780), 1.0, 'en'),
    (const Size(412, 915), 1.0, 'en'),
    (const Size(430, 932), 1.0, 'en'),
    (const Size(393, 852), 1.35, 'en'),
    (const Size(360, 780), 1.0, 'zh'),
    (const Size(430, 932), 1.35, 'zh'),
  ]) {
    testWidgets('fits on ${size.width.round()}x${size.height.round()} at text size $scale in $lang: 16 pt margins, 44 pt close, nothing cut', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final s = await bluemoon(t, inH: 30, goal: 36, size: size);
      if (lang == 'zh') {
        await toZh(t, s);
      }
      await t.tap(k('qbBody'));
      await step(t, 800);
      for (var i = 0; i < 6; i++) {
        await t.ensureVisible(k('cnStep$i'));
        await step(t, 300);
        await t.tap(k('cnStep$i'));
        await step(t, 500);
        expect(t.takeException(), isNull, reason: 'page $i');
        expect(k('cnPage$i'), findsOneWidget);
        expect(t.getRect(k('cnText')).left, 16);
        expect(t.getRect(k('cnText')).right, size.width - 16);
        final step0 = t.getRect(k('cnStep$i'));
        expect(step0.width, greaterThanOrEqualTo(44), reason: 'sign $i is a 44 pt target');
        expect(step0.height, greaterThanOrEqualTo(44));
      }
      expect(t.getSize(k('cnClose')), const Size(44, 44));
      expect(t.getRect(k('sheetFrame')).height, lessThanOrEqualTo(size.height * .92 + .01));
    });
  }

  testWidgets('中文 in Bluemoon: the same pages in 中文, on the phone\'s own sheet', (t) async {
    final s = await bluemoon(t);
    await toZh(t, s);
    await t.tap(k('qbBody'));
    await step(t, 800);
    expect(find.descendant(of: k('sheetFrame'), matching: find.text('身体此刻')), findsOneWidget);
    expect(find.descendant(of: k('cnChip'), matching: find.text('现在')), findsOneWidget);
    expect(words(t, 'cnHours'), '通常在断食的第 12 到 18 小时');
    expect(words(t, 'cnName'), '脂肪燃烧加快');
    expect(words(t, 'cnOwn'), '约 07:58 进入这一段，已经 1 小时 12 分');
    expect(find.text(cnStage['switch']!.what), findsOneWidget);
    for (final h in ['身体在做什么', '你可能会感觉到', '可以怎么做', '能量从哪里来', '参考资料']) {
      expect(find.text(h), findsOneWidget, reason: h);
    }
    expect(words(t, 'cnNote'), cnBodyNote);
    expect(frame(t), const Palette(false).bg, reason: 'never 轻伴\'s paper');
    expect(t.widget<Text>(k('cnName')).style!.fontFamily, isNot(cnSong));
    expect(t.takeException(), isNull);
  });

  testWidgets('Reduce Motion: the page changes at once', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await bluemoon(t);
    await t.tap(k('qbBody'));
    await step(t, 800);
    await t.tap(k('cnStep1'));
    await t.pump();
    await t.pump();
    expect(k('cnPage1'), findsOneWidget);
    expect(k('cnPage3'), findsNothing);
  });

  testWidgets('the studies wait behind Sources at the foot: a 44 pt row that unfolds the list and folds it again', (t) async {
    await bluemoon(t);
    await t.tap(k('qbBody'));
    await step(t, 800);
    expect(k('cnRefList'), findsNothing, reason: 'folded until asked for');
    await t.ensureVisible(k('cnRefs'));
    await step(t, 300);
    final r = t.getRect(k('cnRefs'));
    expect(r.height, greaterThanOrEqualTo(44));
    expect(r.width, greaterThanOrEqualTo(44));
    expect(find.descendant(of: k('cnRefs'), matching: find.text('Sources')), findsOneWidget);
    expect(r.left, closeTo(t.getRect(k('cnNote')).left - 16, .5), reason: 'the word starts where the sentence above it does');
    await t.tap(k('cnRefs'));
    await step(t, 300);
    expect(words(t, 'cnRefList'), enBodyRefs);
    await t.ensureVisible(k('cnRefs'));
    await step(t, 300);
    await t.tap(k('cnRefs'));
    await step(t, 300);
    expect(k('cnRefList'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('with the switch off (newStagesAll) Bluemoon has its sheet of 0.313: one list, opened on the tapped stage', (t) async {
    newStagesAll = false;
    await bluemoon(t);
    await t.tap(k('qbSeal_sugar'));
    await step(t, 900);
    expect(k('cnPages'), findsNothing);
    expect(find.text('Stages of this fast'), findsOneWidget);
    expect(k('bodyText2'), findsOneWidget, reason: 'the stage that was tapped is the one open: Stored sugar');
  });

  test('every stage has its page in English, each resting on the same studies as the 中文, all of them behind Sources', () {
    expect(enStage.keys.toList(), cnStage.keys.toList());
    for (final b in body) {
      final en = enStage[b.id], cn = cnStage[b.id]!;
      expect(en, isNotNull, reason: b.id);
      expect(en!.what, isNotEmpty);
      expect(en.feel, isNotEmpty);
      expect(en.todo.length, cn.todo.length, reason: '${b.id}: as many things to do as in 中文');
      // "Cahill, 2006; Natalucci et al., 2005" names the studies that "Cahill，2006；Natalucci 等，2005" does
      String who(String part) => part.trim().split(RegExp('[ ,，]')).first;
      final names = [for (final p in en.src.split(';')) who(p)];
      expect(names, [for (final p in cn.src.split('；')) who(p)], reason: b.id);
      for (final n in names) {
        expect(enBodyRefs, contains(n), reason: '${b.id}: $n is in the list behind Sources');
      }
    }
    // the two lists name the same studies
    final list = RegExp(r'[A-Z][a-z]+(?= et al\.,|, Annu|, Obesity)');
    expect(list.allMatches(enBodyRefs).map((m) => m[0]).toList(), list.allMatches(cnBodyRefs).map((m) => m[0]).toList());
    expect(enBodyRefs, isNot(contains('Bagherniya')));
  });

  test('the English keeps the body rules: speeds up and never starts, no calories, no weight, ending is always allowed', () {
    for (final e in enStage.entries) {
      final all = '${e.value.what} ${e.value.feel} ${e.value.todo.join(' ')}'.toLowerCase();
      for (final no in ['calorie', 'kcal', 'weight', 'pounds', 'slim', 'autophagy', 'burning starts', 'starts burning', 'start burning', 'starts to burn', 'fat burning begins', 'lose ', 'must', 'should']) {
        expect(all.contains(no), isFalse, reason: '${e.key}: "$no"');
      }
    }
    expect(enStage['switch']!.what, contains('speeds up'));
    expect(nowTx['switch']!.n[0], 'Fat burning speeds up');
    // from the stage where it can get hard, the page says the fast can end
    for (final id in ['switch', 'fat', 'long']) {
      expect(enStage[id]!.todo.join(' ').toLowerCase(), contains('end the fast'), reason: id);
    }
    expect(enBodyNote, contains('not medical advice'));
    expect(cnStageHours(body[0], zh: false), 'Usually hours 0 to 4 of a fast');
  });

  testWidgets('Bluemoon draws the same sign for each stage as 轻伴: the fire is one stage\'s alone', (t) async {
    expect(newStages, isTrue);
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Row(children: [for (final id in stageSigns.keys) RepaintBoundary(child: StageSign(id, size: 22, color: const Color(0xFF000000)))]),
    ));
    expect(find.byType(StageSign), findsNWidgets(6));
    expect(t.takeException(), isNull);
    expect([for (final e in phStageSigns.entries) if (e.value == phStageSigns['switch']) e.key], ['switch']);
  });

  // 0.314.0: the card of the page since 0.311.0 has one line under the stage, and the long fast's sentence was cut
  // off there in English ("… add a pinch of salt if you f…") and in 中文. The card says it short; the Long fast page
  // says the rest.
  for (final china in [true, false]) {
    testWidgets('a long fast: Today\'s card says its line whole on a 360 pt phone (${china ? '轻伴' : 'Bluemoon'})', (t) async {
      // the app's own type, so the width is the one on a phone (the tests' stand-in font is far wider); these two
      // are the file's last tests because a font, once loaded, stays
      if (!china) await t.runAsync(realFont);
      await openFast(t, china: china, season: false, inH: 20, goal: 36, size: const Size(360, 780));
      expect(words(t, 'qbSub'), china ? '多喝水，不舒服就停下。' : 'Sip water. Stop if you feel unwell.');
      final p = t.renderObject<RenderParagraph>(k('qbSub'));
      expect(p.didExceedMaxLines, isFalse, reason: 'nothing cut off');
      expect(t.getRect(k('qbSub')).left, greaterThanOrEqualTo(16 + 24));
      expect(t.getRect(k('qbSub')).right, lessThanOrEqualTo(360 - 16 - 24));
      // it steps aside after a few seconds, for what comes next
      await step(t, 6000);
      expect(words(t, 'qbSub'), isNot(contains(china ? '不舒服' : 'unwell')));
      expect(enStage['long']!.todo.join(' '), contains('pinch of salt'), reason: 'the salt is on the Long fast page');
      expect(cnStage['long']!.todo.join(), contains('盐'));
    });
  }
}
