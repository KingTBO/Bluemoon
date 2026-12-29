// Today's card and its two pills are glass (0.336.0; Tengbo, 2026-12-29: "Alicja和zuzan说 能不能试试看把这个换成liquid
// glass的样子 我们要不要做做看？", from three ways on real pages "我觉得丙挺好的 不过 那么上面两个小窗口 就是左上角和右上角
// 是不是应该也要这样？", and on the card that asked picked "三样一起换"). The card lets the sky through, blurs what is behind
// it a little and has a rim that is bright at the upper left and the lower right; at night the stars go on behind it.
// Not on Android, not on the season's paper by day, not with Increase Contrast; the figures' lines and names and the
// finger's hold end where the card begins, as before; the page is laid out as it was.
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/ui/qb_light.dart';
import 'package:fasting_app/ui/qb_stars.dart';
import 'package:fasting_app/ui/sky.dart';
import 'package:fasting_app/ui/today_dial.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'qingban_days_test.dart' show openDays;
import 'qingban_light_test.dart' show at, contrast, lifted, night, noon, painted, shot;
import 'qingban_stars_test.dart' show china, launch, qbDisc, qbFloor, qbR, qbW, shLat, shLon, sky, skySize;
import 'qingban_today_test.dart' show k, openFast, step;

List<QbEdgePainter> edges(WidgetTester t) => [for (final w in t.widgetList<CustomPaint>(painted<QbEdgePainter>())) w.foregroundPainter! as QbEdgePainter];
Finder blurUnder(String key) => find.ancestor(of: k(key), matching: find.byWidgetPredicate((w) => w is BackdropFilter && w.filterConfig != null && w.child is Container));

/// A test on an iPhone. The platform is put back before the test ends, as the framework asks.
void iphoneTest(String name, Future<void> Function(WidgetTester t) body) => testWidgets(name, (t) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  try {
    await body(t);
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
});

