// 轻伴's pill at the top left of Today (0.301.0; Tengbo, 2026-12-22, of 「深夜 · 日出 06:36」: "有点多余 … 阐明的过多了。
// 我们有多样的东西去阐明一件事情", picked "乙 地点加日出" from real pages): the sky and the disc already say that it is
// night, so the pill names where this sky is and its next turn, 「商丘 · 日出 06:53」, with no info sign. A tap opens the
// same sheet. Bluemoon's pill is as it was.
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
    await openFast(t, at: DateTime(2027, 1, 10, 3, 0), season: false, place: shangqiu);
    expect(words(t, 'navName'), '商丘');
    expect(words(t, 'navTurn'), matches(RegExp(r'^日落 \d\d:\d\d$')), reason: 'a clock time, never a countdown, also while a fast runs');
    expect(k('navInfo'), findsNothing);
    for (final sky in skies) {
      expect(find.descendant(of: k('navSky'), matching: find.text(sky.zh)), findsNothing, reason: '${sky.zh} is said by the sky itself');
    }
    expect(find.bySemanticsLabel(RegExp(r'^已断食 13 小时, 商丘, 日落 \d\d:\d\d\. 打开说明。$')), findsOneWidget);
  });

  testWidgets('at night it is the sunrise, and a tap opens the sheet, whose line names the place too', (t) async {
    await openFast(t, at: DateTime(2027, 1, 10, 22, 0), season: false, place: shangqiu);
    expect(words(t, 'navName'), '商丘');
    expect(words(t, 'navTurn'), matches(RegExp(r'^日出 \d\d:\d\d$')));
    await t.tap(k('navSky'));
    await step(t, 800);
    expect(find.text('月亮和太阳'), findsOneWidget);
    expect(find.text('顶部的小字是商丘下一次日出或日落的时间。'), findsOneWidget, reason: 'the pill now says her fast first, so "不是你的断食时间" would be wrong');
  });

  testWidgets('where no city is near, the turn stands alone: never 当前位置 beside a time', (t) async {
    await openFast(t, at: DateTime(2027, 1, 10, 12, 0), season: false, place: desert);
    expect(k('navName'), findsNothing);
    expect(find.text('当前位置'), findsNothing);
    expect(words(t, 'navTurn'), startsWith('日落 '));
    expect(find.bySemanticsLabel(RegExp(r'^已断食 13 小时, 日落 \d\d:\d\d\. 打开说明。$')), findsOneWidget);
    expect(find.text(' · '), findsNothing, reason: 'nothing to part the time from');
    expect(t.getSize(k('navSky')).height, greaterThanOrEqualTo(44));
    await t.tap(k('navSky'));
    await step(t, 800);
    expect(find.text('顶部的小字是下一次日出或日落的时间。'), findsOneWidget);
  });

  testWidgets('without a shared location it names the city the sky is worked out for', (t) async {
    await openFast(t, at: DateTime(2027, 1, 10, 12, 0), season: false, place: Place.zoneOnly);
    expect(words(t, 'navName'), '奥斯陆', reason: "the tests' phone is in Oslo's zone");
  });

  for (final size in const [Size(360, 760), Size(375, 667), Size(393, 852), Size(430, 932)]) {
    for (final look in const ['day', 'dark', 'season']) {
      testWidgets('a five-character city fits beside the plan at ${size.width.round()} wide ($look), 16 pt from the edge', (t) async {
        await openFast(t, at: DateTime(2027, 1, 10, look == 'dark' ? 22 : 12, 0), season: look == 'season', dark: look == 'dark', size: size, place: hohhot);
        expect(t.takeException(), isNull);
        final pill = t.getRect(k('navSky')), plan = t.getRect(k('navPlan'));
        expect(pill.left, closeTo(16, .5));
        expect(pill.height, greaterThanOrEqualTo(44));
        expect(pill.height, closeTo(plan.height, .5));
        expect(pill.right, lessThanOrEqualTo(plan.left - 12 + .5));
        expect(words(t, 'navName'), '呼和浩特');
        // 轻伴 says 「16小时模式」 since 0.321.0 (Tengbo, 2026-12-27), and both pills are still whole
        expect(find.descendant(of: k('navPlan'), matching: find.text('16小时模式')), findsOneWidget);
        expect(words(t, 'navFasted'), '已断食 13 小时');
        expect(t.getRect(k('navFasted')).bottom, lessThanOrEqualTo(t.getRect(k('navTurn')).top + .5));
        expect(t.getRect(k('navFasted')).left, closeTo(t.getRect(k('navName')).left, .5), reason: 'the two lines start together');
        for (final key in ['navFasted', 'navName', 'navTurn']) {
          expect(t.renderObject<RenderParagraph>(k(key)).didExceedMaxLines, isFalse, reason: '$key is whole');
        }
        // the small line stands in its own 12 pt: on a phone of 360 pt or more it has not had to shrink
        expect(t.getRect(k('navTurn')).width, closeTo(t.getSize(k('navTurn')).width, .5));
      });
    }
  }

  // 0.321.0 (Tengbo, 2026-12-27: "还不够清楚对于 时间 … 最好能让人知道 就是已经断了多少时间", picked "乙 左上角两行")
  group('while a fast runs the pill says how long she has fasted, over the place', () {
    final noon = DateTime(2027, 1, 10, 12, 0);
    testWidgets('whole hours, minutes in the first hour, and on past the goal without a word on it', (t) async {
      for (final (h, say) in const [(.5, '已断食 30 分钟'), (1.0, '已断食 1 小时'), (9.9, '已断食 9 小时'), (17.2, '已断食 17 小时')]) {
        await openFast(t, at: noon, inH: h, season: false, place: shangqiu);
        expect(words(t, 'navFasted'), say);
        expect(words(t, 'navName'), '商丘');
        expect(t.getSize(k('navSky')).height, closeTo(44, .5), reason: 'as tall as before');
        await t.pumpWidget(const SizedBox());
      }
    });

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

    testWidgets('Care mode has it on the card, so the pill stays one line', (t) async {
      await openFast(t, at: noon, care: true, season: false, place: shangqiu);
      expect(k('navFasted'), findsNothing);
      expect(words(t, 'navName'), '商丘');
      expect(find.textContaining('已断食'), findsOneWidget);
      await t.tap(k('navSky'));
      await step(t, 800);
      expect(find.text('顶部写的是商丘下一次日出或日落的时间，不是你的断食时间。'), findsOneWidget);
    });

    testWidgets('Bluemoon has one line, and its card still turns', (t) async {
      final s = await openFast(t, at: noon, china: false, season: false, place: shangqiu);
      expect(k('navFasted'), findsNothing);
      await t.tap(k('qbMid'));
      await step(t, 300);
      expect(find.text('Fasted'), findsOneWidget);
      expect(s.showElapsed, isTrue);
      await step(t, 5000); // the cloud save's own timer (4 s)
    });
  });

  testWidgets('with large text the pill gives way without overflowing', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await openFast(t, at: DateTime(2027, 1, 10, 12, 0), season: false, size: const Size(360, 760), place: hohhot);
    expect(t.takeException(), isNull);
    expect(t.getRect(k('navSky')).right, lessThanOrEqualTo(t.getRect(k('navPlan')).left - 12 + .5));
    expect(words(t, 'navTurn'), matches(RegExp(r'^日[出落] \d\d:\d\d$')));
    expect(t.renderObject<RenderParagraph>(k('navTurn')).didExceedMaxLines, isFalse);
    expect(t.getSize(k('navSky')).height, lessThanOrEqualTo(46), reason: 'the two lines stay inside the bar over the sky');
  });

  testWidgets('Bluemoon\'s pill names the place too (0.311.0), with the next turn in English', (t) async {
    await openFast(t, at: DateTime(2027, 1, 10, 12, 0), china: false, season: false, place: shangqiu);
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
