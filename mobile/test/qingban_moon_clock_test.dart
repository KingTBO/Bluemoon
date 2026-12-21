// 轻伴's moon clock (0.288.0). Tengbo, 2026-12-21: the pull-down close-up as a screensaver ("可以把它视作一种屏保"), its pill
// kept but made to explain itself ("要阐明更明确一点 … 如果这个说明清楚了 就不需要剩余时间了"), picked "丙 月亮钟": a ring and two
// plain lines in the pill, and under the moon the time of day, the 农历 date and one line with the stage and when the
// fast is complete. No countdown there. Left alone, the buttons step back and the screen stays on; Bluemoon's close-up
// is as it was.
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/lunar.dart';
import 'package:fasting_app/native/device.dart';
import 'package:fasting_app/screens/friends_sky_cn.dart' show cnSong;
import 'package:fasting_app/ui/moon_closeup.dart';
import 'package:fasting_app/ui/moon_still.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import 'moon_closeup_test.dart' show moon, info;
import 'qingban_today_test.dart' show openFast, k, step, words;

const fasting = MoonStill(
  top: '深夜 · 已断食 9 小时',
  sub: '目标 16 小时 · 已完成 59%',
  ring: .59,
  clock: '04:30',
  date: '冬月十四 · 周二',
  stage: 'sugar',
  line: '动用储存的糖 · 10:57 完成',
  note: '没有食物进来，肝脏放出储存的糖（糖原），让血糖保持平稳。',
  minute: 270,
);
MoonInfo say(MoonStill s) => MoonInfo(pill: '深夜 · 已 9 小时 · 59%', cap: '剩余时间', time: '6:27:01', spoken: '6 小时 27 分', still: s);

