// The Moon wallpaper on Android (lib/native/wallpaper.dart, MoonWallpaper.kt; Tengbo picked "C · Android live wallpaper",
// 2026-12-11, then asked for the close-up itself, moving, set from the close-up's top right corner): what the app hands
// it, the button in the close-up and the Me row that open Android's preview. Only the fast's start and goal, how full
// the last fast left the moon and until when, and the sky's turns ever reach it. No words: the wallpaper shows none.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/native/wallpaper.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/moon_closeup.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'me_test.dart' show k, openMe, step;
import 'today_pull_test.dart' show nightPlace;

final now = DateTime.utc(2026, 11, 29, 12).millisecondsSinceEpoch;

Future<Store> store({Map<String, dynamic>? cur, List<Map<String, dynamic>> fasts = const [], String lang = 'en'}) async {
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      'lang': lang,
      'profile': {'fastedBefore': true, 'safety': false},
      'planId': '16',
      'place': {'key': 'here', 'lat': 59.91, 'lon': 10.75, 'zone': 'Europe/Oslo'},
      'cur': cur,
      'fasts': fasts,
      'prefs': <String, dynamic>{},
    }),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a running fast: its start and goal and the sky, nothing else', () async {
    final s = await store(cur: {'start': now - 3 * H, 'goalH': 16, 'planId': '16'}, lang: 'zh');
    final p = Wallpaper.payload(s, now);
    expect(p.keys.toSet(), {'start', 'goal', 'sky'});
    expect(p['start'], now - 3 * H);
    expect(p['goal'], now - 3 * H + 16 * H);
    expect((p['sky'] as List).isNotEmpty, isTrue, reason: 'the sunrises and sunsets pick moon or sun while the app sleeps');
  });

  test('no words on the wallpaper, so neither the language nor Ramadan is handed over', () async {
    final s = await store(cur: {'start': now - 3 * H, 'goalH': 14, 'planId': 'ramadan'}, lang: 'zh');
    final p = Wallpaper.payload(s, now);
    expect(p.containsKey('ram'), isFalse);
    expect(p.containsKey('lang'), isFalse);
  });

  test('the eating window: the moon rests as full as the last fast made it, until the window ends (as on Today)', () async {
    final s = await store(fasts: [
      {'id': 'a', 'start': now - 14 * H, 'end': now - 2 * H, 'goalH': 16},
    ]);
    final p = Wallpaper.payload(s, now);
    expect(p.containsKey('start'), isFalse);
    expect(p['rest'], closeTo(12 / 16, 1e-9));
    expect(p['restUntil'], now - 2 * H + 8 * H, reason: 'a 16 hour plan leaves an 8 hour window');
  });

  test('before a first fast: only the sky (the wallpaper shows the whole Moon)', () async {
    final p = Wallpaper.payload(await store(), now);
    expect(p.keys.toSet(), {'sky'});
  });

  group('the close-up: a button at the top right, beside Close, makes it the wallpaper (Android only)', () {
    final calls = <String>[];
    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('app.fasting/wallpaper'), (c) async {
        calls.add(c.method);
        return c.method == 'active' ? false : null;
      });
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('app.fasting/wallpaper'), null);
      Wallpaper.i.ready = false;
      Wallpaper.i.on = false;
    });

    Future<void> closeUp(WidgetTester t, {Size size = const Size(393, 852), String lang = 'en'}) async {
      MoonCloseUp.reset();
      Orb.flat = false;
      await t.runAsync(OrbAssets.load);
      final at = DateTime.now().millisecondsSinceEpoch;
      await openMe(
        t,
        lang: lang,
        size: size,
        extra: {
          'place': nightPlace(),
          'cur': {'start': at - 5 * 3600000, 'goalH': 16, 'plan': '16'},
        },
      );
      await t.tap(k('tab0'));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await step(t, 1200);
      await t.tap(k('orb'));
      await step(t, 1200);
      expect(k('moonCloseUp'), findsOneWidget);
    }

    Future<void> shut(WidgetTester t) async {
      await t.tap(k('moonClose'));
      await step(t, 1200);
      await t.binding.setSurfaceSize(null);
    }

    testWidgets('not on a phone that cannot have it (iPhone): only Close', (t) async {
      await closeUp(t);
      expect(k('moonWall'), findsNothing);
      expect(t.getRect(k('moonClose')).right, closeTo(393 - 16, .5));
      await shut(t);
    });

    testWidgets('44 pt, 8 pt left of Close, and a tap opens Android\'s preview; filled once the Moon is the wallpaper', (t) async {
      Wallpaper.i.ready = true;
      final h = t.ensureSemantics();
      await closeUp(t);
      final wall = t.getRect(k('moonWall')), close = t.getRect(k('moonClose')), pill = t.getRect(k('moonPill'));
      expect(wall.size, const Size(44, 44));
      expect(close.right, closeTo(393 - 16, .5), reason: 'Close keeps its place at the 16 pt margin');
      expect(close.left - wall.right, closeTo(8, .5));
      expect(wall.center.dy, closeTo(close.center.dy, .5));
      expect(pill.left, closeTo(16, .5), reason: 'the pill keeps its place at the left margin');
      expect(pill.right, lessThanOrEqualTo(wall.left - 12 + .5));
      expect(find.bySemanticsLabel('Set as Moon wallpaper'), findsOneWidget);
      expect(k('moonWallOn'), findsNothing);

      await t.tap(k('moonWall'));
      await step(t, 300);
      expect(calls, contains('open'));
      expect(k('moonCloseUp'), findsOneWidget, reason: 'the close-up stays under Android\'s preview');

      Wallpaper.i.on = true;
      Wallpaper.i.notifyListeners();
      await t.pump();
      expect(k('moonWallOn'), findsOneWidget);
      expect(find.bySemanticsLabel('Moon wallpaper, on'), findsOneWidget);
      h.dispose();
      await shut(t);
    });

    for (final w in [360.0, 412.0, 430.0]) {
      testWidgets('中文, $w pt wide: the pill, the button and Close share the row without touching', (t) async {
        Wallpaper.i.ready = true;
        final h = t.ensureSemantics();
        await closeUp(t, size: Size(w, 800), lang: 'zh');
        final wall = t.getRect(k('moonWall')), close = t.getRect(k('moonClose')), pill = t.getRect(k('moonPill'));
        expect(close.right, closeTo(w - 16, .5));
        expect(close.left - wall.right, closeTo(8, .5));
        expect(pill.left, closeTo(16, .5));
        expect(pill.right, lessThanOrEqualTo(wall.left - 12 + .5));
        expect(find.bySemanticsLabel('设为月亮壁纸'), findsOneWidget);
        expect(t.takeException(), isNull);
        h.dispose();
        await shut(t);
      });
    }
  });

  testWidgets('Me: the row shows only where the phone can have the wallpaper, and says On once it is set', (t) async {
    Future<void> open() async {
      final s = await store();
      await t.binding.setSurfaceSize(const Size(412, 915));
      await t.pumpWidget(App(store: s));
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.tap(find.byKey(const ValueKey('tab3')));
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    // the test runs on a computer, which is not Android: no row
    await open();
    expect(find.byKey(const ValueKey('me-wallpaper')), findsNothing);

    Wallpaper.i.ready = true;
    addTearDown(() {
      Wallpaper.i.ready = false;
      Wallpaper.i.on = false;
    });
    await open();
    await t.ensureVisible(find.byKey(const ValueKey('me-wallpaper')));
    await t.pump();
    expect(find.text('Moon wallpaper'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('me-wallpaper')), matching: find.text('On')), findsNothing);
    final row = t.getRect(find.byKey(const ValueKey('me-wallpaper')));
    expect(row.height, greaterThanOrEqualTo(44), reason: 'a tap target of at least 44 pt');

    Wallpaper.i.on = true;
    Wallpaper.i.notifyListeners();
    await t.pump();
    expect(find.descendant(of: find.byKey(const ValueKey('me-wallpaper')), matching: find.text('On')), findsOneWidget);
    await t.binding.setSurfaceSize(null);
  });
}