void main() {
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    QbGlass.card = true;
    QbGlass.pills = true;
    QbGlass.days = true;
    QbLight.lift = true;
  });

  group('where it is glass', () {
    test('on an iPhone by night and by day, and on the season\'s ink night; not on its paper by day, and not on Android', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      expect(QbGlass.at(SkyTheme.night), isTrue);
      expect(QbGlass.at(SkyTheme.day), isTrue);
      expect(QbGlass.at(SkyTheme.paperNight), isTrue);
      expect(QbGlass.at(SkyTheme.paperDay), isFalse, reason: 'nothing is behind a card on paper');
      QbGlass.card = false;
      expect(QbGlass.at(SkyTheme.night), isFalse);
      QbGlass.card = true;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(QbGlass.at(SkyTheme.night), isFalse, reason: 'Android\'s surfaces have no blur');
      expect((QbLight.card(SkyTheme.night).gradient! as LinearGradient).colors.first, const Color(0x1FFFFFFF), reason: 'there the card is the lift of white it was');
    });

    for (final (name, c) in [('the ink night', SkyTheme.paperNight), ('the everyday night', SkyTheme.night), ('the everyday day', SkyTheme.day)]) {
      test('$name: white and nothing else, far less of it than the card had, and its words read', () {
        final g = QbLight.card(c, glass: true).gradient! as LinearGradient, was = QbLight.card(c, glass: false).gradient! as LinearGradient;
        for (var i = 0; i < 2; i++) {
          expect((g.colors[i].r, g.colors[i].g, g.colors[i].b), (1.0, 1.0, 1.0), reason: 'no colour of its own');
          expect(g.colors[i].a, lessThan(was.colors[i].a * .65), reason: 'it lets the sky through');
          expect(g.colors[i].a, greaterThan(.015), reason: 'and is still there');
        }
        expect(g.colors.first.a, greaterThan(g.colors.last.a));
        // over the sky behind it, with the band of light inside its rim and, at night, a star's blurred light
        for (final sky in [c.bands[7], c.bands[11]]) {
          for (final face in g.colors) {
            var under = Color.alphaBlend(face, sky);
            if (c.dark) under = Color.alphaBlend(QbLight.tint(c, false).withValues(alpha: .10), under);
            expect(contrast(c.ink, under), greaterThan(7));
            expect(contrast(c.ink2, under), greaterThan(4.5));
            // and over the heart of the brightest star behind it, as measured on real pages through a year of nights:
            // about an eighth of white more
            if (c.dark) {
              final star = Color.alphaBlend(const Color(0x1EFFFFFF), under);
              expect(contrast(c.ink, star), greaterThan(5.5));
              expect(contrast(c.ink2, star), greaterThan(4));
            }
          }
        }
      });
    }

    test('the blur is a light one and the stars fade out inside the card', () {
      expect(QbGlass.blur / 2, inInclusiveRange(3, 8), reason: 'a star behind it is a soft light, not a dot and not gone');
      expect(QbGlass.under, inInclusiveRange(110, 160), reason: 'the shortest card is taller than this, so no star shows under it');
      expect(QbGlass.under, lessThan(QbToday.bodyH + QbToday.timesH + QbToday.cardPad));
    });
  });

  group('the rim', () {
    for (final (name, c, kind, size, r) in [
      ('the card at night', SkyTheme.night, QbLiftKind.card, const Size(361, 200), 26.0),
      ('the card by day', SkyTheme.day, QbLiftKind.card, const Size(361, 200), 26.0),
      ('a pill at night', SkyTheme.night, QbLiftKind.pill, const Size(160, 44), 999.0),
    ]) {
      testWidgets('$name: bright at the upper left and the lower right, quiet between, and no light over the words', (t) async {
        final s = await shot(t, QbEdgePainter(c, kind, r, glass: true), size);
        // on the rim itself, half a point in: the top and the foot a quarter along, and the sides half way down
        final x = size.width / 4, top = at(s, Offset(x, 0)).a, foot = at(s, Offset(size.width - x, size.height - 1)).a;
        final upperRight = at(s, Offset(size.width - x, 0)).a, lowerLeft = at(s, Offset(x, size.height - 1)).a;
        final more = kind == QbLiftKind.pill ? 8 : 20;
        expect(top, greaterThan(upperRight + more), reason: 'the light comes in at the upper left');
        expect(foot, greaterThan(lowerLeft + more), reason: 'and leaves at the lower right');
        expect(top, greaterThan(foot), reason: 'brightest where it comes in');
        // the middle of the glass has no light of the rim's (by night the card has the moon's light on its top, as before)
        final mid = at(s, size.center(Offset.zero)).a;
        expect(mid, lessThan(kind == QbLiftKind.pill ? 60 : 12));
        final plain = await shot(t, QbEdgePainter(c, kind, r), size);
        expect(at(plain, Offset(x, 0)).a, isNot(top), reason: 'not the light on the upper edge it was');
      });
    }

    test('it is held between a floor and a ceiling', () {
      for (final c in [SkyTheme.night, SkyTheme.day]) {
        expect(QbGlass.rimHi(c), inInclusiveRange(.6, 1.0));
        expect(QbGlass.rimLo(c), lessThan(QbGlass.rimHi(c) * .5));
        expect(QbGlass.band(c), inInclusiveRange(.05, .55));
      }
    });
  });

  group('on Today', () {
    for (final size in const [Size(393, 852), Size(375, 667), Size(360, 800), Size(440, 956)]) {
      testWidgets('an iPhone at night: the card blurs what is behind it, the stars go on behind it, and the page is laid out as it was (${size.width.toInt()}x${size.height.toInt()})', (t) async {
        const keys = ['navSky', 'navPlan', 'orb', 'qbDial', 'qbCard', 'act'];
        await openFast(t, at: night, size: size);
        expect(blurUnder('qbCard'), findsNothing, reason: 'the tests\' own phone is an Android one');
        expect(edges(t).every((e) => !e.glass), isTrue);
        expect(sky(t).open, isNull);

        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        try {
          QbGlass.card = false;
          await openFast(t, at: night, size: size);
          final was = {for (final key in keys) key: t.getRect(k(key))}, floorWas = sky(t).floor;
          QbGlass.card = true;
          await openFast(t, at: night, size: size);
          expect({for (final key in keys) key: t.getRect(k(key))}, was, reason: 'glass takes no room');
          expect(blurUnder('qbCard'), findsOneWidget);
          expect(lifted(t), unorderedEquals([QbLiftKind.pill, QbLiftKind.pill, QbLiftKind.card, QbLiftKind.glassButton]));
          expect(edges(t).length, 3);
          expect(edges(t).every((e) => e.glass), isTrue, reason: 'the card and both pills have the rim');
          expect((t.widget<Container>(k('qbCard')).decoration! as BoxDecoration).gradient, QbLight.card(SkyTheme.paperNight, glass: true).gradient);
          // the sky is deeper and the open sky ends where it did
          final p = sky(t), card = t.getRect(k('qbCard')), top = t.getTopLeft(k('stars')).dy;
          expect(p.floor, floorWas + QbGlass.under);
          expect(p.open, floorWas);
          expect(top + p.floor, lessThanOrEqualTo(card.bottom), reason: 'no star under the card');
          final marks = p.marks(skySize(t));
          expect(marks.where((m) => top + m.at.dy > card.top + 8).length, greaterThan(3), reason: 'stars stand behind the card');
          for (final m in marks) {
            expect(top + m.at.dy, lessThan(card.bottom));
            if (top + m.at.dy >= card.top) expect(m.a, lessThanOrEqualTo(QbSky.throughTop + 1e-9), reason: 'the brightest are held back behind the glass');
          }
          expect(t.takeException(), isNull);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }

    iphoneTest('with no fast the card is the same glass, by night and by day', (t) async {
      await openFast(t, at: night, inH: null, lastH: 3, season: false);
      expect(blurUnder('qbRest'), findsOneWidget);
      expect((t.widget<Container>(k('qbRest')).decoration! as BoxDecoration).gradient, QbLight.card(SkyTheme.night, glass: true).gradient);
      expect(sky(t).open, isNotNull);
      await openFast(t, at: noon, inH: null, lastH: 3, season: false);
      expect(blurUnder('qbRest'), findsOneWidget);
      expect(edges(t).every((e) => e.glass), isTrue);
      final g = (t.widget<Container>(k('qbRest')).decoration! as BoxDecoration).gradient! as LinearGradient;
      expect(g.colors.first.a, lessThan(.5), reason: 'by day the sky\'s blue shows through');
    });

    iphoneTest('the season\'s paper by day keeps its card: nothing is behind it', (t) async {
      await openFast(t, at: noon, inH: null, lastH: 3);
      expect(blurUnder('qbRest'), findsNothing);
      expect(edges(t).every((e) => !e.glass), isTrue);
      expect((t.widget<Container>(k('qbRest')).decoration! as BoxDecoration).gradient, QbLight.card(SkyTheme.paperDay, glass: false).gradient);
    });

    iphoneTest('Increase Contrast: the plain page, as before', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(highContrast: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await openFast(t, at: night);
      expect(blurUnder('qbCard'), findsNothing);
      expect(painted<QbEdgePainter>(), findsNothing);
      expect((t.widget<Container>(k('qbCard')).decoration! as BoxDecoration).color, const Color(0x12FFFFFF));
      expect(sky(t).open, isNull);
    });

    iphoneTest('each switch by itself: the card as it was with its pills, or the glass card with the pills as they were', (t) async {
      QbGlass.card = false;
      await openFast(t, at: night);
      expect(blurUnder('qbCard'), findsNothing);
      expect(edges(t).every((e) => !e.glass), isTrue);
      expect(sky(t).open, isNull);
      expect((t.widget<Container>(k('qbCard')).decoration! as BoxDecoration).gradient, QbLight.card(SkyTheme.paperNight, glass: false).gradient);
      QbGlass.card = true;
      QbGlass.pills = false;
      await openFast(t, at: night);
      expect(blurUnder('qbCard'), findsOneWidget);
      expect(
        [
          for (final e in edges(t))
            if (e.glass) e.kind,
        ],
        [QbLiftKind.card],
      );
      QbGlass.pills = true;
      QbLight.lift = false;
      await openFast(t, at: night);
      expect(blurUnder('qbCard'), findsNothing, reason: 'without the page\'s lift there is no glass either');
      expect(sky(t).open, isNull);
    });

    iphoneTest('it stands still: seconds later nothing of it has changed', (t) async {
      await openFast(t, at: night);
      final e = edges(t), floor = sky(t).floor;
      await step(t, 3000);
      final later = edges(t);
      for (var i = 0; i < e.length; i++) {
        expect(later[i].shouldRepaint(e[i]), isFalse);
      }
      expect(sky(t).floor, floor);
    });

    iphoneTest('Bluemoon has it too, on its own sky', (t) async {
      await openFast(t, at: night, china: false, season: false);
      expect(blurUnder('qbCard'), findsOneWidget);
      expect(edges(t).every((e) => e.glass), isTrue);
      expect(sky(t).open, isNotNull);
      await openFast(t, at: noon, china: false, season: false, inH: null, lastH: 3);
      expect(blurUnder('qbRest'), findsOneWidget);
    });
  });

  group('on 轻伴\'s Days', () {
    iphoneTest('the cards are Today\'s glass, with its rim and without a blur: nothing but the sky is behind them', (t) async {
      await openDays(t);
      final cards = [for (final w in t.widgetList<CustomPaint>(find.byWidgetPredicate((w) => w is CustomPaint && w.foregroundPainter is QbEdgePainter))) w.foregroundPainter! as QbEdgePainter];
      expect(cards.length, greaterThanOrEqualTo(3));
      expect(cards.every((e) => e.glass && e.kind == QbLiftKind.card), isTrue);
      expect(
        find.byWidgetPredicate((w) => w is BackdropFilter && w.filterConfig != null && w.child is Container && (w.child! as Container).decoration is BoxDecoration && ((w.child! as Container).decoration! as BoxDecoration).gradient != null),
        findsNothing,
      );
      QbGlass.days = false;
      await openDays(t);
      final plain = [for (final w in t.widgetList<CustomPaint>(find.byWidgetPredicate((w) => w is CustomPaint && w.foregroundPainter is QbEdgePainter))) w.foregroundPainter! as QbEdgePainter];
      expect(plain.every((e) => !e.glass), isTrue, reason: 'its own switch');
    });
  });

  group('the figures\' lines and names keep to the open sky', () {
    test('with the stars going on behind the card, no name and no counted line stands under the card\'s top', () {
      for (final ms in [launch, china(4, 15, 21.5), china(7, 15, 22), china(11, 5, 22)]) {
        final v = QbSkyView()..at(shLat, shLon, ms, qbW, qbFloor + QbGlass.under, disc: qbDisc, discR: qbR, open: qbFloor);
        final l = v.look!;
        expect(l.floor, qbFloor + QbGlass.under);
        expect(l.open, qbFloor);
        expect(l.stars.where((s) => s.y > qbFloor).length, greaterThan(5), reason: 'the sky itself goes on');
        for (final zh in [true, false]) {
          final f = l.figures(zh: zh, nameR: 168, keep: const [Rect.fromLTRB(0, 0, 393, 111)], width: (s) => s.length * (zh ? 11.0 : 6.0));
          expect(f, isNotEmpty);
          for (final g in f) {
            if (g.nameAt != null) expect(g.nameAt!.dy, lessThanOrEqualTo(qbFloor - 46));
            expect(g.lines.expand((x) => x).where((p) => p.dx > 4 && p.dx < 389 && p.dy > 4 && p.dy < qbFloor - 30).length, greaterThanOrEqualTo(3), reason: 'a figure that shows only behind the card is left out');
          }
        }
      }
    });

    test('behind the glass a star shows less, the brightest are held back, none flares, and the Milky Way stays above the card', () {
      expect(QbSky.through, inInclusiveRange(.6, .9), reason: 'they are still seen');
      expect(QbSky.throughTop, inInclusiveRange(.3, .5), reason: 'and never over the words');
      expect(QbSky.behind(100, null), 0);
      expect(QbSky.behind(qbFloor - QbSky.throughOver - 1, qbFloor), 0, reason: 'the open sky is as it was');
      expect(QbSky.behind(qbFloor, qbFloor), 1);
      expect(QbSky.behind(qbFloor + 80, qbFloor), 1);
      const far = Offset(20, qbFloor + 40);
      expect(QbSky.mask(far, qbDisc, qbR, qbFloor + QbGlass.under, qbFloor), closeTo(QbSky.through, 1e-9));
      expect(QbSky.mask(far, qbDisc, qbR, qbFloor + QbGlass.under, qbFloor), lessThanOrEqualTo(.8));
      expect(QbSky.mask(const Offset(20, qbFloor - 60), qbDisc, qbR, qbFloor + QbGlass.under, qbFloor), 1);
      for (final ms in [launch, china(7, 15, 22), china(11, 5, 22)]) {
        final l = (QbSkyView()..at(shLat, shLon, ms, qbW, qbFloor + QbGlass.under, disc: qbDisc, discR: qbR, open: qbFloor)).look!;
        final b = l.band;
        var above = 0.0;
        for (var n = 0; n < b.v.length; n++) {
          if (b.at[n * 2 + 1] >= qbFloor) expect(b.v[n], 0, reason: 'no Milky Way behind the card');
          above += b.v[n];
        }
        if (ms == china(7, 15, 22)) expect(above, greaterThan(0), reason: 'and it is there above it on a summer night');
      }
    });

    test('without it the open sky is the whole sky, as before', () {
      final v = QbSkyView()..at(shLat, shLon, launch, qbW, qbFloor, disc: qbDisc, discR: qbR);
      expect(v.look!.open, qbFloor);
    });
  });
}
