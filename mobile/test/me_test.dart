// Me, built like the web app: the account card, Why you fast, Fasting, App, Care, Your data and About, with the sheets
// that open from them (Appearance, Time off, Health answers, Your starting point, Erase everything). Also the alignment
// audit (Tengbo, 2026-11-27: "always do the audit") on three phone sizes in English and 中文, and the smooth-motion rule:
// a sheet's page change fades and resizes over many frames, never in one jump.
import 'dart:convert';

import 'package:fasting_app/core/ramadan.dart' show ramadanOn;
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/native/lock.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:fasting_app/ui/version.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const sizes = [Size(412, 915), Size(360, 780), Size(430, 932)];
const tol = .5;

Future<void> step(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

final now0 = DateTime.now().millisecondsSinceEpoch;

String seeded({String lang = 'en', Map<String, dynamic> extra = const {}}) => jsonEncode({
      'v': 1,
      'onboarded': true,
      'lang': lang,
      'profile': {'fastedBefore': true, 'safety': false},
      'planId': '18',
      'customH': 16,
      'place': {'key': 'here', 'lat': 59.9, 'lon': 10.8, 'zone': 'Europe/Oslo'},
      'cur': null,
      'fasts': [
        for (var i = 1; i <= 3; i++) {'id': 'f$i', 'start': now0 - i * D - 17 * H, 'end': now0 - i * D - H, 'goalH': 16, 'plan': '16'},
      ],
      'startedAt': now0 - 40 * D,
      'flex': {'bank': 2, 'used': <String>[]},
      'ramOn': true,
      ...extra,
    });

Future<Store> openMe(WidgetTester t, {String lang = 'en', Size size = const Size(412, 915), Map<String, dynamic> extra = const {}}) async {
  SharedPreferences.setMockInitialValues({'lightly:v1': seeded(lang: lang, extra: extra)});
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(size);
  await t.pumpWidget(App(store: s));
  await step(t, 600);
  await t.tap(find.byKey(const ValueKey('tab3')));
  await step(t, 800);
  return s;
}

Finder k(String key) => find.byKey(ValueKey(key));
Rect r(WidgetTester t, String key) => t.getRect(k(key));
void near(double a, double b, String what) => expect((a - b).abs(), lessThanOrEqualTo(tol), reason: '$what: $a vs $b');

Future<void> tapK(WidgetTester t, String key, [int ms = 800]) async {
  await t.ensureVisible(k(key));
  await t.pump();
  await t.tap(k(key));
  await step(t, ms);
}

/// Presses and holds [key] for [ms] (the hold buttons).
Future<void> hold(WidgetTester t, String key, int ms) async {
  final g = await t.startGesture(t.getCenter(k(key)));
  await step(t, ms);
  await g.up();
  await step(t, 400);
}

void main() {
  // Ramadan mode is switched off for the launch (0.269.0); these tests keep it working for when it comes back
  setUpAll(() => ramadanOn = true);
  tearDownAll(() => ramadanOn = false);
  setUp(() => Orb.flat = false);

  testWidgets('the groups of the web app, in its order, with the rows that work in this build', (t) async {
    await openMe(t);
    final order = ['meCard', 'grpWhy', 'grpFasting', 'grpApp', 'grpCare', 'grpData', 'grpAbout', 'meVersion'];
    for (var i = 1; i < order.length; i++) {
      await t.ensureVisible(k(order[i]));
      await t.pump();
      expect(r(t, order[i]).top, greaterThan(r(t, order[i - 1]).top), reason: '${order[i]} after ${order[i - 1]}');
    }
    for (final w in ['Not signed in', 'Continue with Google', 'Continue with email', 'Ramadan mode', 'Location', 'Usual start time', 'Cheat days', 'Language', 'Appearance', 'Vibration', 'Sounds', 'Live update', '3D moon and sun', 'Time off', 'Health answers', 'Erase everything', 'Privacy Policy', 'Terms of Use']) {
      expect(find.text(w), findsOneWidget, reason: w);
    }
    expect(find.text('1 left'), findsOneWidget, reason: 'a bank of two from before 0.179.0 keeps one');
    expect(find.descendant(of: k('me-place'), matching: find.text('Oslo')), findsOneWidget, reason: 'a shared location is named by its city');
    // Location sits in Your data, not Fasting (Tengbo, 2026-12-01)
    expect(find.descendant(of: k('grpData'), matching: k('me-place')), findsOneWidget);
    expect(find.descendant(of: k('grpFasting'), matching: k('me-place')), findsNothing);
    expect(find.textContaining('Bluemoon · '), findsOneWidget, reason: 'the version line starts with the app\'s name');
    expect(find.textContaining('v$appVersion · saved on this device'), findsOneWidget);
    expect(find.textContaining('Moon and Sun surfaces: NASA’s Scientific Visualization Studio'), findsOneWidget, reason: 'the credit NASA asks for');
  });

  // Tengbo, 2 Dec 2026: the place is named by its city, as a weather app does; no "precise location" and no time zone row.
  // Searching for another city is for Ramadan mode (some follow another city's times where the days are extreme).
  testWidgets('Location names the city, and in Ramadan mode offers another city', (t) async {
    await openMe(t);
    await tapK(t, 'me-place');
    expect(find.descendant(of: k('placeCity'), matching: find.text('Oslo')), findsOneWidget);
    expect(find.text('Update my location'), findsOneWidget);
    expect(find.text('Precise location'), findsNothing);
    expect(k('placeAuto'), findsNothing);
    expect(k('placeFind'), findsOneWidget);
    expect(find.text('Follow another city’s times for Ramadan.'), findsOneWidget);
    expect(find.text('Only your city is used, and it stays on this phone.'), findsOneWidget);
  });

  testWidgets('outside Ramadan mode the Location sheet has no city search', (t) async {
    await openMe(t, extra: {'ramOn': false});
    await tapK(t, 'me-place');
    expect(find.descendant(of: k('placeCity'), matching: find.text('Oslo')), findsOneWidget);
    expect(find.text('Update my location'), findsOneWidget);
    expect(k('placeFind'), findsNothing);
  });

  testWidgets('before a location is shared the city comes from the time zone and the sheet says so', (t) async {
    await openMe(t, extra: {'ramOn': false, 'place': {'key': 'zone'}});
    await tapK(t, 'me-place');
    expect(find.descendant(of: k('placeCity'), matching: find.text('Oslo')), findsOneWidget);
    expect(find.text('Use my location'), findsOneWidget);
    expect(find.text('For now, your city comes from your phone’s time zone.'), findsOneWidget);
    expect(k('placeFind'), findsNothing);
  });

  testWidgets('a city picked earlier can still be changed outside Ramadan mode', (t) async {
    await openMe(t, extra: {'ramOn': false, 'place': {'key': 'chengdu'}});
    await tapK(t, 'me-place');
    expect(find.descendant(of: k('placeCity'), matching: find.text('Chengdu')), findsOneWidget);
    expect(find.text('Use my location'), findsOneWidget);
    expect(k('placeFind'), findsOneWidget);
    expect(find.text('Follow another city’s times for Ramadan.'), findsNothing);
  });

  // signing in: test/account_test.dart

  // Tengbo, 1 Dec 2026: "Live Activity" is Apple's word; iPhone users know the Dynamic Island. Phones without one keep it.
  for (final (top, title, sub) in <(double, String, String?)>[(59.0, 'Dynamic Island', null), (47.0, 'Live Activity', 'On the Lock Screen'), (20.0, 'Live Activity', 'On the Lock Screen')]) {
    testWidgets('on an iPhone with a ${top.round()} pt status bar the running fast switch is "$title"', (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      t.view.padding = FakeViewPadding(top: top * t.view.devicePixelRatio, bottom: 34 * t.view.devicePixelRatio);
      t.view.viewPadding = FakeViewPadding(top: top * t.view.devicePixelRatio, bottom: 34 * t.view.devicePixelRatio);
      addTearDown(t.view.reset);
      try {
        final s = await openMe(t);
        await t.ensureVisible(k('sw-live'));
        await t.pump();
        expect(find.text(title), findsOneWidget);
        if (sub == null) {
          expect(k('sub-live'), findsNothing, reason: 'the name says it all');
        } else {
          expect(t.widget<Text>(k('sub-live')).data, sub);
        }
        expect(find.text('Live update'), findsNothing);
        await tapK(t, 'sw-live', 400);
        expect(s.liveOn, isFalse);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  testWidgets('the switches: Vibration, Live update, 3D moon and sun, Ramadan mode', (t) async {
    final s = await openMe(t);
    await tapK(t, 'sw-haptics', 400);
    expect(s.haptics, isFalse);
    // the running fast outside the app (lib/native/live.dart): on unless turned off here, and kept with the settings
    expect(s.liveOn, isTrue);
    expect(find.text('Live update'), findsOneWidget);
    expect(k('sub-live'), findsNothing, reason: 'no second line on Android (Tengbo, 2 Dec 2026)');
    await tapK(t, 'sw-live', 400);
    expect(s.liveOn, isFalse);
    await tapK(t, 'sw-d3', 400);
    expect(s.d3, isFalse);
    expect(Orb.flat, isTrue, reason: 'Today draws the flat disc');
    await tapK(t, 'sw-ramon', 400);
    expect(s.ramOn, isFalse);
    // turned off, the row goes (it comes back a week before Ramadan with the Ramadan work)
    expect(k('sw-ramon'), findsNothing);
  });

  testWidgets('Appearance: Dark turns the whole app dark and the sheet stays open; Language switches at once', (t) async {
    final s = await openMe(t);
    final light = t.widget<Container>(k('grpApp')).decoration as BoxDecoration;
    await tapK(t, 'me-theme');
    await t.tap(k('pick-dark'));
    await step(t, 600);
    expect(s.theme, 'dark');
    expect(k('pick-dark'), findsOneWidget, reason: 'stays open to see the change');
    final dark = t.widget<Container>(k('grpApp')).decoration as BoxDecoration;
    expect(dark.color, isNot(light.color));
    await t.tap(find.text('Done'));
    await step(t, 800);
    // a picked language sticks; Same as phone goes back to following the phone
    expect(t.widget<Text>(k('v-lang')).data, 'English');
    await tapK(t, 'me-lang');
    await t.tap(k('pick-zh'));
    await step(t, 1000);
    expect(s.lang, 'zh');
    expect(find.text('外观'), findsOneWidget);
    expect(k('pick-zh'), findsNothing, reason: 'the language sheet closes itself');
    expect(t.widget<Text>(k('v-lang')).data, '中文');
    await tapK(t, 'me-lang');
    await t.tap(k('pick-auto'));
    await step(t, 1000);
    expect(s.lang, isNull);
    expect(t.widget<Text>(k('v-lang')).data, 'Same as phone');
  });

  testWidgets('Usual start time: Not set, then 20:00 with the wheel open under the row', (t) async {
    final s = await openMe(t);
    expect(s.usualStart, isNull);
    await tapK(t, 'me-usual');
    expect(s.usualStart, '20:00');
    expect(k('usualWheel'), findsOneWidget);
    expect(r(t, 'usualWheel').top, greaterThanOrEqualTo(r(t, 'usualV').bottom), reason: 'the wheel opens under the row');
    near(r(t, 'usualWheel').left, 16, 'wheel spans the group');
    await t.ensureVisible(k('usualWheel'));
    await step(t, 1500);
    await t.drag(find.descendant(of: k('usualWheel'), matching: k('wh')), const Offset(0, -60));
    await step(t, 1500);
    expect(s.usualStart, isNot('20:00'), reason: 'a turn of the hour wheel saves at once');
    expect(s.usualStart, endsWith(':00'));
  });

  testWidgets('the monthly weight check-in is premium: not in the free app; About you keeps the starting point', (t) async {
    final s = await openMe(t, extra: {'body': {'age': 30, 'kg': 80, 'unit': 'kg', 'at': now0}});
    expect(find.text('Monthly weight check-in', skipOffstage: false), findsNothing);
    expect(k('sw-wcheck'), findsNothing);
    await tapK(t, 'me-bodyinfo');
    expect(find.text('About you'), findsWidgets);
    expect(find.text('Monthly weight check-in'), findsNothing);
    expect(find.text('Compare with others'), findsNothing);
    expect(find.text('80 kg'), findsOneWidget);
    expect(s.body!['kg'], 80);
  });

  testWidgets('About you: weight, goal weight, age and an optional birthday can be changed after setup', (t) async {
    // Tengbo (2026-11-30): people update their weight themselves; the age goes up on the birthday, or once a year
    final s = await openMe(t, extra: {'body': {'age': 30, 'kg': 80, 'unit': 'kg', 'at': now0}});
    await tapK(t, 'me-bodyinfo');
    expect(t.widget<Text>(k('ab-kg-v')).data, '80 kg');
    expect(t.widget<Text>(k('ab-goal-v')).data, 'Not set');
    expect(t.widget<Text>(k('ab-bday-v')).data, 'Add');
    expect(find.text('Add your birthday and it becomes a free day each year: your streak waits.'), findsOneWidget);
    // weight now: two kilos down on its wheel; the first weight is kept as the start
    await tapK(t, 'ab-kg', 600);
    await t.drag(find.byKey(const ValueKey('kgW-kg')), const Offset(0, 36 * 2.0 + 18));
    await step(t, 900);
    expect(s.body!['kg'], 78);
    expect(s.body!['start'], 80);
    expect(s.body!['kgAt'], isNotNull, reason: 'when the weight was given, for Apple Health and Health Connect');
    expect(t.widget<Text>(k('ab-kg-v')).data, '78 kg');
    // the goal weight: one step on its wheel is a kilo under today's weight
    await tapK(t, 'ab-goal', 600);
    await t.drag(find.byKey(const ValueKey('goalW-kg')), const Offset(0, -36 - 18));
    await step(t, 900);
    expect(s.body!['goal'], 77);
    expect(t.widget<Text>(k('ab-goal-v')).data, '77 kg');
    // a birthday with its year, kept only with Save birthday; once given it is not changed here, and the age follows it
    await tapK(t, 'ab-bday', 600);
    final y0 = DateTime.now().year - 30;
    await t.drag(find.byKey(const ValueKey('dwY')), const Offset(0, 36 + 18));
    await step(t, 900);
    expect(s.bday, isNull);
    expect(t.widget<Text>(k('ab-bday-v')).data, contains('${y0 - 1}'));
    await t.ensureVisible(k('bdSave'));
    await tapK(t, 'bdSave', 600);
    expect(s.bday, startsWith('${y0 - 1}-'));
    expect(s.bdayAt, isNotNull, reason: 'birthdays from the day it was given are free days');
    expect(k('ab-bday'), findsNothing);
    expect(t.widget<Text>(k('ab-age-v')).data, '${ageOn(s.bday!, DateTime.now())}');
    expect(find.text('Your age goes up on your birthday.'), findsOneWidget);
    await tapK(t, 'ab-age', 600);
    expect(find.byKey(const ValueKey('ageW-kg')), findsNothing, reason: 'the age only shows once there is a birthday');
    // pounds
    await t.ensureVisible(k('bodyUnit'));
    // 斤 is for Chinese only
    expect(find.descendant(of: k('bodyUnit'), matching: find.text('斤')), findsNothing);
    await t.tap(find.descendant(of: k('bodyUnit'), matching: find.text('lb')));
    await step(t, 600);
    expect(s.body!['unit'], 'lb');
    expect(t.widget<Text>(k('ab-kg-v')).data, '172 lb');
  });

  testWidgets('About you in Care mode: no goal weight', (t) async {
    await openMe(t, extra: {
      'body': {'age': 30, 'kg': 80, 'unit': 'kg', 'at': now0, 'goal': 72},
      'profile': {'fastedBefore': true, 'safety': true, 'care': ['earlier']},
    });
    await tapK(t, 'me-bodyinfo');
    expect(k('ab-kg'), findsOneWidget);
    expect(k('ab-goal'), findsNothing);
  });

  testWidgets('About you without a starting point: a birthday, then a weight can be added; the row stays (0.261.0)', (t) async {
    final s = await openMe(t);
    expect(find.descendant(of: k('me-bodyinfo'), matching: find.text('Add birthday')), findsOneWidget);
    await tapK(t, 'me-bodyinfo');
    expect(k('ab-kg'), findsOneWidget, reason: 'a weight can be added');
    expect(find.descendant(of: k('ab-kg'), matching: find.text('Add')), findsOneWidget);
    expect(k('ab-age'), findsNothing);
    expect(k('ab-goal'), findsNothing);
    await tapK(t, 'ab-bday', 600);
    // the year wheel, two years back: the month wheel can't move up in December
    await t.drag(find.byKey(const ValueKey('dwY')), const Offset(0, 36 * 2 + 18));
    await step(t, 900);
    await t.ensureVisible(k('bdSave'));
    await tapK(t, 'bdSave', 600);
    expect(s.bday, isNotNull);
    expect(s.body, isNull);
    Navigator.of(t.element(k('ab-age'))).pop();
    await step(t, 900);
    // the row stays (it used to go here, so a weight could never be added after setup)
    expect(find.descendant(of: k('me-bodyinfo'), matching: find.text('Add weight')), findsOneWidget);
    await tapK(t, 'me-bodyinfo');
    await tapK(t, 'ab-kg', 600);
    expect(find.descendant(of: k('ab-kg'), matching: find.text('60 kg')), findsOneWidget, reason: 'the open wheel shows what Save keeps');
    await t.drag(find.byKey(const ValueKey('kgW-kg')), const Offset(0, -36 * 2 - 18));
    await step(t, 900);
    await t.ensureVisible(k('wSave'));
    await tapK(t, 'wSave', 600);
    expect(s.body?['kg'], 62);
    expect(s.body?['unit'], 'kg');
    expect(s.body?['age'], isNull, reason: 'the age follows the birthday');
    expect(k('ab-goal'), findsOneWidget, reason: 'with a weight the goal weight can be set');
    Navigator.of(t.element(k('ab-age'))).pop();
    await step(t, 900);
    expect(find.descendant(of: k('me-bodyinfo'), matching: find.text('Saved')), findsOneWidget);
  });

  testWidgets('轻伴: About you offers 斤 and 公斤 only; a pound weight shows in 斤 (Tengbo, 2026-12-14)', (t) async {
    editionOverride = Edition.china;
    addTearDown(() => editionOverride = null);
    await openMe(t, lang: 'zh', extra: {
      'body': {'age': 30, 'kg': 60, 'unit': 'lb', 'at': now0},
    });
    await tapK(t, 'me-bodyinfo');
    await t.ensureVisible(k('bodyUnit'));
    expect(find.descendant(of: k('bodyUnit'), matching: find.text('斤')), findsOneWidget);
    expect(find.descendant(of: k('bodyUnit'), matching: find.text('公斤')), findsOneWidget);
    expect(find.descendant(of: k('bodyUnit'), matching: find.text('磅')), findsNothing);
    expect(find.descendant(of: k('ab-kg'), matching: find.text('120 斤')), findsOneWidget);
  });

  testWidgets('About you asks for Face ID once something is kept; a no keeps it shut; the switch turns it off (0.261.0)', (t) async {
    final asked = <String>[];
    var answer = Unlock.no;
    unlock = (r) async {
      asked.add(r);
      return answer;
    };
    addTearDown(() {
      unlock = (r) async => Unlock.none;
      unlockedAt = 0;
    });
    unlockedAt = 0;
    final s = await openMe(t, extra: {
      'body': {'age': 30, 'kg': 80, 'unit': 'kg', 'at': now0},
    });
    expect(s.aboutLocks, isTrue, reason: 'on by itself');
    await tapK(t, 'me-bodyinfo');
    expect(asked, hasLength(1));
    expect(k('ab-kg'), findsNothing, reason: 'cancelled: stays shut');
    answer = Unlock.yes;
    await tapK(t, 'me-bodyinfo');
    expect(asked, hasLength(2));
    expect(k('ab-kg'), findsOneWidget);
    await t.ensureVisible(k('sw-aboutLock'));
    await t.tap(k('sw-aboutLock'));
    await step(t, 600);
    expect(s.aboutLock, isFalse);
    expect(s.toJson()['prefs']['aboutLock'], false, reason: 'kept');
    Navigator.of(t.element(k('ab-kg'))).pop();
    await step(t, 900);
    unlockedAt = 0;
    await tapK(t, 'me-bodyinfo');
    expect(asked, hasLength(2), reason: 'switched off: no question');
    expect(k('ab-kg'), findsOneWidget);
  });

  testWidgets('About you with nothing kept never asks to unlock', (t) async {
    var asked = 0;
    unlock = (r) async {
      asked++;
      return Unlock.no;
    };
    addTearDown(() => unlock = (r) async => Unlock.none);
    unlockedAt = 0;
    await openMe(t);
    await tapK(t, 'me-bodyinfo');
    expect(asked, 0);
    expect(k('ab-bday'), findsOneWidget);
    expect(k('abLock'), findsNothing, reason: 'nothing to lock yet');
  });

  testWidgets('About you in Care mode with no weight: none is asked for, the row still opens the birthday', (t) async {
    await openMe(t, extra: {
      'profile': {'fastedBefore': true, 'safety': true, 'care': ['earlier']},
    });
    await tapK(t, 'me-bodyinfo');
    expect(k('ab-bday'), findsOneWidget);
    expect(k('ab-kg'), findsNothing);
    expect(k('bodyUnit'), findsNothing);
  });

  testWidgets('Time off: travel for 4 days from the stepper; the page change fades over many frames', (t) async {
    final s = await openMe(t);
    await tapK(t, 'me-timeoff');
    expect(k('offTravel'), findsOneWidget);
    await t.tap(k('offTravel'));
    // the travel page comes in over several frames (an AnimatedSwitcher fade with the sheet resizing), never in one jump
    final seen = <double>[];
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 30));
      final f = find.ancestor(of: k('offN'), matching: find.byType(FadeTransition));
      if (f.evaluate().isNotEmpty) seen.add(t.widget<FadeTransition>(f.first).opacity.value);
    }
    expect(seen.where((o) => o > 0 && o < 1).length, greaterThanOrEqualTo(3), reason: 'fades in: $seen');
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i], greaterThanOrEqualTo(seen[i - 1]));
    }
    await step(t, 600);
    expect(t.widget<Text>(k('offN')).data, '3');
    await t.tap(k('offPlus'));
    await step(t, 300);
    expect(t.widget<Text>(k('offN')).data, '4');
    await t.tap(find.text('Start travel break'));
    await step(t, 800);
    final o = s.offNow(DateTime.now().millisecondsSinceEpoch)!;
    expect((o.kind, o.days), ('travel', 4));
    expect(find.text('Travelling'), findsOneWidget, reason: 'the row says so');
    expect(k('me-cheat'), findsNothing, reason: 'no cheat days during a break');
    await step(t, 4000);
    await tapK(t, 'me-timeoff');
    expect(find.text('Day 1 of 4'), findsOneWidget);
    await t.tap(find.text('I’m back, end the break'));
    await step(t, 800);
    expect(s.offNow(DateTime.now().millisecondsSinceEpoch), isNull);
    await step(t, 4000);
  });

  testWidgets('Health answers: confirm, wait 3 seconds, hold 2; Care mode lowers the plan; Undo puts it back', (t) async {
    final s = await openMe(t);
    await tapK(t, 'me-care');
    await t.tap(k('care-diab'));
    await step(t, 600);
    expect(find.text('Turn on Care mode?'), findsOneWidget);
    // locked at first: a hold does nothing
    await hold(t, 'careGo', 2200);
    expect(s.careKeys, isEmpty);
    await step(t, 3000);
    await hold(t, 'careGo', 2200);
    expect(s.careKeys, ['diab']);
    expect(s.care, isTrue);
    expect(s.planId, '16', reason: '18:6 is past 16:8, so it comes down to the longest earned');
    expect(find.text('Undo'), findsOneWidget);
    await t.tap(find.text('Undo'));
    await step(t, 600);
    expect(s.careKeys, isEmpty);
    expect(s.planId, '18');
    // an answer you have: diabetes eases only after a health professional's OK and 14 days
    s.careAdd('diab', DateTime.now().millisecondsSinceEpoch);
    s.careUndo = null;
    await step(t, 400);
    await t.tap(k('care-diab'));
    await step(t, 600);
    expect(find.text('Start the 14-day wait'), findsOneWidget);
    await t.tap(k('carePro'));
    await step(t, 300);
    await t.tap(find.text('Start the 14-day wait'));
    await step(t, 600);
    expect(s.careOff!['keys'], ['diab']);
    expect(find.textContaining('Easing starts'), findsOneWidget);
    // 14 days later the answer goes, and Care mode with it
    s.careTick(DateTime.now().millisecondsSinceEpoch + 15 * D);
    expect(s.care, isFalse);
    expect(s.profile.fastedBefore, isFalse, reason: 'long fasts start again from zero');
  });

  testWidgets('Erase everything: locked 3 seconds, hold 2, then setup opens on a fresh phone', (t) async {
    final s = await openMe(t);
    await tapK(t, 'me-erase');
    expect(find.text('Are you sure?'), findsOneWidget);
    expect(find.textContaining('You’ll lose all 3 fasts'), findsOneWidget);
    expect(find.text('Erase everything · 3'), findsOneWidget);
    await step(t, 3200);
    expect(find.text('Hold to erase everything'), findsOneWidget);
    await hold(t, 'eraseGo', 1000);
    expect(s.fasts, hasLength(3), reason: 'let go early: nothing happens');
    await hold(t, 'eraseGo', 2200);
    expect(s.fasts, isEmpty);
    expect(s.onboarded, isFalse);
    await step(t, 1500);
    expect(find.byKey(const ValueKey('setup')), findsOneWidget);
  });

  // ---------- the alignment audit ----------
  for (final lang in ['en', 'zh']) {
    for (final sz in sizes) {
      testWidgets('Me is aligned: $lang ${sz.width.toInt()}x${sz.height.toInt()}', (t) async {
        await openMe(t, lang: lang, size: sz, extra: {
          'prefs': {'usualStart': '20:00'},
          'body': {'age': 40, 'kg': 80, 'unit': 'kg', 'at': now0},
        });
        final w = sz.width;
        // every group: 16 in from both edges
        for (final g in ['meCard', 'grpWhy', 'grpFasting', 'grpApp', 'grpCare', 'grpData', 'grpAbout']) {
          await t.ensureVisible(k(g));
          await t.pump();
          near(r(t, g).left, 16, '$g left');
          near(r(t, g).right, w - 16, '$g right');
        }
        // the two sign-in buttons: 16 in from the card, 52 tall, the same width
        for (final b in ['google', 'email']) {
          near(r(t, b).left, 32, '$b left');
          near(r(t, b).right, w - 32, '$b right');
          near(r(t, b).height, 52, '$b height');
        }
        near(r(t, 'meAvatar').left, 32, 'avatar left');
        // rows: icon tiles in one column (32 from the screen edge), centred in a 48 pt row; chevrons and values end on one line
        final rows = ['place', 'cheat', 'lang', 'theme', 'timeoff', 'care', 'bodyinfo', 'erase', 'feedback', 'privacy', 'terms'];
        final sws = ['ramon', 'haptics', 'sounds', 'live', 'd3'];
        for (final id in [...rows, ...sws, 'usual']) {
          await t.ensureVisible(k('mi-$id'));
          await t.pump();
          final mi = r(t, 'mi-$id');
          near(mi.left, 32, 'icon $id left');
          near(mi.width, 30, 'icon $id size');
        }
        for (final id in rows) {
          await t.ensureVisible(k('me-$id'));
          await t.pump();
          final row = r(t, 'me-$id'), mi = r(t, 'mi-$id');
          // 48 pt rows; the test font is very wide, so an English label may wrap here (a second line grows the row, as in the web app)
          if (lang == 'zh') {
            near(row.height, 48, 'row $id height');
          } else {
            expect(row.height, greaterThanOrEqualTo(48 - tol), reason: 'row $id height');
          }
          near(mi.center.dy, row.center.dy, 'icon $id centred');
          if (k('chev-$id').evaluate().isNotEmpty) {
            near(r(t, 'chev-$id').right, w - 32, 'chevron $id right');
            near(r(t, 'chev-$id').center.dy, row.center.dy, 'chevron $id centred');
          }
          if (k('v-$id').evaluate().isNotEmpty) near(r(t, 'v-$id').right, w - 32 - 8 - 12, 'value $id right');
        }
        for (final id in sws) {
          await t.ensureVisible(k('sw-$id'));
          await t.pump();
          final sw = r(t, 'sw-$id'), mi = r(t, 'mi-$id');
          near(sw.right, w - 32, 'switch $id right');
          near(sw.center.dy, mi.center.dy, 'switch $id centred on its row');
        }
        // the time pill ends where the chevrons end
        await t.ensureVisible(k('usualV'));
        await t.pump();
        final pill = find.ancestor(of: k('usualV'), matching: find.byType(AnimatedContainer)).first;
        near(t.getRect(pill).right, w - 32, 'time pill right');
        expect(t.takeException(), isNull, reason: 'no overflow');
      });
    }
  }
}
