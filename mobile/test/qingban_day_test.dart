// 轻伴's day sky on Today (0.298.0; Tengbo, 2026-12-22, once the night had its real stars: "如果我们在月亮后面加了星星 那么
// 早上的太阳我们加什么呢", and picked "平日用甲，过年纸面加洒金" from a page that moves). By day the sun's light breathes;
// on the season's paper the sun warms the paper round it and the paper is flecked with gold leaf that now and then
// catches the light. Nothing crosses the sky, nothing takes room on the page, and with Reduce Motion, in Low Power
// Mode, on another tab or in the background all of it stands still. With Increase Contrast and in Bluemoon it is not
// there; the night keeps its still light and its stars.
import 'dart:math' as math;

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/native/device.dart';
import 'package:fasting_app/ui/qb_day.dart';
import 'package:fasting_app/ui/sky.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'qingban_light_test.dart' show at, painted, shot, sizes;
import 'qingban_today_test.dart' show k, openFast;

final night = DateTime(2027, 1, 10, 22, 10), noon = DateTime(2027, 1, 10, 12, 30);

QbDayPainter day(WidgetTester t) => t.widget<CustomPaint>(painted<QbDayPainter>()).painter! as QbDayPainter;
Size daySize(WidgetTester t) => t.getSize(painted<QbDayPainter>());
double shown(WidgetTester t) => t.widget<AnimatedOpacity>(find.ancestor(of: painted<QbDayPainter>(), matching: find.byType(AnimatedOpacity), matchRoot: false).first).opacity;
List<QbFlake> gold(WidgetTester t) {
  final p = day(t);
  return QbDayPainter.flakes(daySize(t), p.floor, p.at, p.r * 95 / 84);
}

/// The second, within the light's long rhythm, at which it is furthest out, and the one at which it is furthest in.
(double, double) farAndNear() {
  var hi = 0.0, lo = 0.0;
  for (var s = 0.0; s < QbDay.period * QbDay.swell; s += .1) {
    if (QbDay.breathAt(s) > QbDay.breathAt(hi)) hi = s;
    if (QbDay.breathAt(s) < QbDay.breathAt(lo)) lo = s;
  }
  return (hi, lo);
}

