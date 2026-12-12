// 轻伴's 「节后轻断季」 on Friends (Tengbo, 2026-12-10, the 定稿 board's screen 9 "朋友 · 红灯笼"): a group's sky is a night
// with a garland of red 花灯, one per person, lit while that person's fast runs (also past the goal) and out once it is
// ended (Tengbo, 2026-12-11), dashed while resting; a past day keeps a lamp lit for a fast that day; the day's 节气 in brush on the right and 「节后轻断 · 第 N 天 / 21」 at the bottom left; the line
// under it counts the lit lanterns. Only while the season's look is on; never in Bluemoon.
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/friends.dart';
import 'package:fasting_app/core/solar_terms.dart';
import 'package:fasting_app/screens/friends_spring.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'friends_ui_test.dart' show FakeFriends, openFriends, settle;
import 'me_test.dart' show step, k;

String _first(int day) => addDays(dayKey(DateTime.now().millisecondsSinceEpoch), 1 - day);

Future<Store> openGroup(WidgetTester t, {int? day = 7, bool festive = true, bool china = true, bool dark = false, Size size = const Size(412, 915)}) async {
  editionOverride = china ? Edition.china : null;
  CloudCfg.cnForTests = china ? ('https://cn.example.com', 'k') : null;
  final s = await openFriends(t,
      fake: FakeFriends(groups: [FakeFriends.g('g1', '节后一起轻断食', 6)]),
      lang: 'zh',
      size: size,
      extra: {'ramOn': false, 'theme': dark ? 'dark' : 'light'},
      prefs: {
        if (day != null) Store.springPreviewKey: _first(day),
        if (!festive) Store.festiveOffKey: true,
      });
  await step(t, 1500);
  return s;
}

/// The lantern a person's place shows: lit, rest or dark, read from its key.
String lampOf(WidgetTester t, String uid) {
  final keys = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('frLamp-$uid-'));
  expect(keys, findsOneWidget, reason: uid);
  return (t.widget(keys).key! as ValueKey<String>).value.split('-').last;
}

