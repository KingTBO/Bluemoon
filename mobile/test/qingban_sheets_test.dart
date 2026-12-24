// 轻伴's two sheets behind Today's pills (0.309.0; Tengbo, 2026-12-24, with 你的计划 and 月亮和太阳 on his phone: "内容都很好
// 但你觉得还有什么提升的必要或者点吗？优化一下？"; from three ways on real pages he picked the one that changes the colours
// and says each thing once). They stood in the phone's grey-white with yellow over the season's paper. Now they wear the
// page's colours as 身体此刻 does; a plan's row says its name, when it is done and its two numbers, once, the chosen row
// is tinted with a filled mark and Done is a solid button; and the sunrise and sunset are a picture of the day. Bluemoon
// has both sheets too since 0.311.0, in English and in the phone's own colours (it has no season's paper).
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/ui/day_arc.dart';
import 'package:fasting_app/ui/sheet.dart';
import 'package:fasting_app/ui/spring_look.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'qingban_today_test.dart' show openFast, k, step, words;

const shangqiu = Place('here', lat: 34.41, lon: 115.65);
const svalbard = Place('here', lat: 78.22, lon: 15.65);

Color frame(WidgetTester t) => ((t.widget<Container>(k('sheetFrame')).decoration as BoxDecoration).color)!;
BoxDecoration box(WidgetTester t, Finder f) => t.widget<Container>(f).decoration! as BoxDecoration;
BoxDecoration button(WidgetTester t, String key) => box(t, find.descendant(of: k(key), matching: find.byType(Container)).first);

// the card itself, inside the 16 points the sheet keeps at its sides
Rect dayCard(WidgetTester t) => t.getRect(find.descendant(of: k('skyDay'), matching: find.byType(DecoratedBox)).first);
// in the sheet only: Today stands behind it with words of its own
Finder inSheet(Finder f) => find.descendant(of: k('sheetFrame'), matching: f);

Future<void> open(WidgetTester t, String pill) async {
  await t.tap(k(pill));
  await step(t, 800);
}

// More plans stays as it was left for the next time the sheet opens (also from one test to the next), so open it only
// when it is shut
Future<void> more(WidgetTester t) async {
  if (find.text('自定义').evaluate().isEmpty) await t.tap(find.text('更多计划'));
  await step(t, 600);
}

