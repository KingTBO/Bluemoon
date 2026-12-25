// The four tabs are there when Today shows through the leaving setup (0.278.0; Tengbo, 2026-12-21: "每次onboarding
// 做完之后 到今天的页面 下面的四个选项 一直会有delay 会晚一点出来"). The bar was put up only once setup was gone, a
// second after Open Bluemoon was tapped, while Today already shows from 0.6 s, and Apple's own bar (iOS 26) is a
// native view that needs a moment more. Now it goes up under the setup layer as soon as the button is tapped.
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/native/device.dart';
import 'package:fasting_app/screens/setup.dart';
import 'package:fasting_app/screens/today.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'qingban_setup_test.dart' show at, health, k, on, toBefore;
import 'season_setup_test.dart' show open;
import 'setup_test.dart' show setup, step;

Future<void> toLast(WidgetTester t) async {
  await open(t, festive: false);
  await toBefore(t);
  await on(t, 'safety');
  await health(t);
  await on(t, 'summary');
  await step(t, 4000);
}

void main() {
  tearDown(() => editionOverride = null);
  void phone(TargetPlatform p, {bool glass = false}) {
    Device.liquidGlass = glass;
    debugDefaultTargetPlatformOverride = p;
    addTearDown(() {
      Device.liquidGlass = false;
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('iOS 26: Apple’s bar is made when 打开轻伴 is tapped, under setup, and kept when setup is gone', (t) async {
    phone(TargetPlatform.iOS, glass: true);
    var made = 0;
    final m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(SystemChannels.platform_views, (c) async {
      if (c.method == 'create' && (c.arguments as Map)['viewType'] == 'lightly/tabbar') made++;
      return c.method == 'create' ? 0 : null;
    });
    addTearDown(() => m.setMockMethodCallHandler(SystemChannels.platform_views, null));
    await toLast(t);
    expect(k('nativeTabBar'), findsNothing, reason: 'no bar under the questions');
    expect(made, 0);
    await t.tap(k('obDone'));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(SetupScreen), findsOneWidget, reason: 'setup is still leaving');
    expect(at(t), 'summary', reason: 'and it is the same setup, not one begun again');
    expect(setup(t).leaving, isTrue);
    expect(k('nativeTabBar'), findsOneWidget, reason: 'the bar is already there, 0.2 s after the tap');
    expect(made, 1);
    expect(t.widget<IgnorePointer>(find.ancestor(of: k('nativeTabBar'), matching: find.byType(IgnorePointer)).first).ignoring, isTrue, reason: 'only looked at until setup is gone');
    await step(t, 4500);
    expect(find.byType(SetupScreen), findsNothing);
    expect(k('nativeTabBar'), findsOneWidget);
    expect(made, 1, reason: 'the same bar, not made a second time');
    expect(t.widget<IgnorePointer>(find.ancestor(of: k('nativeTabBar'), matching: find.byType(IgnorePointer)).first).ignoring, isFalse);
    debugDefaultTargetPlatformOverride = null; // before the test ends, or Flutter's own check fails it
  });

  testWidgets('Android: the bar is under setup from the tap, takes no tap until setup is gone, and stays where it is', (t) async {
    phone(TargetPlatform.android);
    await toLast(t);
    expect(k('tabBar'), findsNothing, reason: 'no bar under the questions');
    await t.tap(k('obDone'));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(at(t), 'summary');
    final bar = t.getRect(k('tabBar'));
    await t.tap(k('tab3'), warnIfMissed: false);
    await step(t, 4500);
    expect(find.byType(SetupScreen), findsNothing);
    expect(t.getRect(k('tabBar')), bar);
    expect(find.byKey(TodayScreen.orbSpot), findsOneWidget);
    expect(k('meScroll'), findsNothing, reason: 'Today is showing: the tap under setup changed nothing');
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Reduce Motion: setup goes at once and the bar is there with Today', (t) async {
    phone(TargetPlatform.android);
    await open(t, festive: false, reduce: true);
    await toBefore(t);
    await on(t, 'safety');
    await health(t);
    await on(t, 'summary');
    await step(t, 1000);
    await t.tap(k('obDone'));
    await step(t, 600);
    expect(find.byType(SetupScreen), findsNothing);
    expect(k('tabBar'), findsOneWidget);
    expect(t.takeException(), isNull);
    await step(t, 4500); // the backup's own timer
    debugDefaultTargetPlatformOverride = null;
  });
}
