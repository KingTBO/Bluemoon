// Tengbo's second screen recording (27 Nov 2026): Appearance switching showed a blurry screen first, the tab bar stayed
// up while scrolling, and an opened wheel in setup sat half below the fold until he scrolled. Each checked here.
import 'package:fasting_app/main.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/sun.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fasting_app/screens/home.dart';
import 'package:fasting_app/screens/setup.dart';
import 'package:fasting_app/screens/today.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:fasting_app/ui/wheel.dart';
import 'package:fasting_app/ui/icons.dart';
import 'package:fasting_app/native/device.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'me_test.dart' show openMe, k, near, r, seeded;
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

  testWidgets('iPhone, dark mode: coming back to the app sends the status bar style again, on Days and Me too', (t) async {
    // Tengbo (2026-11-29): leaving the app in dark mode and coming back turned the status bar black until another tab
    // was opened. Now coming back always re-sends the screen's style, and Days and Me have one of their own.
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final sent = <Map>[];
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'SystemChrome.setSystemUIOverlayStyle') sent.add(c.arguments as Map);
      return null;
    });
    addTearDown(() => m.setMockMethodCallHandler(SystemChannels.platform, null));
    final s = await openMe(t);
    s.set(() => s.theme = 'dark');
    await step(t, 700);
    for (final tab in ['tab3', 'tab1']) {
      if (tab == 'tab1') {
        await t.tap(k('tab1'));
        await step(t, 700);
      }
      expect(sent.last['statusBarBrightness'], 'Brightness.dark', reason: '$tab: white time and battery in dark mode');
      sent.clear();
      for (final st in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        t.binding.handleAppLifecycleStateChanged(st);
      }
      await step(t, 500);
      expect(sent.where((x) => x['statusBarBrightness'] == 'Brightness.dark'), isNotEmpty, reason: '$tab: sent again on coming back');
      expect(sent.last['statusBarBrightness'], 'Brightness.dark', reason: '$tab: and the last one sent is the dark style');
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('iPhone: the floating tab bar keeps its full size while Me scrolls, both ways', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await openMe(t);
    final bar = r(t, 'tabBar');
    expect(bar.height, 64);
    await t.drag(k('meScroll'), const Offset(0, -260));
    await step(t, 700);
    expect(r(t, 'tabBar'), bar, reason: 'scrolling down no longer shrinks it');
    await t.drag(k('meScroll'), const Offset(0, 60));
    await step(t, 700);
    expect(r(t, 'tabBar'), bar);
    await t.tap(k('tab1'));
    await step(t, 700);
    expect(k('meScroll'), findsNothing, reason: 'Days is showing');
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Android: the tab bar is fixed to the foot, full width and solid, and scrolling leaves it as it is', (t) async {
    await openMe(t);
    final screen = t.getSize(find.byType(Home));
    final bar = r(t, 'tabBar');
    expect(bar.left, 0);
    expect(bar.right, screen.width, reason: 'edge to edge');
    expect(bar.bottom, screen.height, reason: 'fixed to the very foot of the screen, not floating');
    expect(find.descendant(of: k('tabBar'), matching: find.byType(BackdropFilter)), findsNothing, reason: 'no glass on Android');
    final fill = (t.widget<Container>(k('tabBar')).decoration as BoxDecoration).color!;
    expect(fill.a, 1, reason: 'a solid bar, nothing shows through it');
    await t.drag(k('meScroll'), const Offset(0, -260));
    await step(t, 700);
    expect(r(t, 'tabBar'), bar, reason: 'scrolling down does not shrink or move it');
    expect(find.descendant(of: k('tabBar'), matching: find.byType(Text)), findsNWidgets(4), reason: 'every tab has its name under the icon (Tengbo, 2 Dec 2026)');
    for (final w in ['Today', 'Days', 'Friends', 'Me']) {
      expect(find.descendant(of: k('tabBar'), matching: find.text(w)), findsOneWidget, reason: w);
    }
    expect(t.getSemantics(k('tab0')).label, isNotEmpty, reason: 'screen readers still hear every name');
    // the chosen tab's icon sits in its pill, and a tap opens another tab
    near(r(t, 'tabPill').center.dx, t.getRect(find.descendant(of: k('tab3'), matching: find.byType(LineIcon))).center.dx, 'pill under Me');
    await t.tap(k('tab1'));
    await step(t, 700);
    expect(k('meScroll'), findsNothing, reason: 'Days is showing');
    near(r(t, 'tabPill').center.dx, t.getRect(find.descendant(of: k('tab1'), matching: find.byType(LineIcon))).center.dx, 'pill under Days');
    // Today's cards are plain tinted surfaces on Android: no frosted blur anywhere
    await t.tap(k('tab0'));
    await step(t, 900);
    expect(find.byType(BackdropFilter), findsNothing, reason: 'no glass on Today');
  });

  testWidgets('on iOS 26 the tab bar is Apple’s own: our four tabs go in, its taps and height come back', (t) async {
    Device.liquidGlass = true;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final made = <Map<Object?, Object?>>[], updates = <Map<Object?, Object?>>[];
    final m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(SystemChannels.platform_views, (c) async {
      if (c.method == 'create') {
        final a = c.arguments as Map;
        if (a['viewType'] == 'lightly/tabbar') {
          made.add(const StandardMessageCodec().decodeMessage(ByteData.sublistView(a['params'] as Uint8List)) as Map<Object?, Object?>);
        }
        return 0;
      }
      return null;
    });
    const ch = MethodChannel('lightly/tabbar_0');
    m.setMockMethodCallHandler(ch, (c) async {
      if (c.method == 'update') updates.add(c.arguments as Map<Object?, Object?>);
      return null;
    });
    Future<void> fromBar(String method, Object args) async {
      await m.handlePlatformMessage(ch.name, const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)), (_) {});
      await step(t, 500);
    }
    addTearDown(() {
      Device.liquidGlass = false;
      debugDefaultTargetPlatformOverride = null;
      m.setMockMethodCallHandler(SystemChannels.platform_views, null);
      m.setMockMethodCallHandler(ch, null);
    });
    // opened like openMe, but Me is chosen on Apple's bar
    SharedPreferences.setMockInitialValues({'lightly:v1': seeded()});
    deviceZoneName = 'Europe/Oslo';
    final s = Store();
    await s.load();
    await t.binding.setSurfaceSize(const Size(412, 915));
    await t.pumpWidget(App(store: s));
    await step(t, 600);
    expect(made.single['selected'], 0, reason: 'Today is chosen at start');
    await fromBar('select', 3);
    expect(k('tabBar'), findsNothing, reason: 'not the app’s own bar');
    expect(find.descendant(of: k('nativeTabBar'), matching: find.byType(UiKitView)), findsOneWidget);
    expect(made, hasLength(1), reason: 'one bar, kept while switching tabs');
    expect(updates.last['selected'], 3, reason: 'Me is chosen now');
    final tabs = (made.single['tabs'] as List).cast<Map>();
    expect(tabs.map((x) => x['title']), ['Today', 'Days', 'Friends', 'Me']);
    expect(tabs.map((x) => x['symbol']).skip(1), ['calendar', 'person.2', 'person.crop.circle']);
    expect(['sun.max', 'moon'], contains(tabs.first['symbol']), reason: 'Today’s icon follows the sky, like ours');
    expect(tabs.map((x) => x['selectedSymbol']).skip(1), ['calendar', 'person.2.fill', 'person.crop.circle.fill']);
    expect(tabs.map((x) => x['id']), [0, 1, 2, 3]);
    final screen = t.getSize(find.byType(Home));
    near(r(t, 'nativeTabBar').bottom, screen.height, 'Apple’s bar sits at the very foot and draws its own capsule');
    // the bar says how tall it is (with the home indicator's strip); the view takes exactly that, so no strip above it catches touches
    await fromBar('height', 92.0);
    expect(r(t, 'nativeTabBar').height, 92);
    // a tab chosen on Apple's bar opens that tab, and the bar is told what is chosen now
    await fromBar('select', 1);
    expect(k('meScroll'), findsNothing, reason: 'Days is showing');
    expect(updates.last['selected'], 1);
    // scrolling leaves Apple's bar as it is: full size, same place, nothing asked of it
    await fromBar('select', 3);
    final before = updates.length;
    await t.drag(k('meScroll'), const Offset(0, -220));
    await step(t, 700);
    expect(r(t, 'nativeTabBar').height, 92);
    expect(updates.length, before, reason: 'no message to the bar while scrolling');
    expect(updates.every((u) => !u.containsKey('mini')), isTrue);
    expect(k('meScroll'), findsOneWidget, reason: 'still on Me');
    // the bar follows the language
    s.set(() => s.setLang('zh'));
    await step(t, 600);
    expect(((updates.last['tabs'] as List).cast<Map>()).map((x) => x['title']), ['今天', '日子', '朋友', '我的']);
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

  // The plan page of the setup before 0.312.0, which is still there behind newSetupAll (core/edition.dart): the new
  // pages ask the time on a ruler, with nothing to open.
  testWidgets('setup before 0.312.0: Stop eating at opens fully in view, above Continue', (t) async {
    newSetupAll = false;
    addTearDown(() => newSetupAll = true);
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
