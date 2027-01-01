// "Eating again" (Tengbo, 2026-12-12, picked "甲 · 摘要里一张卡片"): after a fast that ran 24 hours or more, the sheet that
// opens when it ends and "Your last fast" carry three short lines on how to start eating, with a source. Not for
// shorter fasts, not in Care mode, not for a Ramadan or sunna fast; in English and 中文; and the end sheet's note does
// not say "eat gently" a second time.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/eat_again.dart';
import 'package:fasting_app/screens/last_fast_sheet.dart';
import 'package:fasting_app/screens/today_sheets.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder k(String key) => find.byKey(ValueKey(key));
int now() => DateTime.now().millisecondsSinceEpoch;

/// A fast of [h] hours (goal [goalH]) that ended half an hour ago.
Fast fast(double h, double goalH, {String? plan}) {
  final e = now() - H ~/ 2;
  return Fast(id: 'a', start: e - (h * H).round(), end: e, goalH: goalH, plan: plan ?? '${goalH.round()}');
}

Future<Store> store({bool care = false, List<Fast> fasts = const []}) async {
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      if (care) 'profile': {'fastedBefore': true, 'safety': true},
      'fasts': [for (final f in fasts) f.toJson()],
    }),
  });
  final s = Store();
  await s.load();
  return s;
}

/// Today on screen after [f], the eating window.
Future<Store> open(WidgetTester t, Fast f, {bool zh = false, bool care = false, Size size = const Size(412, 915), double text = 1}) async {
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      if (zh) 'lang': 'zh',
      if (care) 'profile': {'fastedBefore': true, 'safety': true},
      'fasts': [f.toJson()],
    }),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(size);
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(App(store: s));
  await settle(t, 600);
  return s;
}

/// The sheet that opens when [f] ends, as Today opens it.
Future<void> ended(WidgetTester t, Store s, Fast f) async {
  endSheet(t.element(k('act')), s, f, const []);
  await settle(t);
}

Future<void> last(WidgetTester t, Store s) async {
  lastFastSheet(t.element(k('act')), s);
  await settle(t);
}

void main() {
  test('who gets the card: a finished fast that ran 24 hours or more, outside Care mode and Ramadan', () async {
    final s = await store();
    expect(eatAgainFor(s, fast(36.2, 36)), isTrue);
    expect(eatAgainFor(s, fast(24, 24)), isTrue);
    expect(eatAgainFor(s, fast(23.9, 24)), isFalse, reason: 'ended just short of 24 hours');
    expect(eatAgainFor(s, fast(16.5, 16)), isFalse, reason: 'an everyday fast keeps its one line');
    expect(eatAgainFor(s, fast(25, 16)), isTrue, reason: 'it is the hours without food that count, whatever the plan said');
    expect(eatAgainFor(s, fast(26, 36)), isTrue, reason: 'ended early, but after more than a day');
    expect(eatAgainFor(s, fast(24.5, 24, plan: 'ramadan')), isFalse);
    expect(eatAgainFor(s, fast(24.5, 24, plan: 'sunna')), isFalse);
    final running = Fast(id: 'r', start: now() - 30 * H, goalH: 36, plan: '36');
    expect(eatAgainFor(s, running), isFalse, reason: 'nothing while the fast runs: never on Today');
    expect(eatAgainFor(await store(care: true), fast(25, 16)), isFalse, reason: 'no words about food in Care mode');
  });

  test('the words: three lines in both languages, no numbers, no promise', () {
    expect(eatAgainLines.length, 3);
    for (final l in eatAgainLines) {
      expect(l.length, 2);
      for (final x in l) {
        expect(x.contains(RegExp(r'\d')), isFalse, reason: x);
        expect(x.toLowerCase().contains('calor') || x.contains('卡路里') || x.contains('热量'), isFalse, reason: x);
        expect(x.toLowerCase().contains('weight') || x.contains('体重'), isFalse, reason: x);
      }
    }
  });

  testWidgets('a 36 hour fast ends: the card sits above "How did it feel?", and the note keeps only the water', (t) async {
    final f = fast(36.2, 36);
    final s = await open(t, f);
    await ended(t, s, f);
    expect(k('eatAgain'), findsOneWidget);
    expect(find.text('Eating again'), findsOneWidget);
    for (final l in eatAgainLines) {
      expect(find.text(l[0]), findsOneWidget);
    }
    expect(find.textContaining('not medical advice'), findsOneWidget);
    expect(find.textContaining('GoodRx Health'), findsOneWidget, reason: 'the claim keeps its source');
    expect(find.text('You reached your goal. Drink some water.'), findsOneWidget);
    expect(find.textContaining('Eat gently'), findsNothing, reason: 'said once, by the card');
    expect(t.getBottomLeft(k('eatAgain')).dy, lessThan(t.getTopLeft(find.text('How did it feel?')).dy));
    final box = t.getRect(k('eatAgain'));
    expect(box.left, 16);
    expect(box.right, 412 - 16);
  });

  testWidgets('an everyday fast ends as before: no card, one gentle line', (t) async {
    final f = fast(16.5, 16);
    final s = await open(t, f);
    await ended(t, s, f);
    expect(k('eatAgain'), findsNothing);
    expect(find.text('You reached your goal. Eat gently and drink some water.'), findsOneWidget);
  });

  testWidgets('"Your last fast" keeps the card for that fast, between the hours and the stages', (t) async {
    final f = fast(24.4, 24);
    final s = await open(t, f);
    await last(t, s);
    expect(find.text('Your last fast'), findsOneWidget);
    expect(k('eatAgain'), findsOneWidget);
    expect(t.getTopLeft(k('eatAgain')).dy, greaterThanOrEqualTo(t.getBottomLeft(k('lastHero')).dy));
    expect(t.getBottomLeft(k('eatAgain')).dy, lessThan(t.getTopLeft(find.text('Stages you passed')).dy));
  });

  testWidgets('"Your last fast" after an everyday fast has no card', (t) async {
    final s = await open(t, fast(16.5, 16));
    await last(t, s);
    expect(find.text('Your last fast'), findsOneWidget);
    expect(k('eatAgain'), findsNothing);
  });

  testWidgets('中文, a 360 pt phone, larger text: the same three lines, nothing clipped', (t) async {
    final f = fast(36.2, 36);
    final s = await open(t, f, zh: true, size: const Size(360, 780), text: 1.3);
    await ended(t, s, f);
    expect(find.text('重新开始吃'), findsOneWidget);
    for (final l in eatAgainLines) {
      expect(find.text(l[1]), findsOneWidget);
    }
    expect(find.text('你达成了目标。先喝点水。'), findsOneWidget);
    expect(t.takeException(), isNull);
    final box = t.getRect(k('eatAgain'));
    expect(box.left, 16);
    expect(box.right, 360 - 16);
  });

  testWidgets('Care mode: a fast that ran past a day still ends without words about food', (t) async {
    final f = fast(25, 16);
    final s = await open(t, f, care: true);
    await ended(t, s, f);
    expect(k('eatAgain'), findsNothing);
    await t.ensureVisible(find.text('Start eating window'));
    await t.tap(find.text('Start eating window'));
    await settle(t, 600);
    await last(t, s);
    expect(k('eatAgain'), findsNothing);
  });
}
