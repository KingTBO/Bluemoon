// Today's sky follows the sun's real height, mixed in OKLCH (0.291.0; Tengbo, 2026-12-22, picked "Yes, plus the dimmed
// dark-mode sky"): the sums, the mixing, that no moment of any day jumps, that the words read on every sky, and the page
// itself on a light and a dark phone.
import 'dart:math' as math;


import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/today.dart' show SkyNow;
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/oklch.dart';
import 'package:fasting_app/ui/sky.dart';
import 'package:fasting_app/ui/today_parts.dart' show Glass;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'me_test.dart' show seeded, step;
import 'support/clock.dart';

const cities = {
  'Oslo': PlaceInfo(59.91, 10.75, 1),
  'Shanghai': PlaceInfo(31.23, 121.47, 8),
  'Singapore': PlaceInfo(1.35, 103.82, 8),
  'Sydney': PlaceInfo(-33.87, 151.21, 11),
  'Tromsø': PlaceInfo(69.65, 18.96, 1),
};

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

/// The worst contrast of [ink] where Today's bare words stand.
double reads(Color ink, SkyTheme s) => [for (final b in s.bands.sublist(6, 11)) contrast(Color.alphaBlend(ink, b), b)].reduce(math.min);

SkyTheme skyIn(PlaceInfo p, int at, {bool dim = false}) {
  final h = sunHeight(p, at);
  return SkyTheme.real(h.alt, h.hour, dim: dim, midnight: midnightAmt(placeHour(p, at), h.alt));
}

