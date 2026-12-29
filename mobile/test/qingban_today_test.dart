// 轻伴's Today while a fast runs (0.287.0; Tengbo, 2026-12-21: three things on one screen said the same thing, the moon,
// the time and the timeline; keep the moon, the start and end times and the body's process, "我甚至觉得这个过程比时间更
// 重要"; picked "甲 月亮表盘" and its Figma draft). The stages float round the moon, the body leads under it, the time is
// one row, and the season's card and the cheat days wait until the fast ends. With no fast the curve goes. Bluemoon's
// Today is untouched.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/sky.dart';
import 'package:fasting_app/ui/spring_card.dart';
import 'package:fasting_app/ui/today_dial.dart';
import 'package:fasting_app/ui/today_parts.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'account_test.dart' show FakeSupabase, signedIn;
import 'support/clock.dart';

Finder k(String s) => find.byKey(ValueKey(s));
String words(WidgetTester t, String key) => t.widget<Text>(k(key)).data!;

Future<void> step(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Today at 09:10 on 10 January 2027 (Oslo; [at] for another moment), [inH] hours into a fast of [goal] hours (null: no
/// fast; [lastH] hours after the last one ended), with [fasts] fasts before it (three). [season]: the 节后轻断季 preview
/// on its day 5. [place]: where the sky comes from (a shared location in Oslo). [reached]: whether Today has already
/// seen this fast pass its goal (as the hours say; false for a goal passed while the app was closed).
/// [reached] and [gold]: whether Today has seen the goal, and 节后轻断季 its moment (both, unless a test says otherwise).
Future<Store> openFast(WidgetTester t,
    {double? inH = 13.2, int goal = 16, double? lastH, bool china = true, bool season = true, bool care = false, bool dark = false, int fasts = 3, Size size = const Size(393, 852), DateTime? at, Place? place, bool? reached, bool? gold}) async {
  pinNow(at ?? DateTime(2027, 1, 10, 9, 10), t);
  final now = Now.ms();
  if (china) {
    editionOverride = Edition.china;
    CloudCfg.cnForTests = ('https://cn.example.com', 'k');
  }
  Cloud.client = FakeSupabase().client;
  final last = lastH != null ? now - (lastH * H).round() : now - ((inH ?? 0) * H).round() - 6 * H;
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      'lang': china ? 'zh' : 'en',
      'profile': {'fastedBefore': true, 'safety': care},
      'planId': '$goal',
      'place': place?.toJson() ?? {'key': 'here', 'lat': 59.9, 'lon': 10.8, 'zone': 'Europe/Oslo'},
      'cur': inH == null ? null : {'start': now - (inH * H).round(), 'goalH': goal, 'planId': '$goal', 'reached': reached ?? inH >= goal, 'gold': gold ?? reached ?? inH >= goal, 'lit': inH >= 12},
      'fasts': [
        for (var i = 0; i < fasts; i++) {'id': 'f$i', 'start': last - i * D - (goal * H).round() - 10 * 60000, 'end': last - i * D, 'goalH': goal, 'plan': '$goal'},
      ],
      'startedAt': now - 40 * D,
      'flex': {'bank': 1, 'used': <String>[]},
      'ramOn': false,
      'theme': dark ? 'dark' : 'light',
      'hints': {'on': false, 'done': <String>[], 'at': 0},
    }),
    'lightly:auth': jsonEncode({...signedIn, 'email': '', 'phone': '8613800138000'}),
    if (season) Store.springPreviewKey: addDays(dayKey(now), -4),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(size);
  t.view.physicalSize = size * t.view.devicePixelRatio;
  addTearDown(t.view.resetPhysicalSize);
  await t.pumpWidget(App(store: s));
  await step(t, 1500);
  return s;
}

List<({String id, double t, int state})> stages(WidgetTester t) => (t.widget<CustomPaint>(k('qbDial')).painter as QbDial).stages;

