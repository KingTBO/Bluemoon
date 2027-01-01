// 轻伴's 「节后轻断季」, the three things that move (0.303.0; Tengbo, 2026-12-23), and the red envelope:
//
//  - Fireworks behind the moon when a fast is started while the moon is up ("在晚上 她们开始断食的时候 如果在月亮的时候
//    我们开始断食 然后 放烟火"), never by day.
//  - Gold leaf from behind the red sun when a fast reaches its goal by day ("白天放金箔 … 要很多 … 哗啦一下"), at that
//    second, or once and silently the first time Today shows after it (he picked "到点或之后第一次打开时"). Nothing at
//    a goal under the moon.
//  - The sheet that ends a fast that reached its goal is a red envelope, already open ("乙 升上来已经拆开吧 不过要写
//    节后轻断 第几天"), with a line of her own on four of the season's days only ("太多了 … 第一天 … 50% … 倒数第2天和
//    最后一天"). An early end keeps the plain sheet (it is never red).
//
// Only in the season with 节日外观 on, only in 轻伴, nothing with Reduce Motion, nothing that loops.
import 'dart:math' as math;

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/core/season.dart';
import 'package:fasting_app/screens/spring_end.dart';
import 'package:fasting_app/screens/today.dart' show TodayScreen, TodayState;
import 'package:fasting_app/state/season.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/sheet.dart' show Btn;
import 'package:fasting_app/ui/spring_look.dart';
import 'package:fasting_app/ui/spring_moment.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'me_test.dart' show k;
import 'qingban_today_test.dart' show openFast, step;

// Oslo on 10 January 2027: the sun is up at noon and long down at eight in the evening
final noon = DateTime(2027, 1, 10, 12), evening = DateTime(2027, 1, 10, 20);

TodayState today(WidgetTester t) => t.state<TodayState>(find.byType(TodayScreen));
SpringMomentLayerState layer(WidgetTester t) => t.state<SpringMomentLayerState>(find.byType(SpringMomentLayer));

Future<void> end(WidgetTester t) async {
  today(t).endFast();
  await step(t, 1600);
}

/// The backup that a start or an end asks for waits four seconds: the test waits it out before it ends.
Future<void> rest(WidgetTester t) => step(t, 4200);

