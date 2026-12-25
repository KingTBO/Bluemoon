// 轻伴's icons are Phosphor's (0.279.0; Tengbo, 2026-12-21: "现在的icon 还不够严谨和代表性 … 好好audit一下icon", picked
// "甲 Phosphor" from four sets and then "就按这张图换" on the picture of every icon, now and after): one set, one icon for
// one meaning, the regular drawing from 20 points and the bold one below, the filled one for the chosen tab. Bluemoon
// keeps its own drawings.
import 'dart:io';

import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/native/device.dart';
import 'package:fasting_app/screens/home.dart' show Home;
import 'package:fasting_app/screens/me.dart' show MiTile;
import 'package:fasting_app/screens/today.dart' show SkyNow, TodayScreen;
import 'package:fasting_app/ui/body_signs.dart';
import 'package:fasting_app/ui/icons.dart';
import 'package:fasting_app/ui/native_tab_bar.dart';
import 'package:fasting_app/ui/ph.dart';
import 'package:fasting_app/ui/spring_icons.dart';
import 'package:fasting_app/ui/svg_path.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'me_test.dart' show k, step;
import 'season_today_test.dart' show openToday;
import 'support/clock.dart';

/// Every constant of [Ph], read from the file itself, so a new icon is tested the day it is added.
Map<String, String> allPh() {
  final src = File('lib/ui/ph.dart').readAsStringSync();
  return {for (final m in RegExp(r"static const (\w+) = '(@[^']+)';").allMatches(src)) m.group(1)!: m.group(2)!};
}

/// Where a path's outline really runs (getBounds also counts the control points of its curves, which lie outside).
Rect ink(Path p) {
  Rect? box;
  for (final m in p.computeMetrics()) {
    for (var at = 0.0; at <= m.length; at += 2) {
      final o = m.getTangentForOffset(at)!.position, dot = Rect.fromCircle(center: o, radius: .01);
      box = box?.expandToInclude(dot) ?? dot;
    }
  }
  return box!;
}

List<String> icons(WidgetTester t) => [for (final e in find.byType(LineIcon).evaluate()) (e.widget as LineIcon).d];
List<String> tiles(WidgetTester t) => [for (final e in find.byType(MiTile).evaluate()) (e.widget as MiTile).d];

Future<bool> moonNow(WidgetTester t) async {
  final s = t.widget<Home>(find.byType(Home)).store;
  final id = SkyNow.of(s, Now.ms()).sky.id;
  return id == 'night' || id == 'first' || id == 'evening';
}