double buttons(WidgetTester t) => t.widget<AnimatedOpacity>(k('moonButtons')).opacity;
MoonStill? still(WidgetTester t) => t.widget<Orb>(k('orb')).closeUp!.value?.still;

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

  testWidgets('the pill says the fast in two lines with a ring, the lower half is a clock, and nothing counts down', (t) async {
    await moon(t, zh: true, say: say(fasting));
    await open(t);
    expect(words(t, 'stillTop'), '深夜 · 已断食 9 小时');
    expect(words(t, 'stillSub'), '目标 16 小时 · 已完成 59%');
    expect(k('stillRing'), findsOneWidget);
    expect(words(t, 'stillClock'), '04:30');
    expect(t.widget<Text>(k('stillClock')).style!.fontFamily, cnSong, reason: 'the clock is set in 轻伴\'s Song');
    expect(words(t, 'stillDate'), '冬月十四 · 周二');
    expect(words(t, 'stillLine'), '动用储存的糖 · 10:57 完成');
    expect(k('stillSeal'), findsOneWidget);
    // the old words are gone: no "剩余时间", no h:mm:ss
    expect(k('moonTime'), findsNothing);
    expect(k('moonCap'), findsNothing);
    for (final e in find.descendant(of: k('moonCloseUp'), matching: find.byType(Text)).evaluate()) {
      final s = (e.widget as Text).data ?? '';
      expect(s.contains('剩余') || s.contains('还剩'), isFalse, reason: s);
      expect(RegExp(r'\d:\d\d:\d\d').hasMatch(s), isFalse, reason: 'no seconds in the close-up: $s');
    }
    // read out as one sentence each
    expect(find.bySemanticsLabel('深夜 · 已断食 9 小时，目标 16 小时 · 已完成 59%'), findsOneWidget);
    expect(find.bySemanticsLabel('现在 04:30，冬月十四，周二，动用储存的糖，10:57 完成'), findsOneWidget);
  });

  for (final size in const [Size(360, 780), Size(375, 667), Size(393, 852), Size(430, 932)]) {
    testWidgets('it fits at ${size.width.round()} x ${size.height.round()}: the pill clear of the close button, the clock inside the screen', (t) async {
      await moon(t, zh: true, size: size, say: say(fasting));
      await open(t);
      final pill = t.getRect(k('moonPill')), close = t.getRect(k('moonClose'));
      expect(pill.left, greaterThanOrEqualTo(16 - 2.01), reason: 'the 16 pt margin, less the drift');
      expect(pill.right, lessThanOrEqualTo(close.left - 8), reason: 'the pill $pill ends before the close button $close');
      expect(pill.height, greaterThanOrEqualTo(44));
      expect(close.size, const Size(44, 44));
      expect(close.right, closeTo(size.width - 16, .01));
      final clock = t.getRect(k('stillClock')), date = t.getRect(k('stillDate')), line = t.getRect(k('stillLine')), hint = t.getRect(k('moonHint'));
      for (final r in [clock, date, line, hint]) {
        expect(r.left, greaterThanOrEqualTo(16), reason: '$r');
        expect(r.right, lessThanOrEqualTo(size.width - 16), reason: '$r');
      }
      expect(clock.bottom, lessThanOrEqualTo(date.top + .01));
      expect(date.bottom, lessThan(line.top));
      expect(line.bottom, lessThan(hint.top + .01));
      expect(hint.bottom, lessThanOrEqualTo(size.height - 34), reason: 'above the home indicator');
      expect(pill.bottom, lessThan(clock.top), reason: 'the pill and the clock never meet');
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('larger text (200%) on a 360 pt phone: the pill and the clock grow only as far as they fit', (t) async {
    await moon(t, zh: true, size: const Size(360, 780), say: say(fasting), text: 2);
    await open(t);
    expect(MediaQuery.textScalerOf(t.element(k('moonCloseUp'))).scale(10), 20, reason: 'the test really runs at 200%');
    final pill = t.getRect(k('moonPill')), close = t.getRect(k('moonClose'));
    expect(pill.right, lessThanOrEqualTo(close.left - 8));
    final clock = t.getRect(k('stillClock')), date = t.getRect(k('stillDate')), line = t.getRect(k('stillLine')), hint = t.getRect(k('moonHint'));
    for (final r in [clock, date, line, hint]) {
      expect(r.left, greaterThanOrEqualTo(16), reason: '$r');
      expect(r.right, lessThanOrEqualTo(360 - 16), reason: '$r');
    }
    expect(date.bottom, lessThan(line.top));
    expect(line.bottom, lessThanOrEqualTo(hint.top + .01), reason: 'the line $line and the hint $hint');
    expect(hint.bottom, lessThanOrEqualTo(780 - 34));
    expect(pill.bottom, lessThan(clock.top));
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
    // the pill and the clock stay
    expect(k('stillTop'), findsOneWidget);
    expect(k('stillClock'), findsOneWidget);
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

  testWidgets('the screen stays on only while the clock is up, and for half an hour after the last touch off a charger', (t) async {
    await moon(t, zh: true, say: say(fasting));
    expect(Device.awakeNow, isFalse);
    await open(t);
    expect(Device.awakeNow, isTrue, reason: 'the clock keeps the screen on');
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

  testWidgets('a new stage rises with one sentence for a few seconds, silently, and settles back', (t) async {
    final n = await moon(t, zh: true, say: say(fasting));
    await open(t);
    expect(k('stillNote'), findsNothing);
    const next = MoonStill(
      top: '清晨 · 已断食 12 小时',
      sub: '目标 16 小时 · 已完成 75%',
      ring: .75,
      clock: '07:00',
      date: '冬月十四 · 周二',
      stage: 'switch',
      line: '脂肪燃烧加快 · 10:57 完成',
      note: '这一段脂肪释放加快，更多的能量来自脂肪。',
      minute: 420,
    );
    n.value = say(next);
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
    expect(words(t, 'stillLine'), '脂肪燃烧加快 · 10:57 完成');
    expect(words(t, 'stillNote'), '这一段脂肪释放加快，更多的能量来自脂肪。');
    final note = t.getRect(k('stillNote'));
    expect(note.left, greaterThanOrEqualTo(16));
    expect(note.right, lessThanOrEqualTo(393 - 16));
    await t.pump(MoonCloseUp.riseFor);
    await t.pump(const Duration(seconds: 1));
    expect(k('stillNote'), findsNothing, reason: 'the sentence has gone again');
    // the minute alone changing is not a new stage
    n.value = say(MoonStill(top: next.top, sub: next.sub, ring: next.ring, clock: '07:01', date: next.date, stage: next.stage, line: next.line, note: next.note, minute: 421));
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
    expect(words(t, 'stillClock'), '07:01');
    expect(k('stillNote'), findsNothing);
  });

  testWidgets('Reduce Motion: the line changes with no rise', (t) async {
    final n = await moon(t, zh: true, reduce: true, say: say(fasting));
    await open(t);
    n.value = say(const MoonStill(top: 'a', sub: 'b', ring: .75, clock: '07:00', date: 'c', stage: 'switch', line: '脂肪燃烧加快 · 10:57 完成', note: 'x', minute: 420));
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
    expect(words(t, 'stillLine'), '脂肪燃烧加快 · 10:57 完成');
    expect(k('stillNote'), findsNothing);
  });

  test('the words move a point or two with the minute and come back, so nothing stays on the same pixels for hours', () {
    final seen = <Offset>{};
    for (var m = 0; m < 1440; m++) {
      final d = MoonStill(top: '', clock: '', date: '', minute: m).drift;
      expect(d.dx.abs(), lessThanOrEqualTo(2));
      expect(d.dy.abs(), lessThanOrEqualTo(1));
      seen.add(d);
      final before = MoonStill(top: '', clock: '', date: '', minute: (m + 1439) % 1440).drift;
      if (m % 32 != 0) expect((d - before).distance, lessThanOrEqualTo(1.5), reason: 'minute $m: never a jump');
    }
    expect(seen.length, greaterThanOrEqualTo(8));
    expect(const MoonStill(top: '', clock: '', date: '', minute: 0).drift, Offset.zero);
  });

  testWidgets('the eating window: no ring, the next fast as a clock time; with no fast the pill is one line', (t) async {
    const eat = MoonStill(top: '白天 · 进食中', sub: '下次断食 18:30', clock: '13:05', date: '冬月十四 · 周二', minute: 785);
    final n = await moon(t, zh: true, say: say(eat));
    await open(t);
    expect(k('stillRing'), findsNothing);
    expect(words(t, 'stillSub'), '下次断食 18:30');
    expect(k('stillLine'), findsNothing);
    expect(k('stillSeal'), findsNothing);
    n.value = say(const MoonStill(top: '白天', clock: '13:05', date: '冬月十四 · 周二', line: '准备好了 · 16 小时计划', minute: 785));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(k('stillSub'), findsNothing);
    expect(t.getRect(k('moonPill')).height, 44);
    expect(words(t, 'stillLine'), '准备好了 · 16 小时计划');
    expect(k('stillSeal'), findsNothing);
  });

  testWidgets('Bluemoon\'s close-up is as it was: its own pill and time, the buttons stay, the screen is left alone', (t) async {
    await moon(t);
    await open(t);
    expect(k('moonTime'), findsOneWidget);
    expect(k('moonCap'), findsOneWidget);
    expect(k('stillClock'), findsNothing);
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

  group('what Today hands the clock', () {
    tearDown(() => editionOverride = null);

    testWidgets('a fast: hours fasted, the goal and how far, the stage and when it is complete', (t) async {
      await openFast(t, inH: 13.2);
      final s = still(t)!;
      expect(s.top, endsWith(' · 已断食 13 小时'));
      expect(s.sub, '目标 16 小时 · 已完成 82%');
      expect(s.ring, closeTo(13.2 / 16, .001));
      expect(s.clock, '09:10');
      expect(s.date, '${lunarOf('2027-01-10')!.name} · 周日');
      expect(s.stage, 'switch');
      expect(s.line, '脂肪燃烧加快 · 11:58 完成');
      expect(s.note, '这一段脂肪释放加快，更多的能量来自脂肪。');
      expect(s.minute, 9 * 60 + 10);
    });

    testWidgets('under an hour it says minutes; past the goal the ring is full and nothing counts on', (t) async {
      await openFast(t, inH: .5);
      expect(still(t)!.top, endsWith(' · 已断食 30 分钟'));
      expect(still(t)!.sub, '目标 16 小时 · 已完成 3%');
      expect(still(t)!.stage, 'digest');
      await t.pumpWidget(const SizedBox());
      await openFast(t, inH: 17.5);
      final s = still(t)!;
      expect(s.top, endsWith(' · 已断食 17 小时'));
      expect(s.sub, '目标 16 小时 · 已达成');
      expect(s.ring, 1);
      expect(s.stage, '', reason: 'no stage beyond the goal');
      expect(s.line, '达成于 07:40');
      expect(s.note, '');
    });

    testWidgets('Care mode: no stage, only when the fast is complete', (t) async {
      await openFast(t, care: true, goal: 13, inH: 9.5);
      final s = still(t)!;
      expect(s.stage, '');
      expect(s.note, '');
      expect(s.line, '12:40 完成');
      expect(s.sub, '目标 13 小时 · 已完成 73%');
    });

    testWidgets('the eating window: the next fast as a clock time, no ring; and Bluemoon gets none of it', (t) async {
      await openFast(t, inH: null, lastH: 3);
      final s = still(t)!;
      expect(s.top, endsWith(' · 进食中'));
      expect(RegExp(r'^下次断食 \d\d:\d\d$').hasMatch(s.sub), isTrue, reason: s.sub);
      expect(s.ring, isNull);
      expect(s.line, '');
      expect(s.stage, '');
      await t.pumpWidget(const SizedBox());
      editionOverride = null;
      await openFast(t, china: false, season: false);
      expect(t.widget<Orb>(k('orb')).closeUp!.value, isNotNull);
      expect(still(t), isNull);
    });

    testWidgets('on Today a tap on the moon opens the clock, and it closes again', (t) async {
      // the moon's shader and surface are read from the bundle for real; without them the moon is flat and opens nothing
      MoonCloseUp.reset();
      await t.runAsync(OrbAssets.load);
      await openFast(t, inH: 13.2);
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await step(t, 600);
      await t.tap(k('orb'));
      await step(t, 1500);
      expect(words(t, 'stillClock'), '09:10');
      expect(words(t, 'stillLine'), '脂肪燃烧加快 · 11:58 完成');
      expect(Device.awakeNow, isTrue);
      await t.tap(k('moonClose'));
      await step(t, 2000);
      expect(k('moonCloseUp'), findsNothing);
      expect(Device.awakeNow, isFalse);
      expect(t.takeException(), isNull);
    });
  });
}
