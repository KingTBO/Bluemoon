// 轻伴's Today while a fast runs (0.287.0; Tengbo, 2026-12-21: three things on one screen said the same thing, the moon,
// the time and the timeline; keep the moon, the start and end times and the body's process, "我甚至觉得这个过程比时间更
// 重要"; picked "甲 月亮表盘" and its Figma draft). The stages float round the moon, the body leads under it, the time is
// one row, and the season's card and the cheat days wait until the fast ends. With no fast the curve goes. Bluemoon's
// Today is untouched.
import 'dart:convert';

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/today_dial.dart';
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

/// Today at 09:10 on 10 January 2027 (Oslo), [inH] hours into a fast of [goal] hours (null: no fast; [lastH] hours
/// after the last one ended), with three fasts before it. [season]: the 节后轻断季 preview on its day 5.
Future<Store> openFast(WidgetTester t,
    {double? inH = 13.2, int goal = 16, double? lastH, bool china = true, bool season = true, bool care = false, bool dark = false, Size size = const Size(393, 852)}) async {
  pinNow(DateTime(2027, 1, 10, 9, 10), t);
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
      'place': {'key': 'here', 'lat': 59.9, 'lon': 10.8, 'zone': 'Europe/Oslo'},
      'cur': inH == null ? null : {'start': now - (inH * H).round(), 'goalH': goal, 'planId': '$goal', 'reached': inH >= goal, 'lit': inH >= 12},
      'fasts': [
        for (var i = 0; i < 3; i++) {'id': 'f$i', 'start': last - i * D - (goal * H).round() - 10 * 60000, 'end': last - i * D, 'goalH': goal, 'plan': '$goal'},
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

  testWidgets('a tap on the middle shows how long it has run, and back', (t) async {
    final s = await openFast(t, inH: 2);
    expect(find.text('还剩'), findsOneWidget);
    await t.tap(k('qbMid'));
    await step(t, 300);
    expect(find.text('已断食'), findsOneWidget);
    expect(find.text('2 小时'), findsOneWidget);
    expect(s.showElapsed, isTrue);
    await t.tap(k('qbMid'));
    await step(t, 300);
    expect(find.text('还剩'), findsOneWidget);
    await step(t, 5000); // the cloud save's own timer (4 s)
  });

  testWidgets('past the goal: 已超出, the goal said once, no stage beyond the plan', (t) async {
    await openFast(t, inH: 16.7);
    expect(find.text('已超出'), findsOneWidget);
    expect(find.text('42 分'), findsOneWidget);
    expect(words(t, 'qbSub'), '目标已达成，想什么时候结束都可以');
    expect(stages(t).map((g) => g.id), isNot(contains('fat')), reason: 'fat begins at 18 h, past this plan');
  });

  testWidgets('a tap on the body opens "Your body now"', (t) async {
    await openFast(t);
    await t.tap(k('qbBody'));
    await step(t, 800);
    expect(find.text('这次断食的阶段'), findsOneWidget);
  });

  testWidgets('Care mode: no stages, only how long it has run', (t) async {
    await openFast(t, care: true);
    expect(stages(t), isEmpty);
    expect(find.text('已断食'), findsOneWidget);
    expect(words(t, 'qbStage'), '13 小时 12 分');
    expect(k('bodyFlame'), findsNothing);
  });

  testWidgets('with no fast: no curve; the eating window keeps its clock time, the last fast\'s line and the season\'s card', (t) async {
    await openFast(t, inH: null, lastH: 3);
    expect(k('qbDial'), findsNothing);
    expect(k('trackStart'), findsNothing);
    expect(k('digits'), findsOneWidget);
    expect(k('lastLine'), findsOneWidget, reason: 'shown at once, not after the tip');
    expect(k('springCard'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Bluemoon keeps its Today: the countdown, the curve and the streak', (t) async {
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
          final r = QbToday.ringR(disc.width);
          // the farthest a stage reaches: the ring plus the now-sign's halo
          expect(dial.center.dx - r - 19, greaterThanOrEqualTo(8), reason: 'stages clear of the left edge');
          expect(dial.center.dx + r + 19, lessThanOrEqualTo(size.width - 8));
          final st = t.getRect(k('qbStart')), en = t.getRect(k('qbEnd'));
          expect(st.left, closeTo(16, .5));
          expect(en.right, closeTo(size.width - 16, .5));
          expect(t.getRect(k('qbBody')).top, greaterThanOrEqualTo(dial.center.dy + r + 19 - 4), reason: 'the body\'s lines start under the lowest stage');
          expect(st.bottom, lessThanOrEqualTo(t.getRect(k('act')).top - 8), reason: 'the times above the button');
          expect(t.getSize(k('qbMid')).height, greaterThanOrEqualTo(44));
          expect(st.height, greaterThanOrEqualTo(44));
        });
      }
    }
  }
}
