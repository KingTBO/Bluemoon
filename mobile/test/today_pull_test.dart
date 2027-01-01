// Today answers a finger up and down (Tengbo, 2026-12-03: "people swipe up, down, left and right ... instead of tap on
// the moon, users pull to increase the full size of the moon"). Down pulls the moon out of its place, up pulls the
// "What is happening now" sheet from the bottom, and both follow the finger.
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/screens/days.dart';
import 'package:fasting_app/screens/today.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/moon_closeup.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import 'me_test.dart' show openMe, k, step;

// a place on the equator where it is the middle of the night as the test runs, so Today shows a moon whatever the hour
Map<String, dynamic> nightPlace() {
  const zones = [
    ('Pacific/Honolulu', -10, -157.9),
    ('America/Phoenix', -7, -112.1),
    ('America/Bogota', -5, -74.1),
    ('America/Argentina/Buenos_Aires', -3, -58.4),
    ('Atlantic/Reykjavik', 0, -1.0),
    ('Africa/Lagos', 1, 15.0),
    ('Asia/Riyadh', 3, 45.0),
    ('Asia/Karachi', 5, 75.0),
    ('Asia/Bangkok', 7, 105.0),
    ('Asia/Tokyo', 9, 135.0),
    ('Pacific/Guadalcanal', 11, 165.0),
  ];
  final utc = Now.dt().toUtc(), h = utc.hour + utc.minute / 60;
  double far(int off) {
    final d = ((h + off - 1) % 24 + 24) % 24; // hours past 1 at night
    return d > 12 ? 24 - d : d;
  }

  final z = zones.reduce((a, b) => far(a.$2) <= far(b.$2) ? a : b);
  return {'key': 'pick', 'en': 'Night town', 'zh': '夜城', 'lat': 0.0, 'lon': z.$3, 'zone': z.$1};
}

Future<Store> today(WidgetTester t, {bool care = false, bool fasting = true, Map<String, dynamic> extra = const {}}) async {
  MoonCloseUp.reset();
  Orb.flat = false;
  await t.runAsync(OrbAssets.load);
  final now = Now.ms();
  final s = await openMe(
    t,
    size: const Size(393, 852),
    extra: {
      'place': nightPlace(),
      'cur': fasting ? {'start': now - 5 * 3600000, 'goalH': 16, 'plan': '16'} : null,
      if (care) 'profile': {'fastedBefore': true, 'safety': true},
      ...extra,
    },
  );
  await t.tap(k('tab0'));
  // the moon's shader and surface are read from the bundle for real; without them the moon is flat and opens nothing
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await step(t, 1200);
  return s;
}

({Offset c, double r}) disc() => MoonCloseUp.lastDisc!;
double edge() => disc().c.dy + disc().r;
// the sheet's own title: Today's card says "Your body now" too since 0.311.0
final sheetTitle = find.descendant(of: find.byKey(const ValueKey('sheetFrame')), matching: find.text('Your body now'));

/// A spot on the open sky beside the moon: above the dial's seals, under the bar (the seals round the disc take
/// their own touches since 0.311.0).
const sky = Offset(40, 84);

