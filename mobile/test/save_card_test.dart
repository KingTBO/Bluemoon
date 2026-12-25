// The offer to sign in and back up (Tengbo, 2026-12-08, picked "B · After the first finished fast"): signed out, the
// sheet that opens when a fast ends shows a small card after the first fast that reaches its goal and once more on a
// fast a week later, then never again; "Your last fast" keeps it for that same fast; its ✕ ends it for good; Sign in
// opens the sign-in sheet. Setup never asks.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/last_fast_sheet.dart';
import 'package:fasting_app/screens/save_card.dart';
import 'package:fasting_app/screens/today_sheets.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/l10n.dart';
import 'package:fasting_app/ui/theme.dart';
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

Fast fast(String id, double h, double goalH, {int? end, String? plan}) {
  final e = end ?? now();
  return Fast(id: id, start: e - (h * H).round(), end: e, goalH: goalH, plan: plan ?? '${goalH.round()}');
}

/// A store with the given saved state, not on screen.
Future<Store> store([Map<String, dynamic>? j]) async {
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({'v': 1, 'onboarded': true, ...?j}),
  });
  final s = Store();
  await s.load();
  return s;
}

/// Today on screen, after [fasts] (the last one is the latest), signed out.
Future<Store> open(WidgetTester t, List<Fast> fasts, {bool zh = false, Map<String, dynamic>? prefs, Size size = const Size(412, 915), double text = 1}) async {
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      if (zh) 'lang': 'zh',
      'fasts': [for (final f in fasts) f.toJson()],
      'prefs': ?prefs,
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

void main() {
  test('when the offer is made: the first finished fast, once more a week later, then never', () async {
    final s = await store();
    final t0 = now();
    expect(s.saveAskDue(fast('a', 10, 16), t0), isFalse, reason: 'a fast that ended early is not the moment');
    expect(s.saveAskDue(fast('a', 16.2, 16), t0), isTrue, reason: 'the first fast that reached its goal');
    s.saveAskMade(fast('a', 16.2, 16), t0);
    expect(s.saveAskN, 1);
    expect(s.saveAskDue(fast('b', 16.5, 16), t0 + 2 * D), isFalse, reason: 'not again within the week');
    expect(s.saveAskDue(fast('c', 9, 16), t0 + 7 * D), isTrue, reason: 'a week later, on any fast');
    s.saveAskMade(fast('c', 9, 16), t0 + 7 * D);
    expect(s.saveAsk!['at'], t0, reason: 'the week counts from the first offer');
    expect(s.saveAskN, 2);
    expect(s.saveAskDue(fast('d', 16, 16), t0 + 30 * D), isFalse, reason: 'twice, then sign-in lives in Me');
  });

  test('its ✕ ends it for good, a Ramadan fast never makes it, and it is kept with the other settings', () async {
    final s = await store();
    expect(s.saveAskDue(fast('r', 14, 14, plan: 'ramadan'), now()), isFalse);
    s.saveAskMade(fast('a', 16, 16), now());
    expect(s.saveAskOn(fast('a', 16, 16)), isTrue, reason: '"Your last fast" keeps it for the same fast');
    expect(s.saveAskOn(fast('b', 16, 16)), isFalse, reason: 'and only that one');
    s.saveAskOff();
    expect(s.saveAskOn(fast('a', 16, 16)), isFalse);
    expect(s.saveAskDue(fast('c', 16, 16), now() + 8 * D), isFalse);
    final back = await store((s.toJson()..remove('v')));
    expect(back.saveAsk!['off'], isTrue);
    expect(back.saveAskN, 1);
  });

  test('a phone that saw the old one-time backup offer gets only the one a week later', () async {
    final s = await store({
      'prefs': {'backupAsked': true},
    });
    expect(s.saveAskN, 1);
    expect(s.saveAskDue(fast('a', 16, 16), now()), isTrue, reason: 'its first offer was long ago');
    expect(s.toJson()['prefs']['backupAsked'], isNull, reason: 'the old key is not written again');
  });

  testWidgets('the end of the first finished fast shows the card; ✕ folds it away for good', (t) async {
    final f = fast('a', 16.4, 16);
    final s = await open(t, [f]);
    await ended(t, s, f);
    expect(find.text('Fast saved'), findsOneWidget);
    expect(k('saveCard'), findsOneWidget);
    expect(find.text('Keep this fast safe'), findsOneWidget);
    expect(find.text('Back up my fasts'), findsNothing, reason: 'the old email-only offer is gone');
    expect(s.saveAskN, 1);
    expect(s.saveAsk!['fid'], 'a');
    await t.tap(k('saveOff'));
    await settle(t, 600);
    expect(k('saveCard'), findsNothing);
    expect(s.saveAsk!['off'], isTrue);
  });

  testWidgets('a fast that ended early makes no offer', (t) async {
    final f = fast('a', 9, 16);
    final s = await open(t, [f]);
    await ended(t, s, f);
    expect(find.text('Ended early'), findsOneWidget);
    expect(k('saveCard'), findsNothing);
    expect(s.saveAsk, isNull);
  });

  testWidgets('a week later it comes once more, about all the fasts', (t) async {
    final t0 = now() - 8 * D;
    final f = fast('b', 13.2, 13);
    final s = await open(
      t,
      [fast('a', 13.5, 13, end: t0), f],
      prefs: {
        'saveAsk': {'n': 1, 'at': t0, 'fid': 'a'},
      },
    );
    await ended(t, s, f);
    expect(find.text('Keep your fasts safe'), findsOneWidget);
    expect(s.saveAskN, 2);
  });

  testWidgets('"Your last fast" keeps the card for that fast; Sign in opens the sign-in sheet', (t) async {
    final f = fast('a', 16.4, 16, end: now() - 2 * H);
    final s = await open(
      t,
      [f],
      prefs: {
        'saveAsk': {'n': 1, 'at': now() - 2 * H, 'fid': 'a'},
      },
    );
    lastFastSheet(t.element(k('act')), s);
    await settle(t);
    expect(find.text('Your last fast'), findsOneWidget);
    expect(k('saveCard'), findsOneWidget);
    await t.ensureVisible(k('saveSignIn'));
    await settle(t, 400);
    await t.tap(k('saveSignIn'));
    await settle(t);
    expect(find.text('Your last fast'), findsNothing);
    expect(find.text('Sign in'), findsWidgets);
    expect(find.textContaining('Your fasts are backed up and come with you to a new phone.'), findsOneWidget);
    expect(s.saveAsk!['off'], isNot(true), reason: 'backing out of sign-in leaves the offer as it was');
  });

  testWidgets('no card in "Your last fast" once closed, or for an older fast', (t) async {
    final f = fast('b', 16.4, 16, end: now() - 2 * H);
    final s = await open(
      t,
      [fast('a', 16, 16, end: now() - 30 * H), f],
      prefs: {
        'saveAsk': {'n': 1, 'at': now() - 30 * H, 'fid': 'a'},
      },
    );
    lastFastSheet(t.element(k('act')), s);
    await settle(t);
    expect(find.text('Your last fast'), findsOneWidget);
    expect(k('saveCard'), findsNothing);
  });

  // layout: 16 pt side margins, a 44 pt tap for Sign in, a 48 pt ✕, nothing clipped, on three phone widths and both
  // languages (dark and large text below)
  for (final sz in const [Size(360, 780), Size(412, 915), Size(430, 932)]) {
    for (final zh in [false, true]) {
      for (final text in [1.0]) {
        testWidgets('the card lines up: ${zh ? '中文' : 'English'} ${sz.width.toInt()} wide, text ×$text', (t) async {
          final f = fast('a', 16.4, 16);
          final s = await open(t, [f], zh: zh, size: sz, text: text);
          await ended(t, s, f);
          await t.ensureVisible(k('saveCard'));
          await settle(t, 300);
          final card = t.getRect(k('saveCard'));
          expect(card.left, moreOrLessEquals(16, epsilon: .5));
          expect(card.right, moreOrLessEquals(sz.width - 16, epsilon: .5));
          final link = t.getRect(k('saveSignIn')), x = t.getRect(k('saveOff'));
          expect(link.height, greaterThanOrEqualTo(44));
          expect(link.left, moreOrLessEquals(card.left + 16, epsilon: .5));
          expect(x.width, greaterThanOrEqualTo(44));
          expect(x.height, greaterThanOrEqualTo(44));
          expect(x.right, moreOrLessEquals(card.right, epsilon: .5));
          expect(link.bottom, lessThanOrEqualTo(card.bottom + .5), reason: 'nothing hangs out of the card');
          expect(t.takeException(), isNull);
        });
      }
    }
  }

  // Today itself does not take large text yet (a launch-audit item), so large text is checked on the card alone
  for (final zh in [false, true]) {
    for (final text in [1.6, 2.0]) {
      testWidgets('large text: the card grows, nothing is cut off (${zh ? '中文' : 'English'}, ×$text, 360 wide)', (t) async {
        final s = await store();
        await t.binding.setSurfaceSize(const Size(360, 780));
        await t.pumpWidget(
          CupertinoApp(
            home: Lang(
              zh: zh,
              child: MediaQuery(
                data: MediaQueryData(size: const Size(360, 780), textScaler: TextScaler.linear(text)),
                child: CupertinoPageScaffold(
                  child: ListView(children: [SaveCard(s: s)]),
                ),
              ),
            ),
          ),
        );
        await settle(t, 300);
        expect(t.takeException(), isNull);
        final card = t.getRect(k('saveCard')), link = t.getRect(k('saveSignIn'));
        expect(card.left, 16);
        expect(card.right, 344);
        expect(link.bottom, lessThanOrEqualTo(card.bottom + .5));
        expect(link.height, greaterThanOrEqualTo(44));
      });
    }
  }

  testWidgets('dark: the card takes the dark card colour and the link the tint', (t) async {
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    final f = fast('a', 16.4, 16);
    final s = await open(t, [f]);
    await ended(t, s, f);
    final box = t.widget<Container>(k('saveCard')).decoration as BoxDecoration;
    expect(box.color, const Palette(true).card);
    final link = t.widget<Text>(find.descendant(of: k('saveSignIn'), matching: find.text('Sign in')));
    expect(link.style!.color, const Palette(true).link);
    expect(t.takeException(), isNull);
  });
}
