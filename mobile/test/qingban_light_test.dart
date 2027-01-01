// 轻伴's Today has one light, the moon (0.295.0; Tengbo, 2026-12-22, of the page after its redo: "它还不太高级 … 怎么才能
// 做的更加有高级感、有质感一点，有层次感一点？因为现在就像一张平的纸，然后我们把东西只贴上去", and picked "甲 月光（淡）" from
// pictures of the real page). The moon lights the sky round it, the card, the pills and the button stand in front of
// the sky with a shadow and a lit edge, and the sky has a fine grain. Nothing is added to the page and nothing moves;
// the page is laid out as it was; with Increase Contrast it is as it was; Bluemoon has none of it.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/screens/today.dart' show TodayScreen;
import 'package:fasting_app/ui/qb_light.dart';
import 'package:fasting_app/ui/sky.dart';
import 'package:fasting_app/ui/today_dial.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'qingban_today_test.dart' show k, openFast;

final night = DateTime(2027, 1, 10, 22, 10), noon = DateTime(2027, 1, 10, 12, 30);

const sizes = [Size(360, 800), Size(375, 667), Size(393, 852), Size(430, 932), Size(440, 956)];

/// What Today draws with a [T] (the season's Days, one tab to the right, has the same paper and cards since 0.335.0).
Finder painted<T extends CustomPainter>() => find.descendant(
      of: find.byType(TodayScreen, skipOffstage: false),
      matching: find.byWidgetPredicate((w) => w is CustomPaint && (w.painter is T || w.foregroundPainter is T), skipOffstage: false),
      skipOffstage: false,
    );
QbGlowPainter glow(WidgetTester t) => t.widget<CustomPaint>(painted<QbGlowPainter>()).painter! as QbGlowPainter;
List<QbLiftKind> lifted(WidgetTester t) => [for (final w in t.widgetList<CustomPaint>(painted<QbShadowPainter>())) (w.painter! as QbShadowPainter).kind];

/// What a painter puts on a page of [size], as pixels (r, g, b, a of each, not multiplied).
/// [room]: how far below its own box the painter may draw and be seen (a shadow).
Future<({ByteData px, int w})> shot(WidgetTester t, CustomPainter p, Size size, {double room = 0}) async {
  final rec = ui.PictureRecorder();
  p.paint(Canvas(rec), size);
  final pic = rec.endRecording();
  final data = await t.runAsync(() async {
    final img = await pic.toImage(size.width.ceil(), (size.height + room).ceil());
    return img.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  });
  return (px: data!, w: size.width.ceil());
}

({int r, int g, int b, int a}) at(({ByteData px, int w}) s, Offset o) {
  final i = (o.dy.round() * s.w + o.dx.round()) * 4;
  return (r: s.px.getUint8(i), g: s.px.getUint8(i + 1), b: s.px.getUint8(i + 2), a: s.px.getUint8(i + 3));
}

double lum(Color c) => c.computeLuminance();
double contrast(Color a, Color b) => (lum(a) > lum(b) ? (lum(a) + .05) / (lum(b) + .05) : (lum(b) + .05) / (lum(a) + .05));