void reduce(WidgetTester t) {
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

void main() {
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    SpringMoment.fire = SpringMoment.burst = true;
    SpringMoment.spray = false;
  });

  group('the sums', () {
    const disc = Offset(196.5, 286.75), r = 104.3;

    test('the same number for the same flake, every time, between 0 and 1', () {
      for (var i = 0; i < 3000; i++) {
        final v = SpringMoment.rnd(i);
        expect(v, inInclusiveRange(0, 1));
        expect(SpringMoment.rnd(i), v);
      }
    });

    test('three fireworks, one after the other, each gone in about two seconds and all of it in under three', () {
      expect(SpringMoment.shells.length, 3);
      expect(SpringMoment.fireFor, lessThanOrEqualTo(3.0), reason: 'short: it plays every evening of the season');
      int lit(double t) {
        var n = 0;
        for (var b = 0; b < 3; b++) {
          for (var i = 0; i < SpringMoment.sparks; i++) {
            if (SpringMoment.spark(b, i, 0, t, disc, r) != null) n++;
          }
        }
        return n;
      }

      expect(lit(.1), inInclusiveRange(40, SpringMoment.sparks), reason: 'only the first has opened');
      expect(lit(1.0), greaterThan(SpringMoment.sparks * 2), reason: 'all three are in the sky');
      expect(lit(SpringMoment.fireFor + .01), 0, reason: 'and then the sky is as it was');
      // a spark stays near where its shell opened: nothing crosses the page
      for (var b = 0; b < 3; b++) {
        final s = SpringMoment.shells[b], c = disc + Offset(s.dx * r, s.dy * r);
        for (var i = 0; i < SpringMoment.sparks; i++) {
          for (final t in [.2, .8, 1.5, 2.0]) {
            final p = SpringMoment.spark(b, i, 0, t + s.at, disc, r);
            if (p != null) expect((p.at - c).distance, lessThan(s.reach * r * 1.12 + 13 * t * t + 1), reason: 'shell $b spark $i at $t');
          }
        }
      }
      // each opens beside or above the moon, its middle off the disc
      for (final s in SpringMoment.shells) {
        expect(math.sqrt(s.dx * s.dx + s.dy * s.dy), greaterThan(1.3));
        expect(s.dy, lessThan(0), reason: 'above the middle of the moon, away from the card');
      }
    });

    test('the gold leaf is a lot, all at once, from the sun\'s edge, and gone in about three seconds', () {
      expect(SpringMoment.flakes, greaterThanOrEqualTo(400), reason: '"金箔太少了 我觉得要很多"');
      int air(double t) => [for (var i = 0; i < SpringMoment.flakes; i++) SpringMoment.flake(i, t, disc, r)].whereType<Object>().length;
      expect(air(.15), SpringMoment.flakes, reason: '"一下子": every flake is out within a sixth of a second');
      expect(air(1.0), SpringMoment.flakes);
      expect(air(SpringMoment.burstFor), 0);
      for (var i = 0; i < SpringMoment.flakes; i++) {
        final f = SpringMoment.flake(i, .13, disc, r)!;
        expect((f.at - disc).distance, greaterThan(r * .7), reason: 'flake $i leaves from the edge, not from the face');
        expect(f.s, inInclusiveRange(2, 5.6));
      }
      // they fly out all round the sun, not to one side
      var left = 0, up = 0;
      for (var i = 0; i < SpringMoment.flakes; i++) {
        final f = SpringMoment.flake(i, .5, disc, r)!;
        if (f.at.dx < disc.dx) left++;
        if (f.at.dy < disc.dy) up++;
      }
      expect(left, inInclusiveRange(150, 270));
      expect(up, inInclusiveRange(120, 270));
    });

    test('the gold from the envelope\'s seal goes up and out, comes down, and is gone in under three seconds', () {
      const from = Offset(196.5, 290);
      var above = 0;
      for (var i = 0; i < SpringMoment.sprayFlakes; i++) {
        final f = SpringMoment.sprayFlake(i, .35, from);
        if (f != null && f.at.dy < from.dy) above++;
      }
      expect(above, greaterThan(SpringMoment.sprayFlakes * .9));
      expect([for (var i = 0; i < SpringMoment.sprayFlakes; i++) SpringMoment.sprayFlake(i, SpringMoment.sprayFor, from)].whereType<Object>(), isEmpty);
    });

    test('her line breaks after its first sentence, and only there', () {
      for (final w in springWishes.values) {
        final two = SpringWish.broken(w).split('\n');
        expect(two.length, 2, reason: w);
        expect(two.join(), w);
        expect(two.first.endsWith('。'), isTrue);
        expect(two.every((l) => l.length >= 6), isTrue, reason: 'no stray character on a line of its own: $two');
      }
      expect(SpringWish.broken('只有一句。'), '只有一句。');
      expect(SpringWish.broken('没有句号'), '没有句号');
    });

    test('a line of her own on four days of the season and no other', () {
      expect({for (var d = 1; d <= 21; d++) d: springWish(d, 21)}..removeWhere((_, v) => v == null), {1: 'first', 11: 'half', 20: 'eve', 21: 'last'});
      expect(springWish(0, 21), isNull);
      expect(springWish(22, 21), isNull);
      expect(springWishes.keys, unorderedEquals(['first', 'half', 'eve', 'last']));
      for (final w in springWishes.values) {
        expect(w.runes.length, lessThanOrEqualTo(22), reason: 'short: $w');
        // they praise the day: no hours, no weight, no body, no "more"
        expect(w, isNot(matches(RegExp(r'[0-9]|小时|公斤|斤|瘦|脂|燃|坚持|再'))), reason: w);
      }
    });
  });

  group('fireworks at a Start under the moon', () {
    testWidgets('they play once, behind the moon, and are over in three seconds', (t) async {
      final s = await openFast(t, inH: null, lastH: 10, at: evening);
      expect(layer(t).playing, isNull);
      today(t).beginFast(s.plan);
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      expect(s.cur, isNotNull);
      expect(layer(t).playing, SpringShow.fire);
      final l = t.widget<SpringMomentLayer>(find.byType(SpringMomentLayer)), disc = t.getRect(k('orb'));
      expect((l.disc - disc.center).distance, lessThan(1.5), reason: 'the layer knows where the moon stands');
      expect(l.r, closeTo(disc.width * 84 / 236, .5));
      expect(l.floor, lessThanOrEqualTo(t.getRect(k('qbCard')).top + .5), reason: 'nothing is drawn over the card');
      await step(t, 3000);
      expect(layer(t).playing, isNull);
      expect(t.takeException(), isNull);
      await rest(t);
    });

    testWidgets('never by day', (t) async {
      final s = await openFast(t, inH: null, lastH: 10, at: noon);
      today(t).beginFast(s.plan);
      await step(t, 300);
      expect(s.cur, isNotNull);
      expect(layer(t).playing, isNull);
      expect(layer(t).waiting, isNull);
      await rest(t);
    });

    testWidgets('never with Reduce Motion, and not kept for later', (t) async {
      reduce(t);
      final s = await openFast(t, inH: null, lastH: 10, at: evening);
      today(t).beginFast(s.plan);
      await step(t, 300);
      expect(layer(t).playing, isNull);
      expect(layer(t).waiting, isNull);
      await rest(t);
    });

    testWidgets('its switch turns it off', (t) async {
      SpringMoment.fire = false;
      final s = await openFast(t, inH: null, lastH: 10, at: evening);
      today(t).beginFast(s.plan);
      await step(t, 300);
      expect(layer(t).playing, isNull);
      await rest(t);
    });

    testWidgets('not outside the season, and never in Bluemoon', (t) async {
      var s = await openFast(t, inH: null, lastH: 10, at: evening, season: false);
      // the layer stands ready in 轻伴 (a look turned on after the goal finds it), and draws and plays nothing
      Finder drawn() => find.byWidgetPredicate((w) => w is CustomPaint && w.painter is SpringMomentPainter);
      expect(drawn(), findsNothing);
      today(t).beginFast(s.plan);
      await step(t, 300);
      expect(drawn(), findsNothing);
      expect(layer(t).playing, isNull);
      expect(layer(t).waiting, isNull);
      expect(t.widget<SpringMomentLayer>(find.byType(SpringMomentLayer)).fire, 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      editionOverride = null;
      s = await openFast(t, inH: null, lastH: 3, at: evening, china: false, season: false, size: const Size(412, 915));
      expect(find.byType(SpringMomentLayer), findsNothing);
      await rest(t);
    });
  });

  group('gold leaf at a goal under the sun', () {
    testWidgets('at the second the goal comes, with Today open', (t) async {
      final s = await openFast(t, inH: 15.995, at: noon);
      expect(s.cur!.reached, isFalse);
      expect(layer(t).playing, isNull);
      await step(t, 30000);
      expect(s.cur!.reached, isTrue);
      await t.pump(const Duration(milliseconds: 100));
      expect(layer(t).playing, anyOf(SpringShow.burst, isNull));
      expect(t.widget<SpringMomentLayer>(find.byType(SpringMomentLayer)).burst, 1, reason: 'asked for once');
      expect(t.widget<SpringMomentLayer>(find.byType(SpringMomentLayer)).late, isFalse);
      await step(t, 4000);
      expect(layer(t).playing, isNull);
      await step(t, 60000);
      expect(t.widget<SpringMomentLayer>(find.byType(SpringMomentLayer)).burst, 1, reason: 'and never again in this fast');
    });

    testWidgets('once, a moment after Today shows, when the goal was passed while the app was closed', (t) async {
      final s = await openFast(t, inH: 17.5, at: noon, reached: false);
      expect(s.cur!.reached, isTrue, reason: 'Today has now seen it');
      final l = t.widget<SpringMomentLayer>(find.byType(SpringMomentLayer));
      expect(l.burst, 1);
      expect(l.late, isTrue, reason: 'it waits for the page to stand');
      await step(t, 5000);
      expect(layer(t).playing, isNull, reason: 'over');
      expect(t.widget<SpringMomentLayer>(find.byType(SpringMomentLayer)).burst, 1);
    });

    testWidgets('it plays while the page is in front', (t) async {
      await openFast(t, inH: 15.9999, at: noon);
      SpringShow? seen;
      for (var i = 0; i < 40 && seen == null; i++) {
        await t.pump(const Duration(milliseconds: 100));
        seen = layer(t).playing;
      }
      expect(seen, SpringShow.burst);
    });

    testWidgets('a fast that was already seen past its goal does not throw gold again', (t) async {
      await openFast(t, inH: 17.5, at: noon);
      expect(t.widget<SpringMomentLayer>(find.byType(SpringMomentLayer)).burst, 0);
      expect(layer(t).playing, isNull);
    });

    // Tengbo, 2026-12-29: "如果在目标之后才打开节日主题 就留到打开之后的第一次"
    for (final how in ['节日外观 turned on in Me', 'the season itself begins']) {
      testWidgets('a goal passed in the everyday look keeps its gold until Today first shows the season ($how)', (t) async {
        final s = await openFast(t, inH: 17.5, at: noon, reached: false, season: how != 'the season itself begins');
        if (how == '节日外观 turned on in Me') {
          // the goal was seen with the look off
          s.cur!.reached = s.cur!.gold = false;
          s.setFestive(false);
          await step(t, 400);
        }
        expect(s.cur!.reached, isTrue, reason: 'Today has seen the goal');
        expect(s.cur!.gold, isFalse, reason: 'and its gold is still to come');
        final before = find.byType(SpringMomentLayer).evaluate().isEmpty ? 0 : t.widget<SpringMomentLayer>(find.byType(SpringMomentLayer)).burst;
        how == '节日外观 turned on in Me' ? s.setFestive(true) : s.setSpringPreview(5, Now.ms());
        SpringShow? seen;
        for (var i = 0; i < 20 && seen == null; i++) {
          await t.pump(const Duration(milliseconds: 100));
          seen = find.byType(SpringMomentLayer).evaluate().isEmpty ? null : layer(t).playing;
        }
        expect(seen, SpringShow.burst, reason: 'it plays now');
        final l = t.widget<SpringMomentLayer>(find.byType(SpringMomentLayer));
        expect(l.burst, before + 1);
        expect(l.late, isTrue, reason: 'without the goal\'s sound, a moment after the page stands');
        await step(t, 4500);
        expect(layer(t).playing, isNull);
        // off and on again: it was this goal's one time
        s.setFestive(false);
        await step(t, 400);
        s.setFestive(true);
        await step(t, 400);
        expect(t.widget<SpringMomentLayer>(find.byType(SpringMomentLayer)).burst, before + 1);
        expect(layer(t).playing, isNull);
      });
    }

    testWidgets('turned on under the moon: nothing, and it is not kept for the morning', (t) async {
      final s = await openFast(t, inH: 17.5, at: evening, reached: true, gold: false);
      expect(s.cur!.gold, isTrue);
      expect(t.widget<SpringMomentLayer>(find.byType(SpringMomentLayer)).burst, 0);
      expect(layer(t).playing, isNull);
    });

    testWidgets('a start moved back past the goal has its gold too', (t) async {
      final s = await openFast(t, inH: 14, at: noon);
      expect(layer(t).playing, isNull);
      expect(s.editStart(s.cur!.start - 3 * H, Now.ms()), isNull);
      await step(t, 100);
      expect(s.cur!.gold, isTrue);
      expect(t.widget<SpringMomentLayer>(find.byType(SpringMomentLayer)).burst, 1);
      expect(t.widget<SpringMomentLayer>(find.byType(SpringMomentLayer)).late, isTrue);
      await rest(t);
    });

    testWidgets('a goal moved further away has a moment of its own again', (t) async {
      final s = await openFast(t, inH: 16.5, at: noon);
      expect(s.cur!.gold, isTrue);
      s.choosePlan('18', Now.ms());
      await step(t, 400);
      expect(s.cur!.gold, isFalse);
      expect(layer(t).playing, isNull);
      await rest(t);
    });

    test('the running fast remembers it when the app closes, and an old one has none', () {
      final c = CurFast(start: 1, goalH: 16, planId: '16', reached: true, gold: true);
      expect(CurFast.fromJson(c.toJson()).gold, isTrue);
      expect(CurFast.fromJson({'start': 1, 'goalH': 16, 'planId': '16', 'reached': true}).gold, isFalse);
      expect(CurFast(start: 1, goalH: 16, planId: '16').toJson().containsKey('gold'), isFalse);
    });

    testWidgets('nothing at a goal under the moon', (t) async {
      final s = await openFast(t, inH: 15.9999, at: evening);
      await step(t, 4000);
      expect(s.cur!.reached, isTrue);
      final l = t.widget<SpringMomentLayer>(find.byType(SpringMomentLayer));
      expect(l.burst, 0);
      expect(l.fire, 0);
      expect(layer(t).playing, isNull);
    });

    testWidgets('never with Reduce Motion', (t) async {
      reduce(t);
      await openFast(t, inH: 17.5, at: noon, reached: false);
      expect(layer(t).playing, isNull);
      expect(layer(t).waiting, isNull);
    });
  });

  group('the red envelope', () {
    testWidgets('a fast that reached its goal ends in it: the flap, the day of the season, the seal, the same summary', (t) async {
      await openFast(t, inH: 16.2, at: noon);
      await end(t);
      expect(find.byType(SpringEnvelopeTop), findsOneWidget);
      expect(t.widget<Text>(k('envDay')).data, '节后轻断 · 第 5 天');
      expect(find.descendant(of: k('envSeal'), matching: find.text('福')), findsOneWidget);
      expect(find.text('断食已保存'), findsOneWidget);
      expect(find.text('你的 16小时目标，达成了'), findsOneWidget);
      expect(find.text('感觉怎么样？'), findsOneWidget);
      expect(k('envWish'), findsNothing, reason: 'day 5 has no line: four days have one');
      final go = t.widget<Btn>(find.widgetWithText(Btn, '开始进食窗口'));
      expect(go.fill, SpringColors.seal, reason: 'the button is the envelope\'s red, not the everyday yellow');
      // the paper under the flap
      final frame = t.widget<Container>(k('sheetFrame'));
      expect((frame.decoration as BoxDecoration).color, const Color(0xFFFBF6EC));
      expect(t.takeException(), isNull);
      await rest(t);
    });

    testWidgets('the app ships without the gold from the seal: the envelope rises and stands still', (t) async {
      expect(SpringMoment.spray, isFalse, reason: 'Tengbo took it out, 2026-12-23: the sun has had its gold');
      await openFast(t, inH: 16.2, at: noon);
      today(t).endFast();
      for (var i = 0; i < 8; i++) {
        await step(t, 400);
        expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is SpringSprayPainter), findsNothing);
        final top = find.byType(SpringEnvelopeTop);
        if (top.evaluate().isNotEmpty) expect(t.state<SpringEnvelopeTopState>(top).flying, isFalse);
      }
      expect(find.byType(SpringEnvelopeTop), findsOneWidget);
      expect(t.getSize(k('envSeal')), const Size.square(SpringEnvelope.seal), reason: 'the seal does not swell either');
      expect(t.takeException(), isNull);
      await rest(t);
    });

    testWidgets('with its switch on, the gold leaves the seal once the sheet stands, and the button closes it', (t) async {
      SpringMoment.spray = true;
      await openFast(t, inH: 16.2, at: noon);
      today(t).endFast();
      await step(t, 1500);
      final top = t.state<SpringEnvelopeTopState>(find.byType(SpringEnvelopeTop));
      expect(top.flying, isTrue);
      await step(t, 3200);
      expect(top.flying, isFalse);
      await t.tap(find.text('开始进食窗口'));
      await step(t, 800);
      expect(find.byType(SpringEnvelopeTop), findsNothing);
      expect(t.takeException(), isNull);
      await rest(t);
    });

    testWidgets('with its switch on, closed while the gold is in the air: nothing is left behind', (t) async {
      SpringMoment.spray = true;
      await openFast(t, inH: 16.2, at: noon);
      today(t).endFast();
      await step(t, 1500);
      expect(t.state<SpringEnvelopeTopState>(find.byType(SpringEnvelopeTop)).flying, isTrue);
      await t.tap(find.text('开始进食窗口'));
      await step(t, 1200);
      expect(find.byType(SpringEnvelopeTop), findsNothing);
      expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is SpringSprayPainter), findsNothing);
      expect(t.takeException(), isNull);
      await rest(t);
    });

    testWidgets('with Reduce Motion it is there and nothing flies, switch on or off', (t) async {
      SpringMoment.spray = true;
      reduce(t);
      await openFast(t, inH: 16.2, at: noon);
      await end(t);
      expect(find.byType(SpringEnvelopeTop), findsOneWidget);
      expect(t.state<SpringEnvelopeTopState>(find.byType(SpringEnvelopeTop)).flying, isFalse);
      expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is SpringSprayPainter), findsNothing);
      await rest(t);
    });

    for (final (day, key) in [(1, 'first'), (11, 'half'), (20, 'eve'), (21, 'last')]) {
      testWidgets('day $day has her line', (t) async {
        final s = await openFast(t, inH: 16.2, at: noon);
        s.setSpringPreview(day, Now.ms());
        await step(t, 300);
        await end(t);
        expect(t.widget<Text>(k('envDay')).data, '节后轻断 · 第 $day 天');
        // one line where it fits; where it does not, two, broken after its first sentence and nowhere else
        final said = t.widget<Text>(k('envWish')).data!;
        expect(said.replaceAll('\n', ''), '「${springWishes[key]}」');
        expect(said, anyOf('「${springWishes[key]}」', '「${SpringWish.broken(springWishes[key]!)}」'));
        expect(t.getSize(k('envWish')).height, closeTo(17 * 1.45 * said.split('\n').length, 1), reason: 'no line of it wraps by itself');
        expect(t.takeException(), isNull);
        await rest(t);
      });
    }

    testWidgets('an early end keeps the plain sheet: it is never red', (t) async {
      await openFast(t, inH: 9, at: noon);
      await end(t);
      expect(find.text('提前结束'), findsOneWidget);
      expect(find.byType(SpringEnvelopeTop), findsNothing);
      // ink since 0.315.0 (the yellow before): the page's own colour, and never the envelope's red
      final go = t.widget<Btn>(find.widgetWithText(Btn, '开始进食窗口'));
      expect(go.fill, Palette(false).label);
      expect(go.ink, Palette(false).bg);
      expect(k('endMark'), findsNothing, reason: 'no mark for a goal not reached');
      expect((t.widget<Container>(k('sheetFrame')).decoration as BoxDecoration).color, Palette(false).bg, reason: 'the plain sheet');
      await rest(t);
    });

    // 0.315.0, with the line of time in "Your last fast" (Tengbo, 2026-12-25, picked "乙 一条时间线"): the sheet that ends a
    // fast speaks the same way, ink where the yellow was and "Edit times" one quiet line
    for (final (china, dark) in [(true, false), (true, true), (false, false), (false, true)]) {
      testWidgets('outside the envelope the sheet is in ink: the mark, the button, a quiet "Edit times" (${china ? '轻伴' : 'Bluemoon'}${dark ? ', dark' : ''})', (t) async {
        await openFast(t, inH: 16.2, at: noon, china: china, season: false, dark: dark);
        await end(t);
        final pal = Palette(dark);
        expect(find.byType(SpringEnvelopeTop), findsNothing);
        expect((t.widget<Container>(k('endMark')).decoration as BoxDecoration).color, pal.label);
        final line = find.text(china ? '你的 16小时目标，达成了' : 'Your 16 h goal, reached');
        expect(t.widget<Text>(line).style!.color, pal.label, reason: 'the goal line in full ink beside its mark');
        expect(t.getRect(k('endMark')).center.dy, closeTo(t.getRect(line).center.dy, 1.5));
        expect(t.getRect(k('endMark')).left, 16);
        final go = t.widget<Btn>(k('endGo'));
        expect(go.fill, pal.label);
        expect(go.ink, pal.bg);
        expect(t.getSize(k('endGo')).height, greaterThanOrEqualTo(44));
        final edit = t.widget<Btn>(k('endEdit'));
        expect(edit.quiet, isTrue);
        expect(t.getSize(k('endEdit')).height, greaterThanOrEqualTo(44));
        expect(t.getRect(k('endEdit')).top, greaterThanOrEqualTo(t.getRect(k('endGo')).bottom));
        expect(t.takeException(), isNull);
        await rest(t);
      });
    }

    testWidgets('in the envelope only "Edit times" changed: the quiet goal line and the red button are as they were', (t) async {
      await openFast(t, inH: 16.2, at: noon);
      await end(t);
      expect(find.byType(SpringEnvelopeTop), findsOneWidget);
      expect(k('endMark'), findsNothing);
      expect(t.widget<Text>(find.text('你的 16小时目标，达成了')).style!.fontWeight, FontWeight.w500);
      expect(t.widget<Btn>(k('endGo')).fill, SpringColors.seal);
      expect(t.widget<Btn>(k('endEdit')).quiet, isTrue);
      await rest(t);
    });

    testWidgets('not outside the season, not with 节日外观 off, never in Bluemoon', (t) async {
      await openFast(t, inH: 16.2, at: noon, season: false);
      await end(t);
      expect(find.text('断食已保存'), findsOneWidget);
      expect(find.byType(SpringEnvelopeTop), findsNothing);
      await t.pumpWidget(const SizedBox());

      final s = await openFast(t, inH: 16.2, at: noon);
      s.setFestive(false);
      await step(t, 300);
      await end(t);
      expect(find.byType(SpringEnvelopeTop), findsNothing);
      s.setFestive(true);
      await t.pumpWidget(const SizedBox());

      editionOverride = null;
      await openFast(t, inH: 16.2, at: noon, china: false, season: false, size: const Size(412, 915));
      await end(t);
      expect(find.text('Fast saved'), findsOneWidget);
      expect(find.byType(SpringEnvelopeTop), findsNothing);
      await rest(t);
    });

    for (final size in const [Size(360, 780), Size(393, 852), Size(412, 915), Size(430, 932), Size(375, 667)]) {
      for (final dark in [false, true]) {
        testWidgets('it is laid out right at ${size.width.round()} x ${size.height.round()}${dark ? ', dark' : ''}', (t) async {
          final s = await openFast(t, inH: 16.2, at: noon, size: size, dark: dark);
          s.setSpringPreview(21, Now.ms()); // the longest of her lines
          await step(t, 300);
          await end(t);
          await step(t, 3200);
          final frame = t.getRect(k('sheetFrame')), day = t.getRect(k('envDay')), wish = t.getRect(k('envWish'));
          final seal = t.getRect(k('envSeal'));
          final go = t.getRect(find.widgetWithText(Btn, '开始进食窗口'));
          expect(frame.bottom, size.height);
          expect(frame.height, lessThanOrEqualTo(size.height * .92 + .5));
          // the day stands on the flap, in the middle, above the seal; the seal in the middle on the flap's tip
          expect(day.center.dx, closeTo(size.width / 2, 1));
          expect(day.top, greaterThan(frame.top + 13), reason: 'under the handle');
          expect(day.bottom, lessThan(seal.top));
          expect(seal.center.dx, closeTo(size.width / 2, .5));
          expect(seal.size, const Size(SpringEnvelope.seal, SpringEnvelope.seal));
          expect(seal.center.dy - frame.top, closeTo(SpringEnvelope.sealAt, .5));
          // the summary begins clear of the seal, 16 points from the sides
          final saved = t.getRect(find.text('断食已保存'));
          expect(saved.top, greaterThanOrEqualTo(seal.bottom + 8));
          expect(saved.left, 16);
          expect(wish.left, 16);
          expect(wish.right, lessThanOrEqualTo(size.width - 16));
          expect(wish.height, lessThanOrEqualTo(17 * 1.45 * 2 + 1), reason: 'two lines at most');
          expect(go.height, greaterThanOrEqualTo(44));
          expect(t.widget<Btn>(find.widgetWithText(Btn, '开始进食窗口')).fill, SpringEnvelope.ink(dark));
          expect((t.widget<Container>(k('sheetFrame')).decoration as BoxDecoration).color, SpringEnvelope.look(dark).bg);
          expect(t.takeException(), isNull);
          await rest(t);
        });
      }
    }
  });
}
