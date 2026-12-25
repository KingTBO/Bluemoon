// 轻伴's 「节后轻断季」 tab bar icons (0.213.0, Tengbo picked "甲 吉祥四物", 2026-12-11): in the season the four tabs are the
// sun 日 by day and the moon 月 by night ("今天 我觉得还是要以日月区分开来"), a 黄历 page, a 灯笼 and a 中国结, on Android's bar,
// the older iPhones' glass bar and, as template pictures, Apple's own bar. Everyday icons with 节日外观 off, outside the season
// and in Bluemoon (轻伴's everyday icons are Phosphor's since 0.279.0, Bluemoon's its own).
import 'dart:ui' as ui;

import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/native/device.dart';
import 'package:fasting_app/screens/home.dart' show Home;
import 'package:fasting_app/screens/today.dart' show SkyNow, TodayScreen;
import 'package:fasting_app/ui/icons.dart';
import 'package:fasting_app/ui/native_tab_bar.dart';
import 'package:fasting_app/ui/ph.dart';
import 'package:fasting_app/ui/spring_icons.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'me_test.dart' show k, r, step;
import 'season_today_test.dart' show openToday;
import 'support/clock.dart';

void main() {
  final clock = TodayScreen.clock;
  tearDown(() {
    editionOverride = null;
    TodayScreen.clock = clock;
    debugDefaultTargetPlatformOverride = null;
    Device.liquidGlass = false;
  });

  Future<int> inkOf(String steps, Color color) async {
    final img = await SpringIconPainter.picture(steps, color, 48).toImage(48, 48);
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    var n = 0;
    for (var i = 3; i < bytes.lengthInBytes; i += 4) {
      if (bytes.getUint8(i) > 40) n++;
    }
    return n;
  }

  test('five icons, each with a line form and a filled form with cut-outs that show through', () async {
    expect(SpringTabIcon.art.keys, ['sun', 'moon', 'days', 'friends', 'me']);
    for (final e in SpringTabIcon.art.entries) {
      final off = await inkOf(e.value.$1, const Color(0xFF000000)), on = await inkOf(e.value.$2, const Color(0xFF000000));
      expect(off, greaterThan(60), reason: '${e.key} off draws something');
      expect(on, greaterThan(60), reason: '${e.key} on draws something');
      expect(SpringIconPainter.parse(e.value.$2).any((s) => 'kKx'.contains(s.kind)), isTrue, reason: '${e.key} on has a cut-out');
    }
    // the cut-out is a hole: the filled sun with its dot cut out has less ink than a plain disc
    expect(await inkOf('o:0 0 9.6|x:0 0 2.1', const Color(0xFF000000)), lessThan(await inkOf('o:0 0 9.6', const Color(0xFF000000))));
    expect(SpringTabIcon.asset('sun', on: false), 'SpringSun');
    expect(SpringTabIcon.asset('friends', on: true), 'SpringFriendsOn');
  });

  testWidgets('Android: the season\'s icons on the bar, the sun by day and the moon by night, the chosen one filled', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    for (final h in [12, 22]) {
      pinNow(DateTime(2027, 2, 20, h), t); // the whole app, the bar included, sees this day
      await openToday(t, day: null);
      await step(t, 1400);
      final today = t.widget<SpringTabIcon>(k('springIcon0'));
      // the bar's sun and moon follow the phone's clock, as the everyday icons do
      final night = (await _everydayMoon(t));
      expect(today.kind, night ? 'moon' : 'sun', reason: 'hour $h');
      expect(today.on, isTrue, reason: 'Today is the chosen tab');
      expect(t.widget<SpringTabIcon>(k('springIcon1')).kind, 'days');
      expect(t.widget<SpringTabIcon>(k('springIcon1')).on, isFalse);
      expect(t.widget<SpringTabIcon>(k('springIcon2')).kind, 'friends');
      expect(t.widget<SpringTabIcon>(k('springIcon3')).kind, 'me');
      expect(find.byType(LineIcon).evaluate().where((e) => (e.widget as LineIcon).d == LineIcon.days), isEmpty, reason: 'no everyday Days icon');
      for (var i = 0; i < 4; i++) {
        final b = r(t, 'springIcon$i');
        expect(b.width, 24);
        expect(b.height, 24);
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Apple\'s bar gets template pictures by name', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    Device.liquidGlass = true;
    pinNow(DateTime(2027, 2, 20, 12), t); // the whole app, the bar included, sees this day
    await openToday(t, day: null);
    await step(t, 1400);
    final bar = t.widget<NativeTabBar>(find.byType(NativeTabBar));
    final night = await _everydayMoon(t);
    expect(bar.tabs.map((x) => x.symbol), ['img:Spring${night ? 'Moon' : 'Sun'}', 'img:SpringDays', 'img:SpringFriends', 'img:SpringMe']);
    expect(bar.tabs.map((x) => x.selectedSymbol), ['img:Spring${night ? 'Moon' : 'Sun'}On', 'img:SpringDaysOn', 'img:SpringFriendsOn', 'img:SpringMeOn']);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('everyday icons with 节日外观 off, outside the season and in Bluemoon', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    pinNow(DateTime(2027, 2, 20, 12), t); // the whole app, the bar included, sees this day
    await openToday(t, day: null, festive: false);
    await step(t, 1400);
    expect(find.byType(SpringTabIcon), findsNothing);
    // 轻伴's everyday icons are Phosphor's since 0.279.0 (test/ph_icons_test.dart); Bluemoon keeps its own
    expect(find.byType(LineIcon).evaluate().where((e) => (e.widget as LineIcon).d == Ph.calendar), isNotEmpty);
    expect(find.byType(LineIcon).evaluate().where((e) => (e.widget as LineIcon).d == LineIcon.days), isEmpty);
    await t.pumpWidget(const SizedBox());
    pinNow(DateTime(2027, 3, 8, 12), t); // the whole app, the bar included, sees this day
    await openToday(t, day: null);
    await step(t, 1400);
    expect(find.byType(SpringTabIcon), findsNothing, reason: 'after 惊蛰');
    await t.pumpWidget(const SizedBox());
    editionOverride = null;
    pinNow(DateTime(2027, 2, 20, 12), t); // the whole app, the bar included, sees this day
    await openToday(t, china: false, day: 7);
    await step(t, 1400);
    expect(find.byType(SpringTabIcon), findsNothing, reason: 'never in Bluemoon');
    expect(find.byType(LineIcon).evaluate().where((e) => (e.widget as LineIcon).d == LineIcon.days), isNotEmpty, reason: 'Bluemoon\'s own Days icon');
    debugDefaultTargetPlatformOverride = null;
  });
}

/// Whether the everyday bar would show the moon now: the bar's sun and moon follow the app's clock and place
/// (home.dart reads `SkyNow` at `Now`), so ask the same thing rather than guess the sunrise.
Future<bool> _everydayMoon(WidgetTester t) async {
  final s = t.widget<Home>(find.byType(Home)).store;
  final id = SkyNow.of(s, Now.ms()).sky.id;
  return id == 'night' || id == 'first' || id == 'evening';
}