void main() {
  // the 洒金 is switched off since 0.302.0 (Tengbo, 2026-12-23: "把它取消掉吧 … 反而看着很碍眼"); these tests turn it on, so
  // the gold stays right for the day he asks for it back, and one test below holds the app as it ships
  final leafShips = QbDay.leaf;
  setUp(() {
    Device.lowPowerIs = false;
    QbDay.leaf = true;
  });
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    Device.lowPowerIs = null;
    QbDay.breath = true;
    QbDay.leaf = leafShips;
  });

  group('the page', () {
    for (final size in sizes) {
      testWidgets('by day the light breathes round the sun and takes no room (${size.width.toInt()}x${size.height.toInt()})', (t) async {
        const keys = ['navSky', 'navPlan', 'orb', 'qbDial', 'qbCard', 'act'];
        await openFast(t, at: noon, season: false, size: size);
        expect(painted<QbDayPainter>(), findsOneWidget);
        final p = day(t), with_ = {for (final key in keys) key: t.getRect(k(key))};
        expect(shown(t), 1);
        expect(p.t, isNotNull, reason: 'the light lives');
        expect(p.leaf, 0, reason: 'an everyday sky has no gold and no specks');
        // the light never leaves the sun: its middle is the disc's own, on every phone
        expect((p.at - with_['orb']!.center).distance, lessThan(.5));
        expect(p.r, closeTo(with_['orb']!.width * 84 / 236, .01));
        expect(daySize(t), size, reason: 'the whole sky');
        expect(t.takeException(), isNull);

        QbDay.breath = QbDay.leaf = false;
        await openFast(t, at: noon, season: false, size: size);
        expect(painted<QbDayPainter>(), findsNothing);
        expect({for (final key in keys) key: t.getRect(k(key))}, with_, reason: 'light takes no room');
      });

      testWidgets('on the season\'s paper the gold lies in the sky, off the sun and above the card (${size.width.toInt()}x${size.height.toInt()})', (t) async {
        await openFast(t, at: noon, size: size);
        final p = day(t), orb = t.getRect(k('orb')), card = t.getRect(k('qbCard'));
        expect(p.c.paper, isTrue);
        expect(p.leaf, 1);
        expect(p.floor, lessThanOrEqualTo(card.top + 1));
        final f = gold(t);
        // the gold was thinned to six tenths (Tengbo, 2026-12-22, picked "轻两档"): 37 flakes on the smallest phone
        expect(f.length, inInclusiveRange(25, 110));
        for (final x in f) {
          expect((x.at - orb.center).distance, greaterThan(orb.width * 95 / 236), reason: 'no gold on the sun, nor right at its edge');
          expect(x.at.dy, lessThan(card.top));
          expect(x.at.dx, inInclusiveRange(0, size.width));
          expect(x.alpha, inInclusiveRange(0, .8), reason: 'pale: it is in the paper, not on it');
          expect(x.size, lessThan(4));
        }
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('it breathes: ten pictures a second, and the light is further out or in as the seconds pass', (t) async {
      await openFast(t, at: noon, season: false);
      final clock = day(t).t!, v0 = clock.value;
      await t.pump(const Duration(seconds: 1));
      expect(clock.value, closeTo(v0 + 1, .11));
      final seen = <double>[];
      for (var i = 0; i < 12; i++) {
        seen.add(QbDay.breathAt(clock.value));
        await t.pump(const Duration(seconds: 1));
      }
      expect(seen.reduce(math.max) - seen.reduce(math.min), greaterThan(.4), reason: 'a breath in nine seconds');
      // slow: between two pictures the light changes by a few hundredths at most, never a flicker
      for (var s = 0.0; s < 200; s += .1) {
        expect(QbDay.breathAt(s), inInclusiveRange(0, 1));
        expect((QbDay.breathAt(s + .1) - QbDay.breathAt(s)).abs(), lessThan(.03));
      }
      expect(QbDay.breathAt(null), .5, reason: 'standing still it rests at its middle');
    });

    testWidgets('the gold does not move, and only now and then a flake catches the light', (t) async {
      await openFast(t, at: noon);
      final a = gold(t);
      await t.pump(const Duration(seconds: 3));
      final b = gold(t);
      expect(identical(a, b), isTrue, reason: 'the same sheet');
      var most = 0, ever = 0;
      for (var s = 0.0; s < 60; s += .1) {
        most = math.max(most, a.where((f) => f.glint(s) > .5).length);
      }
      for (final f in a) {
        var hit = false;
        for (var s = 0.0; s < 20 && !hit; s += .1) {
          hit = f.glint(s) > .9;
        }
        if (hit) ever++;
        expect(f.glint(null), 0);
      }
      expect(most, lessThan(a.length ~/ 4), reason: 'some at a time, never the whole sheet');
      expect(ever, a.length, reason: 'every flake has its moment within twenty seconds');
    });

    testWidgets('with no fast the same light and gold stand over the same sun', (t) async {
      await openFast(t, at: noon, inH: null, lastH: 3);
      final p = day(t);
      expect(p.t, isNotNull);
      expect(p.leaf, 1);
      expect((p.at - t.getCenter(k('orb'))).distance, lessThan(.5));
      expect(p.floor, lessThanOrEqualTo(t.getRect(k('qbRest')).top + 1));
      expect(gold(t).length, greaterThan(40));
    });

    testWidgets('at night it is gone and its clock stands: the moon\'s light does not breathe', (t) async {
      await openFast(t, at: night, season: false);
      expect(shown(t), 0);
      expect(day(t).t, isNull);
      await openFast(t, at: night);
      expect(shown(t), 0);
      expect(day(t).t, isNull);
      expect(day(t).leaf, 0, reason: 'no gold on the ink night');
    });

    testWidgets('Reduce Motion: the light rests at its middle, the gold is there and no flake glints', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await openFast(t, at: noon);
      expect(day(t).t, isNull);
      expect(day(t).leaf, 1);
      expect(gold(t).length, greaterThan(40));
      await openFast(t, at: noon, season: false);
      expect(day(t).t, isNull);
      expect(shown(t), 1);
    });

    testWidgets('Low Power Mode: it stands still, and lives again when it is off and the app comes back', (t) async {
      Device.lowPowerIs = true;
      await openFast(t, at: noon);
      expect(day(t).t, isNull);
      Device.lowPowerIs = false;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await t.pump();
      expect(day(t).t, isNull, reason: 'the app is not in front');
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump();
      await t.pump();
      expect(day(t).t, isNotNull);
    });

    testWidgets('the clock stops while another tab shows and while the app is away, and no timer is left behind', (t) async {
      await openFast(t, at: noon);
      final clock = day(t).t!;
      await t.tap(find.byKey(const ValueKey('tab3')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(day(t).t, isNull, reason: 'Me is in front');
      final v1 = clock.value;
      await t.pump(const Duration(seconds: 2));
      expect(clock.value, v1);
      await t.tap(find.byKey(const ValueKey('tab0')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(day(t).t, isNotNull);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump();
      expect(day(t).t, isNull);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump();
    });

    testWidgets('Increase Contrast: the page as it was, no light that breathes and no gold', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(highContrast: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await openFast(t, at: noon);
      expect(painted<QbDayPainter>(), findsNothing);
    });

    testWidgets('as the app ships, the season\'s paper has no gold in it and the sun\'s warmth still breathes', (t) async {
      expect(leafShips, isFalse, reason: 'Tengbo took the 洒金 out, 2026-12-23');
      QbDay.leaf = leafShips;
      await openFast(t, at: noon);
      expect(day(t).leaf, 0);
      expect(day(t).t, isNotNull, reason: 'the light still breathes');
      expect(day(t).c.paper, isTrue);
    });

    testWidgets('each switch by itself', (t) async {
      QbDay.leaf = false;
      await openFast(t, at: noon);
      expect(day(t).leaf, 0);
      expect(day(t).t, isNotNull, reason: 'the light still breathes');
      QbDay.leaf = true;
      QbDay.breath = false;
      await openFast(t, at: noon);
      expect(day(t).leaf, 1);
      expect(day(t).t, isNotNull, reason: 'the gold still glints');
      await openFast(t, at: noon, season: false);
      expect(day(t).t, isNull, reason: 'with neither light nor gold there is nothing to run a clock for');
    });

    testWidgets('Bluemoon has the day\'s light too (0.311.0), and never the gold: it has no paper', (t) async {
      await openFast(t, at: noon, china: false, season: false);
      expect(painted<QbDayPainter>(), findsOneWidget);
      expect(find.byType(QbDaySky), findsOneWidget);
      expect(day(t).leaf, 0);
      expect(day(t).c.paper, isFalse);
    });
  });

  group('what is drawn', () {
    const page = Size(393, 852), disc = Offset(196, 330), r = 104.0;

    testWidgets('on a blue sky: light round the sun, most at its edge, more of it at the top of a breath, none inside the disc', (t) async {
      final (far, near) = farAndNear();
      // a sheet large enough to hold all of the light
      const page = Size(800, 800), disc = Offset(400, 400);
      final out = await shot(t, QbDayPainter(SkyTheme.day, disc, r, .5, floor: 500, t: ValueNotifier(far)), page);
      final in_ = await shot(t, QbDayPainter(SkyTheme.day, disc, r, .5, floor: 500, t: ValueNotifier(near)), page);
      final still = await shot(t, QbDayPainter(SkyTheme.day, disc, r, .5, floor: 500), page);
      final edge = disc + const Offset(0, -(r + 4)), mid = disc + const Offset(0, -(r + 60)), away = disc + const Offset(0, -(r * 3.3 + 4));
      expect(at(out, disc).a, 0);
      expect(at(out, disc + const Offset(r - 6, 0)).a, 0);
      expect(at(out, edge).a, greaterThan(at(out, mid).a));
      expect(at(out, mid).a, greaterThan(0));
      expect(at(out, away).a, 0);
      expect(at(out, edge).a, greaterThan(at(still, edge).a));
      expect(at(still, edge).a, greaterThan(at(in_, edge).a));
      expect(at(in_, edge).a, greaterThan(20), reason: 'the light never goes out');
      final px = at(out, edge);
      expect(px.r, greaterThan(240));
      expect(px.b, greaterThan(220), reason: 'a warm white, not a colour');
      // a fuller sun stands in a little more light
      final full = await shot(t, QbDayPainter(SkyTheme.day, disc, r, 1, floor: 500), page);
      final begun = await shot(t, QbDayPainter(SkyTheme.day, disc, r, 0, floor: 500), page);
      expect(at(full, edge).a, greaterThan(at(begun, edge).a));
      expect(at(begun, edge).a, greaterThan(20));
    });

    testWidgets('on the season\'s paper: the sun warms the paper round it, and the gold is gold', (t) async {
      final warm = await shot(t, QbDayPainter(SkyTheme.paperDay, disc, r, .5, floor: 500), page);
      final edge = at(warm, disc + const Offset(0, -(r + 4)));
      expect(at(warm, disc).a, 0);
      expect(edge.a, greaterThan(30));
      expect(edge.r, greaterThan(edge.b + 60), reason: 'warm, as gold leaf on cream');
      expect(at(warm, disc + const Offset(0, -(r * 2.5 + 4))).a, 0);

      QbDay.breath = false;
      final flakes = QbDayPainter.flakes(page, 500, disc, r * 95 / 84);
      final big = flakes.where((f) => f.size > 2.4 && f.alpha > .5).first;
      final peak = (math.pi / 2 - big.phase) / (2 * math.pi) * big.period + big.period;
      expect(big.glint(peak), closeTo(1, .01));
      final lying = await shot(t, QbDayPainter(SkyTheme.paperDay, disc, r, .5, floor: 500, leaf: 1), page);
      final lit = await shot(t, QbDayPainter(SkyTheme.paperDay, disc, r, .5, floor: 500, leaf: 1, t: ValueNotifier(peak)), page);
      final a = at(lying, big.at), b = at(lit, big.at);
      expect(a.a, greaterThan(60));
      expect(a.r, greaterThan(a.b + 80), reason: 'gold');
      expect(b.g, greaterThan(a.g + 20), reason: 'catching the light it is paler and brighter');
      expect(b.a, greaterThan(a.a));
      // nothing but flakes: most of the sheet is bare, and the disc and the page under the sky have none
      var inked = 0;
      for (var y = 0; y < 500; y += 2) {
        for (var x = 0; x < 393; x += 2) {
          if (at(lying, Offset(x.toDouble(), y.toDouble())).a > 0) inked++;
        }
      }
      expect(inked, inInclusiveRange(40, 2000), reason: 'of 49,000 points looked at');
      expect(at(lying, disc).a, 0);
      for (var x = 0; x < 393; x += 3) {
        expect(at(lying, Offset(x.toDouble(), 520)).a, 0);
      }
      // half the gold: half as strong
      final half = await shot(t, QbDayPainter(SkyTheme.paperDay, disc, r, .5, floor: 500, leaf: .5), page);
      expect(at(half, big.at).a, closeTo(a.a / 2, 6));
    });

    test('how much gold shows: all on the paper by day, fading as the evening comes, none on any other sky', () {
      expect(QbDay.leafOn(SkyTheme.paperDay), 1);
      expect(QbDay.leafOn(SkyTheme.paperNight), 0);
      for (final c in [SkyTheme.day, SkyTheme.morning, SkyTheme.dawn, SkyTheme.sunset, SkyTheme.night]) {
        expect(QbDay.leafOn(c), 0);
      }
      var last = 1.0;
      for (var i = 0; i <= 100; i++) {
        final c = SkyTheme.lerp(SkyTheme.paperDay, SkyTheme.paperNight, i / 100), v = QbDay.leafOn(c);
        expect(v, lessThanOrEqualTo(last + 1e-9), reason: 'it only fades');
        if (c.dark) expect(v, 0);
        // never a jump: gone before the paper turns to ink
        expect(last - v, lessThan(.03));
        last = v;
      }
    });

    test('the sheet is the same sheet each time, and a wider phone has more of it', () {
      final a = qbFlakes(const Size(393, 852), 456, const Offset(196, 287), 118), b = qbFlakes(const Size(393, 852), 456, const Offset(196, 287), 118);
      expect(a.length, b.length);
      for (var i = 0; i < a.length; i++) {
        expect(a[i].at, b[i].at);
        expect(a[i].period, inInclusiveRange(7, 18));
      }
      // 57 since the gold was thinned to six tenths (Tengbo, 2026-12-22, picked "轻两档"); it was 96
      expect(a.length, inInclusiveRange(48, 68));
      expect(qbFlakes(const Size(440, 956), 520, const Offset(220, 330), 130).length, greaterThan(a.length));
    });
  });
}
