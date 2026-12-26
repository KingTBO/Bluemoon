// 轻伴's moon page: the pull-down close-up (0.288.0) and, since 0.304.0, the sentence under the moon. Tengbo, 2026-12-21:
// the close-up as a screensaver ("可以把它视作一种屏保"), its pill kept but made to explain itself ("如果这个说明清楚了 就不需要
// 剩余时间了"): a ring and two plain lines. Under the moon stood a clock ("丙 月亮钟") until he asked for words in its place
// ("可以把时钟去掉 然后换一些 比较激励人的话语 … 按场景投放 … 20 字以内，最多不超过两行 … 每天换", 2026-12-23) and picked "乙 留农历
// 日期": one sentence by where the fast is, over the 农历 date. No clock, no stage line and no countdown there. Left alone,
// the buttons step back and the screen stays on; Bluemoon's close-up is as it was.
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/lunar.dart';
import 'package:fasting_app/core/still_words.dart';
import 'package:fasting_app/native/device.dart';
import 'package:fasting_app/screens/friends_sky_cn.dart' show cnKai;
import 'package:fasting_app/ui/moon_closeup.dart';
import 'package:fasting_app/ui/moon_still.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import 'moon_closeup_test.dart' show moon, info;
import 'qingban_today_test.dart' show openFast, k, step, words;

const line7 = '现在的饿，不是缺，是在腾地方。';
const fasting = MoonStill(top: '深夜 · 已断食 9 小时', sub: '目标 16 小时 · 已完成 59%', ring: .59, say: line7, date: '冬月十四 · 周二', minute: 270);
MoonStill saying(String say) => MoonStill(top: fasting.top, sub: fasting.sub, ring: fasting.ring, say: say, date: fasting.date, minute: fasting.minute);
MoonInfo say(MoonStill s) => MoonInfo(pill: '深夜 · 已 9 小时 · 59%', cap: '剩余时间', time: '6:27:01', spoken: '6 小时 27 分', still: s);

double buttons(WidgetTester t) => t.widget<AnimatedOpacity>(k('moonButtons')).opacity;
MoonStill? still(WidgetTester t) => t.widget<Orb>(k('orb')).closeUp!.value?.still;