void main() {
  final clock = TodayScreen.clock;
  tearDown(() {
    editionOverride = null;
    TodayScreen.clock = clock;
    debugDefaultTargetPlatformOverride = null;
    Device.liquidGlass = false;
  });

  test('every drawing reads: a regular and a bold one, inside the 256 box, and a filled one where the app fills', () {
    final all = allPh();
    expect(all.length, 56, reason: '54 from Phosphor and our two');
    for (final e in all.entries) {
      final parts = e.value.substring(1).split(';');
      expect(parts.length, anyOf(2, 3), reason: e.key);
      for (final (size, fill) in [(24.0, false), (18.0, false), (24.0, true)]) {
        final paths = LineIcon.phPaths(e.value, size, fill: fill);
        expect(paths, isNotEmpty, reason: e.key);
        var box = ink(paths.first);
        for (final p in paths.skip(1)) {
          box = box.expandToInclude(ink(p));
        }
        expect(box.left, greaterThanOrEqualTo(-.1), reason: '${e.key} at $size');
        expect(box.top, greaterThanOrEqualTo(-.1), reason: '${e.key} at $size');
        expect(box.right, lessThanOrEqualTo(256.1), reason: '${e.key} at $size');
        expect(box.bottom, lessThanOrEqualTo(256.1), reason: '${e.key} at $size');
        expect(box.width, greaterThan(120), reason: '${e.key} at $size fills its box');
        expect(box.height, greaterThan(e.key == 'dots' || e.key == 'island' ? 20 : 96), reason: '${e.key} at $size fills its box');
      }
      // under 20 points the bold drawing, from 20 the regular one: they are different shapes
      expect(parts[0] == parts[1], isFalse, reason: '${e.key}: the bold drawing is its own');
      if (!e.value.contains('~')) {
        expect(LineIcon.phPaths(e.value, 20).single.getBounds(), svgPath(parts[0]).getBounds(), reason: '${e.key}: regular from 20 points');
        expect(LineIcon.phPaths(e.value, 19.9).single.getBounds(), svgPath(parts[1]).getBounds(), reason: '${e.key}: bold under 20 points');
      }
    }
    // the five tabs, the place arrow, the lock, the plane and the heart are filled somewhere, so they carry that drawing
    for (final d in [...Ph.tabs.values, Ph.navArrow, Ph.lock, Ph.airplane, Ph.heart]) {
      final parts = d.substring(1).split(';');
      expect(parts.length, 3);
      expect(parts[2] == parts[0] || parts[2] == parts[1], isFalse);
      expect(LineIcon.phPaths(d, 24, fill: true).single.getBounds(), svgPath(parts[2]).getBounds());
      expect(LineIcon.phPaths(d, 16, fill: true).single.getBounds(), svgPath(parts[2]).getBounds(), reason: 'filled at any size');
    }
  });

  test('one icon for one meaning: no two names share a drawing', () {
    final all = allPh();
    expect(all.values.toSet().length, all.length);
  });

  test('Apple\'s tab bar has its ten template pictures, by the names the app asks for', () {
    for (final kind in Ph.tabs.keys) {
      for (final on in [false, true]) {
        final name = Ph.tabAsset(kind, on: on), dir = Directory('ios/Runner/Assets.xcassets/$name.imageset');
        expect(dir.existsSync(), isTrue, reason: name);
        expect(File('${dir.path}/$name@2x.png').lengthSync(), greaterThan(200), reason: name);
        expect(File('${dir.path}/$name@3x.png').lengthSync(), greaterThan(200), reason: name);
        expect(File('${dir.path}/Contents.json').readAsStringSync(), contains('"template-rendering-intent": "template"'));
      }
    }
    expect(Ph.tabAsset('moon', on: false), 'PhMoon');
    expect(Ph.tabAsset('friends', on: true), 'PhFriendsOn');
  });

  testWidgets('轻伴, the bar Flutter draws: Phosphor\'s five, the chosen tab filled, 24 points', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    for (final h in [12, 22]) {
      pinNow(DateTime(2027, 3, 20, h), t); // outside the season
      await openToday(t, day: null);
      await step(t, 1400);
      final night = await moonNow(t);
      final bar = [for (final e in find.descendant(of: k('tabBar'), matching: find.byType(LineIcon)).evaluate()) e.widget as LineIcon];
      expect(bar.map((x) => x.d), [night ? Ph.moon : Ph.sun, Ph.calendar, Ph.users, Ph.userCircle], reason: 'hour $h');
      expect(bar.map((x) => x.fill), [true, false, false, false], reason: 'Today is the chosen tab');
      expect(bar.every((x) => x.size == 24), isTrue);
      expect(find.byType(SpringTabIcon), findsNothing);
      await t.tap(k('tab3'));
      await step(t, 900);
      final after = [for (final e in find.descendant(of: k('tabBar'), matching: find.byType(LineIcon)).evaluate()) e.widget as LineIcon];
      expect(after.map((x) => x.fill), [false, false, false, true], reason: 'Me is the chosen tab');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('轻伴, Apple\'s bar on iOS 26: the same five as template pictures, and 吉祥四物 in the season', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    Device.liquidGlass = true;
    pinNow(DateTime(2027, 3, 20, 12), t);
    await openToday(t, day: null);
    await step(t, 1400);
    var bar = t.widget<NativeTabBar>(find.byType(NativeTabBar));
    final night = await moonNow(t);
    expect(bar.tabs.map((x) => x.symbol), ['img:Ph${night ? 'Moon' : 'Sun'}', 'img:PhDays', 'img:PhFriends', 'img:PhMe']);
    expect(bar.tabs.map((x) => x.selectedSymbol), ['img:Ph${night ? 'Moon' : 'Sun'}On', 'img:PhDaysOn', 'img:PhFriendsOn', 'img:PhMeOn']);
    await t.pumpWidget(const SizedBox());
    pinNow(DateTime(2027, 2, 20, 12), t); // in the season the bar wears its own four
    await openToday(t, day: null);
    await step(t, 1400);
    bar = t.widget<NativeTabBar>(find.byType(NativeTabBar));
    expect(bar.tabs.every((x) => x.symbol.startsWith('img:Spring')), isTrue);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('轻伴\'s Me: every row is a Phosphor icon, and no two rows share one', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    pinNow(DateTime(2027, 3, 20, 12), t);
    await openToday(t, day: null);
    await step(t, 1400);
    await t.tap(k('tab3'));
    await step(t, 900);
    final seen = <String>[];
    // Me is a long list: read the rows that are built, scroll, read again
    for (var i = 0; i < 8; i++) {
      seen.addAll(tiles(t));
      await t.drag(find.byType(Scrollable).last, const Offset(0, -500));
      await step(t, 400);
    }
    final set = seen.toSet();
    expect(set.length, greaterThanOrEqualTo(14), reason: 'the rows of Me');
    expect(set.every((d) => d.startsWith('@')), isTrue, reason: 'no row keeps an old drawing');
    // the pairs that shared a picture before: 休息一下 and 健康, 关于你 and 隐私政策, 3D and the moon, 位置 and the sunrise
    final all = allPh(), names = {for (final e in all.entries) e.value: e.key};
    expect(set.map((d) => names[d]), containsAll(['armchair', 'clipboard', 'mapPin', 'person', 'lock', 'sphere', 'calendarStar', 'palette', 'trash', 'fileText']));
    // one row, one icon: the number of different icons is the number of rows with a tile
    final rows = <String, String>{};
    await t.drag(find.byType(Scrollable).last, const Offset(0, 5000));
    await step(t, 600);
    for (var i = 0; i < 8; i++) {
      for (final e in find.byType(MiTile).evaluate()) {
        final key = (e.widget.key as ValueKey?)?.value as String?;
        if (key != null) rows[key] = (e.widget as MiTile).d;
      }
      await t.drag(find.byType(Scrollable).last, const Offset(0, -500));
      await step(t, 400);
    }
    expect(rows.values.toSet().length, rows.length, reason: 'two rows share an icon: $rows'.replaceAll(RegExp(r'@[^,}]+'), '…'));
    expect(t.takeException(), isNull);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('轻伴\'s body signs are Phosphor\'s; the chosen sizes draw', (t) async {
    editionOverride = Edition.china;
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Row(children: [for (final id in stageSigns.keys) RepaintBoundary(child: StageSign(id, size: 22, color: const Color(0xFF000000)))]),
    ));
    expect(find.byType(StageSign), findsNWidgets(stageSigns.length));
    expect(t.takeException(), isNull);
  });

  // 0.310.0; Tengbo, 2026-12-24, with two flames round the moon on his phone: "当身体在用新燃料的时侯 这个图标是一样的 我觉得要换
  // 要和燃脂区分开", picked "甲 闪电" from real pages (the hourglass of 长时间断食 was on them)
  test('轻伴: every stage of the body has its own sign, and the fire is 燃脂\'s alone', () {
    expect(phStageSigns.keys.toSet(), stageSigns.keys.toSet(), reason: 'a sign for every stage, and no other');
    expect(phStageSigns.values.toSet().length, phStageSigns.length, reason: 'two stages share a sign');
    expect(phStageSigns['switch'], Ph.fire);
    expect(phStageSigns['fat'], Ph.lightning, reason: '新燃料');
    expect(phStageSigns['long'], Ph.hourglass, reason: '长时间断食');
    expect([for (final e in phStageSigns.entries) if (e.value == Ph.fire) e.key], ['switch']);
    // they are drawn 12 to 21 points across round the moon and in the sheet: each reads at the bold and the regular weight
    for (final d in [Ph.lightning, Ph.hourglass]) {
      for (final size in [12.0, 14.0, 16.0, 21.0, 27.0]) {
        expect(LineIcon.phPaths(d, size), isNotEmpty);
      }
    }
    // Bluemoon's own drawings are as they were: its three late stages are one flame
    expect(stageSigns['fat']!.d, stageSigns['switch']!.d);
    expect(stageSigns['long']!.d, stageSigns['switch']!.d);
  });

  testWidgets('Bluemoon keeps its own drawings: no Phosphor icon on Today, Days, Friends or Me', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    pinNow(DateTime(2027, 3, 20, 12), t);
    await openToday(t, china: false, day: null);
    await step(t, 1400);
    for (final tab in ['tab0', 'tab1', 'tab2', 'tab3']) {
      if (k(tab).evaluate().isEmpty) continue;
      await t.tap(k(tab));
      await step(t, 900);
      expect(icons(t).where((d) => d.startsWith('@')), isEmpty, reason: tab);
      expect(tiles(t).where((d) => d.startsWith('@')), isEmpty, reason: tab);
    }
    expect(icons(t), contains(LineIcon.me));
    for (var i = 0; i < 8; i++) {
      await t.drag(find.byType(Scrollable).last, const Offset(0, -500));
      await step(t, 400);
      expect(tiles(t).where((d) => d.startsWith('@')), isEmpty);
    }
    expect(t.takeException(), isNull);
    debugDefaultTargetPlatformOverride = null;
  });
}
