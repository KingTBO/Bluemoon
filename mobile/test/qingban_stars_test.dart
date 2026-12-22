// 轻伴's night sky on Today is the real one (0.294.0; Tengbo, 2026-12-22: "月亮背景后的星空 … 它完全现在没有这个星空的感觉
// 对我看来只是点 没有这种blingbling的感觉", and picked "丙 头顶真实的星" from a page that moves): the stars the eye can
// see, where they stand over her city just now, as large as they are bright and in their own colour, twinkling. Nothing
// crosses the sky, they stand still with Reduce Motion, in Low Power Mode and while the page is not in front, and
// Bluemoon has them too since 0.297.0, in its own sky box.
import 'dart:math' as math;

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/star_cat.g.dart';
import 'package:fasting_app/core/stars.dart';
import 'package:fasting_app/native/device.dart';
import 'package:fasting_app/ui/qb_stars.dart';
import 'package:fasting_app/ui/today_parts.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'qingban_today_test.dart' show k, openFast;

// Shanghai, and the moment the page Tengbo picked from was drawn for: 23:30 there on 21 December 2026
const shLat = 31.23, shLon = 121.47;
final picked = DateTime.utc(2026, 12, 21, 15, 30).millisecondsSinceEpoch;
// a clear winter night in the tests' own place (Oslo), well after dusk
final night = DateTime(2027, 1, 10, 22, 10);

/// The star of the catalogue nearest to a place on the sphere (degrees).
int near(double ra, double dec) {
  var best = 0, d = 1e9;
  for (var i = 0; i < starCount; i++) {
    final dr = ((starCat[i * 4] / 100 - ra + 540) % 360 - 180) * math.cos(dec * math.pi / 180), dd = starCat[i * 4 + 1] / 100 - dec;
    if (dr * dr + dd * dd < d) {
      d = dr * dr + dd * dd;
      best = i;
    }
  }
  return best;
}

QbStarsPainter sky(WidgetTester t) => t.widget<CustomPaint>(find.byKey(const ValueKey('stars'), skipOffstage: false)).painter! as QbStarsPainter;
Size skySize(WidgetTester t) => t.getSize(find.byKey(const ValueKey('stars'), skipOffstage: false));