void main() {
  const minute = 60000;

  test('the sun stands where it should', () {
    final oslo = cities['Oslo']!, day = DateTime.utc(2026, 12, 21).millisecondsSinceEpoch;
    double top(PlaceInfo p) => [for (var m = 0; m < 1440; m++) sunHeight(p, day + m * minute).alt].reduce(math.max);
    expect(top(oslo), closeTo(90 - 59.91 - 23.44, .15));
    expect(top(cities['Shanghai']!), closeTo(90 - 31.23 - 23.44, .15));
    expect(top(cities['Tromsø']!), lessThan(0), reason: 'polar night');
    // at the app's own sunrise and sunset the sun is on the horizon (-0.83 with the air bending its light)
    final sun = sunTimes(oslo, day + 12 * H);
    for (final (h, name) in [(sun.rise, 'sunrise'), (sun.set, 'sunset')]) {
      expect(sunHeight(oslo, day + (h * H).round() - H).alt, closeTo(-.83, .3), reason: name);
    }
    // the morning is before noon, the evening after it
    expect(sunHeight(oslo, day + 8 * H).hour, lessThan(0));
    expect(sunHeight(oslo, day + 14 * H).hour, greaterThan(0));
  });

  test('OKLCH there and back, and blue to orange passes through pink, not grey', () {
    for (final v in [0xFF000000, 0xFFFFFFFF, 0xFF5BA4E4, 0xFFF7A85E, 0xFF0B1029, 0xFFC26F76]) {
      final a = Color(v), b = Oklch.of(a).color;
      expect([(a.r - b.r).abs(), (a.g - b.g).abs(), (a.b - b.b).abs()].reduce(math.max) * 255, lessThan(1), reason: '$a');
    }
    final a = Oklch.of(const Color(0xFF6E93CB)), b = Oklch.of(const Color(0xFFF5B58C)), m = Oklch.lerp(a, b, .5);
    expect(m.c, greaterThan(Oklch.of(Color.lerp(a.color, b.color, .5)!).c * 2));
    expect(m.color.r, greaterThan(m.color.g));
    expect(m.color.b, greaterThan(m.color.g));
  });

  test('no jump at any minute of the day, in any city, in any season, light or dark', () {
    for (final e in cities.entries) {
      for (final month in [3, 6, 9, 12]) {
        for (final dim in [false, true]) {
          final day = DateTime.utc(2026, month, 21).millisecondsSinceEpoch;
          var last = skyIn(e.value, day, dim: dim);
          for (var m = 1; m <= 1440; m++) {
            final s = skyIn(e.value, day + m * minute, dim: dim);
            var g = 0.0;
            for (var i = 0; i < s.bands.length; i++) {
              final a = last.bands[i], b = s.bands[i];
              g = [g, (a.r - b.r).abs(), (a.g - b.g).abs(), (a.b - b.b).abs()].reduce(math.max);
            }
            // a light phone goes quickly through the stretch where no words read well, still in small steps: Today looks
            // every 10 seconds and fades each one
            expect(g * 255, lessThan(dim ? 10 : 60), reason: '${e.key} month $month dim $dim minute $m');
            last = s;
          }
        }
      }
    }
  });

  test('midnight is the Figma frame at 00:00, comes from 21:00 and is gone by 03:00', () {
    for (final (name, off) in [('Oslo', 1), ('Shanghai', 8)]) {
      int at(int h, [int m = 0]) => DateTime.utc(2026, 12, 21, h, m).millisecondsSinceEpoch - off * H;
      final p = cities[name]!;
      for (final dim in [false, true]) {
        final s = skyIn(p, at(24), dim: dim);
        for (final (c, want) in [(s.sky, 0xFF181C1D), (s.bands[7], 0xFF181C1D), (s.sky2, 0xFF1E2125)]) {
          expect(c.toARGB32(), want, reason: '$name $dim');
        }
        expect(s.stars, 1);
        for (final (h, m) in [(20, 59), (27, 1)]) {
          expect(midnightAmt(placeHour(p, at(h, m)), -40), 0);
          expect(SkyTheme.gap(s, skyIn(p, at(h, m), dim: dim)), greaterThan(30), reason: 'the blue night at $h:$m');
        }
      }
    }
    // a light summer night in Oslo has none, a polar noon has none
    expect(midnightAmt(0, -6.6), 0);
    expect(midnightAmt(12, -40), 0);
  });

  test('the words read on every sky', () {
    for (final dim in [false, true]) {
      for (final hour in [-90.0, -30.0, -8.0, 0.0, 8.0, 30.0, 90.0]) {
        for (var alt = -14.0; alt <= 60; alt += .1) {
          final s = SkyTheme.real(alt, hour, dim: dim), at = 'sun $alt hour $hour dim $dim';
          if (dim) expect(s.dark, isTrue, reason: '$at: a dark phone keeps white words');
          // the few minutes in which a light phone's sky turns from dark to light
          final turning = !dim && alt > -4.2 && alt < -2.2;
          for (final ink in [s.ink, s.ink2]) {
            expect(reads(ink, s), greaterThan(turning ? 3.5 : 4.49), reason: at);
          }
          // setup's last page (by day only) has quiet words down to the horizon
          if (alt > -1) {
            final q = SkyTheme.quiet(s.bands, dark: s.dark, to: 13);
            for (var i = 6; i <= 13; i++) {
              final b = s.bands[i];
              // the very edge of a dimmed sunset is the one place where even plain white stays a little under 4.5
              expect(contrast(Color.alphaBlend(q, b), b), greaterThan(i == 13 ? 4 : 4.4), reason: '$at band $i');
            }
          }
        }
      }
    }
  });

  test('the words read all through the night', () {
    for (var m = 0.0; m <= 1; m += .05) {
      for (final alt in [-60.0, -30.0, -18.0, -14.0]) {
        final s = SkyTheme.real(alt, 170, midnight: m);
        expect(s.dark, isTrue);
        for (final ink in [s.ink, s.ink2]) {
          expect(reads(ink, s), greaterThan(7), reason: 'midnight $m sun $alt');
        }
      }
    }
  });

  // 0.292.0 (Tengbo, 2026-12-22, picked "乙 墨色实心"): Start fast is solid in the sky's ink
  test('a button in the sky\'s ink stands out from every sky, and its words read on it', () {
    var low = 99.0;
    for (final dim in [false, true]) {
      for (final c in cities.entries) {
        for (final mo in [3, 6, 9, 12]) {
          final day = DateTime.utc(2026, mo, 21).millisecondsSinceEpoch;
          for (var m = 0; m < 1440; m++) {
            final s = skyIn(c.value, day + m * minute, dim: dim);
            expect(contrast(s.onInk, s.ink), greaterThan(15), reason: '${c.key} $mo $m');
            // where the button stands, from 77% to 93% down the page
            for (final b in s.bands.sublist(10, 13)) {
              low = math.min(low, contrast(s.ink, b));
            }
          }
        }
      }
    }
    printOnFailure('lowest $low');
    expect(low, greaterThanOrEqualTo(3), reason: 'the edge of a control wants 3:1');
  });

  testWidgets('Start fast is solid in the sky\'s ink, day and night, light and dark', (t) async {
    deviceZoneName = 'Europe/Oslo';
    const size = Size(412, 915);
    await t.binding.setSurfaceSize(size);
    t.view.physicalSize = size * t.view.devicePixelRatio;
    addTearDown(t.view.resetPhysicalSize);
    var n = 0;
    for (final dark in [false, true]) {
      for (final at in [DateTime(2026, 6, 21, 12), DateTime(2026, 12, 22, 0, 0), DateTime(2026, 12, 22, 15, 50)]) {
        pinNow(at, t);
        SharedPreferences.setMockInitialValues({'lightly:v1': seeded(extra: {'theme': dark ? 'dark' : 'light', 'ramOn': false})});
        final s = Store();
        await s.load();
        expect(s.cur, isNull);
        await t.pumpWidget(App(key: ValueKey(n++), store: s));
        await step(t, 1500);
        final sky = SkyScope.of(t.element(find.byKey(const ValueKey('orb'))));
        final act = t.widget<Glass>(find.byKey(const ValueKey('act')));
        final words = t.widget<Text>(find.descendant(of: find.byKey(const ValueKey('act')), matching: find.byType(Text)));
        expect(sky.paper, isFalse);
        expect(act.color, sky.ink, reason: '$dark $at');
        expect(act.color.a, 1, reason: 'solid, not glass');
        expect(act.blur, 0);
        expect(words.style!.color, sky.onInk);
        expect(contrast(words.style!.color!, act.color), greaterThan(15));
        expect(sky.ink, dark || at.hour != 12 ? const Color(0xFFFFFFFF) : const Color(0xFF1C1C1E), reason: 'white on a dark sky, near black on a light one');
        await t.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('Today wears the sun\'s sky, dimmed on a dark phone, and follows it while open', (t) async {
    deviceZoneName = 'Europe/Oslo';
    const size = Size(412, 915);
    await t.binding.setSurfaceSize(size);
    t.view.physicalSize = size * t.view.devicePixelRatio;
    addTearDown(t.view.resetPhysicalSize);
    for (final dark in [false, true]) {
      pinNow(DateTime(2026, 6, 21, 12), t);
      SharedPreferences.setMockInitialValues({'lightly:v1': seeded(extra: {'theme': dark ? 'dark' : 'light', 'ramOn': false})});
      final s = Store();
      await s.load();
      await t.pumpWidget(App(key: ValueKey(dark), store: s));
      await step(t, 1500);
      SkyTheme shown() => SkyScope.of(t.element(find.byKey(const ValueKey('orb'))));
      SkyTheme want() => SkyNow.look(s, Now.ms(), dim: dark);
      expect(shown().dark, dark);
      expect(SkyTheme.gap(shown(), want()), lessThan(3));
      final noon = shown();
      // ten hours on, a little at a time: it has moved, and is never more than a step the eye cannot see behind
      for (var i = 0; i < 60; i++) {
        await t.pump(const Duration(minutes: 10));
        await t.pump(const Duration(seconds: 2));
      }
      expect(SkyTheme.gap(noon, shown()), greaterThan(40));
      expect(SkyTheme.gap(shown(), want()), lessThan(4));
      await t.pumpWidget(const SizedBox());
    }
  });
}
