// A cheat day and time off on Today (0.343.0; Tengbo, 2027-01-01, with 轻伴's Today on a cheat day at dusk: "这个设计
// 版面有点太空了", and from three ways on real pages picked "乙 一张卡说完"). The two had kept the page before the new
// Today: a bar over a small moon, the words on the sky and the streak's card far below, with an empty stretch between.
// Now they are the page of every other day: the moon as large as always and one card where the card stands. The bar is
// gone; the card's first line says until when, and the way back is one quiet word at its top right.
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/fmt.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:fasting_app/ui/today_dial.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'qingban_today_test.dart' show openFast, k, step, words;

/// Uses a cheat day for tomorrow, which skips tonight's fast and closes Start at once, and returns when it ends.
Future<int> cheat(WidgetTester t, Store s) async {
  final tom = addDays(dayKey(Now.ms()), 1);
  s.useCheat(tom);
  await step(t, 400);
  expect(s.cheatNow(Now.ms()), isTrue);
  return s.cheatSpan(tom)!.b;
}

/// The card's first line and the word beside it: the line in the middle of the card at its full size, the word at the
/// card's edge in a box a finger can hit, level with the line, and the two apart.
void checkHead(WidgetTester t, {double scaled = 1}) {
  final card = t.getRect(k('qbRest')), act = t.getRect(k('qbRestAct')), label = t.getRect(k('readK'));
  final word = t.getRect(find.descendant(of: k('qbRestAct'), matching: find.byType(Text)));
  expect(card.left, 16);
  expect(card.right, t.view.physicalSize.width / t.view.devicePixelRatio - 16);
  expect(act.height, greaterThanOrEqualTo(44));
  expect(act.width, greaterThanOrEqualTo(44));
  expect(act.top, greaterThanOrEqualTo(card.top), reason: 'the whole target is on the card');
  expect(act.right, lessThanOrEqualTo(card.right));
  expect(word.right, closeTo(card.right - QbRest.actEdge, .6), reason: 'its words end where the lower row ends');
  expect(label.center.dx, closeTo(card.center.dx, .6), reason: 'the line stays in the middle');
  expect(word.center.dy, closeTo(label.center.dy, 2), reason: 'level with the line');
  expect(word.left - label.right, greaterThanOrEqualTo(8), reason: 'the two never touch');
  final own = t.getSize(k('readK')).width;
  expect(label.width, greaterThanOrEqualTo(own * scaled - .6), reason: 'the line is not squeezed to fit');
}