void main() {
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
  });

  testWidgets('while fasting: the stages round the moon, the body under it, one row of times, and nothing else says the time', (t) async {
    await openFast(t);
    expect(k('qbDial'), findsOneWidget);
    expect(stages(t).map((g) => (g.id, g.state)).toList(), [('digest', 1), ('settle', 1), ('sugar', 1), ('switch', 2)], reason: 'stages inside the 16-hour plan, the one now lit');
    expect(stages(t).map((g) => g.t).toList(), [0, 4 / 16, 8 / 16, 12 / 16], reason: 'each where the light will be when it begins');
    expect(words(t, 'qbStage'), '脂肪燃烧加快');
    expect(k('bodyFlame'), findsOneWidget, reason: 'the flame is lit past 12 hours');
    expect(words(t, 'qbSub'), '这次断食的最后一段');
    expect(find.text('还剩'), findsOneWidget);
    expect(find.text('2 小时 48 分'), findsOneWidget);
    expect(find.text('开始'), findsOneWidget);
    expect(find.text('完成'), findsOneWidget);
    // gone while fasting: the big countdown, the curve, the season's card, the cheat days, the pill's countdown
    expect(k('digits'), findsNothing);
    expect(k('trackStart'), findsNothing);
    expect(k('springCard'), findsNothing);
    expect(k('streak'), findsNothing);
    expect(find.textContaining('弹性日'), findsNothing);
    expect(find.textContaining('小时后日'), findsNothing);
    expect(find.textContaining('分后日'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('early on: 消化中, and when the next stage begins on the person\'s clock', (t) async {
    final s = await openFast(t, inH: 2);
    expect(stages(t).map((g) => g.state).toList(), [2, 0, 0, 0]);
    expect(words(t, 'qbStage'), '消化中');
    expect(k('bodyFlame'), findsNothing);
    final next = DateTime.fromMillisecondsSinceEpoch(s.cur!.start + 4 * H);
    expect(words(t, 'qbSub'), '下一段：回落平稳 · ${next.hour.toString().padLeft(2, '0')}:${next.minute.toString().padLeft(2, '0')}');
  });

  // 轻伴 says it in the pill since 0.321.0, so its middle does not turn (qingban_pill_test.dart)
  testWidgets('Bluemoon: a tap on the middle shows how long it has run, and back', (t) async {
    final s = await openFast(t, inH: 2, china: false);
    expect(find.text('Left'), findsOneWidget);
    await t.tap(k('qbMid'));
    await step(t, 300);
    expect(find.text('Fasted'), findsOneWidget);
    expect(find.text('2 h'), findsOneWidget);
    expect(s.showElapsed, isTrue);
    await t.tap(k('qbMid'));
    await step(t, 300);
    expect(find.text('Left'), findsOneWidget);
    await step(t, 5000); // the cloud save's own timer (4 s)
  });

  testWidgets('past the goal: 已超出, the goal said once, no stage beyond the plan', (t) async {
    await openFast(t, inH: 16.7);
    expect(find.text('已超出'), findsOneWidget);
    expect(find.text('42 分'), findsOneWidget);
    expect(words(t, 'qbSub'), '目标已达成，想什么时候结束都可以');
    expect(stages(t).map((g) => g.id), isNot(contains('fat')), reason: 'fat begins at 18 h, past this plan');
  });

  for (final scale in [1.35, 2.0]) {
    testWidgets('larger text ($scale) on a 360 pt phone: the body\'s lines and the row of times stay inside their heights', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await openFast(t, size: const Size(360, 780));
      expect(t.takeException(), isNull);
      expect(t.getSize(k('qbBody')).height, QbToday.bodyH);
    });
  }

  testWidgets('a tap on the body opens "Your body now"', (t) async {
    await openFast(t);
    await t.tap(k('qbBody'));
    await step(t, 800);
    expect(k('cnPage3'), findsOneWidget, reason: '轻伴\'s own sheet (0.288.0), on the stage now');
    expect(find.text('身体在做什么'), findsOneWidget);
  });

  testWidgets('the stage now floats where the light has come, and the stages paint at every moment of a fast', (t) async {
    await openFast(t);
    final d = t.widget<CustomPaint>(k('qbDial')).painter as QbDial;
    expect(d.edge, closeTo(13.2 / 16, .002), reason: 'the light\'s edge at 13.2 of 16 hours');
    // every moment, light and dark, a large and a small disc: nothing throws (a stage fading as the one now passes it included)
    for (final c in [SkyTheme.spring('day'), SkyTheme.spring('night')]) {
      for (final box in [150.0, 300.0]) {
        for (var h = 0.0; h <= 20; h += .25) {
          for (final pop in [0.0, .4, 1.0]) {
            final rec = ui.PictureRecorder();
            QbDial(c: c, box: box, stages: QbToday.stages(h, 16), edge: h < 16 ? h / 16 : null, pop: pop).paint(Canvas(rec), Size.square(box + 2 * QbToday.pad));
            rec.endRecording().dispose();
          }
        }
      }
    }
  });

  for (final reduce in [false, true]) {
    testWidgets('a new stage grows up when the fast comes to it${reduce ? ', and is simply there with Reduce Motion' : ''}', (t) async {
      QbDial d() => t.widget<CustomPaint>(k('qbDial')).painter as QbDial;
      Future<void> at(double h) => t.pumpWidget(MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: Directionality(textDirection: TextDirection.ltr, child: Center(child: SizedBox(width: 332, height: 332, child: QbDialView(c: SkyTheme.spring('night'), box: 300, stages: QbToday.stages(h, 16), edge: h / 16)))),
          ));
      await at(7.99);
      expect(d().pop, 1, reason: 'nothing moves when the page opens');
      await at(8.01);
      await t.pump(const Duration(milliseconds: 100));
      expect(d().pop, reduce ? 1 : lessThan(.5));
      await t.pump(const Duration(milliseconds: 700));
      expect(d().pop, 1);
    });
  }

  testWidgets('Care mode: no stages, only how long it has run', (t) async {
    await openFast(t, care: true);
    expect(stages(t), isEmpty);
    expect(find.text('已断食'), findsOneWidget);
    expect(words(t, 'qbStage'), '13 小时 12 分');
    expect(k('bodyFlame'), findsNothing);
  });

  // the page with no fast has its own file since 0.289.0: test/qingban_rest_test.dart
  testWidgets('with no fast: no curve; the eating window keeps its clock time, the last fast\'s line and the season\'s days', (t) async {
    await openFast(t, inH: null, lastH: 3);
    expect(k('qbDial'), findsNothing);
    expect(k('trackStart'), findsNothing);
    expect(k('digits'), findsOneWidget);
    expect(k('lastLine'), findsOneWidget, reason: 'shown at once, not after the tip');
    expect(k('springCard'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Bluemoon has the page too (0.311.0), in English: the dial, one card, no countdown and no curve', (t) async {
    await openFast(t, china: false, season: false); // 13.2 hours into 16, at 09:10: started 19:58, done 11:58
    expect(k('qbDial'), findsOneWidget);
    expect(k('qbCard'), findsOneWidget);
    expect(k('digits'), findsNothing);
    expect(k('trackStart'), findsNothing);
    expect(k('streak'), findsNothing, reason: 'the card is the fast\'s while one runs');
    expect(stages(t).map((g) => (g.id, g.state)), [('digest', 1), ('settle', 1), ('sugar', 1), ('switch', 2)]);
    expect(find.descendant(of: k('qbBody'), matching: find.text('Your body now')), findsOneWidget);
    expect(words(t, 'qbStage'), 'Fat burning speeds up');
    expect(words(t, 'qbSub'), 'The last stage of this fast');
    expect(k('bodyFlame'), findsOneWidget);
    final texts = [for (final key in ['qbStart', 'qbMid', 'qbEnd']) t.widgetList<Text>(find.descendant(of: k(key), matching: find.byType(Text))).map((w) => w.data).toList()];
    expect(texts, [['Start', '19:58'], ['Left', '2 h 48 m'], ['Finish', '11:58']]);
    expect(find.textContaining(RegExp(r'\d\d:\d\d:\d\d')), findsNothing, reason: 'minutes, never seconds');
    expect(t.takeException(), isNull);
  });

  testWidgets('Bluemoon with the switch off (newTodayAll) has the page of 0.310: the countdown, the curve and the streak', (t) async {
    newTodayAll = false;
    addTearDown(() => newTodayAll = true);
    await openFast(t, china: false, season: false);
    expect(k('qbDial'), findsNothing);
    expect(k('digits'), findsOneWidget);
    expect(k('trackStart'), findsOneWidget);
    expect(k('streak'), findsOneWidget);
  });

  for (final season in [true, false]) {
    testWidgets('with no fast, the smallest iPhone has room${season ? ' in the season' : ''} (issue 591: it overflowed by 3.5 pt)', (t) async {
      await openFast(t, inH: null, lastH: 30, size: const Size(375, 667), season: season);
      expect(t.takeException(), isNull);
      expect(t.getRect(k('act')).bottom, lessThanOrEqualTo(667));
    });
  }

  for (final size in const [Size(375, 667), Size(393, 852), Size(430, 932)]) {
    for (final dark in [false, true]) {
      for (final season in [true, false]) {
        testWidgets('fits on ${size.width.toInt()}x${size.height.toInt()}${dark ? ', dark' : ''}${season ? ', season' : ''}: margins, the stages inside the screen, the times above the button', (t) async {
          await openFast(t, size: size, dark: dark, season: season);
          expect(t.takeException(), isNull, reason: 'no overflow');
          final dial = t.getRect(k('qbDial')), disc = t.getRect(k('orb'));
          // the farthest a stage reaches: the stage now, with its ring and halo
          final r = QbToday.reach(disc.width);
          expect(dial.center.dx - r, greaterThanOrEqualTo(8), reason: 'stages clear of the left edge');
          expect(dial.center.dx + r, lessThanOrEqualTo(size.width - 8));
          expect(dial.center.dy - r, greaterThanOrEqualTo(dial.top - .01), reason: 'and inside the room kept for them');
          for (var i = 0; i < 6; i++) {
            // a resting bead is at most 10.5 points across the middle at full size, and shrinks with the dial
            expect(QbToday.laneR(disc.width, i) + 12 * QbToday.k(disc.width), lessThanOrEqualTo(r), reason: 'a resting stage never reaches further than the one now');
            expect(QbToday.laneR(disc.width, i) - 11, greaterThan(disc.width * 84 / 236), reason: 'nor touches the disc');
          }
          if (season) {
            // the 农历 seal stands clear of the stage now wherever on its way round it is
            final seal = t.getRect(find.byType(SpringSeal)), lane = QbToday.nowR(disc.width), halo = 27 * QbToday.k(disc.width);
            for (var e = 0.0; e <= 1; e += .005) {
              final q = QbToday.at(dial.center, lane, e);
              final dx = (q.dx - q.dx.clamp(seal.left, seal.right)).abs(), dy = (q.dy - q.dy.clamp(seal.top, seal.bottom)).abs();
              expect(math.sqrt(dx * dx + dy * dy), greaterThanOrEqualTo(halo), reason: 'at $e of the fast');
            }
          }
          final st = t.getRect(k('qbStart')), en = t.getRect(k('qbEnd'));
          // the body's lines and the times share one card with the page's 16 pt margins, its own words 18 pt in (0.288.0)
          final card = t.getRect(k('qbCard'));
          expect(card.left, closeTo(16, .01));
          expect(card.right, closeTo(size.width - 16, .01));
          expect(st.left, closeTo(card.left + 18.5, .5));
          expect(en.right, closeTo(card.right - 18.5, .5));
          expect(t.getRect(k('qbBody')).top, greaterThan(card.top));
          expect(st.bottom, lessThanOrEqualTo(card.bottom - 8), reason: 'the times inside the card');
          expect(card.bottom, lessThanOrEqualTo(t.getRect(k('act')).top - 12), reason: 'the card above the button');
          expect(t.getRect(k('qbBody')).top, greaterThanOrEqualTo(dial.center.dy + r), reason: 'the body\'s lines start under the lowest stage');
          expect(st.bottom, lessThanOrEqualTo(t.getRect(k('act')).top - 8), reason: 'the times above the button');
          expect(t.getSize(k('qbMid')).height, greaterThanOrEqualTo(44));
          expect(st.height, greaterThanOrEqualTo(44));
        });
      }
    }
  }
  // Tengbo, 2026-12-21, with a screenshot from a 440 x 956 phone: "他好像太空了 … 开始结束 和 那个键的空隙 我的妈呀 太大了".
  // The moon was capped at a 300 pt box and half of the spare height fell between the times and the button.
  for (final size in const [Size(440, 956), Size(430, 932), Size(393, 852), Size(375, 667)]) {
    testWidgets('no empty stretch on ${size.width.toInt()}x${size.height.toInt()}: the card sits on the button and the moon takes the room', (t) async {
      await openFast(t, size: size, inH: 1.7);
      expect(t.takeException(), isNull);
      final card = t.getRect(k('qbCard')), act = t.getRect(k('act')), dial = t.getRect(k('qbDial')), disc = t.getRect(k('orb'));
      expect(act.top - card.bottom, inInclusiveRange(12, 16), reason: 'the card $card right above the button $act');
      expect(disc.width, lessThanOrEqualTo(QbToday.discMax));
      // what is left over lies evenly above and under the moon, never in one stretch
      final below = card.top - dial.bottom;
      expect(below, greaterThanOrEqualTo(QbToday.air / 2 - .01), reason: 'the moon\'s stages clear of the card');
      expect(below, lessThanOrEqualTo(90), reason: 'no empty stretch between the moon and the card: $below');
      if (size.height >= 932) expect(disc.width, greaterThan(300), reason: 'on a tall phone the moon is larger than it was');
    });
  }

  // 0.287.0 moved the fasting moon down and made it larger, and the stars kept the clearing of the old disc: at night a
  // few showed on the moon's dark side.
  for (final size in const [Size(440, 956), Size(393, 852), Size(375, 667), Size(360, 800)]) {
    testWidgets('the stars leave room for the fasting moon where it stands (${size.width.toInt()}x${size.height.toInt()})', (t) async {
      await openFast(t, size: size, inH: 1.7);
      final stars = t.widget<CustomPaint>(k('stars')).painter! as StarsPainter;
      final at = t.getTopLeft(k('stars')), disc = t.getRect(k('orb'));
      expect(((at + stars.disc) - disc.center).distance, lessThan(1), reason: 'the clearing ${at + stars.disc} is centred on the moon ${disc.center}');
      expect(stars.discR, greaterThanOrEqualTo(disc.width * 84 / 236 + 6), reason: 'and is wider than the moon');
    });
  }

  testWidgets('a short wide-status phone (360 x 800, small bars): the moon grows only as far as its stages fit the width', (t) async {
    await openFast(t, size: const Size(360, 800));
    expect(t.takeException(), isNull);
    final dial = t.getRect(k('qbDial')), disc = t.getRect(k('orb'));
    final r = QbToday.reach(disc.width);
    expect(dial.left, greaterThanOrEqualTo(0));
    expect(dial.right, lessThanOrEqualTo(360));
    expect(dial.center.dx - r, greaterThanOrEqualTo(4));
    expect(dial.center.dx + r, lessThanOrEqualTo(356));
  });
}
