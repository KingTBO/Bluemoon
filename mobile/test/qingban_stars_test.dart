// 轻伴's night sky on Today is the real one (0.294.0; Tengbo, 2026-12-22: "月亮背景后的星空 … 它完全现在没有这个星空的感觉
// 对我看来只是点 没有这种blingbling的感觉", and picked "丙 头顶真实的星" from a page that moves): the stars the eye can
// see, where they stand over her city just now, as large as they are bright and in their own colour, twinkling. Nothing
// crosses the sky, they stand still with Reduce Motion and while the page is not in front (not in Low Power Mode, 0.328.1), and
// Bluemoon has them too since 0.297.0, in its own sky box.
//
// And the sky can be told for the real one (0.300.0; Tengbo, 2026-12-22: "我完全看不出这个是真实星空 … 它看起来 毫无关系
// 就很普通", and picked "转向星座 + 按住看连线" from a page that moves): the view turns to the figure of the season people
// know best and stands it beside the moon, the field is wider and goes down to magnitude 6, bright and faint are
// further apart, the Milky Way is a faint light where it really runs, and a finger resting on the open sky brings up
// the figures' lines and names for as long as it rests.
import 'dart:math' as math;

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/sky_figures.g.dart';
import 'package:fasting_app/core/star_cat.g.dart';
import 'package:fasting_app/core/stars.dart';
import 'package:fasting_app/native/device.dart';
import 'package:fasting_app/ui/qb_stars.dart';
import 'package:fasting_app/ui/today_dial.dart';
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
// the night the page he picked the turning sky from was drawn for: 22:30 in Shanghai on 15 February 2027, the first
// evening of the season 轻伴 launches in; and 轻伴's moon on a phone 393 points wide
final launch = DateTime.utc(2027, 2, 15, 14, 30).millisecondsSinceEpoch;
const qbW = 393.0, qbFloor = 450.5, qbDisc = Offset(196.5, 286.75), qbR = 118.95;