void main() {
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    Device.lowPowerIs = null;
    QbSky.real = true;
    QbSky.twinkle = true;
  });

  group('the catalogue', () {
    test('every star the eye can see, brightest first, each with a place, a brightness and a colour', () {
      expect(starCat.length, starCount * 4);
      expect(starCount, inInclusiveRange(1500, 1800), reason: 'about what a dark sky shows down to magnitude 5');
      for (var i = 0; i < starCount; i++) {
        expect(starCat[i * 4], inInclusiveRange(0, 36000));
        expect(starCat[i * 4 + 1], inInclusiveRange(-9000, 9000));
        expect(starCat[i * 4 + 2], lessThanOrEqualTo(500));
        expect(starCat[i * 4 + 3], inInclusiveRange(-50, 400));
        if (i > 0) expect(starCat[i * 4 + 2], greaterThanOrEqualTo(starCat[(i - 1) * 4 + 2]));
      }
      // Sirius leads: magnitude −1.44, at 6 h 45 m and −16.7°
      expect(starCat.sublist(0, 3), [10129, -1672, -144]);
    });
  });

  group('where the stars stand', () {
    test('the sidereal time at Greenwich at noon on 1 January 2000 is 18 h 41 m 50 s', () {
      expect(siderealDeg(0, DateTime.utc(2000, 1, 1, 12).millisecondsSinceEpoch), closeTo((18 + 41 / 60 + 50.5 / 3600) * 15, .01));
    });

    test('the Pole Star stands as high as the place is north, all night, and to the north', () {
      final polaris = near(37.95, 89.26);
      expect(starCat[polaris * 4 + 2], lessThan(250));
      for (final place in const [(31.23, 121.47), (39.9, 116.4), (22.5, 114.1), (59.9, 10.8)]) {
        for (var h = 0; h < 24; h += 3) {
          final p = starAzAlt(polaris, place.$1, place.$2, picked + h * 3600000);
          expect(p.alt, closeTo(place.$1, .8), reason: '$place at +$h h');
          expect(p.az > 357 || p.az < 3, isTrue, reason: 'north: ${p.az}');
        }
      }
    });

    test('Sirius is due south around local midnight at New Year, and as high as the sums say (90° less the latitude, plus its −16.7°)', () {
      // midnight by the sun at 121.47° east is 15:54 UTC the evening before
      final ms = DateTime.utc(2026, 12, 31, 15, 54).millisecondsSinceEpoch;
      final p = starAzAlt(0, shLat, shLon, ms);
      expect(p.az, closeTo(180, 4));
      expect(p.alt, closeTo(90 - shLat - 16.72, .3));
      // and the moment it is exactly south: its right ascension is the sidereal time
      final wait = ((101.29 - siderealDeg(shLon, ms) + 360) % 360) / 360.98564736629 * 86400000;
      final top = starAzAlt(0, shLat, shLon, ms + wait.round());
      expect(top.az, closeTo(180, .05));
      expect(top.alt, closeTo(90 - shLat - 16.72, .01));
    });

    test('a star that never rises there is never shown, and one below three degrees is left to the haze', () {
      final canopus = near(95.99, -52.7), acrux = near(186.65, -63.1);
      for (var h = 0; h < 24; h++) {
        expect(starAzAlt(acrux, 39.9, 116.4, picked + h * 3600000).alt, lessThan(0), reason: 'the Southern Cross from Beijing');
      }
      for (var h = 0; h < 24; h++) {
        final ms = picked + h * 3600000;
        final seen = starsOver(lat: 39.9, lon: 116.4, ms: ms, az: 180, alt: 30, halfW: 3, top: 3, bottom: 3).map((s) => s.i).toSet();
        expect(seen.contains(acrux), isFalse);
        if (seen.contains(canopus)) expect(starAzAlt(canopus, 39.9, 116.4, ms).alt, greaterThanOrEqualTo(3));
        for (final i in seen) {
          expect(starAzAlt(i, 39.9, 116.4, ms).alt, greaterThanOrEqualTo(2.99));
        }
      }
    });

    test('the view is the one on the page Tengbo picked from: Rigel, Betelgeuse and Aldebaran where they were drawn', () {
      final v = QbSkyView().at(shLat, shLon, picked, 393, 456);
      expect(v.length, inInclusiveRange(190, 225), reason: '208 stars on that page');
      for (var i = 1; i < v.length; i++) {
        expect(v[i].mag, greaterThanOrEqualTo(v[i - 1].mag), reason: 'brightest first');
      }
      Offset at(double ra, double dec) {
        final s = v.firstWhere((s) => s.i == near(ra, dec));
        return Offset(s.x, s.y);
      }

      // (that page put the middle of a 393-point screen at 196, the app puts it at 196.5)
      expect((at(78.63, -8.2) - const Offset(64.4, 232.7)).distance, lessThan(.2), reason: 'Rigel');
      expect((at(88.79, 7.41) - const Offset(69.9, 109.9)).distance, lessThan(.2), reason: 'Betelgeuse');
      expect((at(68.98, 16.51) - const Offset(207.0, 138.9)).distance, lessThan(.2), reason: 'Aldebaran');
      // every star is inside the sky, give or take its glow
      for (final s in v) {
        expect(s.x, inInclusiveRange(-10, 403));
        expect(s.y, inInclusiveRange(-10, 456));
      }
      // a wider phone sees the same piece of sky, only larger
      final wide = QbSkyView().at(shLat, shLon, picked, 440, 456 * 440 / 393);
      final a = v.firstWhere((s) => s.i == near(78.63, -8.2)), b = wide.firstWhere((s) => s.i == a.i);
      expect(b.x / 440, closeTo(a.x / 393, .001));
    });

    test('nothing crosses the sky: in a minute no star moves more than two points, and in an hour the sky has turned', () {
      final view = QbSkyView();
      final a = {for (final s in view.at(shLat, shLon, picked, 393, 456)) s.i: Offset(s.x, s.y)};
      final b = {for (final s in view.at(shLat, shLon, picked + 60000, 393, 456)) s.i: Offset(s.x, s.y)};
      var most = 0.0;
      for (final e in a.entries) {
        if (b[e.key] != null) most = math.max(most, (b[e.key]! - e.value).distance);
      }
      expect(most, inExclusiveRange(.3, 2.0));
      final c = {for (final s in view.at(shLat, shLon, picked + 3600000, 393, 456)) s.i: Offset(s.x, s.y)};
      final rigel = near(78.63, -8.2);
      expect((c[rigel]! - a[rigel]!).distance, greaterThan(40));
      expect(c[rigel]!.dx, greaterThan(a[rigel]!.dx), reason: 'towards the west, which is to the right when facing south-west');
    });

    test('every night of the year and every hour of it has stars, from the south of China to the north', () {
      final view = QbSkyView();
      for (final lat in const [20.0, 31.23, 45.0]) {
        for (var m = 0; m < 12; m++) {
          for (final h in const [12, 16, 20]) {
            // 20:00, 00:00 and 04:00 in China
            final n = view.at(lat, shLon, DateTime.utc(2027, m + 1, 15, h).millisecondsSinceEpoch, 393, 456).length;
            expect(n, greaterThan(60), reason: 'latitude $lat, month ${m + 1}, $h:00 UTC');
          }
        }
      }
    });
  });

  group('how a star is drawn', () {
    test('the brighter the larger and the stronger, and each in its own colour', () {
      expect(QbSky.size(-1.44), greaterThan(QbSky.size(1)));
      expect(QbSky.size(1), greaterThan(QbSky.size(4)));
      expect(QbSky.size(5), closeTo(.45, .01));
      expect(QbSky.strength(-1.44), 1);
      expect(QbSky.strength(5), closeTo(.22, .01));
      // Betelgeuse is orange, Rigel blue-white, the Sun's kind in between; on the season's paper nothing is cold
      expect(QbSky.coolTints[QbSky.tint(1.5, false)], const Color(0xFFFFF4E0));
      expect(QbSky.coolTints[QbSky.tint(-.2, false)], const Color(0xFFC8DCFF));
      expect(QbSky.coolTints[QbSky.tint(.3, false)], const Color(0xFFFFFFFF));
      for (final c in QbSky.warmTints) {
        expect(c.r, greaterThanOrEqualTo(c.b), reason: 'warm: $c');
      }
    });

    test('none on the moon, none on the card, and they fade towards both', () {
      const disc = Offset(196, 286);
      expect(QbSky.mask(const Offset(196, 286), disc, 118, 450), 0);
      expect(QbSky.mask(const Offset(196 + 117, 286), disc, 118, 450), 0);
      expect(QbSky.mask(const Offset(196 + 128, 286), disc, 118, 450), closeTo(.5, .01));
      expect(QbSky.mask(const Offset(30, 60), disc, 118, 450), 1);
      expect(QbSky.mask(const Offset(30, 450), disc, 118, 450), 0);
      expect(QbSky.mask(const Offset(30, 470), disc, 118, 450), 0);
      expect(QbSky.mask(const Offset(30, 450 - 28), disc, 118, 450), closeTo(.5, .01));
    });

    test('each star twinkles on its own rhythm, lively and never a blink, and stands at four fifths when still', () {
      expect(QbSky.breath(3, 2, null), .8);
      var lo = 9.0, hi = 0.0, step = 0.0;
      for (var t = 0.0; t < 120; t += .05) {
        final v = QbSky.breath(3, 2, t);
        lo = math.min(lo, v);
        hi = math.max(hi, v);
        step = math.max(step, (QbSky.breath(3, 2, t + .05) - v).abs());
      }
      // "活一档", Tengbo's pick (0.299.0): between two of the twenty pictures a second a star changes enough to be
      // seen to twinkle (at first the most was three hundredths, which read as a still picture, "像一张壁纸"), and
      // never so much that it blinks. Don't make it busier or calmer without asking.
      expect(step, inExclusiveRange(.04, .09));
      expect(lo, inInclusiveRange(.34, .45));
      expect(hi, inInclusiveRange(.93, 1.0));
      // not in step with one another
      final same = [for (var i = 0; i < 40; i++) QbSky.breath(i, 2, 7.3)];
      expect(same.toSet().length, greaterThan(35));
    });

    test('the quick shimmer is on the brighter stars; a faint one keeps to its breath, and none ever goes out', () {
      var faint = 0.0, most = 0.0, lo = 9.0;
      for (var t = 0.0; t < 60; t += .05) {
        faint = math.max(faint, (QbSky.breath(700, 4.5, t + .05) - QbSky.breath(700, 4.5, t)).abs());
      }
      expect(faint, lessThan(.03));
      for (var i = 0; i < 200; i++) {
        for (final mag in const [.5, 2.0, 3.3, 4.5]) {
          for (var t = 0.0; t < 60; t += .05) {
            final v = QbSky.breath(i, mag, t);
            most = math.max(most, (QbSky.breath(i, mag, t + .05) - v).abs());
            lo = math.min(lo, v);
          }
        }
      }
      expect(most, lessThan(.13), reason: 'no star blinks');
      expect(lo, greaterThan(.3));
    });

    test('every second or two one star flares for about a second, never two at once, and never when the sky stands still', () {
      expect(QbSky.flare(null, 30), isNull);
      expect(QbSky.flare(12, 0), isNull);
      var flares = 0, on = false;
      final who = <int>{};
      for (var t = 0.0; t < 270; t += .05) {
        final f = QbSky.flare(t, 30);
        if (f != null) {
          expect(f.k, inInclusiveRange(0, 29));
          expect(f.v, inInclusiveRange(0, 1));
          who.add(f.k);
        }
        if (f != null && !on) flares++;
        on = f != null;
      }
      expect(QbSky.flares, 1);
      expect(flares, inInclusiveRange(185, 200), reason: 'one in about 1.4 seconds over four and a half minutes');
      expect(who.length, greaterThan(15), reason: 'not the same star again and again');
    });
  });

  group('on Today', () {
    for (final size in const [Size(393, 852), Size(440, 956), Size(375, 667), Size(360, 800)]) {
      testWidgets('at night the sky is the real one, off the moon and above the card (${size.width.toInt()}x${size.height.toInt()})', (t) async {
        await openFast(t, at: night, size: size);
        final p = sky(t), marks = p.marks(skySize(t));
        expect(p.warm, isTrue, reason: 'the season is on paper');
        expect(p.lat, 59.9);
        expect(p.lon, 10.8);
        expect(marks.length, greaterThan(40));
        final at = t.getTopLeft(k('stars')), disc = t.getRect(k('orb')), card = t.getRect(k('qbCard'));
        expect(p.floor, lessThanOrEqualTo(card.top - at.dy + 1), reason: 'the sky ends where the card begins');
        for (final m in marks) {
          expect(((at + m.at) - disc.center).distance, greaterThanOrEqualTo(disc.width * 84 / 236 + 6), reason: 'no star on the moon');
          expect(at.dy + m.at.dy, lessThan(card.top));
          expect(m.a, inExclusiveRange(0, 1.0001));
          expect(m.r, inInclusiveRange(.4, 5));
        }
        // the brightest carry a small cross of light, the rest none
        expect(marks.where((m) => m.ray > 0).length, lessThan(12));
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('they twinkle: a second later each stands where it stood and most are a little brighter or fainter', (t) async {
      await openFast(t, at: night, season: false);
      expect(sky(t).warm, isFalse, reason: 'the everyday night is blue');
      expect(sky(t).t, isNotNull);
      final a = sky(t).marks(skySize(t));
      await t.pump(const Duration(seconds: 1));
      final b = sky(t).marks(skySize(t));
      expect(b.length, a.length);
      var changed = 0;
      for (var i = 0; i < a.length; i++) {
        expect((a[i].at - b[i].at).distance, lessThan(.1));
        if ((a[i].a - b[i].a).abs() > .005) changed++;
      }
      expect(changed, greaterThan(a.length ~/ 2));
    });

    testWidgets('with no fast the same sky stands over the same moon', (t) async {
      await openFast(t, at: night, inH: null, lastH: 3);
      final p = sky(t);
      expect(p.marks(skySize(t)).length, greaterThan(40));
      expect(p.t, isNotNull);
      expect(p.floor, lessThanOrEqualTo(t.getRect(k('qbRest')).top + 1));
    });

    testWidgets('Reduce Motion: the stars are there and stand still', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await openFast(t, at: night);
      expect(sky(t).t, isNull);
      final a = sky(t).marks(skySize(t));
      expect(a.length, greaterThan(40));
      await t.pump(const Duration(seconds: 1));
      final b = sky(t).marks(skySize(t));
      // (the sky itself has turned by a second, a fortieth of a point, which is all that changes)
      expect(b.length, a.length);
      for (var i = 0; i < a.length; i++) {
        expect(b[i].a, closeTo(a[i].a, .002));
        expect(b[i].ray, closeTo(a[i].ray, 1e-9));
        expect(b[i].r, a[i].r);
      }
    });

    testWidgets('Low Power Mode: they stand still, and twinkle again when it is off and the app comes back', (t) async {
      Device.lowPowerIs = true;
      await openFast(t, at: night);
      expect(sky(t).t, isNull);
      Device.lowPowerIs = false;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await t.pump();
      expect(sky(t).t, isNull, reason: 'the app is not in front');
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump();
      await t.pump();
      expect(sky(t).t, isNotNull);
    });

    testWidgets('the clock stops while another tab shows and while the app is away, and no timer is left behind', (t) async {
      await openFast(t, at: night);
      final clock = sky(t).t!;
      final v0 = clock.value;
      await t.pump(const Duration(seconds: 1));
      expect(clock.value, closeTo(v0 + 1, .06), reason: 'twenty steps a second');
      await t.tap(find.byKey(const ValueKey('tab3')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(sky(t).t, isNull, reason: 'Me is in front');
      final v1 = clock.value;
      await t.pump(const Duration(seconds: 2));
      expect(clock.value, v1);
      await t.tap(find.byKey(const ValueKey('tab0')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(sky(t).t, isNotNull);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump();
      expect(sky(t).t, isNull);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump();
    });

    testWidgets('by day there is no star and no clock', (t) async {
      await openFast(t, at: DateTime(2027, 1, 10, 12, 30));
      expect(sky(t).marks(skySize(t)), isEmpty);
      expect(sky(t).t, isNull);
    });

    testWidgets('each switch by itself: no twinkle, or the old dots', (t) async {
      QbSky.twinkle = false;
      await openFast(t, at: night);
      expect(sky(t).t, isNull);
      expect(sky(t).marks(skySize(t)).length, greaterThan(40));
      QbSky.real = false;
      await t.pump(const Duration(seconds: 1));
      expect(t.widget<CustomPaint>(k('stars')).painter.runtimeType, StarsPainter);
    });

    testWidgets('Bluemoon has the same real stars, in its own sky box (Tengbo, 2026-12-22)', (t) async {
      await openFast(t, at: night, china: false, season: false);
      expect(find.byType(QbStars), findsOneWidget);
      expect(sky(t).marks(skySize(t)).length, greaterThan(20));
      expect(sky(t).warm, isFalse, reason: 'the everyday blue night, never the paper');
      expect(t.getSize(k('stars')).height, 420, reason: 'they keep to the top of the screen, clear of the words under the disc');
      QbSky.real = false;
      await t.pump(const Duration(seconds: 1));
      expect(t.widget<CustomPaint>(k('stars')).painter.runtimeType, StarsPainter);
    });
  });
}