void main() {
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
  });

  group('你的计划', () {
    testWidgets('on the season\'s paper by day it is paper: each row says its name, when it is done and its numbers, once', (t) async {
      await openFast(t, at: DateTime(2027, 1, 10, 12, 0)); // 13.2 hours into 16: started 22:48, done 14:48
      await open(t, 'navPlan');
      expect(find.text('你的计划'), findsOneWidget);
      expect(frame(t), const Color(0xFFFBF6EC), reason: 'the paper, as 身体此刻 has it, and not the phone\'s grey-white');
      // once: no words for the hours and no bar, the two numbers say it; the line is when it is done, in Today's word
      expect(inSheet(find.textContaining('断食')), findsNothing);
      expect(inSheet(find.textContaining('，到')), findsNothing);
      expect(find.text('已达成'), findsOneWidget, reason: '13 hours are behind her');
      expect(find.text('完成 14:48'), findsOneWidget);
      expect(find.text('完成 16:48'), findsOneWidget);
      expect(find.text('完成 18:48'), findsOneWidget);
      for (final n in ['13+11', '16+8', '18+6', '20+4']) {
        expect(find.text(n), findsOneWidget);
      }
      // the chosen row: tinted, with a filled seal-red mark; the others an empty ring
      expect(find.descendant(of: k('planChosen'), matching: find.text('经典')), findsOneWidget);
      expect(t.widget<Container>(k('planChosen')).color, isNotNull);
      expect(box(t, k('planMarkOn')).color, SpringColors.seal);
      for (final id in ['13', '18', '20']) {
        expect(box(t, k('planMarkOff$id')).border, isNotNull);
        expect(box(t, k('planMarkOff$id')).color, isNull);
      }
      // Done is a solid ink button, not a grey one that looks switched off
      expect(button(t, 'planDone').color, const Color(0xFF2A221C));
      expect(t.getSize(k('planDone')).height, greaterThanOrEqualTo(52));
      expect(t.takeException(), isNull);
    });

    testWidgets('a tap on another row chooses it: the tint and the mark move, and the fast takes the new goal', (t) async {
      final s = await openFast(t, at: DateTime(2027, 1, 10, 12, 0));
      await open(t, 'navPlan');
      await t.tap(find.text('稳健'));
      await step(t, 600);
      expect(s.cur!.goalH, 18);
      expect(find.descendant(of: k('planChosen'), matching: find.text('稳健')), findsOneWidget);
      expect(k('planMarkOn'), findsOneWidget);
      expect(k('planMarkOff16'), findsOneWidget);
      await t.tap(k('planDone'));
      await step(t, 800);
      expect(find.text('你的计划'), findsNothing);
      await t.pump(const Duration(seconds: 6)); // the save's own quiet timers (backup, notifications)
    });

    testWidgets('on the season\'s ink night it is the warm ink, with the night\'s seal red', (t) async {
      await openFast(t, at: DateTime(2027, 1, 10, 22, 0));
      await open(t, 'navPlan');
      expect(frame(t), SpringColors.nightPaper);
      expect(box(t, k('planMarkOn')).color, SpringColors.nightSeal);
      expect(button(t, 'planDone').color, SpringColors.nightInk);
      expect(t.takeException(), isNull);
    });

    testWidgets('on an everyday page the sheet is the phone\'s own, with ink where the yellow was', (t) async {
      await openFast(t, at: DateTime(2027, 1, 10, 22, 0), season: false);
      await open(t, 'navPlan');
      final pal = Palette.of(t.element(find.text('你的计划')));
      expect(frame(t), pal.bg);
      expect(box(t, k('planMarkOn')).color, pal.label, reason: 'ink, not the yellow tick');
      expect(button(t, 'planDone').color, pal.label);
      expect(inSheet(find.textContaining('断食')), findsNothing);
      // the rows under More plans are the same rows: the long ones and Custom keep their own lines and can be chosen
      await more(t);
      expect(k('planMarkOffcustom'), findsOneWidget);
      expect(find.textContaining('小时之间'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('in Care mode a plan that is not offered carries no ring: it cannot be chosen', (t) async {
      await openFast(t, at: DateTime(2027, 1, 10, 12, 0), care: true, inH: 5, goal: 16);
      await open(t, 'navPlan');
      await more(t);
      expect(k('planMarkNone24'), findsOneWidget);
      expect(box(t, k('planMarkNone24')).border, isNull);
      expect(t.takeException(), isNull);
    });

    testWidgets('narrow and wide phones: nothing overflows, the rows keep 16 points at the sides and 64 in height', (t) async {
      for (final size in const [Size(360, 780), Size(430, 932)]) {
        await openFast(t, at: DateTime(2027, 1, 10, 22, 0), size: size);
        await open(t, 'navPlan');
        final row = t.getRect(k('planChosen'));
        expect(row.left, 16);
        expect(row.right, size.width - 16);
        expect(row.height, greaterThanOrEqualTo(64));
        expect(t.getRect(k('planMarkOn')).right, lessThanOrEqualTo(size.width - 32));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('Bluemoon has the sheet too (0.311.0), in English and the phone\'s own colours', (t) async {
      final s = await openFast(t, at: DateTime(2027, 1, 10, 22, 0), china: false, season: false); // 13.2 h into 16: done 00:48
      await open(t, 'navPlan');
      expect(find.text('Your plan'), findsOneWidget);
      expect(frame(t), Palette.of(t.element(find.text('Your plan'))).bg, reason: 'no paper in Bluemoon');
      // each row says its name, when it is done and its two numbers, once
      expect(inSheet(find.textContaining('Fast 16 hours')), findsNothing);
      expect(find.text('Reached'), findsOneWidget, reason: '13 hours are behind them');
      for (final w in ['Sunrise', 'Classic', 'Steady', 'Warrior', 'Finish 00:48', 'Finish 02:48', 'Finish 04:48']) {
        expect(inSheet(find.text(w)), findsOneWidget, reason: w);
      }
      // (More plans may stand open from the test before, and Custom then shows 16:8 as well)
      for (final n in ['13:11', '16:8', '18:6', '20:4']) {
        expect(inSheet(find.text(n)), findsWidgets, reason: n);
      }
      expect(find.descendant(of: k('planChosen'), matching: find.text('Classic')), findsOneWidget);
      expect(k('planMarkOn'), findsOneWidget);
      for (final id in ['13', '18', '20']) {
        expect(box(t, k('planMarkOff$id')).border, isNotNull);
      }
      expect(t.getSize(k('planDone')).height, greaterThanOrEqualTo(52));
      expect(find.descendant(of: k('planDone'), matching: find.text('Done')), findsOneWidget);
      // a tap on another row chooses it
      await t.tap(find.text('Steady'));
      await step(t, 600);
      expect(s.cur!.goalH, 18);
      expect(find.descendant(of: k('planChosen'), matching: find.text('Steady')), findsOneWidget);
      await t.ensureVisible(k('planDone'));
      await step(t, 300);
      await t.tap(k('planDone'));
      await step(t, 800);
      expect(find.text('Your plan'), findsNothing);
      await t.pump(const Duration(seconds: 6)); // the save's own quiet timers
      expect(t.takeException(), isNull);
    });
  });

  group('月亮和太阳', () {
    test('the picture of the day: the sun goes along its arc by the clock, over the horizon by day and under it by night', () {
      expect(dayArcAt(7, 17, 7), (up: true, t: 0.0));
      expect(dayArcAt(7, 17, 12), (up: true, t: .5));
      expect(dayArcAt(7, 17, 17), (up: true, t: 1.0));
      final late = dayArcAt(7, 17, 0), early = dayArcAt(7, 17, 6.5);
      expect(late.up, false);
      expect(late.t, closeTo(.5, 1e-9), reason: 'midnight is the middle of this night');
      expect(early.up, false);
      expect(early.t, greaterThan(.9));
      // sunrise on the left, sunset on the right (as on setup's compass: south on top, east to the left)
      const w = 329.0;
      expect(DayArc.spot(w, 7, 17, 7).dx, closeTo(DayArc.inset, .01));
      expect(DayArc.spot(w, 7, 17, 17).dx, closeTo(w - DayArc.inset, .01));
      expect(DayArc.spot(w, 7, 17, 12), offsetMoreOrLessEquals(const Offset(w / 2, DayArc.top), epsilon: .01));
      // by night it comes back from the right under the horizon, and never leaves the picture
      expect(DayArc.spot(w, 7, 17, 18).dx, greaterThan(w / 2));
      expect(DayArc.spot(w, 7, 17, 6).dx, lessThan(w / 2));
      for (var h = 0.0; h < 24; h += .25) {
        final p = DayArc.spot(w, 7, 17, h), up = h >= 7 && h <= 17;
        expect(up ? p.dy <= DayArc.ground + 1e-9 : p.dy >= DayArc.ground - 1e-9, isTrue, reason: '$h');
        expect(p.dy, inInclusiveRange(DayArc.top - .01, DayArc.ground + DayArc.deep + .01));
        expect(p.dx, inInclusiveRange(DayArc.inset - .01, w - DayArc.inset + .01));
      }
      // a place where the day is over midnight on its clock
      expect(dayArcAt(22, 4, 1).up, true);
      expect(dayArcAt(22, 4, 12).up, false);
    });

    // The tests' clock is Oslo's, so 商丘's sun is up in Oslo's small hours (about 00:24 to 10:10 on this day).
    testWidgets('by day: the same line, then the day\'s arc with the sun on it, the two times at its feet and how long the day is', (t) async {
      await openFast(t, at: DateTime(2027, 1, 10, 3, 0), place: shangqiu);
      await open(t, 'navSky');
      expect(find.text('月亮和太阳'), findsOneWidget);
      expect(find.text('顶部写的是商丘下一次日出或日落的时间，不是你的断食时间。'), findsOneWidget);
      expect(frame(t), const Color(0xFFFBF6EC));
      expect(find.byType(ValueRow), findsNothing, reason: 'the two rows of clock times became the picture');
      final arc = t.widget<DayArc>(k('skyArc'));
      expect(dayArcAt(arc.rise, arc.set, arc.hour).up, true);
      expect(arc.sun, SpringColors.seal);
      final rise = words(t, 'skyRise'), set = words(t, 'skySet');
      expect(rise, matches(RegExp(r'^\d\d:\d\d$')));
      expect(set, matches(RegExp(r'^\d\d:\d\d$')));
      int mins(String c) => int.parse(c.substring(0, 2)) * 60 + int.parse(c.substring(3));
      final len = mins(set) - mins(rise);
      expect(len, inInclusiveRange(9 * 60 + 30, 10 * 60 + 30), reason: '商丘 in January');
      expect(words(t, 'skyLen'), '白天 ${len ~/ 60} 小时${len % 60 > 0 ? ' ${len % 60} 分' : ''}', reason: 'the three numbers agree to the minute');
      // sunrise under the left end, sunset under the right; the card keeps the sheet's 16 points
      final card = dayCard(t);
      expect(card.left, 16);
      expect(card.right, 393 - 16);
      expect(t.getRect(k('skyRise')).left, card.left + 16);
      expect(t.getRect(k('skySet')).right, card.right - 16);
      // the length stands inside the arc, over the horizon, in the middle
      final lenAt = t.getRect(k('skyLen')), arcAt = t.getRect(k('skyArc'));
      expect(lenAt.center.dx, closeTo(arcAt.center.dx, .5));
      expect(lenAt.bottom, lessThan(arcAt.top + DayArc.ground));
      expect(lenAt.top, greaterThan(arcAt.top + DayArc.top + 20));
      expect(t.takeException(), isNull);
    });

    testWidgets('by night the sun is under the horizon, and on an everyday page the sheet is the phone\'s own', (t) async {
      await openFast(t, at: DateTime(2027, 1, 10, 22, 0), season: false, place: shangqiu);
      await open(t, 'navSky');
      final arc = t.widget<DayArc>(k('skyArc')), pal = Palette.of(t.element(find.text('月亮和太阳')));
      expect(dayArcAt(arc.rise, arc.set, arc.hour).up, false);
      expect(DayArc.spot(300, arc.rise, arc.set, arc.hour).dy, greaterThan(DayArc.ground));
      expect(frame(t), pal.bg);
      expect(arc.card, pal.card);
      expect(t.takeException(), isNull);
    });

    testWidgets('where the sun does not rise there is no arc to draw: the two rows stand, with a dash', (t) async {
      await openFast(t, at: DateTime(2027, 1, 10, 12, 0), place: svalbard);
      await open(t, 'navSky');
      expect(k('skyArc'), findsNothing);
      expect(find.byType(ValueRow), findsNWidgets(2));
      expect(find.text('–'), findsNWidgets(2));
      expect(t.takeException(), isNull);
    });

    testWidgets('narrow and wide phones, and the night\'s paper: nothing overflows', (t) async {
      for (final size in const [Size(360, 780), Size(430, 932)]) {
        await openFast(t, at: DateTime(2027, 1, 10, 22, 0), size: size, place: shangqiu);
        await open(t, 'navSky');
        expect(frame(t), SpringColors.nightPaper);
        expect(t.widget<DayArc>(k('skyArc')).sun, SpringColors.nightSeal);
        expect(dayCard(t).left, 16);
        expect(dayCard(t).right, size.width - 16);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('Bluemoon has the picture of the day too (0.311.0), in English and the phone\'s own colours', (t) async {
      await openFast(t, at: DateTime(2027, 1, 10, 22, 0), china: false, season: false, place: shangqiu);
      await open(t, 'navSky');
      expect(find.text('Moon and sun'), findsOneWidget);
      expect(inSheet(find.textContaining('The top shows the next sunrise or sunset')), findsOneWidget);
      expect(inSheet(find.textContaining('It’s not your fast.')), findsOneWidget);
      expect(find.byType(ValueRow), findsNothing);
      final arc = t.widget<DayArc>(k('skyArc')), pal = Palette.of(t.element(find.text('Moon and sun')));
      expect(frame(t), pal.bg);
      expect(arc.card, pal.card);
      expect(inSheet(find.text('Sunrise')), findsOneWidget);
      expect(inSheet(find.text('Sunset')), findsOneWidget);
      final rise = words(t, 'skyRise'), set = words(t, 'skySet');
      int mins(String c) => int.parse(c.substring(0, 2)) * 60 + int.parse(c.substring(3));
      final len = mins(set) - mins(rise);
      expect(words(t, 'skyLen'), 'Daylight ${len ~/ 60} h${len % 60 > 0 ? ' ${len % 60} m' : ''}', reason: 'the three numbers agree to the minute');
      expect(t.takeException(), isNull);
    });
  });
}
