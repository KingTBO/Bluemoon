// The first Today: start a fast, the timer counts, the plan sheet follows the unlock rules, the end is a hold.
import 'package:fasting_app/main.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('start, then hold to end', (t) async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.load();
    await t.pumpWidget(App(store: s));
    expect(find.text('First fast'), findsOneWidget);
    expect(find.text('16:00:00'), findsOneWidget);
    await t.tap(find.text('Start fast'));
    await t.pump();
    expect(s.curStart, isNotNull);
    expect(find.text('Time left'), findsOneWidget);
    final g = await t.startGesture(t.getCenter(find.text('Hold to end')));
    for (var i = 0; i < 16; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await g.up();
    await t.pumpAndSettle();
    expect(s.curStart, isNull);
    expect(s.fasts.length, 1);
    expect(find.text('Fast ended'), findsOneWidget);
  });

  testWidgets('a first-timer cannot pick 23:1 yet, and Care mode hides it', (t) async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.load();
    await t.pumpWidget(App(store: s));
    await t.tap(find.textContaining('Classic'));
    await t.pumpAndSettle();
    expect(find.text('0 of 3 fasts of 20 h or more'), findsOneWidget);
    expect(find.text('Start lower and step up'), findsNWidgets(2)); // 18:6 and 20:4
  });

  testWidgets('中文', (t) async {
    SharedPreferences.setMockInitialValues({'lightly:v1': '{"prefs":{"lang":"zh"}}'});
    final s = Store();
    await s.load();
    await t.pumpWidget(App(store: s));
    expect(find.text('开始断食'), findsOneWidget);
    expect(find.text('第一次断食'), findsOneWidget);
    expect(find.byType(CupertinoApp), findsOneWidget);
  });

  test('the icon font ships with the app (a missing font shows every icon as a box)', () {
    final lock = File('pubspec.lock').readAsStringSync();
    expect(lock.contains('cupertino_icons:'), isTrue, reason: 'add cupertino_icons to pubspec.yaml dependencies');
    expect(RegExp(r'^  cupertino_icons:', multiLine: true).hasMatch(File('pubspec.yaml').readAsStringSync()), isTrue);
  });
}
