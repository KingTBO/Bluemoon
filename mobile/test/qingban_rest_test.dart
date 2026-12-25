// 轻伴's Today with no fast running (0.289.0; Tengbo, 2026-12-22, picked "丙 一张卡，圆点在卡里"). The page had stayed a
// generation behind the fasting one: a small sun, an empty stretch over the button, "16:00:00" with seconds before a
// first fast. Now the moon is as large as while a fast runs and one card stands where the fasting card stands: what
// comes next, one large line (a clock time, or the plan's hours), the last fast, and under a hairline the season's days
// or the week. The eating window keeps its rule: a clock time that stands still, nothing that counts down.
// Bluemoon's Today is untouched.
import 'package:fasting_app/ui/sky.dart';
import 'package:fasting_app/ui/spring_card.dart';
import 'package:fasting_app/ui/today_dial.dart';
import 'package:fasting_app/ui/today_parts.dart';
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'qingban_today_test.dart' show openFast, k, step, words;

final _clock = RegExp(r'^\d\d:\d\d$');

void main() {
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
  });

  testWidgets('the eating window: the next fast as a clock time that stands still, the last fast, the season\'s days in the card', (t) async {
    await openFast(t, inH: null, lastH: 3);
    expect(k('qbRest'), findsOneWidget);
    expect(words(t, 'readK'), '下次断食 · 5 小时后', reason: 'how long sits small beside the words, in hours and minutes');
    final big = words(t, 'qbRestBig');
    expect(big, matches(_clock), reason: 'a clock time, never a countdown');
    expect(words(t, 'qbRestLast'), '16 小时 10 分');
    expect(k('tip'), findsNothing, reason: 'the last fast takes the quiet line');
    // one card: the season's days are a row inside it, not a card of their own
    final card = t.getRect(k('qbRest')), row = t.getRect(k('springCard'));
    expect(t.widget<SpringCard>(k('springCard')).bare, isTrue);
    expect(row.height, greaterThanOrEqualTo(44), reason: 'the whole row takes the tap');
    expect(row.top, greaterThan(t.getRect(k('qbRestLine')).bottom));
    expect(row.bottom, lessThan(card.bottom));
    expect(words(t, 'springCardDay'), '节后轻断 · 第 5 天');
    expect(words(t, 'springCardNote'), '还有 1 个弹性日');
    expect(k('streak'), findsNothing);
    expect(k('trackStart'), findsNothing);
    expect(k('qbDial'), findsNothing);
    // nothing on the page runs: a minute later the large line and the moon's light are what they were
    final disc0 = t.getRect(k('orb'));
    await t.pump(const Duration(seconds: 50));
    expect(words(t, 'qbRestBig'), big);
    expect(find.textContaining(RegExp(r'\d\d:\d\d:\d\d')), findsNothing, reason: 'no seconds anywhere');
    expect(t.getRect(k('orb')), disc0);
    expect(t.takeException(), isNull);
  });

  testWidgets('a tap on the upper half opens the last fast, a tap on the season\'s row opens what the streak row opens', (t) async {
    await openFast(t, inH: null, lastH: 3);
    expect(t.getSize(k('lastLine')).height, greaterThanOrEqualTo(44));
    await t.tap(k('qbRestLast'));
    await step(t, 900);
    expect(find.text('重新开始吃'), findsNothing, reason: 'a 16-hour fast has no "Eating again" card');
    expect(find.textContaining('上次断食'), findsWidgets);
    expect(k('sheetFrame'), findsOneWidget, reason: 'the summary sheet is up');
    await t.pumpWidget(const SizedBox());
    await openFast(t, inH: null, lastH: 3);
    await t.tap(k('springDots'));
    await step(t, 900);
    expect(k('sheetFrame'), findsOneWidget, reason: 'the streak sheet is up');
  });

  testWidgets('ready for the next fast: the plan\'s hours, never seconds, and one line with when it would end', (t) async {
    await openFast(t, inH: null, lastH: 30);
    expect(words(t, 'readK'), '准备好了');
    expect(words(t, 'qbRestBig'), '16');
    expect(find.descendant(of: k('digits'), matching: find.text('小时')), findsOneWidget);
    expect(words(t, 'tip'), '现在开始，01:10 结束', reason: 'one line, without the full stop');
    expect(find.textContaining('16:00:00'), findsNothing);
    expect(k('lastLine'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('before a first fast: 首次断食, the plan\'s hours, the week waiting', (t) async {
    await openFast(t, inH: null, fasts: 0, season: false);
    expect(words(t, 'readK'), '首次断食');
    expect(words(t, 'qbRestBig'), '16');
    expect(words(t, 'tip'), '现在开始，01:10 结束');
    expect(find.text('还没有连续记录'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the planned start has passed: its clock time, "从 … 开始" and "改为现在开始" all fit the smallest iPhone', (t) async {
    await openFast(t, inH: null, lastH: 10, size: const Size(375, 667));
    expect(t.takeException(), isNull);
    expect(words(t, 'readK'), '计划开始');
    expect(words(t, 'qbRestBig'), '07:10');
    expect(words(t, 'tip'), '从 07:10 算起，23:10 结束');
    expect(k('startNow'), findsOneWidget);
    final card = t.getRect(k('qbRest')), act = t.getRect(k('act'));
    expect(card.bottom, lessThanOrEqualTo(act.top - 12));
    expect(t.getRect(k('startNow')).bottom, lessThanOrEqualTo(667));
  });

  testWidgets('everyday look: the week and the cheat days are the card\'s lower row, and open the streak', (t) async {
    await openFast(t, inH: null, lastH: 3, season: false);
    final card = t.getRect(k('qbRest')), row = t.getRect(k('streak'));
    expect(row.left, closeTo(card.left + 18.5, .5));
    expect(row.right, closeTo(card.right - 18.5, .5));
    expect(row.top, greaterThan(t.getRect(k('qbRestLine')).bottom));
    expect(row.bottom, lessThan(card.bottom));
    expect(row.height, greaterThanOrEqualTo(44));
    expect(words(t, 'streakSub'), '还有 1 个弹性日');
    expect(k('springCard'), findsNothing);
    final sky = SkyScope.of(t.element(k('orb')));
    expect(sky.paper, isFalse);
    expect(t.widget<Text>(k('qbRestBig')).style!.fontFamily, isNot('QingbanSong'), reason: 'Song digits belong to the season\'s paper');
    await t.tap(k('streak'));
    await step(t, 900);
    expect(k('sheetFrame'), findsOneWidget);
  });

  testWidgets('on the season\'s paper the large line is Song type, the hours\' unit too', (t) async {
    await openFast(t, inH: null, lastH: 30);
    final texts = t.widgetList<Text>(find.descendant(of: k('digits'), matching: find.byType(Text)));
    expect(texts.length, 2);
    expect(texts.every((w) => w.style?.fontFamily == 'QingbanSong'), isTrue);
  });

  testWidgets('Care mode: the week only, nothing to open, no cheat days and no season; before a first fast the card ends at its line', (t) async {
    await openFast(t, inH: null, lastH: 3, care: true);
    expect(k('springCard'), findsNothing);
    expect(find.text('这一周'), findsOneWidget);
    expect(k('streakSub'), findsNothing);
    expect(k('streakChev'), findsNothing);
    expect(find.textContaining('弹性日'), findsNothing);
    await t.tap(k('streak'));
    await step(t, 600);
    expect(k('sheetFrame'), findsNothing);
    final withRow = t.getRect(k('qbRest')).height;
    await t.pumpWidget(const SizedBox());
    await openFast(t, inH: null, fasts: 0, care: true);
    expect(k('streak'), findsNothing);
    expect(k('qbRestLine'), findsNothing);
    expect(t.getRect(k('qbRest')).height, lessThan(withRow - 60));
    expect(t.getRect(k('act')).top - t.getRect(k('qbRest')).bottom, inInclusiveRange(12, 16));
    expect(t.takeException(), isNull);
  });

  // at Start nothing jumps: the moon and the card stand where they stand while a fast runs
  for (final size in const [Size(440, 956), Size(430, 932), Size(393, 852), Size(375, 667), Size(360, 800)]) {
    for (final season in [true, false]) {
      testWidgets('the moon and the card stand where the fasting ones stand, ${size.width.toInt()}x${size.height.toInt()}${season ? ', season' : ''}', (t) async {
        await openFast(t, inH: null, lastH: 3, size: size, season: season);
        expect(t.takeException(), isNull);
        final disc = t.getRect(k('orb')), card = t.getRect(k('qbRest'));
        await t.pumpWidget(const SizedBox());
        await openFast(t, inH: 1.7, size: size, season: season);
        final disc1 = t.getRect(k('orb')), card1 = t.getRect(k('qbCard'));
        for (final (a, b, what) in [(disc, disc1, 'the moon'), (card, card1, 'the card')]) {
          expect(a.left, closeTo(b.left, .01), reason: what);
          expect(a.top, closeTo(b.top, .01), reason: what);
          expect(a.width, closeTo(b.width, .01), reason: what);
          expect(a.height, closeTo(b.height, .01), reason: what);
        }
      });
    }
  }

  for (final size in const [Size(440, 956), Size(430, 932), Size(412, 915), Size(393, 852), Size(375, 667), Size(360, 780)]) {
    for (final dark in [false, true]) {
      for (final season in [true, false]) {
        testWidgets('fits on ${size.width.toInt()}x${size.height.toInt()}${dark ? ', dark' : ''}${season ? ', season' : ''}: margins, the card on the button, the moon takes the room', (t) async {
          await openFast(t, inH: null, lastH: 3, size: size, dark: dark, season: season);
          expect(t.takeException(), isNull, reason: 'no overflow');
          final card = t.getRect(k('qbRest')), act = t.getRect(k('act')), disc = t.getRect(k('orb'));
          expect(card.left, closeTo(16, .01));
          expect(card.right, closeTo(size.width - 16, .01));
          expect(act.top - card.bottom, inInclusiveRange(12, 16), reason: 'the card right above the button');
          expect(act.bottom, lessThanOrEqualTo(size.height));
          expect(disc.width, lessThanOrEqualTo(QbToday.discMax));
          if (size.height >= 932) expect(disc.width, greaterThan(300), reason: 'on a tall phone the moon is as large as while fasting');
          // the disc itself (84/236 of its box) is clear of the card and of the pills above it
          final rim = disc.width * 84 / 236;
          expect(disc.center.dy + rim, lessThanOrEqualTo(card.top - 8));
          expect(disc.center.dy - rim, greaterThanOrEqualTo(t.getRect(k('navSky')).bottom));
          // the moon's box keeps the room its stages take while a fast runs, so nothing moves at Start; past that, no empty stretch
          expect(card.top - (disc.bottom + QbToday.pad), lessThanOrEqualTo(90), reason: 'no empty stretch between the moon and the card');
          // the words inside the card keep clear of its edge
          for (final key in ['readK', 'digits', season ? 'springCardDay' : 'streak']) {
            final rr = t.getRect(k(key));
            expect(rr.left, greaterThanOrEqualTo(card.left + 18 - .5), reason: key);
            expect(rr.right, lessThanOrEqualTo(card.right - 18 + .5), reason: key);
          }
          // the label is clear of the digits (it stood 6 pt over them)
          expect(t.getRect(k('digits')).top - t.getRect(k('readK')).bottom, greaterThanOrEqualTo(8));
          if (season) {
            final seal = t.getRect(k('springSeal'));
            expect(seal.right, lessThanOrEqualTo(size.width - 8));
            expect(seal.left, greaterThanOrEqualTo(disc.center.dx + rim + 4), reason: 'the 农历 seal clear of the disc');
          }
          // the stars leave room for the moon where it stands
          final stars = t.widget<CustomPaint>(k('stars')).painter! as StarsPainter, at = t.getTopLeft(k('stars'));
          expect(((at + stars.disc) - disc.center).distance, lessThan(1));
          expect(stars.discR, greaterThanOrEqualTo(rim + 6));
        });
      }
    }
  }

  for (final scale in [1.35, 2.0]) {
    testWidgets('larger text ($scale) on a 360 pt phone: the card keeps its height and nothing overflows', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await openFast(t, inH: null, lastH: 3, size: const Size(360, 780));
      expect(t.takeException(), isNull);
      final h = t.getRect(k('qbRest')).height;
      await t.pumpWidget(const SizedBox());
      t.platformDispatcher.clearTextScaleFactorTestValue();
      await openFast(t, inH: null, lastH: 3, size: const Size(360, 780));
      expect(t.getRect(k('qbRest')).height, closeTo(h, .01));
    });
  }

  testWidgets('a screen reader hears the card as what comes next and the last fast, as one button', (t) async {
    final h = t.ensureSemantics();
    await openFast(t, inH: null, lastH: 3);
    expect(find.bySemanticsLabel(RegExp(r'^下次断食 · 5 小时后，\d\d:\d\d。上次断食：16 小时 10 分，看这次断食$')), findsOneWidget);
    h.dispose();
  });

  testWidgets('Bluemoon has the page with no fast too (0.311.0), in English: one card, the large moon, no curve', (t) async {
    await openFast(t, inH: null, lastH: 3, china: false, season: false);
    expect(k('qbRest'), findsOneWidget);
    expect(k('trackStart'), findsNothing);
    expect(words(t, 'readK'), 'Next fast · in 5 h');
    expect(words(t, 'qbRestBig'), matches(RegExp(r'^\d\d:\d\d$')), reason: 'a clock time, never a countdown');
    expect(find.descendant(of: k('qbRest'), matching: find.text('Last fast: ')), findsOneWidget);
    expect(words(t, 'qbRestLast'), '16 h 10 m');
    expect(find.descendant(of: k('qbRest'), matching: k('streak')), findsOneWidget, reason: 'the streak is the card\'s lower row');
    expect(t.getRect(k('orb')).width, greaterThan(236));
    expect(t.getRect(k('qbRest')).left, 16);
    expect(t.getRect(k('qbRest')).right, 393 - 16);
    expect(t.takeException(), isNull);
  });
}
