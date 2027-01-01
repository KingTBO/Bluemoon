// Tengbo's third round on the phones (27 Nov 2026): closing Appearance showed a blurred screen that snapped sharp at
// the end, after setup (from Erase everything, at the bottom of Me) the tab bar was gone for good, and after a hold
// ended a fast its dark fill stayed in the button. Each checked here.
import 'package:fasting_app/core/dates.dart' show H;
import 'package:fasting_app/screens/setup.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'me_test.dart' show openMe, k, tapK, hold, now0;
import 'setup_test.dart' show setup, step;

double sigma(WidgetTester t) {
  final f = find.byKey(const ValueKey('sheetBlur'));
  if (f.evaluate().isEmpty) return 0;
  final m = RegExp(r'blur\(([\d.]+)').firstMatch(t.widget<BackdropFilter>(f).filter.toString());
  return double.parse(m!.group(1)!);
}

void main() {
  testWidgets('closing a sheet clears the blur with it, frame by frame, like the web app’s scrim', (t) async {
    final s = await openMe(t);
    await tapK(t, 'me-theme');
    await step(t, 800);
    expect(sigma(t), closeTo(4, .05), reason: 'open: the full 4 px blur');
    await t.tap(k('pick-dark'));
    await step(t, 300);
    expect(s.theme, 'dark');
    Navigator.of(t.element(k('pick-dark'))).pop();
    final xs = <double>[];
    for (var f = 0; f < 60; f++) {
      await t.pump(const Duration(milliseconds: 16));
      xs.add(sigma(t));
    }
    for (var i = 1; i < xs.length; i++) {
      expect(xs[i], lessThanOrEqualTo(xs[i - 1] + .01), reason: 'the blur only clears as the sheet goes (frame $i)');
    }
    expect(xs.where((x) => x > .3 && x < 3.7).length, greaterThan(4), reason: 'it clears over several frames, not in one snap at the end');
    expect(xs.last, 0);
    expect(find.byKey(const ValueKey('sheetScrim')), findsNothing, reason: 'the sheet is gone');
  });

  testWidgets('iPhone: the tab bar is there, full size, on Today after Erase everything and setup', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final s = await openMe(t);
    await t.drag(k('meScroll'), const Offset(0, -400));
    await step(t, 700);
    double barH() => t.getRect(k('tabBar')).height;
    expect(barH(), 64, reason: 'scrolling Me leaves it full size');
    await tapK(t, 'me-erase');
    await step(t, 3200);
    await hold(t, 'eraseGo', 2200);
    await step(t, 1500);
    expect(s.onboarded, isFalse);
    expect(find.byType(SetupScreen), findsOneWidget);
    setup(t).finish();
    await step(t, 2500);
    expect(find.byType(SetupScreen), findsNothing);
    expect(s.onboarded, isTrue);
    expect(barH(), 64, reason: 'back after setup, full size');
    expect(t.getRect(k('tabBar')).bottom, lessThanOrEqualTo(915 - 12 + .5), reason: 'on the screen, not below it');
    await t.tap(k('tab3'));
    await step(t, 600);
    expect(k('meScroll'), findsOneWidget, reason: 'and it takes taps');
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a first-timer before any fast has the streak card on Today, and it opens cheat days', (t) async {
    final s = await openMe(t, extra: {'profile': {'fastedBefore': false, 'safety': false}, 'fasts': <Object>[], 'startedAt': now0, 'flex': {'used': <String>[]}});
    await t.tap(k('tab0'));
    await step(t, 800);
    expect(k('streak'), findsOneWidget);
    expect(find.text('No streak yet'), findsOneWidget);
    await t.tap(k('streak'));
    await step(t, 800);
    final g = await t.startGesture(t.getCenter(find.text('Hold to use a cheat day')));
    await step(t, 1500);
    await g.up();
    await step(t, 3500);
    final today = DateTime.now();
    final key = '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    expect(s.flex.used, contains(key), reason: 'the cheat day was used');
  });

  testWidgets('in Care mode the card still waits for a first fast (it opens nothing there)', (t) async {
    await openMe(t, extra: {'profile': {'fastedBefore': false, 'safety': true}, 'fasts': <Object>[], 'startedAt': now0});
    await t.tap(k('tab0'));
    await step(t, 800);
    expect(k('streak'), findsNothing);
  });

  testWidgets('after a hold ends the fast, the fill springs back out of the button, like the web app', (t) async {
    final s = await openMe(t, extra: {'cur': {'start': now0 - 5 * H, 'goalH': 16, 'plan': '16'}});
    await t.tap(k('tab0'));
    await step(t, 800);
    expect(find.text('Hold to end fast'), findsOneWidget);
    double fill() => t.widget<FractionallySizedBox>(find.descendant(of: k('act'), matching: find.byType(FractionallySizedBox))).widthFactor!;
    final g = await t.startGesture(t.getCenter(k('act')));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(fill(), inInclusiveRange(.4, .6), reason: 'half way through the hold');
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await g.up();
    await step(t, 1500);
    expect(s.cur, isNull, reason: 'the hold ended the fast');
    expect(find.text('Start eating window'), findsOneWidget);
    await t.tap(find.text('Start eating window'));
    await step(t, 1500);
    expect(s.cur, isNull, reason: 'closing the sheet starts nothing');
    expect(find.text('Start fast'), findsOneWidget);
    expect(fill(), 0, reason: 'no dark fill left over the Start fast button');
    await t.tap(k('act'));
    await step(t, 1500);
    expect(s.cur, isNotNull);
    expect(find.text('Hold to end fast'), findsOneWidget);
    expect(fill(), 0, reason: 'the next fast starts with a clear button');
    await step(t, 4000); // the toast goes
  });
  // Tengbo, 1 Dec 2026: while holding, Android showed the grey fill as a square bar over the pill, and the iPhone
  // showed a thin green and orange line under the button in daytime (a scaled glass blur).
  for (final tp in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('while holding, the fill stays inside the pill and the glass blur is never scaled ($tp)', (t) async {
      debugDefaultTargetPlatformOverride = tp;
      try {
        await openMe(t, extra: {'cur': {'start': now0 - 5 * H, 'goalH': 16, 'plan': '16'}});
        await t.tap(k('tab0'));
        await step(t, 800);
        final g = await t.startGesture(t.getCenter(k('act')));
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(find.text('Keep holding…'), findsOneWidget);
        final bar = find.descendant(of: k('act'), matching: find.byType(FractionallySizedBox));
        final clip = find.ancestor(of: bar, matching: find.byKey(const ValueKey('actFill')));
        expect(clip, findsOneWidget, reason: 'the fill is clipped');
        expect(t.widget<ClipRRect>(clip).borderRadius, BorderRadius.circular(999), reason: 'to the pill');
        expect(t.getSize(clip), t.getSize(k('act')), reason: 'the clip is the whole button');
        // the button is pressed in, by a scale that sits under the blur, never over it
        final blur = find.descendant(of: k('act'), matching: find.byType(BackdropFilter));
        final press = find.descendant(of: k('act'), matching: find.byType(Transform));
        expect(press, findsOneWidget);
        expect(t.widget<Transform>(press).transform.storage[0], closeTo(.97, .001));
        if (tp == TargetPlatform.android) {
          expect(blur, findsNothing, reason: 'no glass on Android');
        } else {
          expect(blur, findsOneWidget);
          expect(find.descendant(of: blur, matching: find.byType(Transform)), findsOneWidget, reason: 'the scale is inside the blur');
          final shape = t.renderObject<RenderClipRRect>(find.ancestor(of: blur, matching: find.descendant(of: k('act'), matching: find.byType(ClipRRect))));
          final box = t.getRect(k('act'));
          final got = shape.clipper!.getClip(box.size);
          expect(got.width, closeTo(box.width * .97, .01), reason: 'the blur is clipped to the pressed pill');
          expect(got.height, closeTo(box.height * .97, .01));
          expect(got.center.dx, closeTo(box.width / 2, .01));
        }
        await g.cancel();
        await step(t, 600);
        expect(find.text('Hold to end fast'), findsOneWidget);
        expect(t.widget<Transform>(press).transform.storage[0], closeTo(1, .001));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
}