/// The count of days Today numbers a sentence by.
int dayNo(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

/// A sentence's characters without its marks.
int chars(String s) => s.replaceAll(RegExp('[，。「」]'), '').length;

Future<void> open(WidgetTester t) async {
  await t.tap(k('orb'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 1500));
}

void main() {
  setUp(() {
    Orb.flat = false;
    Device.awakeNow = false;
  });

  group('the sentences', () {
    test('27 of them, each one once, 20 characters at most and two lines at most', () {
      expect(stillAll.length, 27);
      expect(stillAll.toSet().length, 27);
      for (final s in stillAll) {
        expect(chars(s), lessThanOrEqualTo(20), reason: s);
        expect(s.endsWith('。'), isTrue, reason: s);
        final l = stillLines(s).split('\n');
        expect(l.length, lessThanOrEqualTo(2), reason: s);
        for (final x in l) {
          expect(x.length, lessThanOrEqualTo(14), reason: 'a line of "$s" is too long for a 360 pt phone: $x');
          expect(x.endsWith('，') || x.endsWith('。') || stillBreaks.containsKey(s), isTrue, reason: 'a line ends on its mark: $x');
        }
        expect(l.join(), s, reason: 'breaking it loses nothing');
      }
    });

    test('nothing asks her to hold on, counts, promises or blames', () {
      for (final s in stillAll) {
        for (final no in ['坚持', '再忍', '撑', '放弃', '加油', '卡', '公斤', '斤', '体重', '瘦', '失败', '偷懒', '必须', '应该', '连续']) {
          expect(s.contains(no), isFalse, reason: '"$no" in: $s');
        }
        expect(RegExp(r'\d').hasMatch(s), isFalse, reason: 'no numbers: $s');
        expect(s.contains('开始燃') || s.contains('燃烧开始'), isFalse, reason: 'fat burning never "starts": $s');
      }
      // past the goal one sentence, and it does not ask her to go on
      expect(stillWords[StillScene.done], ['今天你做到了，身体记住了这份守信用。']);
    });

    test('a short sentence stays on one line; a long one breaks after the mark nearest its middle', () {
      expect(stillLines('你不需要完美。'), '你不需要完美。');
      expect(stillLines('你不是在忍，你是在选。'), '你不是在忍，你是在选。');
      expect(stillLines('不是想吃，是想歇一会儿。可以歇，不用吃。'), '不是想吃，是想歇一会儿。\n可以歇，不用吃。');
      expect(stillLines('今天这一次，你只需要先开始，不用想全天。'), '今天这一次，\n你只需要先开始，不用想全天。');
      expect(stillLines(stillFirst), '今天你已经做到了\n昨天觉得做不到的事。', reason: 'no mark inside: broken where it is told to');
    });

    test('the scene follows the fast: the start, before and past half, from 13 hours, late at night, the goal', () {
      StillScene at(double el, {double goal = 16, int hour = 14}) => stillScene(fasting: true, el: el, goal: goal, hour: hour);
      expect(at(0), StillScene.begin);
      expect(at(1.99), StillScene.begin);
      expect(at(2), StillScene.early);
      expect(at(7.9), StillScene.early);
      expect(at(8), StillScene.half);
      expect(at(12.99), StillScene.half);
      expect(at(13), StillScene.late);
      expect(at(15.99), StillScene.late);
      expect(at(16), StillScene.done);
      expect(at(40), StillScene.done);
      // 22:00 to 05:00, once the first two hours are over and until the goal
      expect(at(5, hour: 22), StillScene.night);
      expect(at(14, hour: 3), StillScene.night);
      expect(at(5, hour: 4), StillScene.night);
      expect(at(5, hour: 5), StillScene.early);
      expect(at(5, hour: 21), StillScene.early);
      expect(at(1, hour: 23), StillScene.begin);
      expect(at(16, hour: 23), StillScene.done);
      // no fast
      expect(stillScene(fasting: false, eating: true), StillScene.eat);
      expect(stillScene(fasting: false, eating: true, lastDone: false), StillScene.eased);
      expect(stillScene(fasting: false), StillScene.rest);
    });

    test('the hunger and fat sentences stand only from 13 hours on a plan that goes that far', () {
      for (final goal in [10.0, 11.0, 12.0, 13.0]) {
        for (var el = 0.0; el <= goal + 4; el += .25) {
          for (var h = 0; h < 24; h++) {
            expect(stillScene(fasting: true, el: el, goal: goal, hour: h), isNot(StillScene.late), reason: 'a $goal h plan at $el h');
          }
        }
      }
      for (var el = 0.0; el < 13; el += .25) {
        expect(stillScene(fasting: true, el: el, goal: 20, hour: 12), isNot(StillScene.late));
      }
      expect(stillWords[StillScene.late], contains('此刻的饿，是脂肪在敲门，问能不能进来。'));
      for (final e in stillWords.entries) {
        if (e.key == StillScene.late) continue;
        for (final s in e.value) {
          expect(s.contains('脂肪'), isFalse, reason: 'fat is named only from 13 hours: $s');
        }
      }
    });

    test('Care mode and a fast of 24 hours or more get only the calm sentences', () {
      const calm = {StillScene.rest, StillScene.done, StillScene.eat};
      for (var el = 0.0; el <= 40; el += .5) {
        for (var h = 0; h < 24; h++) {
          for (final goal in [13.0, 16.0]) {
            expect(calm, contains(stillScene(fasting: true, el: el, goal: goal, hour: h, care: true)), reason: 'Care mode at $el h');
          }
          for (final goal in [24.0, 36.0, 72.0]) {
            expect(calm, contains(stillScene(fasting: true, el: el, goal: goal, hour: h)), reason: 'a $goal h fast at $el h');
          }
        }
      }
      expect(stillScene(fasting: true, el: 23.9, goal: 23, hour: 12), StillScene.done);
      expect(stillScene(fasting: true, el: 14, goal: 23, hour: 12), StillScene.late, reason: 'a 23 h goal is an everyday custom goal');
      expect(stillScene(fasting: false, eating: true, lastDone: false, care: true), StillScene.eat, reason: 'nothing about an early end in Care mode');
      for (final sc in calm) {
        for (final s in stillWords[sc]!) {
          expect(s.contains('饿') || s.contains('忍'), isFalse, reason: 'no hunger in a calm sentence: $s');
        }
      }
    });

    test('one sentence a day: the next day the next one, every one of a scene in turn', () {
      for (final sc in StillScene.values) {
        final l = stillWords[sc]!;
        final seen = <String>{};
        for (var d = 20000; d < 20000 + l.length; d++) {
          final s = stillSay(sc, d);
          expect(l, contains(s));
          expect(stillSay(sc, d), s, reason: 'the same all day');
          if (l.length > 1) expect(stillSay(sc, d + 1), isNot(s), reason: 'another one tomorrow');
          seen.add(s);
        }
        expect(seen.length, l.length, reason: '$sc shows every sentence before one comes again');
        expect(l, contains(stillSay(sc, -3)));
      }
    });

    test('the morning sentence only at the start of a fast begun in the morning; the first-time one only at the goal', () {
      final begin = {for (var d = 0; d < 6; d++) stillSay(StillScene.begin, d, morning: true)};
      expect(begin, contains(stillMorning));
      expect(begin.length, 3);
      for (final sc in StillScene.values) {
        for (var d = 0; d < 12; d++) {
          expect(stillSay(sc, d), isNot(stillMorning));
          expect(stillSay(sc, d), isNot(stillFirst));
          if (sc != StillScene.begin) expect(stillSay(sc, d, morning: true), isNot(stillMorning));
          if (sc != StillScene.done) expect(stillSay(sc, d, first: true), isNot(stillFirst));
        }
      }
      expect(stillSay(StillScene.done, 7, first: true), stillFirst);
    });
  });

  testWidgets('the pill says the fast in two lines with a ring, under the moon one sentence over the date, and nothing counts down', (t) async {
    await moon(t, zh: true, say: say(fasting));
    await open(t);
    expect(words(t, 'stillTop'), '深夜 · 已断食 9 小时');
    expect(words(t, 'stillSub'), '目标 16 小时 · 已完成 59%');
    expect(k('stillRing'), findsOneWidget);
    expect(words(t, 'stillSay'), '现在的饿，不是缺，\n是在腾地方。');
    final st = t.widget<Text>(k('stillSay')).style!;
    expect(st.fontFamily, cnKai, reason: 'the sentence is set in 轻伴\'s 楷 (0.316.0)');
    expect(StillSay.size, 25, reason: 'a size up from the Song it had: a 楷 character is smaller in its box');
    expect(st.fontSize, StillSay.size);
    expect(t.widget<Text>(k('stillSay')).maxLines, 2);
    expect(words(t, 'stillDate'), '冬月十四 · 周二');
    // the clock and the stage line are gone, and so are the old words: no "剩余时间", no clock time, no h:mm:ss
    for (final gone in ['stillClock', 'stillLine', 'stillSeal', 'stillNote', 'moonTime', 'moonCap']) {
      expect(k(gone), findsNothing, reason: gone);
    }
    for (final e in find.descendant(of: k('moonCloseUp'), matching: find.byType(Text)).evaluate()) {
      final s = (e.widget as Text).data ?? '';
      expect(s.contains('剩余') || s.contains('还剩'), isFalse, reason: s);
      expect(RegExp(r'\d:\d\d').hasMatch(s), isFalse, reason: 'no clock and no countdown in the close-up: $s');
    }
    // read out as one sentence each
    expect(find.bySemanticsLabel('深夜 · 已断食 9 小时，目标 16 小时 · 已完成 59%'), findsOneWidget);
    expect(find.bySemanticsLabel('现在的饿，不是缺，是在腾地方。，冬月十四，周二'), findsOneWidget);
    expect(fasting.spoken, '深夜 · 已断食 9 小时，目标 16 小时 · 已完成 59%，现在的饿，不是缺，是在腾地方。，冬月十四，周二');
  });

  for (final size in const [Size(360, 780), Size(375, 667), Size(393, 852), Size(430, 932)]) {
    testWidgets('it fits at ${size.width.round()} x ${size.height.round()}: the pill clear of the close button, the sentence inside the screen', (t) async {
      final n = await moon(t, zh: true, size: size, say: say(fasting));
      await open(t);
      final pill = t.getRect(k('moonPill')), close = t.getRect(k('moonClose'));
      expect(pill.left, greaterThanOrEqualTo(16 - 2.01), reason: 'the 16 pt margin, less the drift');
      expect(pill.right, lessThanOrEqualTo(close.left - 8), reason: 'the pill $pill ends before the close button $close');
      expect(pill.height, greaterThanOrEqualTo(44));
      expect(close.size, const Size(44, 44));
      expect(close.right, closeTo(size.width - 16, .01));
      double? dateTop;
      // every sentence the page can say, one after the other
      for (final s in stillAll) {
        n.value = say(saying(s));
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
        final words = t.getRect(k('stillSay')), date = t.getRect(k('stillDate')), hint = t.getRect(k('moonHint'));
        for (final r in [words, date, hint]) {
          expect(r.left, greaterThanOrEqualTo(16), reason: '$s: $r');
          expect(r.right, lessThanOrEqualTo(size.width - 16), reason: '$s: $r');
        }
        expect(words.bottom, lessThan(date.top), reason: s);
        expect(date.bottom, lessThan(hint.top + .01));
        expect(hint.bottom, lessThanOrEqualTo(size.height - 34), reason: 'above the home indicator');
        expect(pill.bottom, lessThan(words.top), reason: 'the pill and the sentence never meet');
        // one line or two, the date stands where it stood
        dateTop ??= date.top;
        expect(date.top, closeTo(dateTop, .01), reason: 'the date does not move under "$s"');
        expect(t.takeException(), isNull, reason: s);
      }
    });
  }

  testWidgets('larger text (200%) on a 360 pt phone: the pill and the sentence grow only as far as they fit', (t) async {
    final n = await moon(t, zh: true, size: const Size(360, 780), say: say(fasting), text: 2);
    await open(t);
    expect(MediaQuery.textScalerOf(t.element(k('moonCloseUp'))).scale(10), 20, reason: 'the test really runs at 200%');
    final pill = t.getRect(k('moonPill')), close = t.getRect(k('moonClose'));
    expect(pill.right, lessThanOrEqualTo(close.left - 8));
    for (final s in stillAll) {
      n.value = say(saying(s));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      final words = t.getRect(k('stillSay')), date = t.getRect(k('stillDate')), hint = t.getRect(k('moonHint'));
      for (final r in [words, date, hint]) {
        expect(r.left, greaterThanOrEqualTo(16), reason: '$s: $r');
        expect(r.right, lessThanOrEqualTo(360 - 16), reason: '$s: $r');
      }
      expect(words.bottom, lessThan(date.top), reason: s);
      expect(date.bottom, lessThanOrEqualTo(hint.top + .01), reason: 'the date $date and the hint $hint');
      expect(hint.bottom, lessThanOrEqualTo(780 - 34));
      expect(pill.bottom, lessThan(words.top));
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('left alone for a few seconds the buttons and the hint step back; a tap brings them back and does not close', (t) async {
    await moon(t, zh: true, say: say(fasting));
    await open(t);
    expect(buttons(t), 1);
    expect(t.widget<AnimatedOpacity>(find.ancestor(of: k('moonHint'), matching: find.byType(AnimatedOpacity))).opacity, 1);
    await t.pump(MoonCloseUp.quietAfter + const Duration(milliseconds: 600));
    expect(buttons(t), 0, reason: 'the close button has stepped back');
    expect(t.widget<AnimatedOpacity>(find.ancestor(of: k('moonHint'), matching: find.byType(AnimatedOpacity))).opacity, 0);
    // the pill and the sentence stay
    expect(k('stillTop'), findsOneWidget);
    expect(k('stillSay'), findsOneWidget);
    // a tap where the close button was does nothing but wake the buttons
    await t.tapAt(t.getCenter(k('moonClose')));
    await t.pump(const Duration(milliseconds: 600));
    expect(k('moonCloseUp'), findsOneWidget, reason: 'the first tap only brings the buttons back');
    expect(buttons(t), 1);
    // and a drag turns the Moon and counts as a touch too
    await t.pump(MoonCloseUp.quietAfter + const Duration(milliseconds: 600));
    expect(buttons(t), 0);
    await t.drag(k('moonCloseUp'), const Offset(60, 0));
    await t.pump(const Duration(milliseconds: 600));
    expect(buttons(t), 1);
    expect(k('moonCloseUp'), findsOneWidget);
    // with the buttons there, the close button closes as before
    await t.tap(k('moonClose'));
    await step(t, 2000);
    expect(k('moonCloseUp'), findsNothing);
  });

  testWidgets('the screen stays on only while the page is up, and for half an hour after the last touch off a charger', (t) async {
    await moon(t, zh: true, say: say(fasting));
    expect(Device.awakeNow, isFalse);
    await open(t);
    expect(Device.awakeNow, isTrue, reason: 'the page keeps the screen on');
    await t.pump(MoonCloseUp.awakeFor - const Duration(minutes: 1));
    expect(Device.awakeNow, isTrue);
    await t.pump(const Duration(minutes: 2));
    await t.pump(const Duration(seconds: 3));
    expect(Device.awakeNow, isFalse, reason: 'no charger (the test has none): the phone may dim as it is set to');
    // a touch starts it again
    await t.tapAt(const Offset(120, 420));
    await t.pump(const Duration(milliseconds: 300));
    expect(Device.awakeNow, isTrue);
    // and leaving gives the phone its own setting back at once
    await t.tapAt(const Offset(120, 420));
    await t.pump(const Duration(milliseconds: 50));
    expect(Device.awakeNow, isFalse);
    await step(t, 2000);
    expect(k('moonCloseUp'), findsNothing);
  });

  testWidgets('when the fast comes to its next scene the sentence changes at once: nothing rises, nothing sounds', (t) async {
    final n = await moon(t, zh: true, say: say(fasting));
    await open(t);
    final at = t.getRect(k('stillDate'));
    n.value = say(const MoonStill(top: '清晨 · 已断食 16 小时', sub: '目标 16 小时 · 已达成', ring: 1, say: '今天你做到了，身体记住了这份守信用。', date: '冬月十四 · 周二', minute: 270));
    await t.pump();
    expect(words(t, 'stillSay'), '今天你做到了，\n身体记住了这份守信用。');
    expect(t.getRect(k('stillDate')), at, reason: 'nothing moves');
    expect(find.ancestor(of: k('stillSay'), matching: find.byType(Transform)).evaluate().where((e) => (e.widget as Transform).transform.getMaxScaleOnAxis() > 1.001), isEmpty, reason: 'nothing grows');
    expect(t.binding.hasScheduledFrame, isFalse, reason: 'no animation runs for it');
  });

  test('the words move a point or two with the minute and come back, so nothing stays on the same pixels for hours', () {
    final seen = <Offset>{};
    for (var m = 0; m < 1440; m++) {
      final d = MoonStill(top: '', say: '', date: '', minute: m).drift;
      expect(d.dx.abs(), lessThanOrEqualTo(2));
      expect(d.dy.abs(), lessThanOrEqualTo(1));
      seen.add(d);
      final before = MoonStill(top: '', say: '', date: '', minute: (m + 1439) % 1440).drift;
      if (m % 32 != 0) expect((d - before).distance, lessThanOrEqualTo(1.5), reason: 'minute $m: never a jump');
    }
    expect(seen.length, greaterThanOrEqualTo(8));
    expect(const MoonStill(top: '', say: '', date: '', minute: 0).drift, Offset.zero);
  });

  testWidgets('the eating window: no ring, the next fast as a clock time; with no fast Today\'s own words; with none one line', (t) async {
    const eat = MoonStill(top: '白天 · 进食中', sub: '下次断食 18:30', say: '第一口慢一点，身体等了很久，别吓到它。', date: '冬月十四 · 周二', minute: 785);
    final n = await moon(t, zh: true, say: say(eat));
    await open(t);
    expect(k('stillRing'), findsNothing);
    expect(words(t, 'stillSub'), '下次断食 18:30');
    expect(words(t, 'stillSay'), '第一口慢一点，\n身体等了很久，别吓到它。');
    n.value = say(const MoonStill(top: '白天', sub: '准备好了 · 16 小时计划', say: '慢慢来，身体比你想象的有耐心。', date: '冬月十四 · 周二', minute: 785));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(k('stillRing'), findsNothing);
    expect(words(t, 'stillSub'), '准备好了 · 16 小时计划');
    n.value = say(const MoonStill(top: '白天', say: '慢慢来，身体比你想象的有耐心。', date: '冬月十四 · 周二', minute: 785));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(k('stillSub'), findsNothing);
    expect(t.getRect(k('moonPill')).height, 44);
  });

  testWidgets('Bluemoon\'s close-up is as it was: its own pill and time, the buttons stay, the screen is left alone', (t) async {
    await moon(t);
    await open(t);
    expect(k('moonTime'), findsOneWidget);
    expect(k('moonCap'), findsOneWidget);
    expect(k('stillSay'), findsNothing);
    expect(k('stillTop'), findsNothing);
    expect(t.getRect(k('moonPill')).height, 44);
    expect(find.text(info.pill), findsOneWidget);
    expect(Device.awakeNow, isFalse);
    await t.pump(MoonCloseUp.quietAfter * 3);
    expect(buttons(t), 1, reason: 'nothing steps back in Bluemoon');
    expect(Device.awakeNow, isFalse);
    await t.tapAt(const Offset(120, 420));
    await step(t, 2000);
    expect(k('moonCloseUp'), findsNothing, reason: 'a tap closes it, as before');
  });

  group('what Today hands the page', () {
    tearDown(() => editionOverride = null);
    // openFast's clock: Sunday 10 January 2027, 09:10
    final now = DateTime(2027, 1, 10, 9, 10);
    DateTime began(double inH) => now.subtract(Duration(minutes: (inH * 60).round()));

    testWidgets('a fast past 13 hours: hours fasted, the goal and how far, and a sentence of that scene by the day it began', (t) async {
      await openFast(t, inH: 13.2);
      final s = still(t)!;
      expect(s.top, endsWith(' · 已断食 13 小时'));
      expect(s.sub, '目标 16 小时 · 已完成 82%');
      expect(s.ring, closeTo(13.2 / 16, .001));
      expect(s.date, '${lunarOf('2027-01-10')!.name} · 周日');
      expect(s.minute, 9 * 60 + 10);
      expect(stillWords[StillScene.late], contains(s.say));
      expect(s.say, stillSay(StillScene.late, dayNo(began(13.2))), reason: 'numbered by the evening it began, not by today');
      expect(s.say, isNot(stillSay(StillScene.late, dayNo(now))));
    });

    testWidgets('under an hour it says minutes, and a fast begun in the morning may say good morning', (t) async {
      await openFast(t, inH: .5);
      final s = still(t)!;
      expect(s.top, endsWith(' · 已断食 30 分钟'));
      expect(s.sub, '目标 16 小时 · 已完成 3%');
      expect(s.say, stillSay(StillScene.begin, dayNo(now), morning: true));
      expect([stillMorning, ...stillWords[StillScene.begin]!], contains(s.say));
    });

    testWidgets('past the goal the ring is full and the sentence asks for nothing more', (t) async {
      await openFast(t, inH: 17.5);
      final s = still(t)!;
      expect(s.top, endsWith(' · 已断食 17 小时'));
      expect(s.sub, '目标 16 小时 · 已达成');
      expect(s.ring, 1);
      expect(s.say, '今天你做到了，身体记住了这份守信用。', reason: 'she has reached 16 hours before');
    });

    testWidgets('the first time she reaches a goal this long it says so; never for a fast of 24 hours or more', (t) async {
      await openFast(t, inH: 17.5, fasts: 0);
      expect(still(t)!.say, stillFirst);
      await t.pumpWidget(const SizedBox());
      // three finished 13-hour fasts, then her first 16
      final s = await openFast(t, inH: 16.2, goal: 13);
      s.cur!
        ..goalH = 16
        ..planId = '16'
        ..reached = true;
      s.notifyListeners();
      await step(t, 1500);
      expect(still(t)!.sub, '目标 16 小时 · 已达成');
      expect(still(t)!.say, stillFirst);
      await t.pumpWidget(const SizedBox());
      await openFast(t, inH: 24.5, goal: 24, fasts: 0);
      expect(still(t)!.sub, '目标 24 小时 · 已达成');
      expect(still(t)!.say, '今天你做到了，身体记住了这份守信用。');
    });

    testWidgets('Care mode, and a 24-hour fast while it runs: only the calm sentences', (t) async {
      await openFast(t, care: true, goal: 13, inH: 9.5);
      expect(still(t)!.sub, '目标 13 小时 · 已完成 73%');
      expect(stillWords[StillScene.rest], contains(still(t)!.say));
      await t.pumpWidget(const SizedBox());
      await openFast(t, inH: 14, goal: 24);
      expect(still(t)!.sub, '目标 24 小时 · 已完成 58%');
      expect(stillWords[StillScene.rest], contains(still(t)!.say));
    });

    testWidgets('the eating window: the next fast as a clock time, no ring, a sentence about eating again', (t) async {
      await openFast(t, inH: null, lastH: 3);
      final s = still(t)!;
      expect(s.top, endsWith(' · 进食中'));
      expect(RegExp(r'^下次断食 \d\d:\d\d$').hasMatch(s.sub), isTrue, reason: s.sub);
      expect(s.ring, isNull);
      expect(stillWords[StillScene.eat], contains(s.say));
      expect(s.say, stillSay(StillScene.eat, dayNo(now)), reason: 'numbered by the day the fast ended');
    });

    testWidgets('after a fast ended early the sentence is kind, and in Care mode it says nothing about it', (t) async {
      for (final care in [false, true]) {
        final s = await openFast(t, inH: null, lastH: 3, care: care, goal: care ? 13 : 16);
        final le = s.lastFast!;
        s.fasts = [for (final f in s.fasts) f.id == le.id ? Fast(id: f.id, start: f.end! - 6 * H, end: f.end, goalH: f.goalH, plan: f.plan) : f];
        s.notifyListeners();
        await step(t, 1500);
        expect(isDone(s.lastFast!), isFalse);
        expect(still(t)!.top, endsWith(' · 进食中'));
        expect(stillWords[care ? StillScene.eat : StillScene.eased], contains(still(t)!.say), reason: 'care $care');
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('no fast yet: Today\'s own words in the pill, a sentence that asks for nothing; and Bluemoon gets none of it', (t) async {
      await openFast(t, inH: null, fasts: 0);
      final s = still(t)!;
      expect(s.top.contains('·'), isFalse, reason: 'the sky\'s name alone: ${s.top}');
      expect(s.sub, isNotEmpty);
      expect(s.ring, isNull);
      expect(stillWords[StillScene.rest], contains(s.say));
      await t.pumpWidget(const SizedBox());
      editionOverride = null;
      await openFast(t, china: false, season: false);
      expect(t.widget<Orb>(k('orb')).closeUp!.value, isNotNull);
      expect(still(t), isNull);
    });

    testWidgets('on Today a tap on the moon opens the page, and it closes again', (t) async {
      // the moon's shader and surface are read from the bundle for real; without them the moon is flat and opens nothing
      MoonCloseUp.reset();
      await t.runAsync(OrbAssets.load);
      await openFast(t, inH: 13.2);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await step(t, 600);
      await t.tap(k('orb'));
      await step(t, 1500);
      expect(words(t, 'stillSay'), stillLines(stillSay(StillScene.late, dayNo(began(13.2)))));
      expect(k('stillClock'), findsNothing);
      expect(Device.awakeNow, isTrue);
      await t.tap(k('moonClose'));
      await step(t, 2000);
      expect(k('moonCloseUp'), findsNothing);
      expect(Device.awakeNow, isFalse);
      expect(t.takeException(), isNull);
    });
  });
}
