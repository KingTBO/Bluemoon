// 轻伴's pill at the top left of Today (0.301.0; Tengbo, 2026-12-22, of 「深夜 · 日出 06:36」: "有点多余 … 阐明的过多了。
// 我们有多样的东西去阐明一件事情", picked "乙 地点加日出" from real pages): the sky and the disc already say that it is
// night, so the pill names where this sky is and its next turn, 「商丘 · 日出 06:53」, with no info sign. A tap opens the
// same sheet. While a fast runs it says only how long she has fasted, 「已断食 9 小时」 (0.321.0, alone since 0.331.0), and a
// tap opens it into a small window that says it to the minute with the share of the goal (0.334.0).
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'qingban_today_test.dart' show openFast, k, words, step;

const shangqiu = Place('here', lat: 34.41, lon: 115.65);
const desert = Place('here', lat: 39.0, lon: 83.0); // the Taklamakan: no listed city within reach
const hohhot = Place('pick', en: 'Hohhot', zh: '呼和浩特', lat: 40.84, lon: 111.75);

/// The window's first line: the pill's own words and the minutes.
String top(WidgetTester t) => words(t, 'fastedTop') + words(t, 'fastedRest');

void main() {
  // the pills are measured in the app's own letters: the tests' font draws every digit as wide as it is tall (104 pt for
  // 「日落 17:24」, about 62 on a phone), and with 「16小时模式」 on the right the room is too tight to guess
  setUpAll(() async {
    final f = FontLoader(kFont)..addFont(rootBundle.load('assets/fonts/InstrumentSans-Regular.ttf'));
    await f.load();
  });
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
  });

  test('the place as one word: the city, a picked city, the time zone, and nothing where no city is near', () {
    expect(placeWord(shangqiu, true), '商丘');
    expect(placeWord(shangqiu, false), 'Shangqiu');
    expect(placeWord(desert, true), '', reason: '"当前位置" names no place');
    expect(placeName(desert, true), '当前位置', reason: 'Me and the sheets keep their words');
    expect(placeWord(hohhot, true), '呼和浩特');
    final zone = deviceZoneName;
    addTearDown(() => deviceZoneName = zone);
    deviceZoneName = 'Asia/Shanghai';
    expect(placeWord(Place.zoneOnly, true), '上海', reason: 'not shared: the city the sky is worked out for');
    for (final z in ['UTC', 'Etc/GMT-8', 'GMT']) {
      deviceZoneName = z;
      expect(placeWord(Place.zoneOnly, true), '', reason: '$z is no place');
    }
  });

  // The tests' clock is Oslo's, so 商丘's sun is up in Oslo's small hours (about 00:24 to 10:10 on this day).
  testWidgets('by day the pill says the place and the clock time of the sunset, and not the sky', (t) async {
    await openFast(t, at: DateTime(2027, 1, 10, 3, 0), inH: null, lastH: 20, season: false, place: shangqiu);
    expect(words(t, 'navName'), '商丘');
    expect(words(t, 'navTurn'), matches(RegExp(r'^日落 \d\d:\d\d$')), reason: 'a clock time, never a countdown');
    expect(k('navInfo'), findsNothing);
    for (final sky in skies) {
      expect(find.descendant(of: k('navSky'), matching: find.text(sky.zh)), findsNothing, reason: '${sky.zh} is said by the sky itself');
    }
    expect(find.bySemanticsLabel(RegExp(r'^商丘, 日落 \d\d:\d\d\. 打开说明。$')), findsOneWidget);
  });

  testWidgets('at night it is the sunrise, and a tap opens the sheet, whose line names the place too', (t) async {
    await openFast(t, at: DateTime(2027, 1, 10, 22, 0), inH: null, lastH: 20, season: false, place: shangqiu);
    expect(words(t, 'navName'), '商丘');
    expect(words(t, 'navTurn'), matches(RegExp(r'^日出 \d\d:\d\d$')));
    await t.tap(k('navSky'));
    await step(t, 800);
    expect(find.text('月亮和太阳'), findsOneWidget);
    expect(find.text('顶部写的是商丘下一次日出或日落的时间，不是你的断食时间。'), findsOneWidget);
  });

  testWidgets('where no city is near, the turn stands alone: never 当前位置 beside a time', (t) async {
    await openFast(t, at: DateTime(2027, 1, 10, 12, 0), inH: null, lastH: 20, season: false, place: desert);
    expect(k('navName'), findsNothing);
    expect(find.text('当前位置'), findsNothing);
    expect(words(t, 'navTurn'), startsWith('日落 '));
    expect(find.bySemanticsLabel(RegExp(r'^日落 \d\d:\d\d\. 打开说明。$')), findsOneWidget);
    expect(find.text(' · '), findsNothing, reason: 'nothing to part the time from');
    expect(t.getSize(k('navSky')).height, greaterThanOrEqualTo(44));
    await t.tap(k('navSky'));
    await step(t, 800);
    expect(find.text('顶部写的是下一次日出或日落的时间，不是你的断食时间。'), findsOneWidget);
  });

  testWidgets('without a shared location it names the city the sky is worked out for', (t) async {
    await openFast(t, at: DateTime(2027, 1, 10, 12, 0), inH: null, lastH: 20, season: false, place: Place.zoneOnly);
    expect(words(t, 'navName'), '奥斯陆', reason: "the tests' phone is in Oslo's zone");
  });

  for (final size in const [Size(360, 760), Size(375, 667), Size(393, 852), Size(430, 932)]) {
    for (final look in const ['day', 'dark', 'season']) {
      for (final running in const [true, false]) {
        testWidgets('${running ? 'the hours fasted fit' : 'a five-character city fits'} beside the plan at ${size.width.round()} wide ($look), 16 pt from the edge', (t) async {
          await openFast(t,
              at: DateTime(2027, 1, 10, look == 'dark' ? 22 : 12, 0),
              inH: running ? 13.2 : null,
              lastH: 20,
              season: look == 'season',
              dark: look == 'dark',
              size: size,
              place: hohhot);
          expect(t.takeException(), isNull);
          final pill = t.getRect(k('navSky')), plan = t.getRect(k('navPlan'));
          expect(pill.left, closeTo(16, .5));
          expect(pill.height, closeTo(44, .5));
          expect(pill.height, closeTo(plan.height, .5));
          expect(pill.right, lessThanOrEqualTo(plan.left - 12 + .5));
          // 轻伴 says 「16小时模式」 since 0.321.0 (Tengbo, 2026-12-27), and both pills are still whole
          expect(find.descendant(of: k('navPlan'), matching: find.text('16小时模式')), findsOneWidget);
          for (final key in running ? const ['navFasted'] : const ['navName', 'navTurn']) {
            expect(t.renderObject<RenderParagraph>(k(key)).didExceedMaxLines, isFalse, reason: '$key is whole');
          }
          if (running) {
            expect(words(t, 'navFasted'), '已断食 13 小时');
            final say = t.getRect(k('navFasted'));
            expect(say.center.dy, closeTo(pill.center.dy, .5));
            expect(say.width, closeTo(t.getSize(k('navFasted')).width, .5), reason: 'at the usual text size it has not had to shrink');
          } else {
            expect(words(t, 'navName'), '呼和浩特');
          }
        });
      }
    }
  }

  // 0.321.0 (Tengbo, 2026-12-27: "还不够清楚对于 时间 … 最好能让人知道 就是已经断了多少时间"); the place and the turn under it
  // went in 0.331.0 (2026-12-28: "下面的location和日出日落 有点太拥挤了 还是把下面的location和日出日落给去掉吧")
  group('while a fast runs the pill says how long she has fasted, and only that', () {
    final noon = DateTime(2027, 1, 10, 12, 0);
    testWidgets('whole hours, minutes in the first hour, and on past the goal without a word on it', (t) async {
      for (final (h, say) in const [(.5, '已断食 30 分钟'), (1.0, '已断食 1 小时'), (9.9, '已断食 9 小时'), (17.2, '已断食 17 小时')]) {
        await openFast(t, at: noon, inH: h, season: false, place: shangqiu);
        expect(words(t, 'navFasted'), say);
        expect(k('navName'), findsNothing);
        expect(k('navTurn'), findsNothing);
        expect(find.textContaining('商丘'), findsNothing);
        expect(find.textContaining(RegExp('日[出落]')), findsNothing);
        expect(find.bySemanticsLabel('$say. 打开进度。'), findsOneWidget);
        expect(t.getSize(k('navSky')).height, closeTo(44, .5), reason: 'as tall as before');
        await t.pumpWidget(const SizedBox());
      }
    });

    // Tengbo, 2026-12-28, of the sheet 月亮和太阳 behind it: "打开之后现在是日落的日出的时间其实不是很对 … 它就一个窗口，就告诉你是这样子"
    testWidgets('a tap opens a small window where the pill stands: the hours to the minute and the share of the goal, and no more', (t) async {
      for (final (h, goal, say, sub) in const [
        (.3, 16, '已断食 18 分钟', '已完成 1%'),
        (9.4, 16, '已断食 9 小时 24 分', '已完成 58%'),
        (17.5, 16, '已断食 17 小时 30 分', '已达成'),
        (33.2, 36, '已断食 33 小时 12 分', '已完成 92%'),
      ]) {
        await openFast(t, at: noon, inH: h, goal: goal, season: false, place: shangqiu);
        final pill = t.getRect(k('navSky'));
        await t.tap(k('navSky'));
        await step(t, 600);
        expect(top(t), say);
        expect(words(t, 'fastedSub'), sub);
        expect(find.bySemanticsLabel('$say，$sub'), findsOneWidget);
        expect(find.text('月亮和太阳'), findsNothing);
        final w = t.getRect(k('fastedWindow'));
        expect(w.topLeft, offsetMoreOrLessEquals(pill.topLeft, epsilon: .5));
        expect(find.descendant(of: k('fastedWindow'), matching: find.byType(Text)), findsNWidgets(3), reason: 'the words of the pill, the minutes and the share: no goal hours, no name of the sky');
        await t.tapAt(const Offset(200, 700));
        await step(t, 600);
        expect(k('fastedWindow'), findsNothing);
        expect(words(t, 'navFasted'), startsWith('已断食'));
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('it goes on with the minute, a tap on it closes it, and it goes when the fast ends', (t) async {
      final s = await openFast(t, at: noon, inH: 9.4, season: false, place: shangqiu);
      await t.tap(k('navSky'));
      await step(t, 600);
      expect(top(t), '已断食 9 小时 24 分');
      await t.pump(const Duration(seconds: 61));
      await t.pump();
      expect(top(t), '已断食 9 小时 25 分');
      await t.tap(k('fastedWindow'));
      await step(t, 600);
      expect(k('fastedWindow'), findsNothing);
      await t.tap(k('navSky'));
      await step(t, 600);
      expect(k('fastedWindow'), findsOneWidget);
      s.cur = null;
      s.refresh();
      await step(t, 2200);
      expect(k('fastedWindow'), findsNothing);
      expect(t.takeException(), isNull);
    });

    // Tengbo, 2026-12-29, of 0.334.0: "这个小窗口 的动画效果看着有点卡卡的 尤其是从大窗口退回到小窗口的时候". It stood still for 200 ms of
    // the 360 and then was gone at once; and one frame had neither the window nor the pill
    testWidgets('it grows out of the pill and goes back into it: it moves on every frame, never jumps, and one of the two is always there', (t) async {
      await openFast(t, at: noon, inH: 9.4, season: false, place: shangqiu);
      final pill = t.getRect(k('navSky')), hours = t.getRect(k('navFasted'));
      bool pillShown() => t.widget<Visibility>(find.ancestor(of: k('navSky'), matching: find.byType(Visibility)).first).visible;
      Future<List<Rect>> frames() async {
        final out = <Rect>[];
        for (var i = 0; i < 60; i++) {
          final open = t.any(k('fastedWindow'));
          expect(open, isNot(pillShown()), reason: 'frame $i: the window or the pill, never both and never neither');
          if (open) out.add(t.getRect(k('fastedWindow')));
          await t.pump(const Duration(milliseconds: 16));
        }
        return out;
      }

      void smooth(List<Rect> way, {required bool out}) {
        final far = (way.last.width - way.first.width).abs();
        expect(far, greaterThan(40));
        // it is on its way by the third frame, and half of it is done by a third of a second
        expect((way[3].width - way.first.width).abs(), greaterThan(far * .04), reason: 'it answers at once');
        final half = way.indexWhere((r) => (r.width - way.first.width).abs() > far / 2);
        expect(half, inInclusiveRange(3, 12));
        for (var i = 1; i < way.length; i++) {
          final d = (way[i].width - way[i - 1].width) * (out ? 1 : -1);
          expect(d, greaterThanOrEqualTo(-.01), reason: 'frame $i goes back');
          expect(d, lessThan(far * .2), reason: 'frame $i jumps');
        }
      }

      await t.tap(k('navSky'));
      await t.pump();
      // it begins as the pill, to the point, and so do its words
      expect(rectMoreOrLessEquals(pill, epsilon: .6).matches(t.getRect(k('fastedWindow')), {}), isTrue);
      expect(rectMoreOrLessEquals(hours, epsilon: .6).matches(t.getRect(k('fastedTop')), {}), isTrue);
      final way = await frames();
      smooth(way, out: true);
      await t.tapAt(const Offset(200, 700));
      await t.pump();
      final back = await frames();
      smooth(back, out: false);
      expect(rectMoreOrLessEquals(pill, epsilon: .6).matches(back.last, {}), isTrue, reason: 'it ends as the pill: ${back.last} $pill');
      expect(back.length, lessThan(32), reason: 'and is out of the way within half a second');
      expect(pillShown(), isTrue);
    });

    testWidgets('a tap while it still opens turns it round without a jump', (t) async {
      await openFast(t, at: noon, inH: 9.4, season: false, place: shangqiu);
      await t.tap(k('navSky'));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      var w = t.getRect(k('fastedWindow')).width;
      await t.tapAt(const Offset(200, 700));
      for (var i = 0; i < 50 && t.any(k('fastedWindow')); i++) {
        final n = t.getRect(k('fastedWindow')).width;
        expect((n - w).abs(), lessThan(18), reason: 'frame $i');
        w = n;
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(k('fastedWindow'), findsNothing);
      expect(k('navFasted'), findsOneWidget);
    });

    for (final size in const [Size(360, 760), Size(375, 667), Size(393, 852), Size(430, 932)]) {
      for (final scale in const [1.0, 1.6]) {
        testWidgets('it fits at ${size.width.round()} wide, text × $scale: clear of the plan, nothing cut, with Reduce Motion too', (t) async {
          t.platformDispatcher.textScaleFactorTestValue = scale;
          t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: scale > 1);
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
          await openFast(t, at: noon, inH: 33.7, goal: 36, season: false, size: size, place: shangqiu);
          await t.tap(k('navSky'));
          await step(t, 600);
          final w = t.getRect(k('fastedWindow')), plan = t.getRect(k('navPlan'));
          expect(w.left, closeTo(16, .5));
          expect(w.right, lessThanOrEqualTo(plan.left - 8 + .5));
          expect(w.height, inInclusiveRange(44, 100));
          for (final key in const ['fastedTop', 'fastedRest', 'fastedSub']) {
            expect(t.renderObject<RenderParagraph>(k(key)).didExceedMaxLines, isFalse);
            final r = t.getRect(k(key));
            expect(r.right, lessThanOrEqualTo(w.right - 12));
          }
          expect(t.takeException(), isNull);
        });
      }
    }

    testWidgets('it is said once: the middle of the card is what is left, and a tap does not turn it', (t) async {
      final s = await openFast(t, at: noon, inH: 9.2, season: false, place: shangqiu);
      expect(find.text('还剩'), findsOneWidget);
      await t.tap(k('qbMid'), warnIfMissed: false);
      await step(t, 300);
      expect(find.text('还剩'), findsOneWidget);
      expect(s.showElapsed, isFalse);
      expect(find.textContaining('已断食'), findsOneWidget);
    });

    testWidgets('an old choice to see the elapsed time in the card does not say it twice', (t) async {
      final s = await openFast(t, at: noon, inH: 9.2, season: false, place: shangqiu);
      s.showElapsed = true;
      s.refresh();
      await step(t, 300);
      expect(find.text('还剩'), findsOneWidget);
      expect(find.textContaining('已断食'), findsOneWidget);
    });

    testWidgets('Care mode has it on the card, so the pill keeps the place', (t) async {
      await openFast(t, at: noon, care: true, season: false, place: shangqiu);
      expect(k('navFasted'), findsNothing);
      expect(words(t, 'navName'), '商丘');
      expect(find.textContaining('已断食'), findsOneWidget);
      await t.tap(k('navSky'));
      await step(t, 800);
      expect(find.text('顶部写的是商丘下一次日出或日落的时间，不是你的断食时间。'), findsOneWidget);
    });

    testWidgets('Bluemoon says it in the pill too since 0.340.0: whole hours, and a tap opens the minutes and the share', (t) async {
      await openFast(t, at: noon, china: false, season: false, place: shangqiu);
      expect(words(t, 'navFasted'), 'Fasted 13 h');
      expect(k('navName'), findsNothing);
      expect(find.text('Left'), findsOneWidget, reason: 'the card says what is left, once');
      final handle = t.ensureSemantics();
      expect(find.bySemanticsLabel('Fasted 13 h. Opens your progress.'), findsOneWidget);
      await t.tap(k('navSky'));
      await step(t, 800);
      expect(top(t), matches(RegExp(r'^Fasted 13 h \d+ m$')));
      expect(words(t, 'fastedSub'), matches(RegExp(r'^\d+% done$')));
      expect(find.text('Moon and sun'), findsNothing);
      expect(find.textContaining('已'), findsNothing);
      expect(t.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('Bluemoon in Care mode has it on the card, so the pill keeps the place', (t) async {
      await openFast(t, at: noon, china: false, care: true, season: false, place: shangqiu);
      expect(k('navFasted'), findsNothing);
      expect(words(t, 'navName'), 'Shangqiu');
    });
  });

  for (final running in const [true, false]) {
    testWidgets('with large text the pill gives way without overflowing (${running ? 'a fast runs' : 'no fast'})', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await openFast(t, at: DateTime(2027, 1, 10, 12, 0), inH: running ? 13.2 : null, lastH: 20, season: false, size: const Size(360, 760), place: hohhot);
      expect(t.takeException(), isNull);
      expect(t.getRect(k('navSky')).right, lessThanOrEqualTo(t.getRect(k('navPlan')).left - 12 + .5));
      final key = running ? 'navFasted' : 'navTurn';
      expect(words(t, key), running ? '已断食 13 小时' : matches(RegExp(r'^日[出落] \d\d:\d\d$')));
      // without a fast the pill is as it was: with a four-character city at this size its clock time gives way
      if (running) expect(t.renderObject<RenderParagraph>(k(key)).didExceedMaxLines, isFalse);
      expect(t.getSize(k('navSky')).height, lessThanOrEqualTo(46), reason: 'it stays inside the bar over the sky');
    });
  }

  testWidgets('Bluemoon\'s pill names the place too (0.311.0), with the next turn in English', (t) async {
    await openFast(t, at: DateTime(2027, 1, 10, 12, 0), inH: null, lastH: 20, china: false, season: false, place: shangqiu);
    expect(words(t, 'navName'), 'Shangqiu');
    expect(skies.map((x) => x.en), isNot(contains(words(t, 'navName'))));
    expect(words(t, 'navTurn'), matches(RegExp(r'^Sun(rise|set) \d\d:\d\d$')));
    expect(find.descendant(of: k('navPlan'), matching: find.text('16h')), findsOneWidget, reason: 'the plan is said as before');
    await t.tap(k('navSky'));
    await step(t, 800);
    expect(find.text('The top shows the next sunrise or sunset in Shangqiu. It’s not your fast.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
