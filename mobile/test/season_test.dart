// 轻伴's 「节后轻断季」 (Tengbo, 2026-12-10): the season's dates (lib/core/season.dart), the 窗花 it is drawn with
// (lib/ui/papercut.dart), and Me in the season's look, which Tengbo picked from pictures ("甲 窗花纸页"): cream paper,
// the 月与梅 窗花 at the top right, a group with the 节日外观 switch. Bluemoon never has any of it.
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/season.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/today.dart' show TodayScreen;
import 'package:fasting_app/state/season.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/papercut.dart';
import 'package:fasting_app/ui/spring_look.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'account_test.dart' show FakeSupabase, signedIn;
import 'me_test.dart' show seeded, step, k, r;

/// Me in 轻伴, signed in with a phone number, on day [day] of a previewed season (null: no season).
Future<Store> openMe(WidgetTester t, {int? day = 7, bool festive = true, bool china = true, Size size = const Size(412, 915), bool signed = true, bool dark = false}) async {
  if (china) {
    editionOverride = Edition.china;
    if (signed) CloudCfg.cnForTests = ('https://cn.example.com', 'k'); // with a server 轻伴 opens only signed in
  }
  Cloud.client = FakeSupabase().client;
  final now = DateTime.now().millisecondsSinceEpoch;
  SharedPreferences.setMockInitialValues({
    'lightly:v1': seeded(lang: china ? 'zh' : 'en', extra: {'ramOn': false, 'name': '小林', 'theme': dark ? 'dark' : 'light'}),
    if (signed) 'lightly:auth': jsonEncode({...signedIn, 'email': '', 'phone': '8613800138000'}),
    if (day != null) Store.springPreviewKey: addDays(dayKey(now), 1 - day),
    if (!festive) Store.festiveOffKey: true,
  });
  deviceZoneName = 'Asia/Shanghai';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(size);
  await t.pumpWidget(App(store: s));
  await step(t, 600);
  await t.tap(k('tab3'));
  await step(t, 800);
  return s;
}

