// The Moon wallpaper on Android (lib/native/wallpaper.dart, MoonWallpaper.kt; Tengbo picked "C · Android live wallpaper",
// 2026-12-11, then asked for the close-up itself, moving, set from the close-up's top right corner): what the app hands
// it, the button in the close-up and the Me row that open Android's preview. Only the fast's start and goal, how full
// the last fast left the moon and until when, the sky's turns, and the few words the waiting Moon says before a fast
// starts ever reach it (Tengbo picked "B · The words come and go", 2026-12-11).
import 'dart:convert';

import 'package:fasting_app/core/ramadan.dart' show ramadanOn;
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/native/wallpaper.dart';
import 'package:fasting_app/state/ram.dart';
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

Future<Store> store({Map<String, dynamic>? cur, List<Map<String, dynamic>> fasts = const [], String lang = 'en', Map<String, dynamic> more = const {}}) async {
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
      ...more,
    }),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  return s;
}

void main() {
  // Ramadan mode is switched off for the launch (0.269.0); these tests keep it working for when it comes back
  setUpAll(() => ramadanOn = true);
  tearDownAll(() => ramadanOn = false);
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a running fast: its start and goal and the sky, and the words for when the Moon waits again', () async {
    final s = await store(cur: {'start': now - 3 * H, 'goalH': 16, 'planId': '16'}, lang: 'zh');
    final p = Wallpaper.payload(s, now);
    expect(p.keys.toSet(), {'start', 'goal', 'lang', 'sky', 'wait', 'say', 'tap'});
    expect(p['lang'], 'zh', reason: 'the lock screen words the time left in the app\'s language');
    expect(p['start'], now - 3 * H);
    expect(p['goal'], now - 3 * H + 16 * H);
    expect((p['sky'] as List).isNotEmpty, isTrue, reason: 'the sunrises and sunsets pick moon or sun while the app sleeps');
  });

  test('nothing about the person goes with the words: no plan, no streak, no place, no Ramadan', () async {
    final s = await store(cur: {'start': now - 3 * H, 'goalH': 14, 'planId': '16'}, lang: 'zh');
    final p = Wallpaper.payload(s, now);
    expect(p.containsKey('ram'), isFalse, reason: 'an everyday fast says Goal, not Iftar');
    expect(p.containsKey('plan'), isFalse);
    expect(p.containsKey('goalH'), isFalse);
    expect(jsonEncode(p).contains('Oslo'), isFalse);
  });

  test('a Ramadan fast: the lock screen says Iftar instead of Goal, nothing more (0.217.0)', () async {
    final s = await store(cur: {'start': now - 3 * H, 'goalH': 12, 'planId': 'ramadan'});
    final p = Wallpaper.payload(s, now);
    expect(p['ram'], 1);
    expect(p['lang'], 'en');
    expect(p.containsKey('wait'), isTrue, reason: 'a Ramadan fast outside Ramadan mode is just a fast');
  });

  test('the eating window: the moon rests as full as the last fast made it, until the window ends (as on Today)', () async {
    final s = await store(fasts: [
      {'id': 'a', 'start': now - 14 * H, 'end': now - 2 * H, 'goalH': 16},
    ]);
    final p = Wallpaper.payload(s, now);
    expect(p.containsKey('start'), isFalse);
    expect(p['rest'], closeTo(12 / 16, 1e-9));
    expect(p['restUntil'], now - 2 * H + 8 * H, reason: 'a 16 hour plan leaves an 8 hour window');
    expect(p['wait'], 1, reason: 'once the window is over the Moon waits dark, without the app being opened');
    expect(p['say'], ['Bluemoon', 'Ready for your next fast', 'Ready']);
  });

  test('the double tap is told on the Moon, in the app\'s language, in every state (Tengbo picked "B · The Moon tells you")', () async {
    expect(Wallpaper.payload(await store(), now)['tap'], 'Double-tap the Moon to open');
    expect(Wallpaper.payload(await store(lang: 'zh'), now)['tap'], '双击月亮，打开轻伴');
    final s = await store(cur: {'start': now - 3 * H, 'goalH': 16, 'planId': '16'});
    expect(Wallpaper.payload(s, now)['tap'], 'Double-tap the Moon to open', reason: 'during a fast too: the line sits under the time left');
    // only the words: how often it shows is the wallpaper's own count, kept on the phone
    expect(Wallpaper.tapWords(zh: false).contains(RegExp(r'\d')), isFalse);
  });

  group('before a fast starts the Moon waits dark and has a few words (Tengbo picked "B · The words come and go")', () {
    test('before a first fast: the sky, the waiting Moon and "Ready for your first fast"', () async {
      final p = Wallpaper.payload(await store(), now);
      expect(p.keys.toSet(), {'sky', 'wait', 'say', 'tap'});
      expect(p['wait'], 1);
      expect(p['say'], ['Bluemoon', 'Ready for your first fast', 'First fast'], reason: "Today's own words at rest: a state, never a call to start");
    });

    test('after a fast: "Ready for your next fast", and "Ready" inside the small Moon at home', () async {
      final s = await store(fasts: [
        {'id': 'a', 'start': now - 40 * H, 'end': now - 24 * H, 'goalH': 16},
      ]);
      final p = Wallpaper.payload(s, now);
      expect(p['restUntil'] as int, lessThan(now), reason: 'the eating window is long over: the wallpaper reads that from the clock and lets the Moon wait');
      expect(p['say'], ['Bluemoon', 'Ready for your next fast', 'Ready']);
    });

    test('中文: 轻伴 and Today\'s own words', () async {
      expect(Wallpaper.payload(await store(lang: 'zh'), now)['say'], ['轻伴', '准备开始首次断食', '首次断食']);
      final s = await store(lang: 'zh', fasts: [
        {'id': 'a', 'start': now - 40 * H, 'end': now - 24 * H, 'goalH': 16},
      ]);
      expect(Wallpaper.payload(s, now)['say'], ['轻伴', '准备开始下一次断食', '准备好了']);
    });

    test('the words never tell anyone to start', () {
      for (final zh in [false, true]) {
        for (final first in [false, true]) {
          final w = Wallpaper.words(zh: zh, first: first);
          expect(w.length, 3);
          for (final line in w) {
            expect(line.toLowerCase().contains('start'), isFalse, reason: line);
            expect(line.contains('现在') || line.contains('马上') || line.contains('!') || line.contains('！'), isFalse, reason: line);
          }
        }
      }
    });

    test('on time off the Moon waits but says nothing', () async {
      final s = await store(more: {
        'off': [
          {'id': 'o1', 'kind': 'travel', 'start': now - D, 'days': 4},
        ],
      });
      expect(s.offNow(now), isNotNull, reason: 'the test wrote time off the way the app keeps it');
      final p = Wallpaper.payload(s, now);
      expect(p['wait'], 1);
      expect(p.containsKey('say'), isFalse);
    });

    test('in Ramadan mode the wallpaper stays as it was: no waiting Moon, no words', () async {
      final s = await store();
      s.ramOn = true;
      s.setRamPreview(5, now, quiet: true);
      expect(s.ramMode(now), isTrue);
      final p = Wallpaper.payload(s, now);
      expect(p.containsKey('wait'), isFalse);
      expect(p.containsKey('say'), isFalse);
    });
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
      Wallpaper.i.hintFrom(null);
      Wallpaper.i.hint = false;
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

    // The hint (Tengbo, 2026-12-11: "when user pull down the moon, we should give like a small like the hint ... here you
    // can set your progress with a fasting moon as wallpaper"; picked A's tip under the button with C's ring, no word)
    Future<SharedPreferences> hinted(WidgetTester t) async {
      final p = await SharedPreferences.getInstance();
      Wallpaper.i.hintFrom(p);
      await t.pump();
      return p;
    }

    testWidgets('the hint: a tip under the button and a ring round it that flashes twice; the cross ends it for good on this phone', (t) async {
      Wallpaper.i.ready = true;
      final h = t.ensureSemantics();
      await closeUp(t);
      expect(k('hintWall'), findsNothing, reason: 'nothing until this phone is known not to have had it');
      final p = await hinted(t);
      await step(t, 400);
      final tip = t.getRect(k('hintWall')), wall = t.getRect(k('moonWall')), close = t.getRect(k('moonClose'));
      expect(tip.right, closeTo(393 - 16, .5), reason: 'the tip keeps the 16 pt margin');
      expect(tip.left, greaterThanOrEqualTo(16 - .5));
      expect(tip.top, closeTo(wall.bottom + 8, .5), reason: 'under the row of buttons, its arrow clear of the ring');
      expect(tip.width, 264);
      // its arrow is drawn 74 pt in from the tip's right edge: the middle of the wallpaper button
      expect(tip.right - 74, closeTo(wall.center.dx, .5));
      expect(find.text('Live Moon wallpaper'), findsOneWidget);
      expect(find.text('Your fast, live on your lock and home screen.'), findsOneWidget);
      expect(find.bySemanticsLabel('Live Moon wallpaper. Your fast, live on your lock and home screen.'), findsOneWidget);
      expect(t.getSize(k('hintClose')), const Size(44, 44));
      // nothing of the close-up's own is under it
      expect(tip.bottom, lessThan(t.getRect(k('moonCap')).top));

      // the ring: 5 pt outside the button, clear of Close
      final ring = t.getRect(k('hintGlow'));
      expect(ring, wall.inflate(5));
      expect(close.left - ring.right, closeTo(3, .5));
      await step(t, 3200);
      expect(k('hintGlow'), findsNothing, reason: 'two flashes, then the ring is gone');
      expect(k('hintWall'), findsOneWidget, reason: 'the tip stays until it is closed or used');

      await t.tap(k('hintClose'));
      await step(t, 300);
      expect(k('hintWall'), findsNothing);
      expect(calls, isNot(contains('open')), reason: 'the cross only closes the tip');
      expect(p.getBool(Store.wallHintKey), isTrue);
      expect(k('moonWall'), findsOneWidget, reason: 'the button stays');
      h.dispose();
      await shut(t);

      // the close-up again, and the app again: never twice
      await closeUp(t);
      Wallpaper.i.hintFrom(p);
      await step(t, 400);
      expect(k('hintWall'), findsNothing);
      expect(k('hintGlow'), findsNothing);
      await shut(t);
    });

    testWidgets('the hint: a tap on the tip opens Android\'s preview like the button, and that ends it', (t) async {
      Wallpaper.i.ready = true;
      await closeUp(t);
      final p = await hinted(t);
      await step(t, 400);
      await t.tap(find.text('Live Moon wallpaper'));
      await step(t, 300);
      expect(calls, contains('open'));
      expect(k('hintWall'), findsNothing);
      expect(k('hintGlow'), findsNothing);
      expect(p.getBool(Store.wallHintKey), isTrue);
      await shut(t);
    });

    testWidgets('the hint: the button itself ends it too', (t) async {
      Wallpaper.i.ready = true;
      await closeUp(t);
      final p = await hinted(t);
      await step(t, 400);
      expect(k('hintWall'), findsOneWidget);
      await t.tap(k('moonWall'));
      await step(t, 300);
      expect(calls, contains('open'));
      expect(k('hintWall'), findsNothing);
      expect(p.getBool(Store.wallHintKey), isTrue);
      await shut(t);
    });

    testWidgets('the hint: none once the Moon is the wallpaper, also after it is taken off again; none on iPhone', (t) async {
      // iPhone: no button, so no tip
      await closeUp(t);
      var p = await hinted(t);
      await step(t, 400);
      expect(k('hintWall'), findsNothing);
      await shut(t);

      Wallpaper.i.ready = true;
      await closeUp(t);
      p = await hinted(t);
      await step(t, 400);
      expect(k('hintWall'), findsOneWidget);
      // Android says the Moon is the wallpaper now
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('app.fasting/wallpaper'), (c) async => c.method == 'active' ? true : null);
      await Wallpaper.i.check();
      await step(t, 300);
      expect(k('hintWall'), findsNothing);
      expect(k('hintGlow'), findsNothing);
      expect(k('moonWallOn'), findsOneWidget);
      expect(p.getBool(Store.wallHintKey), isTrue);
      Wallpaper.i.on = false;
      Wallpaper.i.notifyListeners();
      await step(t, 300);
      expect(k('hintWall'), findsNothing, reason: 'they know where it is');
      await shut(t);
    });

    testWidgets('the hint, Reduce Motion: the ring is a still line that fades, the tip comes without growing', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      Wallpaper.i.ready = true;
      await closeUp(t);
      await hinted(t);
      await step(t, 1000);
      expect(k('hintWall'), findsOneWidget);
      expect(k('hintGlow'), findsOneWidget);
      expect(find.descendant(of: k('hintWall'), matching: find.byType(Transform)), findsNothing);
      await step(t, 4000);
      expect(k('hintGlow'), findsNothing);
      expect(k('hintWall'), findsOneWidget);
      expect(t.takeException(), isNull);
      await shut(t);
    });

    for (final w in [360.0, 412.0, 430.0]) {
      testWidgets('the hint, 中文, $w pt wide: inside the margins, its words whole', (t) async {
        Wallpaper.i.ready = true;
        await closeUp(t, size: Size(w, 800), lang: 'zh');
        await hinted(t);
        await step(t, 400);
        final tip = t.getRect(k('hintWall')), wall = t.getRect(k('moonWall'));
        expect(tip.right, closeTo(w - 16, .5));
        expect(tip.left, greaterThanOrEqualTo(16 - .5));
        expect(tip.right - 74, closeTo(wall.center.dx, .5));
        expect(find.text('动态月亮壁纸'), findsOneWidget);
        final msg = t.getRect(find.text('把断食进度放上锁屏和桌面。'));
        expect(msg.left, greaterThanOrEqualTo(tip.left + 14 - .5));
        expect(msg.right, lessThanOrEqualTo(tip.right - 40 + .5), reason: 'clear of the cross');
        expect(t.takeException(), isNull);
        await shut(t);
      });
    }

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
    expect(find.byKey(const ValueKey('sub-wallpaper')), findsNothing, reason: 'no Samsung tip on other phones');

    // a Samsung phone with the Moon set: one quiet line under the row (Tengbo picked "1 + 3", 2026-12-14)
    Wallpaper.i.samsung = true;
    addTearDown(() => Wallpaper.i.samsung = false);
    Wallpaper.i.notifyListeners();
    await t.pump();
    expect(find.byKey(const ValueKey('sub-wallpaper')), findsOneWidget);
    expect(find.text('Tip: Lock screen › Notifications › Icons only keeps notifications off the Moon.'), findsOneWidget);
    final sub = t.getRect(find.byKey(const ValueKey('sub-wallpaper')));
    expect(sub.left, greaterThanOrEqualTo(16));
    expect(sub.right, lessThanOrEqualTo(412 - 16));
    await t.binding.setSurfaceSize(null);
  });

  test('the Samsung tip: only on a Samsung phone with the Moon set, in both languages', () {
    expect(Wallpaper.samsungTip(zh: false, samsung: true, on: true), 'Tip: Lock screen › Notifications › Icons only keeps notifications off the Moon.');
    expect(Wallpaper.samsungTip(zh: true, samsung: true, on: true), '提示：锁定屏幕 › 通知 › 仅图标，月亮就不会被通知挡住。');
    expect(Wallpaper.samsungTip(zh: false, samsung: false, on: true), isNull);
    expect(Wallpaper.samsungTip(zh: false, samsung: true, on: false), isNull);
  });
}
