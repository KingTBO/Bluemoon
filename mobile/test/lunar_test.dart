// 农历 under the dates in 轻伴's Days calendar (Tengbo, 2026-12-10: "update the regular calendar here to 农历"). The table
// in lib/core/lunar.dart was checked day by day from 1999-02-16 to 2100-12-31 against lunar_python (the Purple Mountain
// Observatory's calendar): every 农历 date, festival and 节气 matched. These rows keep the known days pinned.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/lunar.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  String lab(String d) => lunarLabel(d)!.text;

  test('the 2027 season days (checked by the season thread)', () {
    expect(lab('2027-02-04'), '立春');
    expect(lab('2027-02-05'), '除夕');
    expect(lab('2027-02-06'), '春节');
    expect(lab('2027-02-14'), '初九');
    expect(lab('2027-02-19'), '雨水');
    expect(lab('2027-02-20'), '元宵');
    expect(lab('2027-03-06'), '惊蛰');
    expect(lunarLabel('2027-02-14')!.red, isFalse);
    expect(lunarLabel('2027-02-20')!.red, isTrue);
  });

  test('dates, month names and leap months', () {
    final l = lunarOf('2026-12-10')!;
    expect((l.year, l.month, l.day, l.leap), (2026, 11, 2, false));
    expect(l.name, '冬月初二');
    expect(lab('2026-12-09'), '冬月'); // 初一 shows the month
    expect(lab('2026-12-07'), '大雪');
    expect(lab('2026-12-22'), '冬至');
    expect(lab('2027-01-08'), '腊月');
    expect(lunarOf('2025-07-25')!.monthName, '闰六月'); // 2025 had a leap sixth month
    expect(lunarOf('2028-07-03')!.monthName, '闰五月');
    expect(lab('2026-02-16'), '除夕'); // 腊月 of 2025 had 29 days
    expect(lab('2026-06-19'), '端午');
    expect(lab('2026-09-25'), '中秋');
    expect(lab('2026-04-05'), '清明');
    expect(lunarOf('2027-02-06')!.yearMonth, '丁未年正月');
    expect(lunarOf('2026-12-10')!.ganzhi, '丙午');
    expect(lunarMonthLine(2027, 1), '2027 · 丁未年正月'); // February: the season header's line
    expect(lunarMonthLine(2026, 11), '2026 · 丙午年冬月');
    expect(lunarMonthLine(2027, 0), '2027 · 丙午年腊月'); // January 2027 is still the lunar year 丙午
    expect(cnMonthTitle(11), '十二月');
  });

  test('节气 within minutes of midnight in Beijing land on the official day', () {
    expect(lab('2014-03-06'), '惊蛰');
    expect(lab('2014-03-05'), isNot('惊蛰'));
    expect(lab('2051-03-20'), '春分');
  });

  test('outside the table: nothing, never a wrong label', () {
    expect(lunarOf('1999-02-15'), isNull);
    expect(lunarOf('2101-03-01'), isNull);
    expect(lunarLabel('2101-03-01'), isNull);
  });

  Future<void> openDays(WidgetTester t) async {
    final now0 = DateTime.now().millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'lightly:v1': jsonEncode({
        'v': 1, 'onboarded': true, 'lang': 'zh',
        'profile': {'fastedBefore': true, 'safety': false}, 'planId': '16', 'customH': 16,
        'place': {'key': 'here', 'lat': 31.2, 'lon': 121.5}, 'cur': null,
        'fasts': [{'id': 'a', 'start': now0 - 2 * D - 17 * H, 'end': now0 - 2 * D - H, 'goalH': 16, 'plan': '16'}],
        'startedAt': now0 - 80 * D, 'flex': {'bank': 1, 'used': <String>[]},
      })
    });
    deviceZoneName = 'Europe/Oslo';
    final s = Store();
    await s.load();
    await t.binding.setSurfaceSize(const Size(360, 780));
    await t.pumpWidget(App(store: s));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.tap(find.byKey(const ValueKey('tab1')));
    for (var i = 0; i < 15; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('轻伴 writes the 农历 under each date, and the cell stays a 44 pt target', (t) async {
    editionOverride = Edition.china;
    addTearDown(() => editionOverride = null);
    await openDays(t);
    final now = DateTime.now();
    final dim = DateTime(now.year, now.month + 1, 0).day;
    expect(find.byKey(const ValueKey('lunar')), findsNWidgets(dim));
    final k = dayKey(now.millisecondsSinceEpoch);
    final cell = find.byKey(ValueKey('day-$k'));
    expect(find.descendant(of: cell, matching: find.text(lunarLabel(k)!.text)), findsOneWidget);
    expect(t.getSize(cell).height, greaterThanOrEqualTo(44));
    // the label sits under the disc, inside the cell, and is read out with the date
    final lr = t.getRect(find.descendant(of: cell, matching: find.byKey(const ValueKey('lunar'))));
    expect(t.getRect(cell).contains(lr.bottomCenter - const Offset(0, .5)), isTrue);
    expect(t.getSemantics(cell).label, contains(lunarLabel(k)!.red ? lunarLabel(k)!.text : '农历'));
    // the header: the month in 宋体 (Tengbo: "就是没有这个颜色而已"), and since 0.317.0, where the chosen day stands large
    // beside it, that day's own 农历 under it (「丙午年 · 冬月十八」); a festival or 节气 is added in seal red
    expect((t.widget<Text>(find.byKey(const ValueKey('calTitle')))).data, cnMonthTitle(now.month - 1));
    final lu = lunarOf(k)!, ll = lunarLabel(k)!;
    expect((t.widget<Text>(find.byKey(const ValueKey('calLunar')))).textSpan!.toPlainText(), '${lu.ganzhi}年 · ${lu.name}${ll.red ? ' · ${ll.text}' : ''}');
  });

  testWidgets('Bluemoon has no 农历 in its calendar, also in 中文', (t) async {
    await openDays(t);
    expect(find.byKey(const ValueKey('lunar')), findsNothing);
    expect(find.byKey(const ValueKey('calLunar')), findsNothing);
    expect(find.textContaining('农历'), findsNothing);
    expect(t.getSize(find.byKey(ValueKey('day-${dayKey(DateTime.now().millisecondsSinceEpoch)}'))).height, greaterThanOrEqualTo(44), reason: 'a day is still a full tap target');
  });
}
