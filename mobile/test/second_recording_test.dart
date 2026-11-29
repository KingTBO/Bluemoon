// Tengbo's second screen recording (27 Nov 2026): Appearance switching showed a blurry screen first, the tab bar stayed
// up while scrolling, and an opened wheel in setup sat half below the fold until he scrolled. Each checked here.
import 'package:fasting_app/screens/home.dart';
import 'package:fasting_app/screens/setup.dart';
import 'package:fasting_app/screens/today.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:fasting_app/ui/wheel.dart';
import 'package:fasting_app/native/device.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'me_test.dart' show openMe, k, near, r;
import 'setup_test.dart' show fresh, setup, step, tapCta;

void main() {
  testWidgets('Appearance changes colours in place: no screen is rebuilt from scratch', (t) async {
    final s = await openMe(t);
    final today = t.state<TodayState>(find.byType(TodayScreen, skipOffstage: false));
    for (final th in ['dark', 'auto', 'light', 'auto', 'dark']) {
      s.set(() => s.theme = th);
      await t.pump();
      expect(identical(t.state<TodayState>(find.byType(TodayScreen, skipOffstage: false)), today), isTrue,
          reason: 'switching to $th kept Today (and its moon) as it was');
      expect(k('meScroll'), findsOneWidget, reason: 'still on Me after $th');
    }
  });

  testWidgets('scrolling Me down shrinks the tab bar to a small pill; up, the top and a tab tap bring it back', (t) async {
    await openMe(t);
    final screen = t.getSize(find.byType(Home));
    bool small() => r(t, 'tabBar').height < 50;
    expect(small(), isFalse);
    expect(r(t, 'tabBar').height, 64);
    await t.drag(k('meScroll'), const Offset(0, -220));
    await step(t, 700);
    expect(small(), isTrue, reason: 'down 220 shrinks it');
    final bar = r(t, 'tabBar');
    expect(bar.height, 48);
    expect(bar.width, 8 + 56 * 4, reason: 'four icons, 56 each, in a 4-point inset');
    near(bar.center.dx, screen.width / 2, 'the small bar is centred');
    near(bar.bottom, screen.height - 12, 'it keeps its place at the foot of the screen');
    expect(t.widget<Opacity>(find.ancestor(of: k('tabLabel3'), matching: find.byType(Opacity)).first).opacity, 0, reason: 'icons only');
    await t.drag(k('meScroll'), const Offset(0, 60));
    await step(t, 700);
    expect(small(), isFalse, reason: 'a little up brings the full bar back');
    await t.drag(k('meScroll'), const Offset(0, -220));
    await step(t, 700);
    expect(small(), isTrue);
    await t.drag(k('meScroll'), const Offset(0, 1200));
    await step(t, 900);
    expect(small(), isFalse, reason: 'at the top it is always full');
    // the small bar's own tab opens it up again, in place
    await t.drag(k('meScroll'), const Offset(0, -260));
    await step(t, 700);
    expect(small(), isTrue);
    await t.tap(k('tab3'));
    await step(t, 700);
    expect(small(), isFalse);
    expect(k('meScroll'), findsOneWidget, reason: 'still on Me');
    // and the small bar still takes taps: another tab opens straight away, with the full bar
    await t.drag(k('meScroll'), const Offset(0, -260));
    await step(t, 700);
    expect(small(), isTrue);
    await t.tap(k('tab1'));
    await step(t, 700);
    expect(small(), isFalse);
    expect(k('meScroll'), findsNothing, reason: 'Days is showing');
  });

  testWidgets('on iOS 26 the tab bar sits on Apple’s own glass, and still shrinks, takes taps and keeps its place', (t) async {
    Device.liquidGlass = true;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform_views, (c) async => c.method == 'create' ? 0 : null);
    addTearDown(() {
      Device.liquidGlass = false;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    });
    await openMe(t);
    final glass = find.descendant(of: k('tabBar'), matching: find.byType(UiKitView));
    expect(glass, findsOneWidget, reason: 'Apple’s glass under the tabs');
    expect(find.descendant(of: k('tabBar'), matching: find.byType(BackdropFilter)), findsNothing, reason: 'not the app’s own blur as well');
    expect(t.getRect(glass), t.getRect(k('tabBar')), reason: 'the glass fills the bar');
    final screen = t.getSize(find.byType(Home));
    near(r(t, 'tabBar').left, 16, 'bar left');
    near(r(t, 'tabBar').bottom, screen.height - 12, 'bar foot');
    await t.drag(k('meScroll'), const Offset(0, -220));
    await step(t, 700);
    expect(r(t, 'tabBar').height, 48, reason: 'it still shrinks');
    expect(t.getRect(glass).width, r(t, 'tabBar').width, reason: 'and the glass shrinks with it');
    await t.tap(k('tab1'));
    await step(t, 700);
    expect(k('meScroll'), findsNothing, reason: 'the tabs on top take the taps');
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('an opened wheel in Me is brought fully into view above the tab bar', (t) async {
    final s = await openMe(t, size: const Size(360, 780));
    s.set(() => s.usualStart = '20:00');
    await t.pump();
    await t.ensureVisible(k('usualV'));
    await step(t, 300);
    await t.tap(k('usualV'));
    await step(t, 1200);
    final wheel = r(t, 'usualWheel');
    expect(wheel.bottom, lessThanOrEqualTo(r(t, 'tabBar').top + .5), reason: 'the whole wheel shows above the tab bar');
    expect(r(t, 'tabBar').height, 64, reason: 'the app’s own scroll leaves the tab bar full');
  });

  testWidgets('setup: Stop eating at opens fully in view, above Continue', (t) async {
    await fresh(t, size: const Size(360, 780));
    await tapCta(t, 'Get started');
    await t.tap(find.byKey(const ValueKey('why-snack')));
    await step(t, 600);
    await tapCta(t, 'Continue');
    await step(t, 3500);
    await tapCta(t, 'Not now');
    expect(setup(t).flow[setup(t).step], 'plan');
    await t.ensureVisible(find.byKey(const ValueKey('obStart')));
    await step(t, 300);
    await t.tap(find.byKey(const ValueKey('obStart')));
    await step(t, 1200);
    final wheel = t.getRect(find.byKey(const ValueKey('timeWheel24')));
    final view = t.getRect(find.byKey(const ValueKey('scroll-plan')));
    expect(wheel.bottom, lessThanOrEqualTo(view.bottom + .5), reason: 'the wheel is not cut off by the bottom of the page');
    expect(wheel.top, greaterThanOrEqualTo(view.top - .5));
    expect(find.byType(SetupScreen), findsOneWidget);
  });

  testWidgets('the date-and-time wheel looks like the web app’s and never stays after now', (t) async {
    final max = DateTime(2026, 11, 27, 14, 20).millisecondsSinceEpoch;
    var v = DateTime(2026, 11, 27, 13, 10).millisecondsSinceEpoch;
    await t.binding.setSurfaceSize(const Size(412, 915));
    await t.pumpWidget(CupertinoApp(
      home: Center(
        child: StatefulBuilder(
          builder: (c, set) => DateTimeWheel(value: v, min: max - 400 * 86400000, max: max, zh: false, now: () => max, onChanged: (x) => set(() => v = x)),
        ),
      ),
    ));
    await t.pump();
    expect(find.byKey(const ValueKey('wheelBand')), findsOneWidget, reason: 'one band behind all three columns');
    expect(find.text('Today'), findsWidgets);
    Color colour(String k) => t.widget<Text>(find.byKey(ValueKey(k)).first).style!.color!;
    expect(colour('h15'), const Palette(false).label3, reason: 'hours after now are greyed on today');
    expect(colour('h13'), const Palette(false).label);
    // spin the hours past now: the wheel glides back to now
    final hours = find.ancestor(of: find.byKey(const ValueKey('h13')).first, matching: find.byType(KeptPicker)).first;
    await t.drag(hours, const Offset(0, -36 * 4.0 - 18));
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(v, lessThanOrEqualTo(max), reason: 'never after now');
    expect(DateTime.fromMillisecondsSinceEpoch(v).hour, 14);
    final c = t.state<KeptPickerState>(hours).controller;
    expect((c.offset / 36 - (c.offset / 36).round()).abs(), lessThan(.01), reason: 'it rests on a row');
  });
}
