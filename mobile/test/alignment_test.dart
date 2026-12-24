// The alignment audit for Today and the tab bar (Tengbo, 2026-11-27: "make sure the UI is aligned... always do the audit").
// Runs on three phone sizes, in English and 中文, ready and mid-fast, and checks the layout rules from docs/ui-rules:
//  - every block sits on the same 16 pt side margins (the sky pill, the plan chip, the arc's ends, the streak card,
//    the main button and the tab bar)
//  - the moon and the big digits are centred on the screen
//  - in the tab bar, each icon is centred over its label; on the iPhone the icon and label are centred inside the pill of the
//    floating bar (on the side margins), on Android the bar is fixed edge to edge at the foot, icon over name, and the pill sits behind the chosen icon
//  - the two top pills share their top and height, and nothing overlaps
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/icons.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const sizes = [Size(412, 915), Size(360, 780), Size(430, 932)];
const tol = .5;

String seeded(String lang) {
  final now = DateTime.now().millisecondsSinceEpoch;
  Map<String, dynamic> f(int daysAgo, double h) {
    final e = now - daysAgo * D;
    return {'id': 'q$daysAgo', 'start': e - (h * H).round(), 'end': e, 'goalH': 16, 'plan': '16'};
  }

  return jsonEncode({
    'v': 1,
    'onboarded': true,
    'lang': lang,
    'profile': {'fastedBefore': true, 'safety': false},
    'planId': '16',
    'customH': 16,
    'place': {'key': 'here', 'lat': 59.9, 'lon': 10.8},
    'cur': null,
    'fasts': [f(1, 16.5), f(2, 16), f(3, 15), f(5, 17)],
    'startedAt': now - 9 * D,
  });
}

Rect r(WidgetTester t, String key) => t.getRect(find.byKey(ValueKey(key)));

void near(double a, double b, String what) => expect((a - b).abs(), lessThanOrEqualTo(tol), reason: '$what: $a vs $b');

Future<void> audit(WidgetTester t, Size sz, String where) async {
  final w = sz.width;
  // side margins
  near(r(t, 'navSky').left, 16, '$where sky pill left');
  near(r(t, 'navPlan').right, w - 16, '$where plan chip right');
  // since 0.311.0 Bluemoon's Today is the moon and one card (轻伴's page of 0.287.0 to 0.289.0): the card with the
  // stage and the row of times while a fast runs, the same card with the plan and the week when none does
  final fasting = find.byKey(const ValueKey('qbCard')).evaluate().isNotEmpty, card = fasting ? 'qbCard' : 'qbRest';
  if (fasting) {
    near(r(t, 'qbStart').left, 16 + 18, '$where start time left');
    near(r(t, 'qbEnd').right, w - 16 - 18, '$where finish time right');
    near(r(t, 'qbMid').center.dx, w / 2, '$where time left centre');
  }
  final android = defaultTargetPlatform == TargetPlatform.android;
  for (final k in [card, 'act', if (!android) 'tabBar']) {
    near(r(t, k).left, 16, '$where $k left');
    near(r(t, k).right, w - 16, '$where $k right');
  }
  // the top pills line up
  near(r(t, 'navSky').top, r(t, 'navPlan').top, '$where pill tops');
  near(r(t, 'navSky').height, r(t, 'navPlan').height, '$where pill heights');
  // centred on the screen
  near(r(t, 'orb').center.dx, w / 2, '$where moon centre');
  near(r(t, fasting ? 'qbStage' : 'digits').center.dx, w / 2, '$where the large line centre');
  // the tab bar
  final pill = r(t, 'tabPill'), bar = r(t, 'tabBar');
  if (android) {
    near(bar.left, 0, '$where Android bar left edge');
    near(bar.right, w, '$where Android bar right edge');
    near(bar.bottom, t.getSize(find.byType(App)).height, '$where Android bar at the foot');
  } else {
    near(pill.center.dy, bar.center.dy, '$where pill in the bar');
  }
  for (var i = 0; i < 4; i++) {
    final tab = find.byKey(ValueKey('tab$i'));
    final icon = t.getRect(find.descendant(of: tab, matching: find.byType(LineIcon)));
    near(icon.center.dx, t.getRect(tab).center.dx, '$where tab $i centred in its slot');
    if (android) {
      // every tab has its name under the icon again (Tengbo, 2 Dec 2026)
      final label = t.getRect(find.descendant(of: tab, matching: find.byType(Text)));
      expect(icon.height, 24, reason: '$where Android icons are 24 points');
      near(icon.center.dx, label.center.dx, '$where tab $i icon over its name');
      near(label.top - icon.bottom, 6, '$where tab $i name 6 points under the icon');
      near(icon.expandToInclude(label).center.dy, bar.top + 32, '$where tab $i icon and name centred in the bar above the gesture strip');
      expect(label.width, lessThanOrEqualTo(t.getRect(tab).width), reason: '$where tab $i name fits its slot');
      if (i == 0) near(pill.center.dy, icon.center.dy, '$where pill behind the chosen icon');
    } else {
      final label = t.getRect(find.descendant(of: tab, matching: find.byType(Text)));
      near(icon.center.dx, label.center.dx, '$where tab $i icon over label');
      near(icon.expandToInclude(label).center.dy, pill.center.dy, '$where tab $i icon and label centred in the pill');
    }
  }
  near(pill.center.dx, t.getRect(find.byKey(const ValueKey('tab0'))).center.dx, '$where pill under the selected tab');
  // nothing overlaps, top to bottom
  expect(r(t, 'navSky').bottom, lessThan(r(t, 'orb').top), reason: '$where pills / moon');
  expect(r(t, 'orb').bottom, lessThan(r(t, card).top), reason: '$where moon / card');
  expect(r(t, fasting ? 'qbStage' : 'digits').top, greaterThan(r(t, card).top), reason: '$where the large line in the card');
  expect(r(t, fasting ? 'qbStart' : 'digits').bottom, lessThan(r(t, card).bottom), reason: '$where the card holds its lines');
  expect(r(t, card).bottom, lessThan(r(t, 'act').top), reason: '$where card / button');
  expect(find.byKey(const ValueKey('trackStart')), findsNothing, reason: '$where no arc: the moon alone says how far');
  near(r(t, 'tabBar').top - r(t, 'act').bottom, 12, '$where gap between the button and the tab bar');
}

Future<void> step(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  for (final plat in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final lang in ['en', 'zh']) {
      for (final sz in sizes) {
        testWidgets('Today is aligned on ${plat.name}: $lang ${sz.width.toInt()}x${sz.height.toInt()}, ready and fasting', (t) async {
          debugDefaultTargetPlatformOverride = plat;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          SharedPreferences.setMockInitialValues({'lightly:v1': seeded(lang)});
          deviceZoneName = 'Europe/Oslo';
          final s = Store();
          await s.load();
          await t.binding.setSurfaceSize(sz);
          await t.pumpWidget(App(store: s));
          await step(t, 1500);
          await audit(t, sz, '$lang ready');
          await t.tap(find.byKey(const ValueKey('act')));
          await step(t, 1500);
          expect(s.cur, isNotNull);
          await audit(t, sz, '$lang fasting');
          await step(t, 4000); // the toast leaves
          debugDefaultTargetPlatformOverride = null;
        });
      }
    }
  }
}