void main() {
  final clock = TodayScreen.clock;
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    TodayScreen.clock = clock;
  });

  group('the dates', () {
    test('14 February to 惊蛰, 6 March 2027: 21 days, 元宵 is day 7', () {
      expect(springSeasons.single.days, 21);
      expect(springDayOf('2027-02-13'), isNull); // the last day of the holiday
      expect(springDayOf('2027-02-14'), 1); // the first workday, 轻伴's launch day
      expect(springDayOf('2027-02-20'), 7);
      expect(lanternDays, contains('2027-02-20'));
      expect(springDayOf('2027-03-06'), 21);
      expect(springDayOf('2027-03-07'), isNull);
      expect(springDayOf('2026-12-10'), isNull);
      expect(springSeasonOf('2027-02-20')?.lastName, '惊蛰');
    });

    test('the test page can pretend: 21 days from the day it names', () {
      expect(springDayOf('2026-12-10', preview: '2026-12-04'), 7);
      expect(springDayOf('2026-12-03', preview: '2026-12-04'), isNull);
      expect(springDayOf('2026-12-24', preview: '2026-12-04'), 21);
      expect(springDayOf('2026-12-25', preview: '2026-12-04'), isNull);
      expect(springSeasonOf('2026-12-10', preview: '2026-12-04')?.last, '2026-12-24');
    });

    test('only 轻伴 has a season: Bluemoon has none on the same day', () {
      final s = Store(), feb20 = DateTime(2027, 2, 20, 12).millisecondsSinceEpoch;
      expect(s.springDay(feb20), isNull);
      expect(s.springLook(feb20), isFalse);
      editionOverride = Edition.china;
      expect(s.springDay(feb20), 7);
      expect(s.springLook(feb20), isTrue);
      s.festive = false;
      expect(s.springDay(feb20), 7, reason: 'the switch changes the look, not the dates');
      expect(s.springLook(feb20), isFalse);
    });
  });

  group('the 窗花', () {
    Future<ui.Image> draw(CutArt art) async {
      final rec = ui.PictureRecorder(), c = Canvas(rec);
      art.paint(c, const Offset(100, 100), 90, SpringColors.seal);
      return rec.endRecording().toImage(200, 200);
    }

    Future<int> alphaAt(ui.Image im, double x, double y) async {
      final d = (await im.toByteData())!;
      return d.getUint8(((100 + y * 90).round() * 200 + (100 + x * 90).round()) * 4 + 3);
    }

    testWidgets('月与梅 is one sheet of cut paper: a ring with an open middle, a crescent, a branch', (t) async {
      await t.runAsync(() async {
        final ring = await draw(CutArt.ring), whole = await draw(CutArt.moonAndPlum), mark = await draw(CutArt.plum);
        expect(await alphaAt(ring, 0, 0), 0, reason: 'the ring is open in the middle');
        expect(await alphaAt(ring, 0, -.9), 255, reason: 'paper in the band');
        expect(await alphaAt(ring, 0, -1.04), 0, reason: 'nothing outside the scalloped edge');
        expect(await alphaAt(whole, -.655, -.08), 255, reason: 'the crescent');
        expect(await alphaAt(whole, .05, -.2), 0, reason: 'the sky inside the crescent is cut away');
        expect(await alphaAt(whole, .3, .08), 255, reason: 'the branch');
        expect(await alphaAt(mark, .12, -.4), 255, reason: 'a petal of the small mark');
        expect(await alphaAt(mark, 0, 0), 0, reason: 'its heart is cut');
      });
    });
  });

  group('Me in the season', () {
    testWidgets('paper, the 窗花 at the top right, and the 节日外观 switch with the day and the end', (t) async {
      final s = await openMe(t);
      expect(k('mePaper'), findsOneWidget);
      expect(k('meCut'), findsOneWidget);
      expect(k('grpSpring'), findsOneWidget);
      expect(find.text('节后轻断季'), findsOneWidget);
      expect(find.text('节日外观'), findsOneWidget);
      final end = keyToDate(s.springSeason(DateTime.now().millisecondsSinceEpoch)!.last);
      expect(find.text('第 7 天 · 到 ${end.month} 月 ${end.day} 日'), findsOneWidget);
      expect(t.widget<CupertinoSwitch>(k('sw-festive')).value, isTrue);
      expect(t.widget<CupertinoSwitch>(k('sw-festive')).activeTrackColor, SpringColors.seal, reason: 'switches are seal red on the paper');
    });

    testWidgets('in dark mode the page is the everyday black, the 窗花 the colour of cream paper, the switch still seal red', (t) async {
      // Tengbo, 2026-12-10, picked "乙 夜里的白窗花": no warm black page, no bright red 窗花
      await openMe(t, dark: true);
      expect(t.widget<ColoredBox>(k('mePaper')).color, const Color(0xFF000000));
      expect(t.widget<PaperCut>(k('meCut')).color, const Color(0xFFD8CFBE));
      expect(t.widget<CupertinoSwitch>(k('sw-festive')).activeTrackColor, SpringColors.seal);
      await t.pumpWidget(const SizedBox());
      await openMe(t);
      expect(t.widget<ColoredBox>(k('mePaper')).color, const Color(0xFFFBF6EC));
      expect(t.widget<PaperCut>(k('meCut')).color, SpringColors.seal, reason: 'by day the 窗花 is seal red on the paper');
    });

    testWidgets('in the real season the line names 惊蛰', (t) async {
      TodayScreen.clock = () => DateTime(2027, 2, 20, 12).millisecondsSinceEpoch;
      await openMe(t, day: null);
      expect(find.text('第 7 天 · 到 3 月 6 日惊蛰'), findsOneWidget);
      expect(k('meCut'), findsOneWidget);
    });

    testWidgets('the switch turns the look off and on again; the group stays so it can come back', (t) async {
      final s = await openMe(t);
      await t.tap(k('sw-festive'));
      await step(t, 600);
      expect(s.festive, isFalse);
      expect(s.prefs!.getBool(Store.festiveOffKey), isTrue);
      expect(k('mePage'), findsOneWidget);
      expect(k('mePaper'), findsNothing);
      expect(k('meCut'), findsNothing);
      expect(k('grpSpring'), findsOneWidget);
      expect(t.widget<CupertinoSwitch>(k('sw-festive')).value, isFalse);
      await t.tap(k('sw-festive'));
      await step(t, 600);
      expect(s.festive, isTrue);
      expect(s.prefs!.getBool(Store.festiveOffKey), isNull);
      expect(k('mePaper'), findsOneWidget);
    });

    testWidgets('outside the season Me is the everyday page, with no group', (t) async {
      await openMe(t, day: null);
      expect(k('mePage'), findsOneWidget);
      expect(k('grpSpring'), findsNothing);
      expect(k('meCut'), findsNothing);
    });

    testWidgets('Bluemoon never has it, not even on a day inside the season', (t) async {
      TodayScreen.clock = () => DateTime(2027, 2, 20, 12).millisecondsSinceEpoch;
      await openMe(t, china: false, day: 7);
      expect(k('mePage'), findsOneWidget);
      expect(k('grpSpring'), findsNothing);
      expect(k('meCut'), findsNothing);
    });

    testWidgets('alignment on three phones, light and dark: 16 pt margins, the name clear of the 窗花, the switch 44 pt to tap', (t) async {
      for (final size in const [Size(360, 780), Size(412, 915), Size(430, 932)]) {
        for (final dark in [false, true]) {
          await openMe(t, size: size, dark: dark);
          final g = r(t, 'grpSpring'), cut = r(t, 'meCut'), name = r(t, 'meName'), av = r(t, 'meAvBtn');
          expect(g.left, closeTo(16, .5), reason: '$size');
          expect(g.right, closeTo(size.width - 16, .5), reason: '$size');
          expect(av.left, closeTo(16, .5), reason: '$size');
          // the cut paper itself ends 6 % inside its box
          expect(name.right, lessThanOrEqualTo(cut.left + cut.width * .03 + .5), reason: 'the name stays off the 窗花 at $size');
          expect(cut.center.dx, closeTo(size.width - 21, 1), reason: 'cut off by the screen edge at $size');
          expect((cut.center.dy - av.center.dy).abs(), lessThan(6), reason: 'the 窗花 sits level with the picture');
          expect(cut.top, greaterThanOrEqualTo(0), reason: 'not under the status bar');
          expect(g.height, greaterThanOrEqualTo(48), reason: 'a row tall enough to tap');
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox());
        }
      }
    });

    testWidgets('signed out (a test build with no China server): the usual card, on paper, without the 窗花', (t) async {
      await openMe(t, signed: false);
      expect(k('mePaper'), findsOneWidget);
      expect(k('grpSpring'), findsOneWidget);
      expect(k('meCut'), findsNothing);
    });
  });
}