int china(int month, int day, double hour) => DateTime.utc(2027, month, day).millisecondsSinceEpoch + ((hour - 8) * 3600000).round();
QbLook lookAt(double lat, double lon, int ms) => (QbSkyView()..at(lat, lon, ms, qbW, qbFloor, disc: qbDisc, discR: qbR)).look!;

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
    QbSky.turns = true;
    QbSky.milky = true;
    QbSky.lines = true;
  });

  group('the catalogue', () {
    test('every star the eye can see, brightest first, each with a place, a brightness and a colour', () {
      expect(starCat.length, starCount * 4);
      expect(starCount, inInclusiveRange(4900, 5200), reason: 'what a dark sky shows down to magnitude 6 (0.300.0; it was 1,627 down to magnitude 5)');
      for (var i = 0; i < starCount; i++) {
        expect(starCat[i * 4], inInclusiveRange(0, 36000));
        expect(starCat[i * 4 + 1], inInclusiveRange(-9000, 9000));
        expect(starCat[i * 4 + 2], lessThanOrEqualTo(600));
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

    test('with the turning off, the view is the plain one: to the south-west, a little over half way up', () {
      QbSky.turns = false;
      final view = QbSkyView(), v = view.at(shLat, shLon, picked, 393, 456);
      expect(view.look!.figure, isNull);
      expect(view.look!.view.az, 222);
      expect(view.look!.view.alt, 54);
      for (var i = 1; i < v.length; i++) {
        expect(v[i].mag, greaterThanOrEqualTo(v[i - 1].mag), reason: 'brightest first');
      }
      // every star is inside the sky, give or take its glow
      for (final s in v) {
        expect(s.x, inInclusiveRange(-10, 403));
        expect(s.y, inInclusiveRange(-10, 456));
      }
      // the field is wider than it was (237 points to the radian on a 393-point phone, not 363): Rigel and Betelgeuse,
      // 18.6 degrees apart, stand about 77 points from each other
      Offset at(double ra, double dec) {
        final s = v.firstWhere((s) => s.i == near(ra, dec));
        return Offset(s.x, s.y);
      }

      expect((at(78.63, -8.2) - at(88.79, 7.41)).distance, inInclusiveRange(72, 84));
      // a wider phone sees the same piece of sky, only larger
      final wide = QbSkyView().at(shLat, shLon, picked, 440, 456 * 440 / 393);
      final a = v.firstWhere((s) => s.i == near(78.63, -8.2)), b = wide.firstWhere((s) => s.i == a.i);
      expect(b.x / 440, closeTo(a.x / 393, .001));
    });

    test('nothing crosses the sky: in a minute no star moves more than three points, and in an hour the sky has turned', () {
      final view = QbSkyView();
      final a = {for (final s in view.at(shLat, shLon, picked, 393, 456)) s.i: Offset(s.x, s.y)};
      final b = {for (final s in view.at(shLat, shLon, picked + 60000, 393, 456)) s.i: Offset(s.x, s.y)};
      var most = 0.0;
      for (final e in a.entries) {
        if (b[e.key] != null) most = math.max(most, (b[e.key]! - e.value).distance);
      }
      // (two points until 0.300.0: the view now follows a figure, so the stars far from it swing a little more)
      expect(most, inExclusiveRange(.3, 3.0));
      QbSky.turns = false;
      final plain = QbSkyView();
      final c = {for (final s in plain.at(shLat, shLon, picked, 393, 456)) s.i: Offset(s.x, s.y)};
      final d = {for (final s in plain.at(shLat, shLon, picked + 3600000, 393, 456)) s.i: Offset(s.x, s.y)};
      final rigel = near(78.63, -8.2);
      expect((d[rigel]! - c[rigel]!).distance, greaterThan(25));
      expect(d[rigel]!.dx, greaterThan(c[rigel]!.dx), reason: 'towards the west, which is to the right when facing south-west');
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
      expect(QbSky.strength(-1.44), 1);
      // bright and faint are far apart (0.300.0; he picked "亮暗拉开" as part of the turning sky): a star of magnitude
      // 2 is nearly twice one of magnitude 4 across and the faintest are fine dust, so a figure's shape stands out of
      // them. Held between a floor and a ceiling: no star a blob, none lost
      expect(QbSky.size(2) / QbSky.size(4), inInclusiveRange(1.7, 2.1));
      expect(QbSky.size(0) / QbSky.size(2), inInclusiveRange(1.9, 2.4));
      expect(QbSky.size(6), inInclusiveRange(.4, .5));
      expect(QbSky.size(-1.44), inInclusiveRange(3.0, 3.4));
      expect(QbSky.strength(2), inInclusiveRange(.85, 1.0));
      expect(QbSky.strength(4), inInclusiveRange(.45, .55));
      expect(QbSky.strength(6), inInclusiveRange(.12, .18));
      // Betelgeuse and Antares are orange, Rigel blue-white, the Sun's kind in between; on the season's paper nothing is cold
      expect(QbSky.coolTints[QbSky.tint(1.85, false)], const Color(0xFFFFCCA0));
      expect(QbSky.warmTints[QbSky.tint(1.85, true)], const Color(0xFFFFC492));
      expect(QbSky.coolTints[QbSky.tint(1.2, false)], const Color(0xFFFFF4E0));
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

  group('a sky that can be told for the real one (0.300.0)', () {
    test('the figures people know: each has its lines and a name in both languages', () {
      expect(skyLines.length, 29);
      for (final e in skyLines.entries) {
        final n = QbSky.names[e.key];
        expect(n, isNotNull, reason: e.key);
        expect(n!.$1, matches(RegExp(r'^[A-Z][A-Za-zö ]+$')));
        expect(n.$2, endsWith('座'));
        for (final l in e.value) {
          expect(l.length, greaterThanOrEqualTo(4));
          expect(l.length.isEven, isTrue);
          for (var i = 0; i < l.length; i += 2) {
            expect(l[i], inInclusiveRange(0, 36000));
            expect(l[i + 1], inInclusiveRange(-9000, 9000));
          }
        }
      }
      // the lines run through the stars themselves
      bool through(String id, double ra, double dec) => skyLines[id]!.any((l) => [for (var i = 0; i < l.length; i += 2) (l[i] / 100 - ra).abs() < .2 && (l[i + 1] / 100 - dec).abs() < .2].contains(true));
      expect(through('Ori', 88.79, 7.41), isTrue, reason: 'Betelgeuse');
      expect(through('Ori', 78.63, -8.2), isTrue, reason: 'Rigel');
      expect(through('Sco', 247.35, -26.43), isTrue, reason: 'Antares');
      expect(through('UMa', 165.93, 61.75), isTrue, reason: 'Dubhe');
      expect(through('UMa', 206.89, 49.31), isTrue, reason: 'Alkaid, the end of the handle');
      for (final f in skyFigures) {
        expect(skyLines.containsKey(f.id), isTrue, reason: f.id);
        expect(f.weight, inInclusiveRange(.5, 1.0));
      }
    });

    test('the Milky Way is brightest towards the heart of the galaxy, faint on the far side and dark at its poles', () {
      final heart = milkyWayAt(266.4, -29.0), far = milkyWayAt(86.4, 28.9), swan = milkyWayAt(305, 40);
      expect(heart, greaterThan(.4));
      expect(far, inExclusiveRange(.05, .3));
      expect(swan, inExclusiveRange(far, heart));
      expect(milkyWayAt(192.86, 27.13), 0);
      expect(milkyWayAt(12.86, -27.13), 0);
      for (var ra = 0.0; ra < 360; ra += 7) {
        for (var dec = -88.0; dec < 90; dec += 7) {
          expect(milkyWayAt(ra, dec), inInclusiveRange(0, 1));
        }
      }
      // a faint light, never a cloud: held between a floor and a ceiling, so don't make it stronger without asking
      expect(QbSky.milkyGain, inInclusiveRange(.3, .5));
      expect(QbSky.milkyGain * QbSky.milkyTop, inInclusiveRange(.15, .3), reason: 'at its brightest it adds a quarter of white');
    });

    test('which figure: Orion in winter, the Big Dipper in spring, Scorpius in summer, the Swan in autumn; the Southern Cross from the south only', () {
      expect(skyFigureAt(shLat, shLon, launch)!.id, 'Ori');
      expect(skyFigureAt(shLat, shLon, china(4, 15, 21.5))!.id, 'UMa');
      expect(skyFigureAt(shLat, shLon, china(7, 15, 22))!.id, 'Sco');
      expect(skyFigureAt(shLat, shLon, china(11, 5, 22))!.id, 'Cyg');
      // Sydney, eight in the evening on 1 May
      expect(skyFigureAt(-33.87, 151.21, DateTime.utc(2027, 5, 1, 10).millisecondsSinceEpoch)!.id, 'Cru');
      for (var d = 0; d < 365; d += 5) {
        for (var h = 0; h < 24; h += 2) {
          expect(skyFigureAt(39.9, 116.4, china(1, 1, 0) + d * 86400000 + h * 3600000)?.id, isNot('Cru'), reason: 'it never rises over Beijing');
        }
      }
      // a figure counts once it stands well, not at the horizon, and less again straight overhead
      expect(skyFigureStands(5), 0);
      expect(skyFigureStands(30), 1);
      expect(skyFigureStands(85), inExclusiveRange(.2, .5));
    });

    test('on the first night of the launch season Orion stands to the right of the moon, whole, where the page he picked from drew it', () {
      final l = lookAt(shLat, shLon, launch);
      expect(l.figure, 'Ori');
      final bet = l.spot(88.79, 7.41)!, rig = l.spot(78.63, -8.2)!, belt = l.spot(84.05, -1.2)!;
      for (final p in [bet, rig, belt, l.spot(81.28, 6.35)!, l.spot(86.94, -9.67)!]) {
        expect((p - qbDisc).distance, greaterThan(qbR + 4), reason: 'clear of the moon: $p');
        expect(p.dx, inExclusiveRange(qbDisc.dx + qbR * .9, qbW - 4), reason: 'to its right and on the page: $p');
        expect(p.dy, inExclusiveRange(120, qbFloor - 60));
      }
      // (that page: Betelgeuse at 334, 208 and Rigel at 372, 285)
      expect((bet - const Offset(334.4, 208.3)).distance, lessThan(10));
      expect((rig - const Offset(371.8, 285.3)).distance, lessThan(10));
      // and its middle is where the figure is asked to stand: 15 degrees up from the right of the disc, 1.35 radii out
      expect((belt - (qbDisc + Offset(math.cos(math.pi / 12), -math.sin(math.pi / 12)) * (1.35 * qbR))).distance, lessThan(6));
      // the plain way of looking had all of it behind the moon that night
      QbSky.turns = false;
      final plain = lookAt(shLat, shLon, launch);
      expect((plain.spot(88.79, 7.41)! - qbDisc).distance, lessThan(qbR));
      expect((plain.spot(78.63, -8.2)! - qbDisc).distance, lessThan(qbR));
    });

    test('each season\'s figure shows most of itself beside the moon, in 轻伴 and in Bluemoon', () {
      // how much of a figure's lines is on the page and off the moon
      double shows(QbLook l, double w, double floor, Offset disc, double r) {
        var all = 0, seen = 0;
        for (final line in skyLines[l.figure]!) {
          for (var i = 2; i < line.length; i += 2) {
            for (var j = 0; j < 6; j++) {
              final q = (j + .5) / 6, ra = line[i - 2] / 100 + (((line[i] - line[i - 2]) / 100 + 540) % 360 - 180) * q;
              final p = l.spot(ra, (line[i - 1] + (line[i + 1] - line[i - 1]) * q) / 100, above: 2);
              all++;
              if (p != null && p.dx > 4 && p.dx < w - 4 && p.dy > 40 && p.dy < floor - 30 && (p - disc).distance > r) seen++;
            }
          }
        }
        return seen / all;
      }

      for (final (id, ms, least) in [('Ori', launch, .6), ('Leo', china(5, 20, 22), .7), ('Sco', china(7, 15, 22), .8), ('Cyg', china(11, 5, 22), .6), ('Cas', china(10, 1, 21), .9)]) {
        final l = lookAt(shLat, shLon, ms);
        expect(l.figure, id);
        expect(shows(l, qbW, qbFloor, qbDisc, qbR), greaterThan(least), reason: '$id in 轻伴');
        // Bluemoon's moon is smaller and stands higher, in a sky box 322 points deep
        final b = (QbSkyView()..at(shLat, shLon, ms, 393, 322, disc: const Offset(196.5, 180), discR: 95)).look!;
        expect(shows(b, 393, 322, const Offset(196.5, 180), 95), greaterThan(least - .25), reason: '$id in Bluemoon');
      }
      // the Big Dipper's seven stars, whatever becomes of the Bear's legs
      final l = lookAt(shLat, shLon, china(4, 15, 21.5));
      expect(l.figure, 'UMa');
      for (final (ra, dec) in const [(165.93, 61.75), (165.46, 56.38), (178.46, 53.69), (183.86, 57.03), (193.51, 55.96), (200.98, 54.93), (206.89, 49.31)]) {
        final p = l.spot(ra, dec)!;
        expect((p - qbDisc).distance, greaterThan(qbR + 4));
        expect(p.dx, inExclusiveRange(4, qbW - 4));
        expect(p.dy, inExclusiveRange(40, qbFloor - 30));
      }
    });

    test('the view never jumps and never hurries: through a year of nights it turns by about a degree a minute at most, and looks neither at the ground nor straight up', () {
      for (final lat in const [22.5, shLat, 45.8, -33.9]) {
        var worst = 0.0, changes = 0, nights = 0;
        for (var d = 0; d < 365; d += 13) {
          nights++;
          ({SkyFigure? figure, double az, double alt})? was;
          for (var m = 0; m < 720; m++) {
            // 18:00 to 06:00 in China
            final ms = china(1, 1, 18) + d * 86400000 + m * 60000;
            final now = QbSkyView.aim(lat, shLon, ms, qbW, qbFloor, qbDisc, qbR);
            if (now.figure != null) expect(now.alt, inInclusiveRange(skyAimLow, skyAimHigh));
            if (was != null) {
              if (was.figure?.id == now.figure?.id) {
                worst = math.max(worst, QbSkyView.apart(SkyView(lat: lat, lon: shLon, ms: ms, az: was.az, alt: was.alt), SkyView(lat: lat, lon: shLon, ms: ms, az: now.az, alt: now.alt)));
              } else {
                changes++;
              }
            }
            was = now;
          }
        }
        // (the sky itself turns a quarter of a degree a minute; the first way of working the view out swung nine
        // degrees in a minute when a figure climbed past 57 degrees)
        expect(worst, lessThan(1.2), reason: 'latitude $lat');
        expect(changes / nights, lessThan(7), reason: 'a handful of figures a night at most, latitude $lat');
      }
    });

    test('when the view changes over to another figure the sky dims out and comes back; it never swings across', () {
      final view = QbSkyView();
      view.at(shLat, shLon, launch, qbW, qbFloor, disc: qbDisc, discR: qbR, time: 10);
      final orion = view.look!;
      expect(view.shown(10).a, 1);
      // (the next moment in the test is a spring night: another figure)
      view.at(shLat, shLon, china(4, 15, 21.5), qbW, qbFloor, disc: qbDisc, discR: qbR, time: 20);
      expect(view.look!.figure, 'UMa');
      final out = view.shown(20 + QbSky.changeFor * .5);
      expect(identical(out.look, orion), isTrue, reason: 'the look before, going out');
      expect(out.a, closeTo(.5, .01));
      expect(view.shown(20 + QbSky.changeFor).a, closeTo(0, .01));
      final back = view.shown(20 + QbSky.changeFor * 1.5);
      expect(back.look.figure, 'UMa');
      expect(back.a, closeTo(.5, .01));
      expect(view.shown(20 + QbSky.changeFor * 2.1).a, 1);
      expect(QbSky.changeFor, inInclusiveRange(.4, 1.2));
      // a sky that stands still (Reduce Motion) simply shows the new look
      final still = QbSkyView()..at(shLat, shLon, launch, qbW, qbFloor, disc: qbDisc, discR: qbR);
      still.at(shLat, shLon, china(4, 15, 21.5), qbW, qbFloor, disc: qbDisc, discR: qbR);
      expect(still.shown(null).a, 1);
      expect(still.shown(null).look.figure, 'UMa');
    });

    test('the Milky Way is drawn where it runs: none on the moon or at the foot of the sky, and strongest on a summer night', () {
      double most(QbLook l) {
        final b = l.band;
        var top = 0.0;
        for (var i = 0; i < b.v.length; i++) {
          final p = Offset(b.at[i * 2], b.at[i * 2 + 1]);
          expect(b.v[i], inInclusiveRange(0, QbSky.milkyTop));
          if ((p - qbDisc).distance <= qbR || p.dy >= qbFloor) expect(b.v[i], 0, reason: '$p');
          top = math.max(top, b.v[i]);
        }
        return top;
      }

      final winter = most(lookAt(shLat, shLon, launch)), summer = most(lookAt(shLat, shLon, china(7, 15, 22)));
      expect(winter, greaterThan(.03));
      expect(summer, greaterThan(winter));
    });

    test('names: the figure the view turned to comes first and is named beside itself, off the moon, the bar and the other names', () {
      final keep = [const Rect.fromLTRB(0, 0, 393, 111)];
      for (final ms in [launch, china(4, 15, 21.5), china(7, 15, 22), china(11, 5, 22)]) {
        final l = lookAt(shLat, shLon, ms);
        for (final zh in [true, false]) {
          final f = l.figures(zh: zh, nameR: 168, keep: keep, width: (s) => s.length * (zh ? 11.0 : 6.0));
          expect(f.first.id, l.figure);
          expect(f.first.name, zh ? QbSky.names[l.figure]!.$2 : QbSky.names[l.figure]!.$1);
          expect(f.first.nameAt, isNotNull, reason: '${l.figure} is named');
          expect(f.length, inInclusiveRange(2, 12));
          final named = [for (final g in f) if (g.nameAt != null) g];
          for (final g in named) {
            final hw = g.name.length * (zh ? 11.0 : 6.0) / 2, at = g.nameAt!;
            expect(at.dx - hw, greaterThanOrEqualTo(8));
            expect(at.dx + hw, lessThanOrEqualTo(385));
            expect(at.dy, inInclusiveRange(111 + 8, qbFloor - 46));
            for (final e in [at.translate(-hw, 0), at, at.translate(hw, 0)]) {
              expect((e - qbDisc).distance, greaterThanOrEqualTo(g.id == l.figure ? qbR + 14 : 168));
            }
            for (final o in named) {
              if (!identical(o, g)) expect((o.nameAt!.dx - at.dx).abs() >= o.name.length * (zh ? 11.0 : 6.0) / 2 + hw + 5 || (o.nameAt!.dy - at.dy).abs() >= 17, isTrue, reason: '${g.name} and ${o.name}');
            }
          }
          // a figure mostly off the page or under the ground is left out, lines and all
          for (final g in f) {
            expect(g.lines.expand((x) => x).where((p) => p.dx > 4 && p.dx < 389 && p.dy > 4 && p.dy < qbFloor - 30).length, greaterThanOrEqualTo(3));
          }
        }
      }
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
      // (of a thousand faint stars one may just have come over an edge in that second)
      expect((b.length - a.length).abs(), lessThanOrEqualTo(2));
      var stood = 0, changed = 0;
      for (final m in a) {
        final n = b.where((n) => (n.at - m.at).distance < .1 && n.tint == m.tint).firstOrNull;
        if (n == null) continue;
        stood++;
        if ((m.a - n.a).abs() > .005) changed++;
      }
      expect(stood, greaterThanOrEqualTo(a.length - 2));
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
      // (the sky itself has turned by a second, a fortieth of a point, which is all that changes: of a thousand faint
      // stars one may just have come over an edge)
      expect((b.length - a.length).abs(), lessThanOrEqualTo(2));
      var same = 0;
      for (final m in a) {
        final n = b.where((n) => (n.at - m.at).distance < .2 && n.r == m.r).firstOrNull;
        if (n == null) continue;
        same++;
        expect(n.a, closeTo(m.a, .004));
        expect(n.ray, closeTo(m.ray, 1e-9));
      }
      expect(same, greaterThanOrEqualTo(a.length - 2));
    });

    for (final cn in [true, false]) {
      testWidgets('Low Power Mode: they twinkle all the same, ${cn ? '轻伴' : 'Bluemoon'} (0.328.1)', (t) async {
        Device.lowPowerIs = true;
        await openFast(t, at: night, china: cn, season: false);
        final clock = sky(t).t!, was = clock.value;
        await t.pump(const Duration(seconds: 1));
        expect(clock.value, greaterThan(was + .5));
        // away they rest as before, and back in front they go on
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        await t.pump();
        expect(sky(t).t, isNull, reason: 'the app is not in front');
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await t.pump();
        await t.pump();
        expect(sky(t).t, isNotNull);
      });
    }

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

    testWidgets('Bluemoon has the same real stars (Tengbo, 2026-12-22), down to the card since it has the page (0.311.0)', (t) async {
      await openFast(t, at: night, china: false, season: false);
      expect(find.byType(QbStars), findsOneWidget);
      expect(sky(t).marks(skySize(t)).length, greaterThan(20));
      expect(sky(t).warm, isFalse, reason: 'the everyday blue night, never the paper');
      expect(t.getSize(k('stars')).height, 852, reason: 'the sky is the page; the stars end at the dial\'s foot (floor)');
      expect(sky(t).floor, lessThan(t.getRect(k('qbCard')).top), reason: 'none behind the card');
      QbSky.real = false;
      await t.pump(const Duration(seconds: 1));
      expect(t.widget<CustomPaint>(k('stars')).painter.runtimeType, StarsPainter);
    });

    // a point of open sky, to the lower left of the moon: clear of the disc, the seals, the bar and the card
    Offset openSky(WidgetTester t, [double down = 95]) => Offset(t.getRect(k('stars')).left + 22, t.getRect(k('orb')).center.dy + down);
    Future<void> steps(WidgetTester t, [int n = 6]) async {
      for (var i = 0; i < n; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    testWidgets('a finger resting on the open sky brings up the figures\' lines and names, and they go when it lifts', (t) async {
      await openFast(t, at: night, season: false);
      final size = skySize(t);
      expect(sky(t).hold!.value, 0);
      expect(sky(t).lines(size).a, 0);
      expect(sky(t).view.look!.figure, 'Ori', reason: 'a winter evening in Oslo');
      final g = await t.startGesture(openSky(t));
      await t.pump(const Duration(milliseconds: 200));
      expect(sky(t).hold!.value, 0, reason: 'a touch is not yet a hold');
      await t.pump(const Duration(milliseconds: 150));
      await t.pump(const Duration(milliseconds: 50));
      expect(sky(t).hold!.value, inExclusiveRange(0, 1), reason: 'they come up, they do not pop');
      await steps(t);
      expect(sky(t).hold!.value, 1);
      final l = sky(t).lines(size);
      expect(l.a, greaterThan(.9));
      expect(l.figures.length, greaterThanOrEqualTo(2));
      expect(l.figures.first.id, 'Ori');
      expect(l.figures.first.name, '猎户座');
      expect(l.figures.first.nameAt, isNotNull);
      // no name on the moon, on the bar at the top or on a seal round the moon
      final at = t.getTopLeft(k('stars')), disc = t.getRect(k('orb'));
      for (final f in l.figures) {
        if (f.nameAt == null) continue;
        expect(((at + f.nameAt!) - disc.center).distance, greaterThan(disc.width * 95 / 236 + 10), reason: f.name);
        for (final key in ['navSky', 'navPlan']) {
          expect(t.getRect(k(key)).inflate(4).contains(at + f.nameAt!), isFalse, reason: '${f.name} on $key');
        }
      }
      // the finger may wander: the lines stay for as long as it is down
      await g.moveBy(const Offset(6, 30));
      await steps(t, 3);
      expect(sky(t).hold!.value, 1);
      await g.up();
      await t.pump(const Duration(milliseconds: 50));
      expect(sky(t).hold!.value, inExclusiveRange(0, 1));
      await steps(t);
      expect(sky(t).hold!.value, 0);
      expect(sky(t).lines(size).a, 0);
      expect(k('moonCloseUp'), findsNothing, reason: 'a hold on the sky opens nothing');
      expect(t.takeException(), isNull);
    });

    testWidgets('a hold on the moon, on a seal, on the bar or on the card is theirs as before, and a pull down from the sky is still the page\'s', (t) async {
      await openFast(t, at: night, season: false);
      final orb = t.getRect(k('orb'));
      final seals = [for (final g in QbToday.spots(orb.width, QbToday.stages(13.2, 16), 13.2 / 16)) orb.center + g.at];
      expect(seals.length, greaterThanOrEqualTo(3));
      // and the figures' lines stop short of each seal, as they do of the moon
      for (final at in seals) {
        final g = sky(t).gaps.where((g) => (t.getTopLeft(find.byType(QbStars)) + g.center - at).distance < 1);
        expect(g.length, 1, reason: 'no gap in the lines at the seal at $at');
        expect(g.single.width, greaterThanOrEqualTo(28));
      }
      for (final at in [orb.center, ...seals, t.getCenter(k('navSky')), t.getCenter(k('navPlan')), t.getCenter(k('qbCard'))]) {
        final g = await t.startGesture(at);
        await t.pump(const Duration(milliseconds: 600));
        expect(sky(t).hold!.value, 0, reason: '$at');
        await g.cancel();
        await t.pump();
      }
      // a drag that begins on the open sky goes to the page before the hold's time is up
      final g = await t.startGesture(openSky(t, 60));
      for (var i = 0; i < 8; i++) {
        await g.moveBy(const Offset(0, 14));
        await t.pump(const Duration(milliseconds: 16));
      }
      await t.pump(const Duration(milliseconds: 400));
      expect(sky(t).hold!.value, 0, reason: 'a drag is not a hold');
      await g.up();
      await t.pump(const Duration(milliseconds: 400));
      expect(t.takeException(), isNull);
    });

    testWidgets('Reduce Motion: the lines are there at once and gone at once, nothing fades', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await openFast(t, at: night, season: false);
      final g = await t.startGesture(openSky(t));
      await t.pump(const Duration(milliseconds: 350));
      await t.pump();
      expect(sky(t).hold!.value, 1);
      expect(sky(t).lines(skySize(t)).figures, isNotEmpty);
      await g.up();
      await t.pump();
      expect(sky(t).hold!.value, 0);
    });

    testWidgets('the Milky Way is a faint light at night and not there by day; by day the sky cannot be held', (t) async {
      await openFast(t, at: night, season: false);
      final m = sky(t).milky(skySize(t))!;
      expect(m.a.reduce(math.max), inExclusiveRange(0, QbSky.milkyGain * QbSky.milkyTop + 1e-6));
      expect(m.tri.length % 3, 0);
      await openFast(t, at: DateTime(2027, 1, 10, 12, 30), season: false);
      expect(sky(t).milky(skySize(t)), isNull);
      final g = await t.startGesture(openSky(t));
      await t.pump(const Duration(milliseconds: 600));
      expect(sky(t).hold!.value, 0);
      await g.cancel();
    });

    testWidgets('each new switch by itself: no lines, no Milky Way, no turning', (t) async {
      QbSky.lines = false;
      await openFast(t, at: night, season: false);
      final g = await t.startGesture(openSky(t));
      await t.pump(const Duration(milliseconds: 600));
      await steps(t);
      expect(sky(t).hold!.value, 0);
      expect(sky(t).lines(skySize(t)).a, 0);
      await g.cancel();
      QbSky.milky = false;
      await t.pump(const Duration(seconds: 1));
      expect(sky(t).milky(skySize(t)), isNull);
      expect(sky(t).view.look!.figure, 'Ori');
      QbSky.turns = false;
      await t.pump(const Duration(seconds: 1));
      sky(t).marks(skySize(t));
      expect(sky(t).view.look!.figure, isNull);
      expect(sky(t).view.look!.view.az, QbSky.az);
    });

    testWidgets('Bluemoon has the turning sky and the hold too, with the names in English', (t) async {
      await openFast(t, at: night, china: false, season: false);
      expect(sky(t).view.look!.figure, 'Ori');
      final g = await t.startGesture(openSky(t, 50));
      await t.pump(const Duration(milliseconds: 350));
      await steps(t);
      expect(sky(t).hold!.value, 1);
      final l = sky(t).lines(skySize(t));
      expect(l.figures.first.name, 'Orion');
      for (final f in l.figures) {
        expect(f.name, matches(RegExp(r'^[A-Z][A-Za-zö ]+$')));
      }
      await g.up();
      await steps(t);
      expect(sky(t).hold!.value, 0);
      expect(t.takeException(), isNull);
    });
  });
  // 0.309.0 (Tengbo, 2026-12-24, with the sky on his phone: "它好像只占了上半部分 下半部分有点稍微的空 用月亮来举例的话 好像就占
  // 了月亮的一半左右"): the view kept to 40 degrees whatever the page, and on 轻伴's deep sky the ground (no star is drawn
  // under 3 degrees) then crossed the page half way down the moon. Now the view looks no lower than where the ground
  // meets the foot of the sky on that page.
  group('the stars reach the card (0.309.0)', () {
    // 轻伴's page: in these tests, the same phone under an iPhone's insets (59 above, 34 below: measured from the page), and
    // a narrower and a taller page
    const pages = [(qbW, qbFloor, qbDisc), (393.0, 462.5, Offset(196.5, 292.8)), (360.0, 451.0, Offset(180, 300)), (430.0, 560.0, Offset(215, 380))];

    test('the lowest the view looks follows the page: deeper for 轻伴\'s sky, and as it was for Bluemoon\'s box', () {
      // Bluemoon's sky box is 322 points deep: at 40 degrees its ground was at or under its foot already, so it stays as
      // it was on a phone 380 points wide or more, and rises by under two degrees on a narrower one
      expect(QbSkyView.low(393, 322), skyAimLow);
      expect(QbSkyView.low(430, 322), skyAimLow);
      expect(QbSkyView.low(360, 322), closeTo(41.7, .3));
      expect(QbSkyView.low(qbW, qbFloor), closeTo(51.5, .5));
      expect(QbSkyView.low(393, 462.5), closeTo(52.6, .5), reason: 'under an iPhone\'s insets');
      expect(QbSkyView.low(393, 5000), skyAimHigh, reason: 'never past the height where "up" turns about itself');
      for (final (w, floor, _) in pages) {
        // at that height the middle of the foot is exactly the ground
        final v = SkyView(lat: shLat, lon: shLon, ms: launch, az: 200, alt: QbSkyView.low(w, floor));
        expect(v.sky(0, floor * (1 - QbSky.eye) / (w * QbSky.scale)).up, closeTo(skyGround, .01));
      }
    });

    test('through a year of nights, in the south and far north too, the middle of the foot of the sky is sky and never ground', () {
      for (final (lat, lon) in const [(22.5, 114.1), (shLat, shLon), (34.41, 115.65), (45.8, 126.5), (59.91, 10.75), (-33.9, 151.2)]) {
        for (final (w, floor, disc) in pages) {
          for (var d = 0; d < 365; d += 29) {
            for (var h = 0; h < 12; h += 2) {
              final ms = china(1, 1, 18) + d * 86400000 + h * 3600000;
              final l = (QbSkyView()..at(lat, lon, ms, w, floor, disc: disc, discR: w * .3)).look!;
              expect(l.view.alt, greaterThanOrEqualTo(QbSkyView.low(w, floor) - 1e-9), reason: '$lat $w day $d hour $h');
              expect(l.view.sky(0, floor * (1 - QbSky.eye) / (w * QbSky.scale)).up, greaterThanOrEqualTo(skyGround - .01), reason: '$lat $w day $d hour $h');
            }
          }
        }
      }
    });

    testWidgets('the night he saw it, in Oslo, on an iPhone: stars stand beside the lower half of the moon and under it, down to the card', (t) async {
      t.view.padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
      t.view.viewPadding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
      addTearDown(t.view.reset);
      // 01:12 on 24 December 2026, 4 hours 16 minutes into 18 (the tests' place is Oslo)
      await openFast(t, at: DateTime(2026, 12, 24, 1, 12), inH: 4.27, goal: 18);
      final p = sky(t), w = skySize(t).width, card = t.getRect(k('qbCard')).top;
      final stars = p.view.at(p.lat, p.lon, p.ms, w, p.floor, disc: p.disc, discR: p.discR), v = p.view.look!.view;
      expect(card - p.floor, inInclusiveRange(0, 16), reason: 'the foot of the sky is the card\'s top');
      expect(v.alt, greaterThanOrEqualTo(QbSkyView.low(w, p.floor) - 1e-9));
      // at 40 degrees the ground stood here, half way down the moon ("好像就占了月亮的一半左右"): under it there was nothing
      final was = p.floor * QbSky.eye + w * QbSky.scale * math.tan((skyAimLow - skyGround) / 2 * math.pi / 180);
      expect(was, inExclusiveRange(p.disc.dy, p.disc.dy + p.discR * .5));
      final lower = stars.where((s) => s.y > was + 8).length, under = stars.where((s) => s.y > p.disc.dy + p.discR + 6).length, lowest = stars.map((s) => s.y).reduce(math.max);
      expect(lower, greaterThan(150), reason: 'the lower half of the sky: some 300 stars now');
      expect(under, greaterThan(30), reason: 'the strip between the moon and the card: some 70');
      expect(lowest, greaterThan(p.floor - 15), reason: 'down to the card, where they fade into it');
      // and they are the real ones: every star drawn stands over the ground
      for (final s in stars) {
        expect(v.sky((s.x - w / 2) / (w * QbSky.scale), (s.y - p.floor * QbSky.eye) / (w * QbSky.scale)).up, greaterThan(skyGround - .05));
      }
    });

    test('Bluemoon\'s sky looks the way it did', () {
      for (var d = 0; d < 365; d += 17) {
        final ms = china(1, 1, 21) + d * 86400000;
        final f = skyFigureAt(shLat, shLon, ms);
        if (f == null) continue;
        const w = 393.0, floor = 322.0, disc = Offset(196.5, 180), r = 95.0;
        final a = f.turn * math.pi / 180, sx = math.min(disc.dx + f.reach * r * math.cos(a), w - 36), sy = disc.dy - f.reach * r * math.sin(a);
        final old = skyAim(lat: shLat, lon: shLon, ms: ms, ra: f.ra, dec: f.dec, x: (sx - w / 2) / (w * QbSky.scale), y: (sy - floor * QbSky.eye) / (w * QbSky.scale));
        final now = QbSkyView.aim(shLat, shLon, ms, w, floor, disc, r);
        expect((now.az, now.alt), (old.az, old.alt), reason: 'day $d');
      }
    });
  });
}