void main() {
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    QbLight.glow = true;
    QbLight.lift = true;
    QbLight.grain = true;
  });

  group('the page', () {
    for (final size in sizes) {
      testWidgets('the light is there and the page is laid out as it was (${size.width.toInt()}x${size.height.toInt()})', (t) async {
        const keys = ['navSky', 'navPlan', 'orb', 'qbDial', 'qbCard', 'act'];
        await openFast(t, at: night, size: size);
        expect(painted<QbGlowPainter>(), findsOneWidget);
        expect(painted<QbGrainPainter>(), findsOneWidget);
        expect(lifted(t), unorderedEquals([QbLiftKind.pill, QbLiftKind.pill, QbLiftKind.card, QbLiftKind.glassButton]), reason: 'the two pills, the card and Hold to end fast');
        expect(painted<QbEdgePainter>(), findsNWidgets(3), reason: 'the pills and the card have a lit edge; the button has its own hairline');
        final lit = {for (final key in keys) key: t.getRect(k(key))};
        // the light never leaves the disc: its middle is the disc's own, on every phone
        final g = glow(t);
        expect((g.at - lit['orb']!.center).distance, lessThan(.5));
        expect(g.r, closeTo(lit['orb']!.width * 84 / 236, .01));
        expect(t.takeException(), isNull);

        QbLight.glow = QbLight.lift = QbLight.grain = false;
        await openFast(t, at: night, size: size);
        expect(painted<QbGlowPainter>(), findsNothing);
        expect({for (final key in keys) key: t.getRect(k(key))}, lit, reason: 'light and shadow take no room');
      });
    }

    testWidgets('with no fast: the same light, the card lifted, Start solid with its own shadow', (t) async {
      await openFast(t, at: noon, inH: null, lastH: 3);
      expect(painted<QbGlowPainter>(), findsOneWidget);
      expect(lifted(t), unorderedEquals([QbLiftKind.pill, QbLiftKind.pill, QbLiftKind.card, QbLiftKind.button]));
      final card = t.widget<Container>(k('qbRest')).decoration! as BoxDecoration;
      expect(card.gradient, isNotNull);
      expect(card.color, isNull);
      expect((glow(t).at - t.getCenter(k('orb'))).distance, lessThan(.5));
    });

    testWidgets('the light is as strong as the moon is lit', (t) async {
      await openFast(t, at: night, inH: 2);
      final early = glow(t).lit;
      await openFast(t, at: night, inH: 13.2);
      final late = glow(t).lit;
      expect(early, inInclusiveRange(.05, .2));
      expect(late, greaterThan(early + .5));
      await openFast(t, at: night, inH: 17);
      expect(glow(t).lit, 1, reason: 'full at the goal and no brighter past it');
      expect(QbGlowPainter.strength(0), .3, reason: 'never out');
      expect(QbGlowPainter.strength(1), 1);
      expect(QbGlowPainter.strength(3), 1);
    });

    testWidgets('nothing of it moves: seconds later the light stands where it stood, as strong as it was', (t) async {
      await openFast(t, at: night, inH: null, lastH: 3);
      final a = glow(t), grain = t.widget<CustomPaint>(painted<QbGrainPainter>()).painter! as QbGrainPainter;
      final at0 = a.at;
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final b = glow(t);
      expect(b.at, at0);
      expect(b.r, a.r);
      expect(b.lit, a.lit);
      expect((t.widget<CustomPaint>(painted<QbGrainPainter>()).painter! as QbGrainPainter).shouldRepaint(grain), isFalse);
    });

    testWidgets('Reduce Motion changes nothing of it', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await openFast(t, at: night);
      expect(painted<QbGlowPainter>(), findsOneWidget);
      expect(painted<QbGrainPainter>(), findsOneWidget);
      expect(lifted(t).length, 4);
    });

    testWidgets('Increase Contrast: the page as it was, a plain card with its hairline', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(highContrast: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await openFast(t, at: night);
      expect(painted<QbGlowPainter>(), findsNothing);
      expect(painted<QbGrainPainter>(), findsNothing);
      expect(lifted(t), isEmpty);
      final card = t.widget<Container>(k('qbCard')).decoration! as BoxDecoration;
      expect(card.color, const Color(0x12FFFFFF));
      expect(card.border, isNotNull);
    });

    testWidgets('each switch by itself', (t) async {
      QbLight.glow = false;
      await openFast(t, at: night);
      expect(painted<QbGlowPainter>(), findsNothing);
      expect(painted<QbGrainPainter>(), findsOneWidget);
      expect(lifted(t).length, 4);
      QbLight.glow = true;
      QbLight.grain = false;
      await openFast(t, at: night);
      expect(painted<QbGlowPainter>(), findsOneWidget);
      expect(painted<QbGrainPainter>(), findsNothing);
      QbLight.grain = true;
      QbLight.lift = false;
      await openFast(t, at: night);
      expect(lifted(t), isEmpty);
      expect((t.widget<Container>(k('qbCard')).decoration! as BoxDecoration).color, const Color(0x12FFFFFF));
      expect(painted<QbGlowPainter>(), findsOneWidget);
    });

    testWidgets('Bluemoon has the light too (0.311.0), on its own blue sky; with the page of 0.310 it has none', (t) async {
      await openFast(t, at: night, china: false, season: false);
      expect(painted<QbGlowPainter>(), findsOneWidget);
      expect(painted<QbGrainPainter>(), findsOneWidget);
      expect(lifted(t), isNotEmpty);
      await openFast(t, at: noon, china: false, season: false, inH: null, lastH: 3);
      expect(painted<QbGlowPainter>(), findsOneWidget);
      expect(lifted(t), isNotEmpty);
      newTodayAll = false;
      addTearDown(() => newTodayAll = true);
      await openFast(t, at: night, china: false, season: false);
      expect(painted<QbGlowPainter>(), findsNothing);
      expect(painted<QbGrainPainter>(), findsNothing);
      expect(lifted(t), isEmpty);
      expect(painted<QbEdgePainter>(), findsNothing);
    });
  });

  group('what is drawn', () {
    const page = Size(393, 852), disc = Offset(196, 330), r = 118.0;

    testWidgets('at night the moon glows, strongest at its edge, and nothing is drawn inside the disc', (t) async {
      final full = await shot(t, QbGlowPainter(SkyTheme.paperNight, disc, r, 1), page);
      for (final f in [0.0, .5, .9, .98]) {
        expect(at(full, disc + Offset(r * f, 0)).a, 0, reason: 'the unlit part of the disc is see-through: no light behind it ($f)');
      }
      final rim = at(full, disc + const Offset(r * 1.04, 0)), far = at(full, disc + const Offset(r * 1.5, 0));
      // the strengths below are those of "轻两档" (0.298.0; Tengbo found 0.295.0's glow and shadows too much): four
      // tenths of the first glow, a quarter of the button's shadow. Each check still asks that the light or shadow is there.
      expect(rim.a, inExclusiveRange(25, 70));
      expect(far.a, lessThan(rim.a));
      expect(far.a, greaterThan(0));
      expect(rim.r, greaterThan(rim.b), reason: 'warm on the season\'s paper');
      final begun = await shot(t, QbGlowPainter(SkyTheme.paperNight, disc, r, .1), page);
      expect(at(begun, disc + const Offset(r * 1.04, 0)).a, inExclusiveRange(10, rim.a * .5), reason: 'a moon that has only begun glows faintly');
      final cool = at(await shot(t, QbGlowPainter(SkyTheme.night, disc, r, 1), page), disc + const Offset(r * 1.04, 0));
      expect(cool.b, greaterThan(cool.r), reason: 'cool from the everyday moon');
      // the corners are darker than the middle
      final corner = at(full, const Offset(4, 846));
      expect(corner.a, greaterThan(40));
      expect(corner.r + corner.g + corner.b, 0);
    });

    testWidgets('on the paper by day nothing glows: the disc casts a warm shadow under it', (t) async {
      final s = await shot(t, QbGlowPainter(SkyTheme.paperDay, disc, r, 1), page);
      expect(at(s, disc).a, 0);
      final under = at(s, disc + const Offset(0, r * 1.08)), over = at(s, disc - const Offset(0, r * 1.15));
      expect(under.a, greaterThan(30));
      expect(under.r, greaterThan(under.b), reason: 'warm');
      expect(over.r, greaterThan(240), reason: 'light above the disc, no shadow there');
      expect(under.r, lessThan(over.r - 25), reason: 'a shadow, darker than the paper');
    });

    testWidgets('on a blue sky by day the sun has its light and casts no shadow', (t) async {
      final s = await shot(t, QbGlowPainter(SkyTheme.day, disc, r, 1, sun: true), page);
      expect(at(s, disc).a, 0);
      for (final o in [const Offset(0, r * 1.06), const Offset(0, -r * 1.06), const Offset(r * 1.06, 0)]) {
        final p = at(s, disc + o);
        expect(p.a, inExclusiveRange(18, 45));
        expect(p.r, greaterThan(240));
        expect(p.b, greaterThan(240));
      }
    });

    testWidgets('a shadow falls only outside its shape, and a pressed button\'s shadow shrinks with it', (t) async {
      const size = Size(360, 200);
      for (final c in [SkyTheme.paperNight, SkyTheme.paperDay, SkyTheme.day]) {
        final s = await shot(t, QbShadowPainter(c, QbLiftKind.card, 26, 1, null), size, room: 80);
        for (final o in [const Offset(180, 100), const Offset(180, 197), const Offset(3, 100), const Offset(180, 3)]) {
          expect(at(s, o).a, 0, reason: 'the card is see-through: nothing under it');
        }
        expect(at(s, const Offset(180, 212)).a, greaterThan(12), reason: 'and its shadow below it');
      }
      const btn = Size(360, 54);
      final rest = await shot(t, QbShadowPainter(SkyTheme.night, QbLiftKind.glassButton, 999, 1, null), btn);
      final held = await shot(t, QbShadowPainter(SkyTheme.night, QbLiftKind.glassButton, 999, .97, null), btn);
      expect(at(rest, const Offset(40, 0)).a, 0);
      expect(at(held, const Offset(40, 0)).a, greaterThan(0), reason: 'no bare gap between a pressed button and its shadow');
      expect(at(held, const Offset(180, 27)).a, 0);
      // a solid button's shadow has the button's own colour
      final red = await shot(t, QbShadowPainter(SkyTheme.paperDay, QbLiftKind.button, 999, 1, const Color(0xFFB8322A)), btn, room: 40);
      final p = at(red, const Offset(180, 64));
      expect(p.a, inExclusiveRange(6, 20), reason: 'there, and too faint to read as a glow under the button');
      expect(p.r, greaterThan(p.g + 40));
    });

    testWidgets('the edge is brightest at the top, and by day no light lies over the card\'s words', (t) async {
      const size = Size(360, 200);
      final nightEdge = await shot(t, QbEdgePainter(SkyTheme.paperNight, QbLiftKind.card, 26), size);
      final top = at(nightEdge, const Offset(180, 0)), side = at(nightEdge, const Offset(0, 150)), foot = at(nightEdge, const Offset(180, 199));
      expect(top.a, greaterThan(side.a + 60));
      expect(top.a, greaterThan(foot.a + 60));
      expect(at(nightEdge, const Offset(180, 20)).a, inExclusiveRange(0, 30), reason: 'a little of the moon\'s light on the card\'s top');
      final dayEdge = await shot(t, QbEdgePainter(SkyTheme.paperDay, QbLiftKind.card, 26), size);
      expect(at(dayEdge, const Offset(180, 20)).a, 0);
      expect(at(dayEdge, const Offset(180, 100)).a, 0);
      final pill = await shot(t, QbEdgePainter(SkyTheme.night, QbLiftKind.pill, 999), const Size(190, 44));
      expect(at(pill, const Offset(95, 0)).a, greaterThan(at(pill, const Offset(95, 43)).a + 30));
      expect(at(pill, const Offset(95, 22)).a, 0);
    });

    testWidgets('the grain is one small tile, made once, and stands still', (t) async {
      final a = QbGrainPainter.tiles(2), b = QbGrainPainter.tiles(2);
      expect(a, isNotNull);
      expect(identical(a!.$1, b!.$1), isTrue, reason: 'made once');
      expect(a.$1.width, 400);
      final data = (await t.runAsync(() => a.$1.toByteData(format: ui.ImageByteFormat.rawStraightRgba)))!;
      var specks = 0;
      for (var i = 3; i < data.lengthInBytes; i += 4) {
        if (data.getUint8(i) > 0) specks++;
      }
      // about 1,540 specks, each a pixel or a few with their soft edges, on 160,000
      expect(specks, inInclusiveRange(1200, 12000));
      // a running fast does not repaint it: only another kind of sky does
      final p = QbGrainPainter(SkyTheme.paperNight, 2);
      expect(QbGrainPainter(SkyTheme.paperNight, 2).shouldRepaint(p), isFalse);
      expect(QbGrainPainter(SkyTheme.paperDay, 2).shouldRepaint(p), isTrue);
      final s = await shot(t, p, const Size(393, 852));
      var seen = 0;
      for (var y = 0; y < 852; y += 3) {
        for (var x = 0; x < 393; x += 3) {
          if (at(s, Offset(x.toDouble(), y.toDouble())).a > 0) seen++;
        }
      }
      expect(seen, greaterThan(200), reason: 'laid over the whole sky');
      expect(QbGrainPainter.alphas(SkyTheme.paperNight).$1, lessThanOrEqualTo(.06), reason: 'fine: it never reads as noise');
      expect(QbGrainPainter.alphas(SkyTheme.day).$1, lessThanOrEqualTo(.12));
    });
  });

  group('the card stays a lift of white, and its words read', () {
    for (final (name, c) in [('the ink night', SkyTheme.paperNight), ('the paper day', SkyTheme.paperDay), ('the everyday night', SkyTheme.night), ('the everyday day', SkyTheme.day)]) {
      test(name, () {
        final g = QbLight.card(c).gradient! as LinearGradient;
        for (final x in g.colors) {
          expect((x.r, x.g, x.b), (1.0, 1.0, 1.0), reason: '浮白: white and no colour of its own');
        }
        expect(g.colors.first.a, greaterThan(g.colors.last.a), reason: 'whiter at the top, where the light falls');
        // over the sky behind it (the card stands in the lower half), with the light on its top at night
        for (final sky in [c.bands[7], c.bands[11]]) {
          for (final face in g.colors) {
            var under = Color.alphaBlend(face, sky);
            if (c.dark) under = Color.alphaBlend(QbLight.tint(c, false).withValues(alpha: .10), under);
            expect(contrast(c.ink, under), greaterThan(7));
            expect(contrast(c.ink2, under), greaterThan(4.5));
          }
        }
        expect(QbToday.card(c).color, isNotNull, reason: 'without the light it is the plain card');
      });
    }
  });
}
