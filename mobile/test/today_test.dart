// Today, built like the web app: start a fast, the timer counts, the plan sheet follows the unlock rules, the end is a hold,
// and the end summary asks how it felt.
import 'dart:convert';
import 'dart:io';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The moon keeps a gentle animation running, so tests step time on instead of waiting for everything to settle.
Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<Store> open(WidgetTester t, [String? saved]) async {
  // these tests start after setup (test/setup_test.dart covers setup itself)
  final j = saved == null ? <String, dynamic>{'v': 1} : jsonDecode(saved) as Map<String, dynamic>;
  j.putIfAbsent('onboarded', () => true);
  SharedPreferences.setMockInitialValues({'lightly:v1': jsonEncode(j)});
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(const Size(412, 915));
  await t.pumpWidget(App(store: s));
  await settle(t, 300);
  return s;
}

void main() {
  testWidgets('start, then hold to end, then the summary', (t) async {
    final s = await open(t);
    expect(find.text('First fast'), findsOneWidget);
    expect(find.text('16-hour plan', findRichText: true), findsNothing); // shown with its dot: "·  16-hour plan"
    expect(find.text('·  16-hour plan'), findsOneWidget);
    await t.tap(find.text('Start fast'));
    await settle(t, 300);
    expect(s.cur, isNotNull);
    expect(find.text('Time left'), findsOneWidget);
    expect(find.text('Hold to end fast'), findsOneWidget);
    // pretend it started 17 hours ago, so the end is a finished fast
    s.cur!.start -= 17 * H;
    s.save();
    await settle(t, 1100);
    final g = await t.startGesture(t.getCenter(find.text('Hold to end fast')));
    await settle(t, 600);
    expect(find.text('Keep holding…'), findsOneWidget);
    await settle(t, 1000);
    await g.up();
    await settle(t, 1500);
    expect(s.cur, isNull);
    expect(s.fasts.length, 1);
    expect(find.text('Fast saved'), findsOneWidget);
    expect(find.text('How did it feel?'), findsOneWidget);
    await t.tap(find.text('Easy'));
    await settle(t, 300);
    expect(s.fasts.single.feel, 'easy');
    await settle(t, 4000); // the toast leaves
  });

  testWidgets('a first-timer sees the ladder in the plan sheet', (t) async {
    await open(t);
    await t.tap(find.text('16h'));
    await settle(t);
    expect(find.text('Your plan'), findsOneWidget);
    expect(find.text('Advanced'), findsNWidgets(2)); // 18:6 and 20:4 carry a warning for first-timers
    await t.ensureVisible(find.text('More plans'));
    await settle(t, 300);
    await t.tap(find.text('More plans'));
    await settle(t);
    expect(find.text('0 of 3 fasts of 20 h or more'), findsOneWidget); // 23:1
  });

  testWidgets('during a fast, "Your body now" opens the stages', (t) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await open(t, '{"cur":{"start":${now - 6 * H},"goalH":16,"planId":"16"},"fasts":[]}');
    await settle(t, 1000);
    expect(find.text('settling'), findsOneWidget);
    await t.tap(find.text('settling'));
    await settle(t);
    expect(find.text('What is happening now'), findsOneWidget);
  });

  testWidgets('中文', (t) async {
    await open(t, '{"lang":"zh"}');
    expect(find.text('开始断食'), findsOneWidget);
    expect(find.text('首次断食'), findsOneWidget);
    expect(find.byType(CupertinoApp), findsOneWidget);
  });

  test('the icon font ships with the app (a missing font shows every icon as a box)', () {
    final lock = File('pubspec.lock').readAsStringSync();
    expect(lock.contains('cupertino_icons:'), isTrue, reason: 'add cupertino_icons to pubspec.yaml dependencies');
    expect(RegExp(r'^  cupertino_icons:', multiLine: true).hasMatch(File('pubspec.yaml').readAsStringSync()), isTrue);
  });

  test('the moon shader and its surface are bundled', () {
    final y = File('pubspec.yaml').readAsStringSync();
    for (final f in ['shaders/orb.frag', 'assets/moon_albedo.png', 'assets/moon_height.png']) {
      expect(y.contains('- $f'), isTrue, reason: '$f must be listed in pubspec.yaml');
      expect(File(f).existsSync(), isTrue, reason: '$f is missing');
    }
  });

  testWidgets('a birthday: Today greets quietly, and the day keeps the streak', (t) async {
    final n = DateTime.now(), md = '${'${n.month}'.padLeft(2, '0')}-${'${n.day}'.padLeft(2, '0')}';
    final s = await open(t, jsonEncode({'v': 1, 'bday': '1990-$md', 'bdayAt': n.millisecondsSinceEpoch - 40 * D}));
    expect(s.birthday(n.millisecondsSinceEpoch), isTrue);
    expect(find.text('Happy birthday'), findsOneWidget);
    expect(find.text('Today is a free day. Your streak is safe.'), findsOneWidget);
    expect(find.text('Start fast'), findsOneWidget); // fasting is still there for anyone who wants to
    // no greeting while a fast runs
    await t.tap(find.text('Start fast'));
    await settle(t, 300);
    expect(find.text('Happy birthday'), findsNothing);
    expect(find.text('Today is a free day. Your streak is safe.'), findsNothing);
    await settle(t, 6000); // the start's own timers
  });

  testWidgets('a birthday kept without its year by an older test build gets the year its age points to', (t) async {
    final n = DateTime.now(), md = '${'${n.month}'.padLeft(2, '0')}-${'${n.day}'.padLeft(2, '0')}';
    final b = {'age': 30, 'kg': 80, 'unit': 'kg', 'at': n.millisecondsSinceEpoch - 40 * D, 'ageAt': n.millisecondsSinceEpoch - 40 * D, 'bday': md, 'bdayAt': n.millisecondsSinceEpoch - 40 * D};
    final s = await open(t, jsonEncode({'v': 1, 'body': b}));
    expect(s.bday, '${n.year - 31}-$md'); // 30 forty days ago, and today is the birthday
    expect(s.body!.containsKey('bday'), isFalse);
    expect(s.birthday(n.millisecondsSinceEpoch), isTrue);
  });
}