void main() {
  testWidgets('a pull down on Today takes the moon out under the finger, and a swipe up in the close-up puts it back', (t) async {
    await today(t);
    expect(t.widget<Orb>(k('orb')).moon, 1, reason: 'it is night where this Today is');
    // beside the moon, on the sky: the pull starts anywhere
    final g = await t.startGesture(sky);
    await g.moveBy(const Offset(0, 30)); // recognised within these
    await t.pump();
    expect(k('moonCloseUp'), findsNothing);
    await g.moveBy(const Offset(0, 4));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(k('moonCloseUp'), findsOneWidget, reason: 'the moon is in the finger\'s hand');
    final e0 = edge() - 4, r0 = disc().r;
    for (var i = 1; i <= 16; i++) {
      await g.moveBy(const Offset(1, 10));
      await t.pump(const Duration(milliseconds: 16));
      expect(edge() - e0, closeTo(4 + 10.0 * i, .6), reason: 'move $i: the moon\'s lower edge goes down with the finger');
      
    }
    // (Today's disc is larger since 0.311.0, 127 points to the old 95, so the same pull less than doubles it)
    expect(disc().r, greaterThan(r0 + 110));
    expect(find.byType(DaysScreen), findsNothing, reason: 'the tabs did not move');
    await g.up();
    await step(t, 1200);
    expect(disc().r, closeTo(393, .5), reason: 'past ${MoonCloseUp.commit}: it carried on to the close-up');
    expect(find.byKey(const ValueKey('moonPill')), findsOneWidget);

    final g2 = await t.startGesture(const Offset(200, 700));
    await g2.moveBy(const Offset(0, -40));
    for (var i = 0; i < 20; i++) {
      await g2.moveBy(const Offset(0, -10));
      await t.pump(const Duration(milliseconds: 16));
    }
    await g2.up();
    await step(t, 900);
    expect(k('moonCloseUp'), findsNothing, reason: 'back on Today');
    expect(sheetTitle, findsNothing, reason: 'and that swipe up opened nothing else');

    // a short pull comes back, and the tap still opens it
    final g3 = await t.startGesture(const Offset(200, 420));
    await g3.moveBy(const Offset(0, 30));
    await g3.moveBy(const Offset(0, 50));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(k('moonCloseUp'), findsOneWidget);
    await g3.up();
    await step(t, 900);
    expect(k('moonCloseUp'), findsNothing);
    await t.tap(k('orb'));
    await step(t, 1200);
    expect(disc().r, closeTo(393, .5));
  });

  testWidgets('while the moon goes back Today takes the finger at once: a tap there never opens it again', (t) async {
    // Tengbo, 2026-12-06 (a screen recording): "when it goes back, and I was pressing on the other area of the UI, it
    // still shows the moon in full size". A tap on Today while the moon shrank landed on the close-up and turned it round.
    await today(t);
    final r0 = t.getRect(k('orb')).width * 84 / 236;
    // pulled out, then sent back with a swipe up
    final g = await t.startGesture(sky);
    await g.moveBy(const Offset(0, 30));
    for (var i = 0; i < 20; i++) {
      await g.moveBy(const Offset(0, 10));
      await t.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await step(t, 1200);
    expect(disc().r, closeTo(393, .5));
    final g2 = await t.startGesture(const Offset(200, 700));
    await g2.moveBy(const Offset(0, -40));
    for (var i = 0; i < 20; i++) {
      await g2.moveBy(const Offset(0, -10));
      await t.pump(const Duration(milliseconds: 16));
    }
    await g2.up();
    await t.pump(const Duration(milliseconds: 16));
    await t.pump(const Duration(milliseconds: 16));
    expect(k('moonCloseUp'), findsOneWidget, reason: 'still on its way back');
    // a tap on the sky, where the close-up still is
    await t.tapAt(sky);
    var last = disc().r;
    for (var i = 0; i < 60 && k('moonCloseUp').evaluate().isNotEmpty; i++) {
      await t.pump(const Duration(milliseconds: 16));
      if (k('moonCloseUp').evaluate().isEmpty) break;
      expect(disc().r, lessThanOrEqualTo(last + .01), reason: 'frame $i: the tap did not turn it round, it only shrinks');
      last = disc().r;
    }
    await step(t, 300);
    expect(k('moonCloseUp'), findsNothing, reason: 'back on Today');
    expect(last, closeTo(r0, 2));

    // tapped open, closed with its button, and a tab tapped on the way back: the tab opens
    await t.tap(k('orb'));
    await step(t, 1200);
    expect(disc().r, closeTo(393, .5));
    await t.tap(k('moonClose'));
    await t.pump(const Duration(milliseconds: 16));
    await t.pump(const Duration(milliseconds: 16));
    expect(k('moonCloseUp'), findsOneWidget, reason: 'still on its way back');
    await t.tap(k('tab1'));
    await step(t, 1200);
    expect(k('moonCloseUp'), findsNothing);
    expect(find.byType(DaysScreen), findsOneWidget, reason: 'the tap reached the tab bar under the shrinking moon');
  });

  testWidgets('a swipe up on Today pulls the body sheet up under the finger; a short one lets it fall back', (t) async {
    await today(t);
    double top() => t.getTopLeft(find.byKey(const ValueKey('sheetFrame'))).dy;
    var g = await t.startGesture(const Offset(200, 560));
    await g.moveBy(const Offset(0, -30));
    await t.pump();
    await g.moveBy(const Offset(0, -4));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(sheetTitle, findsOneWidget);
    final t0 = top() + 4;
    expect(t0, closeTo(852, 2), reason: 'it starts at the bottom edge, not part of the way up');
    for (var i = 1; i <= 5; i++) {
      await g.moveBy(const Offset(0, -10));
      await t.pump(const Duration(milliseconds: 16));
      expect(t0 - top(), closeTo(4 + 10.0 * i, .6), reason: 'move $i: the sheet\'s top goes up with the finger');
    }
    await g.up();
    await step(t, 900);
    expect(sheetTitle, findsNothing, reason: 'let go early: it falls back');
    expect(k('moonCloseUp'), findsNothing);

    g = await t.startGesture(const Offset(200, 560));
    await g.moveBy(const Offset(0, -30));
    for (var i = 0; i < 12; i++) {
      await g.moveBy(const Offset(0, -10));
      await t.pump(const Duration(milliseconds: 16));
    }
    final mid = top();
    await g.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(top(), lessThanOrEqualTo(mid), reason: 'it carries on up');
    await step(t, 900);
    expect(sheetTitle, findsOneWidget);
    final h = t.getSize(find.byKey(const ValueKey('sheetFrame'))).height;
    expect(top(), closeTo(852 - h, .5), reason: 'all the way open, like the sheet a tap opens');
    // it closes like any sheet
    await t.tapAt(const Offset(200, 60));
    await step(t, 900);
    expect(sheetTitle, findsNothing);
  });

  // Tengbo, 2026-12-04: people whose eating window is over, and people who have never fasted, "shall be allowed to drop
  // by with the moon in bigger scale". The moon opens whenever Today shows one, with Today's own words beside it.
  String words(String key) => (find.byKey(ValueKey(key)).evaluate().single.widget is Text
          ? find.byKey(ValueKey(key))
          : find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Text)))
      .evaluate()
      .map((e) => (e.widget as Text).data)
      .join();

  Future<void> pullDown(WidgetTester t) async {
    final g = await t.startGesture(sky);
    var ms = 0;
    await g.moveBy(const Offset(0, 30), timeStamp: Duration(milliseconds: ms += 16));
    await t.pump();
    for (var i = 0; i < 17; i++) {
      await g.moveBy(const Offset(0, 10), timeStamp: Duration(milliseconds: ms += 16));
      await t.pump(const Duration(milliseconds: 16));
    }
    await g.up(timeStamp: Duration(milliseconds: ms + 16));
    await step(t, 1200);
  }

  Future<void> close(WidgetTester t) async {
    await t.tap(k('moonClose'));
    await step(t, 900);
    expect(k('moonCloseUp'), findsNothing);
  }

  testWidgets('with no fast running the moon still comes out large, pulled or tapped, with the plan that is waiting', (t) async {
    // the last fast ended two days ago: no planned start is waiting to be counted from (test/next_fast_test.dart)
    final n = DateTime.now().millisecondsSinceEpoch;
    await today(t, fasting: false, extra: {
      'fasts': [
        {'id': 'f1', 'start': n - 2 * D - 17 * H, 'end': n - 2 * D - H, 'goalH': 16, 'plan': '16'},
      ],
    });
    expect(t.widget<Orb>(k('orb')).p, 1, reason: 'the eating window is over: the moon shows whole, as it is (Tengbo, 2026-12-06)');
    await pullDown(t);
    expect(disc().r, closeTo(393, .5), reason: 'all the way to the close-up');
    expect(words('moonPill'), matches(RegExp(r'^Night townSun(rise|set) \d\d:\d\d$')), reason: 'where this sky is and its next turn, not the name of the sky (0.340.0)');
    expect(words('moonCap'), 'Ready · 18-hour plan');
    expect(words('moonTime'), '18:00:00');
    await close(t);
    await t.tap(k('orb'));
    await step(t, 1200);
    expect(disc().r, closeTo(393, .5));
    await close(t);
    expect(find.byType(TodayScreen), findsOneWidget);
  });

  testWidgets('before a first fast, and on a cheat day, the moon comes out too', (t) async {
    await today(t, fasting: false, extra: {'fasts': <Object>[]});
    await pullDown(t);
    expect(disc().r, closeTo(393, .5));
    expect(words('moonCap'), 'First fast · 18-hour plan');
    expect(words('moonTime'), '18:00:00');
    await close(t);

    await today(t, fasting: false, extra: {
      'flex': {'bank': 2, 'used': [dayKey(DateTime.now().millisecondsSinceEpoch)]},
    });
    await pullDown(t);
    expect(disc().r, closeTo(393, .5));
    expect(words('moonCap'), 'Cheat day');
    expect(words('moonTime'), 'Day off');
    await close(t);
  });

  testWidgets('a swipe up has nothing to open with no fast behind you, or in Care mode', (t) async {
    await today(t, fasting: false, extra: {'fasts': <Object>[]});
    for (final care in [false, true]) {
      if (care) await today(t, care: true);
      final g = await t.startGesture(const Offset(200, 560));
      await g.moveBy(const Offset(0, -30));
      await t.pump();
      await g.moveBy(const Offset(0, -160));
      await t.pump(const Duration(milliseconds: 16));
      await g.up();
      await step(t, 600);
      expect(sheetTitle, findsNothing);
      expect(find.text('Your last fast'), findsNothing);
      expect(k('moonCloseUp'), findsNothing);
    }
    expect(find.byType(TodayScreen), findsOneWidget);
  });

  testWidgets('Reduce Motion: nothing follows the finger; a clear swipe opens the close-up or the sheet at its end', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await today(t);
    var g = await t.startGesture(const Offset(200, 420));
    await g.moveBy(const Offset(0, 30));
    await g.moveBy(const Offset(0, 80));
    await t.pump(const Duration(milliseconds: 16));
    expect(k('moonCloseUp'), findsNothing, reason: 'not while the finger is down');
    await g.up();
    await step(t, 600);
    expect(k('moonCloseUp'), findsOneWidget);
    await t.tap(k('moonClose'));
    await step(t, 600);
    expect(k('moonCloseUp'), findsNothing);

    g = await t.startGesture(const Offset(200, 560));
    await g.moveBy(const Offset(0, -30));
    await g.moveBy(const Offset(0, -80));
    await t.pump(const Duration(milliseconds: 16));
    expect(sheetTitle, findsNothing);
    await g.up();
    await step(t, 900);
    expect(sheetTitle, findsOneWidget);
  });
}