void main() {
  // the words are measured in the app's own letters: the tests' font draws every letter as wide as it is tall
  setUpAll(() async {
    final f = FontLoader(kFont)..addFont(rootBundle.load('assets/fonts/InstrumentSans-Regular.ttf'));
    await f.load();
  });
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    QbToday.offCard = true;
  });

  testWidgets('轻伴 on a cheat day: the page of every other day, one card that says until when, and 收回 at its top right', (t) async {
    final s = await openFast(t, inH: null, lastH: 3, season: false);
    final moon = t.getRect(k('orb')), before = t.getRect(k('qbRest'));
    final end = await cheat(t, s), now = Now.ms();
    // the moon and the card are where they were: nothing jumps when the day becomes a cheat day
    expect(t.getRect(k('orb')), moon);
    expect(t.getRect(k('qbRest')), before);
    expect(find.textContaining('弹性日到'), findsNothing, reason: 'no bar over the moon, and the time is said once');
    expect(words(t, 'readK'), '弹性日 · 到${nearTxt(end, now, true)}');
    expect(words(t, 'qbRestBig'), '休息');
    expect(words(t, 'tip'), '今天的连续记录保住了');
    expect(k('qbRestLast'), findsNothing);
    expect(words(t, 'streakSub'), '弹性日已用完', reason: 'the row under it says what is left, not the time again');
    expect(find.text('收回'), findsOneWidget);
    checkHead(t);
    expect(t.getSemantics(k('qbRestAct')), matchesSemantics(label: '收回', isButton: true, hasTapAction: true));
    expect(k('actDim'), findsOneWidget, reason: 'Start stays closed until the cheat day is taken back');
    // the word opens the cheat day's sheet, and taking it back there brings the everyday card back
    await t.tap(k('qbRestAct'));
    await step(t, 900);
    expect(k('sheetFrame'), findsOneWidget);
    await t.ensureVisible(k('cheatBack'));
    await t.pump();
    await t.tap(k('cheatBack'));
    await step(t, 1200);
    expect(s.flex.used, isEmpty);
    expect(k('qbRestAct'), findsNothing);
    expect(k('qbRestLast'), findsOneWidget);
    expect(t.takeException(), isNull);
    await step(t, 4500); // the backup's own wait after a save
  });

  testWidgets('time off is the same page: the day of the break, the wish, and 结束休息 at the card\'s top right', (t) async {
    final s = await openFast(t, inH: null, lastH: 3, season: false);
    final moon = t.getRect(k('orb'));
    s.startOff('travel', 5, Now.ms());
    await step(t, 400);
    expect(t.getRect(k('orb')), moon);
    expect(find.textContaining('旅行中'), findsNothing, reason: 'no bar over the moon');
    expect(words(t, 'readK'), '第 1 天，共 5 天');
    expect(words(t, 'qbRestBig'), '旅途平安');
    expect(words(t, 'tip'), '连续记录会等你');
    expect(find.text('结束休息'), findsOneWidget);
    expect(k('streakSub'), findsNothing, reason: 'no cheat days during time off, as before');
    checkHead(t);
    await t.tap(k('qbRestAct'));
    await step(t, 900);
    expect(k('sheetFrame'), findsOneWidget, reason: 'the time off sheet is up');
    expect(t.takeException(), isNull);
    await step(t, 4500); // the backup's own wait after a save
  });

  testWidgets('in Care mode time off has the card without a lower row', (t) async {
    final s = await openFast(t, inH: null, lastH: 3, season: false, care: true);
    s.startOff('unwell', 14, Now.ms());
    await step(t, 400);
    expect(words(t, 'qbRestBig'), '早日康复');
    expect(words(t, 'tip'), '好好休息，没有什么需要补的');
    expect(find.textContaining('连续'), findsNothing, reason: 'Care mode says nothing of a streak');
    checkHead(t);
    expect(t.takeException(), isNull);
    await step(t, 4500); // the backup's own wait after a save
  });

  testWidgets('in 节后轻断季 the card is the season\'s, and its row does not say the time again', (t) async {
    final s = await openFast(t, inH: null, lastH: 3);
    final end = await cheat(t, s);
    expect(words(t, 'readK'), '弹性日 · 到${nearTxt(end, Now.ms(), true)}');
    expect(words(t, 'qbRestBig'), '休息');
    expect(words(t, 'springCardNote'), '弹性日已用完');
    final card = t.getRect(k('qbRest')), row = t.getRect(k('springCard'));
    expect(row.bottom, lessThan(card.bottom));
    checkHead(t);
    expect(t.takeException(), isNull);
    await step(t, 4500); // the backup's own wait after a save
  });

  testWidgets('Bluemoon in English: the time alone over the day\'s name, so it fits beside "Take back"', (t) async {
    final s = await openFast(t, inH: null, lastH: 3, china: false, season: false);
    final end = await cheat(t, s);
    expect(find.textContaining('Cheat day until'), findsNothing);
    expect(words(t, 'readK'), 'Until ${nearTxt(end, Now.ms(), false)}');
    expect(words(t, 'qbRestBig'), 'Cheat day');
    expect(words(t, 'tip'), 'Your streak holds today');
    expect(words(t, 'streakSub'), 'No cheat days left');
    expect(find.text('Take back'), findsOneWidget);
    checkHead(t);
    expect(t.takeException(), isNull);
    await step(t, 4500); // the backup's own wait after a save
  });

  testWidgets('Bluemoon in English on time off: "Day 1 of 5" over the wish, and "End break"', (t) async {
    final s = await openFast(t, inH: null, lastH: 3, china: false, season: false);
    s.startOff('travel', 5, Now.ms());
    await step(t, 400);
    expect(find.textContaining('Travelling'), findsNothing);
    expect(words(t, 'readK'), 'Day 1 of 5');
    expect(words(t, 'qbRestBig'), 'Safe travels');
    expect(words(t, 'tip'), 'Your streak will wait');
    expect(find.text('End break'), findsOneWidget);
    checkHead(t);
    expect(t.takeException(), isNull);
    await step(t, 4500); // the backup's own wait after a save
  });

  for (final china in [true, false]) {
    for (final size in const [Size(360, 780), Size(412, 915), Size(430, 932), Size(375, 667)]) {
      testWidgets('${china ? '轻伴' : 'Bluemoon'} at ${size.width.round()} x ${size.height.round()}: the line at full size in the middle, the word at the edge, the button on the page', (t) async {
        final s = await openFast(t, inH: null, lastH: 3, china: china, season: false, size: size);
        await cheat(t, s);
        checkHead(t);
        final card = t.getRect(k('qbRest')), act = t.getRect(k('act')), moon = t.getRect(k('orb'));
        expect(moon.bottom, lessThanOrEqualTo(card.top + 40), reason: 'the moon stands over the card');
        expect(act.top, greaterThanOrEqualTo(card.bottom), reason: 'the button is under the card');
        expect(act.bottom, lessThanOrEqualTo(size.height));
        expect(act.height, greaterThanOrEqualTo(44));
        // time off on the same phone
        s.undoCheat(addDays(dayKey(Now.ms()), 1));
        s.startOff(china ? 'unwell' : 'travel', 14, Now.ms());
        await step(t, 400);
        checkHead(t);
        expect(t.takeException(), isNull);
        await step(t, 4500);
      });
    }
  }

  testWidgets('with larger text the word stays on the card and the line gives way beside it', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final s = await openFast(t, inH: null, lastH: 3, china: false, season: false, size: const Size(360, 780));
    await cheat(t, s);
    final card = t.getRect(k('qbRest')), act = t.getRect(k('qbRestAct')), label = t.getRect(k('readK'));
    final word = t.getRect(find.descendant(of: k('qbRestAct'), matching: find.byType(Text)));
    expect(act.right, lessThanOrEqualTo(card.right));
    expect(act.top, greaterThanOrEqualTo(card.top));
    expect(word.left - label.right, greaterThanOrEqualTo(8));
    expect(label.center.dx, closeTo(card.center.dx, .6));
    expect(t.takeException(), isNull);
    await step(t, 4500); // the backup's own wait after a save
  });

  testWidgets('with Increase Contrast and with Reduce Motion the page is laid out the same', (t) async {
    for (final f in const [FakeAccessibilityFeatures(highContrast: true), FakeAccessibilityFeatures(disableAnimations: true)]) {
      t.platformDispatcher.accessibilityFeaturesTestValue = f;
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final s = await openFast(t, inH: null, lastH: 3, season: false);
      await cheat(t, s);
      expect(words(t, 'qbRestBig'), '休息');
      checkHead(t);
      expect(t.takeException(), isNull);
      await step(t, 4500);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('with its switch off 轻伴 has the page before: the bar over the moon', (t) async {
    QbToday.offCard = false;
    final s = await openFast(t, inH: null, lastH: 3, season: false);
    final end = await cheat(t, s);
    expect(find.text('弹性日到${nearTxt(end, Now.ms(), true)}'), findsNWidgets(2), reason: 'the bar, and the streak\'s row under it');
    expect(find.text('收回'), findsOneWidget);
    expect(k('qbRest'), findsNothing);
    expect(k('qbRestAct'), findsNothing);
    expect(find.text('今天的连续记录保住了。'), findsOneWidget);
    expect(t.takeException(), isNull);
    await step(t, 4500); // the backup's own wait after a save
  });
}