void main() {
  setUp(() => Orb.flat = false);
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
  });

  testWidgets('a lantern per person: lit while the fast runs, out once it is ended, dashed while resting', (t) async {
    await openGroup(t);
    expect(lampOf(t, 'u1'), 'lit', reason: 'fasting');
    expect(lampOf(t, 'u2'), 'lit', reason: 'reached the goal, the fast still running (an older database keeps that)');
    expect(lampOf(t, 'u3'), 'lit', reason: 'fasting');
    expect(lampOf(t, 'u4'), 'rest', reason: 'resting');
    expect(lampOf(t, 'u5'), 'dark', reason: 'no fast');
    expect(lampOf(t, 'u6'), 'dark', reason: 'ended early: the lamp goes out');
    expect(t.takeException(), isNull);
    await settle(t);
  });

  testWidgets('a fast ended at the goal puts its lamp out; past the goal and going on keeps it lit', (t) async {
    editionOverride = Edition.china;
    CloudCfg.cnForTests = ('https://cn.example.com', 'k');
    await openFriends(t,
        fake: FakeFriends(groups: [FakeFriends.g('g1', '节后一起轻断食', 6)], more: {
          'u2': {'still_fasting': true, 'goal_reached': true},
          'u6': {'status': 'reached', 'progress': 1.0, 'still_fasting': false, 'goal_reached': true},
        }),
        lang: 'zh',
        extra: {'ramOn': false},
        prefs: {Store.springPreviewKey: _first(7)});
    await step(t, 1500);
    expect(lampOf(t, 'u2'), 'lit', reason: 'past the goal and still fasting');
    expect(lampOf(t, 'u6'), 'dark', reason: 'reached the goal and ended');
    expect(t.widget<Text>(k('frSum')).data, contains('3 盏灯亮着 · 1 人休息'));
    await settle(t);
  });

  test('the rule: today only a running fast; a past day any fast that day', () {
    expect(frSpringLit({'status': 'fasting'}), isTrue);
    expect(frSpringLit({'status': 'reached', 'still_fasting': true}), isTrue);
    expect(frSpringLit({'status': 'reached'}), isTrue, reason: 'an older database cannot say, so a reached goal keeps it');
    expect(frSpringLit({'status': 'reached', 'still_fasting': false}), isFalse);
    expect(frSpringLit({'status': 'fasted'}), isFalse);
    expect(frSpringLit({'status': 'resting'}) || frSpringLit({'status': 'none'}) || frSpringLit(null), isFalse);
    for (final st in ['reached', 'fasted', 'fasting']) {
      expect(frSpringLit({'status': st, 'still_fasting': false}, today: false), isTrue, reason: st);
    }
    expect(frSpringLit({'status': 'resting'}, today: false), isFalse);
    expect(frSpringSummary([
      {'status': 'fasted'},
      {'status': 'reached', 'still_fasting': false}
    ], '周三', today: false), '周三 · 2 盏灯亮着');
  });

  testWidgets('the 节气 in brush, the season\'s chip, and the line counts the lit lanterns', (t) async {
    await openGroup(t);
    final term = termOfDay();
    expect(find.text('节后轻断 · 第 7 天 / 21'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^${term.term.zh}，')), findsOneWidget);
    expect(t.widget<Text>(k('frSum')).data, contains('3 盏灯亮着 · 1 人休息'));
    expect(frSpringSummary([
      {'status': 'fasting'},
      {'status': 'none'}
    ], '今天'), '今天 · 1 盏灯亮着');
    await settle(t);
  });

  testWidgets('the 二十四节气 chip stays in the season, beside the season\'s chip, and opens the ring', (t) async {
    await openGroup(t);
    final sky = t.getRect(k('frSky')), sign = t.getRect(k('frSign')), chip = t.getRect(k('frSpringChip'));
    expect(sign.height, greaterThanOrEqualTo(44), reason: 'a full-size place to tap');
    expect(sign.right, lessThanOrEqualTo(chip.left), reason: 'side by side, the ring first as all year');
    expect((sign.center.dy - chip.center.dy).abs(), lessThan(1), reason: 'on one line');
    expect(chip.right, lessThanOrEqualTo(sky.right - 12), reason: 'both fit inside the sky');
    expect(sign.left, closeTo(sky.left + 12, 1));
    await t.tap(k('frSign'));
    await step(t, 1200);
    expect(k('termRing'), findsOneWidget);
    expect(k('termCard-${termOfDay().term.k}'), findsOneWidget, reason: 'opens on this term');
    await settle(t);
  });

  testWidgets('a tap on a lantern still picks the person; the lanterns sit left of the 节气 column', (t) async {
    await openGroup(t);
    await t.tap(k('frStar-u3'));
    await step(t, 600);
    expect(k('frSel'), findsWidgets);
    final sky = t.getRect(k('frSky'));
    for (final u in ['u1', 'u2', 'u3', 'u4', 'u5', 'u6']) {
      final r = t.getRect(k('frStar-$u'));
      expect(r.right, lessThan(sky.left + (358 - 92) * sky.width / 358), reason: '$u clear of the column');
      expect(r.width, greaterThanOrEqualTo(44));
    }
    await settle(t);
  });

  testWidgets('the everyday paper sky with 节日外观 off, outside the season, and Bluemoon keeps its own', (t) async {
    for (final (festive, day, china) in [(false, 7, true), (true, null, true), (true, 7, false)]) {
      await openGroup(t, festive: festive, day: day, china: china);
      expect(find.byType(CustomPaint).evaluate().where((e) => (e.widget as CustomPaint).painter is HuaDengPainter), isEmpty, reason: '$festive $day $china');
      expect(k('frSpringChip'), findsNothing);
      await settle(t);
    }
  });

  for (final w in [360.0, 412.0, 430.0]) {
    testWidgets('fits at $w pt, light and dark: at least 16 pt margins and centred, the chip inside the sky, no overflow', (t) async {
      for (final dark in [false, true]) {
        await openGroup(t, dark: dark, size: Size(w, 915));
        final sky = t.getRect(k('frSky')), chip = t.getRect(k('frSpringChip'));
        // the board keeps its 358 points on a wider phone and is centred, as every group's sky is
        expect(sky.left, greaterThanOrEqualTo(16));
        expect(w - sky.right, closeTo(sky.left, .5));
        expect(sky.contains(chip.topLeft) && sky.contains(chip.bottomRight), isTrue);
        expect(t.takeException(), isNull);
        await settle(t);
      }
    });
  }

  test('ten places, all left of the 节气 column, five under five on the same strings', () {
    expect(springSlots.length, frMaxMembers);
    for (var i = 0; i < 5; i++) {
      expect(springSlots[i + 5][0], springSlots[i][0]);
      expect(springSlots[i + 5][1] - springSlots[i][1], greaterThan(90));
    }
    expect(springSlots.every((p) => p[0] + 26 < 358 - 92), isTrue);
  });
}
