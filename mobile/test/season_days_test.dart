// 轻伴's 「节后轻断季」 on Days (Tengbo, 2026-12-10, picked "丙 黄历加灯笼"): a red 黄历 header with a toothed edge, each day of
// the season a lantern on a small gold hook (lit for a day with a fast, pale for a day without one, dashed for a day to
// come, today ringed), and "断食一天，点亮一盏灯" under the month. The 农历 line stays under every date. Since 0.324.0 it is
// the new Days page that wears it (Tengbo, 2026-12-27, picked "丙 黄历": the page on the season's paper, the month as a
// 黄历 card on it; `DaysSeason` in lib/screens/days_cn.dart, and more of it in qingban_days_test.dart). This file opens
// the season by its tester preview on a pinned day in the middle of a month (0.342.2: it read the real date, and on the
// first of a month the three seeded fasts lay in the month before, so two tests failed on 1 January 2027), and once on
// purpose on the first of a month. Only while the season's look is on; never in Bluemoon.
// Since 0.335.0 the month stands on the paper itself and the 黄历 card is behind the switch `DaysSeason.sky`.
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/lunar.dart';
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/core/season.dart';
import 'package:fasting_app/screens/days.dart' show DaysSeason;
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/papercut.dart';
import 'package:fasting_app/ui/spring_days.dart';
import 'package:fasting_app/ui/spring_look.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'me_test.dart' show step, k;
import 'season_today_test.dart' show openToday;
import 'support/clock.dart';

/// The day the page opens on: the middle of a month, so the three fasts before it lie in the month the calendar shows.
final midMonth = DateTime(2026, 12, 18, 12);

Future<Store> openDays(WidgetTester t,
    {int? day = 7, bool festive = true, bool china = true, bool dark = false, Size size = const Size(412, 915), DateTime? at}) async {
  if (!china) editionOverride = null;
  pinNow(at ?? midMonth, t);
  final now = Now.ms();
  final s = await openToday(t, day: day, festive: festive, china: china, dark: dark, size: size, extra: {
    // the fasts of the three days before the pinned day (me_test's own are counted from the real clock)
    'fasts': [
      for (var i = 1; i <= 3; i++) {'id': 'f$i', 'start': now - i * D - 17 * H, 'end': now - i * D - H, 'goalH': 16, 'plan': '16'},
    ],
    'startedAt': now - 40 * D,
  });
  await t.tap(k('tab1'));
  await step(t, 1500);
  // the calendar stands under the tiles: bring it up
  if (k('legend').evaluate().isNotEmpty) {
    await t.ensureVisible(k('legend'));
    await step(t, 300);
  }
  return s;
}

/// The season's days in the month the calendar opens on (this month).
List<String> seasonDaysHere(Store s) {
  final now = Now.dt(), dim = DateTime(now.year, now.month + 1, 0).day;
  return [
    for (var d = 1; d <= dim; d++)
      if (springDayOf(dayKey(DateTime(now.year, now.month, d, 12).millisecondsSinceEpoch), preview: s.springPreview) != null)
        dayKey(DateTime(now.year, now.month, d, 12).millisecondsSinceEpoch),
  ];
}

