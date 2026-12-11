// The Moon wallpaper on Android (lib/native/wallpaper.dart, MoonWallpaper.kt; Tengbo picked "C · Android live wallpaper",
// 2026-12-11): what the app hands it, and the Me row that opens Android's preview. Only the fast's start and goal, how
// full the last fast left the moon and until when, the language and the sky's turns ever reach it.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/native/wallpaper.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  test('a running fast: its start and goal, the language and the sky, nothing else', () async {
    final s = await store(cur: {'start': now - 3 * H, 'goalH': 16, 'planId': '16'}, lang: 'zh');
    final p = Wallpaper.payload(s, now);
    expect(p.keys.toSet(), {'lang', 'start', 'goal', 'sky'});
    expect(p['start'], now - 3 * H);
    expect(p['goal'], now - 3 * H + 16 * H);
    expect(p['lang'], 'zh');
    expect((p['sky'] as List).isNotEmpty, isTrue, reason: 'the sunrises and sunsets pick moon or sun while the app sleeps');
  });

  test('a Ramadan fast says so, for "Iftar in" on the lock screen', () async {
    final s = await store(cur: {'start': now - 3 * H, 'goalH': 14, 'planId': 'ramadan'});
    expect(Wallpaper.payload(s, now)['ram'], isTrue);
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

  test('before a first fast: only the language and the sky (the wallpaper shows the whole Moon)', () async {
    final p = Wallpaper.payload(await store(), now);
    expect(p.keys.toSet(), {'lang', 'sky'});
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