void main() {
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    DaysSeason.sky = true;
  });

  testWidgets('a lantern for each season day of the month, lit by a fast, today ringed, days to come dashed; 农历 under each', (t) async {
    final s = await openDays(t);
    final here = seasonDaysHere(s), today = dayKey(Now.ms());
    expect(here, contains(today));
    expect(find.byType(LanternCell), findsNWidgets(here.length));
    final lit = {for (final f in s.fasts) dayKey(f.end!)};
    for (final key in here) {
      final c = t.widget<LanternCell>(k('lamp-$key'));
      final want = lit.contains(key) ? LampState.lit : (key == today ? LampState.today : (keyLT(today, key) ? LampState.future : LampState.pale));
      expect(c.state, want, reason: key);
      expect(c.lunar?.text, lunarLabel(key)?.text, reason: 'the 农历 line stays under the date');
      expect(t.getSize(k('day-$key')).height, greaterThanOrEqualTo(44));
      if (c.state == LampState.lit) expect(t.getSemantics(k('day-$key')).label, contains('灯已点亮'));
    }
    expect(here.where(lit.contains), isNotEmpty, reason: 'the seeded fasts light their lanterns');
    // a day outside the season keeps its dot
    final now = Now.dt(), dim = DateTime(now.year, now.month + 1, 0).day;
    final outside = [
      for (var d = 1; d <= dim; d++) dayKey(DateTime(now.year, now.month, d, 12).millisecondsSinceEpoch)
    ].where((x) => !here.contains(x));
    for (final key in outside) {
      expect(k('lamp-$key'), findsNothing);
      expect(k('day-$key'), findsOneWidget);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('on the first of a month the fasts lie in the month before: the page opens, today is ringed, no lantern of this month is lit', (t) async {
    final s = await openDays(t, at: DateTime(2027, 1, 1, 12));
    final here = seasonDaysHere(s), today = dayKey(Now.ms());
    expect(today, '2027-01-01');
    expect(here.first, today);
    expect(find.byType(LanternCell), findsNWidgets(here.length));
    expect(t.widget<LanternCell>(k('lamp-$today')).state, LampState.today);
    final lit = {for (final f in s.fasts) dayKey(f.end!)};
    expect(lit, {'2026-12-31', '2026-12-30', '2026-12-29'});
    for (final key in here) {
      expect(t.widget<LanternCell>(k('lamp-$key')).state, isNot(LampState.lit), reason: key);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('the month is a white card on the paper under the red 黄历 header, the month in cream; the line under the month', (t) async {
    DaysSeason.sky = false;
    await openDays(t);
    expect(k('springHead'), findsOneWidget);
    expect(k('springTeeth'), findsOneWidget);
    final card = t.widget<Container>(k('springCal'));
    expect((card.decoration! as BoxDecoration).color, const Color(0xFFFFFFFF));
    expect(Palette.of(t.element(k('springCal'))).bg, const Color(0xFFFBF6EC));
    expect(t.widget<Text>(k('calTitle')).style!.color, springCream);
    expect(k('springLine'), findsOneWidget);
    expect(find.text('断食一天，点亮一盏灯'), findsOneWidget);
    expect(find.text('节后轻断季'), findsOneWidget);
  });

  testWidgets('a tapped lantern is ringed and opens the day as before', (t) async {
    final s = await openDays(t);
    final key = dayKey(s.fasts.first.end!);
    await t.ensureVisible(k('day-$key'));
    await step(t, 300);
    await t.tap(k('day-$key'));
    await step(t, 800);
    expect(t.widget<LanternCell>(k('lamp-$key')).selected, isTrue);
    expect(k('dd-${s.fasts.first.id}'), findsOneWidget);
  });

  testWidgets('dark (Tengbo picked "乙 只留一条红线", and for the paper "暖墨色"): a warm ink card, cream type, one seal line, no red band', (t) async {
    DaysSeason.sky = false;
    await openDays(t, dark: true);
    expect((t.widget<Container>(k('springCal')).decoration! as BoxDecoration).color, const Color(0xFF302A22));
    expect(Palette.of(t.element(k('springCal'))).bg, SpringColors.nightPaper);
    expect(k('springHead'), findsNothing);
    expect(k('springTeeth'), findsOneWidget);
    expect(t.widget<Text>(k('calTitle')).style!.color, const SpringColors(true).red);
  });

  testWidgets('everyday calendar with 节日外观 off, outside the season, and always in Bluemoon', (t) async {
    for (final (festive, day, china) in [(false, 7, true), (true, null, true), (true, 7, false)]) {
      await openDays(t, festive: festive, day: day, china: china);
      expect(find.byType(LanternCell), findsNothing, reason: '$festive $day $china');
      expect(k('springHead'), findsNothing);
      expect(k('springLine'), findsNothing);
    }
  });

  for (final w in [360.0, 412.0, 430.0]) {
    for (final dark in [false, true]) {
      testWidgets('alignment of the 黄历 card at $w pt, ${dark ? 'dark' : 'light'}: lanterns inside their cells, 16 pt margins, no overflow', (t) async {
        DaysSeason.sky = false;
        final s = await openDays(t, dark: dark, size: Size(w, 915));
        final cardR = t.getRect(k('springCal'));
        expect(cardR.left, 16);
        expect(w - cardR.right, 16);
        for (final key in seasonDaysHere(s)) {
          final cell = t.getRect(k('day-$key')), lamp = t.getRect(k('lamp-$key'));
          expect(cell.left <= lamp.left && lamp.right <= cell.right + .01, isTrue, reason: key);
          expect(lamp.height, greaterThanOrEqualTo(44), reason: 'the same tap target as the everyday cell');
        }
        final line = t.getRect(k('springLine')), mark = t.getRect(find.descendant(of: k('springLine'), matching: find.byType(PaperCut)));
        expect(mark.left - cardR.left, 16);
        expect(line.right, lessThanOrEqualTo(cardR.right));
        expect(t.takeException(), isNull);
      });
    }
  }
}
