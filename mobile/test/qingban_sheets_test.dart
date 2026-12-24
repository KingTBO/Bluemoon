// 轻伴's two sheets behind Today's pills (0.309.0; Tengbo, 2026-12-24, with 你的计划 and 月亮和太阳 on his phone: "内容都很好
// 但你觉得还有什么提升的必要或者点吗？优化一下？"; from three ways on real pages he picked the one that changes the colours
// and says each thing once). They stood in the phone's grey-white with yellow over the season's paper. Now they wear the
// page's colours as 身体此刻 does; a plan's row says its name, when it is done and its two numbers, once, the chosen row
// is tinted with a filled mark and Done is a solid button; and the sunrise and sunset are a picture of the day. Bluemoon
// has both sheets too since 0.311.0, in English and in the phone's own colours (it has no season's paper).
// Since 0.313.0 轻伴's picture of the day is a ring of the 24 hours, gold by day and the night's blue by night; Bluemoon
// keeps the arc until it is given the ring (skyRingAll).
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/screens/today_sheets.dart' show skyRingAll;
import 'package:fasting_app/ui/day_arc.dart';
import 'package:fasting_app/ui/day_ring.dart';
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
    test('Bluemoon\'s arc (0.311.0): the sun goes along it by the clock, over the horizon by day and under it by night', () {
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

    test('the picture of the day: the 24 hours are one ring, noon on top, sunrise on the left and sunset on the right', () {
      expect(dayRingAt(7, 17, 12), (up: true, turn: 0.0));
      expect(dayRingAt(7, 17, 7).up, true);
      expect(dayRingAt(7, 17, 17).up, true);
      expect(dayRingAt(7, 17, 0), (up: false, turn: .5), reason: 'midnight is the middle of this night, at the foot');
      expect(dayRingAt(7, 17, 6.5).up, false);
      expect(dayRingAt(7, 17, 17.5).up, false);
      // by the clock: an hour is the same step all the way round, and the day goes with the clock's hands
      for (var h = 0.0; h < 24; h += .25) {
        expect(((dayRingAt(7, 17, h + .25).turn - dayRingAt(7, 17, h).turn) % 1 + 1) % 1, closeTo(.25 / 24, 1e-9), reason: '$h');
      }
      const mid = DayRing.size / 2;
      expect(DayRing.spot(7, 17, 12), offsetMoreOrLessEquals(const Offset(mid, mid - DayRing.radius), epsilon: .01));
      expect(DayRing.spot(7, 17, 0), offsetMoreOrLessEquals(const Offset(mid, mid + DayRing.radius), epsilon: .01));
      // sunrise on the left, sunset on the right (as on setup's compass: south on top, east to the left), at one height
      final up = DayRing.spot(7, 17, 7), down = DayRing.spot(7, 17, 17);
      expect(up.dx, lessThan(mid - 40));
      expect(down.dx, greaterThan(mid + 40));
      expect(up.dy, closeTo(down.dy, .01));
      expect(mid - up.dx, closeTo(down.dx - mid, .01));
      // a short day keeps to the top of the ring, a long one reaches under its middle
      expect(DayRing.spot(9, 15, 9).dy, lessThan(mid));
      expect(DayRing.spot(4, 22, 4).dy, greaterThan(mid));
      // the sun never leaves the ring, and the ring keeps inside its picture with room for the sun's glow
      for (var h = 0.0; h < 24; h += .25) {
        expect((DayRing.spot(7, 17, h) - const Offset(mid, mid)).distance, closeTo(DayRing.radius, 1e-6));
      }
      expect(DayRing.radius + DayRing.thick / 2, lessThan(mid));
      expect(DayRing.room, greaterThan(110), reason: 'room for how long the day is');
      // a place where the day is over midnight on its clock
      expect(dayRingAt(22, 4, 1), (up: true, turn: 0.0));
      expect(dayRingAt(22, 4, 12).up, false);
    });

    test('the ring is gold where the sun is up and the night\'s blue where it is not, and never a jump between them', () {
      double lum(Color c) => c.computeLuminance();
      for (final dark in [false, true]) {
        for (final paper in [false, true]) {
          Color at(double alt) => dayRingTint(alt, paper: paper, dark: dark);
          final night = at(-30), low = at(8), high = at(60), why = 'paper $paper, dark $dark';
          expect(at(-90), night, reason: why);
          expect(at(90), high, reason: why);
          // gold: more red than green than blue, and bright; paler the higher the sun stands
          for (final g in [low, high]) {
            expect(g.r, greaterThan(g.g), reason: why);
            expect(g.g, greaterThan(g.b + .2), reason: why);
          }
          expect(lum(high), greaterThan(lum(low)), reason: why);
          expect(lum(low), greaterThan(.35), reason: why);
          // the night is dark, and far from the gold
          expect(lum(night), lessThan(.06), reason: why);
          expect(lum(low) / (lum(night) + .05), greaterThan(4), reason: '$why: the day reads against the night');
          // no step: a tenth of a degree never moves a channel by more than a little
          for (var a = -20.0; a < 70; a += .1) {
            final x = at(a), y = at(a + .1);
            expect([(x.r - y.r).abs(), (x.g - y.g).abs(), (x.b - y.b).abs()].reduce((m, v) => v > m ? v : m), lessThan(.03), reason: '$why at $a');
          }
        }
      }
      // an everyday night is blue (the season's is ink), and a phone in dark mode gets a lighter blue so it shows on the card
      final blue = dayRingTint(-30, paper: false, dark: false), blueDark = dayRingTint(-30, paper: false, dark: true);
      expect(blue.b, greaterThan(blue.r + .1));
      expect(lum(blueDark), greaterThan(lum(blue)));
    });

    // The tests' clock is Oslo's, so 商丘's sun is up in Oslo's small hours (about 00:24 to 10:10 on this day).
    testWidgets('by day: the same line, then the ring with the sun on its gold, how long the day is inside it and the two times beside it', (t) async {
      await openFast(t, at: DateTime(2027, 1, 10, 3, 0), place: shangqiu);
      await open(t, 'navSky');
      expect(find.text('月亮和太阳'), findsOneWidget);
      expect(find.text('顶部写的是商丘下一次日出或日落的时间，不是你的断食时间。'), findsOneWidget);
      expect(frame(t), const Color(0xFFFBF6EC));
      expect(find.byType(ValueRow), findsNothing, reason: 'the two rows of clock times became the picture');
      final ring = t.widget<DayRing>(k('skyRing'));
      expect(dayRingAt(ring.rise, ring.set, ring.hour).up, true);
      expect(ring.sun, SpringColors.seal, reason: 'the season\'s red sun');
      final rise = words(t, 'skyRise'), set = words(t, 'skySet');
      expect(rise, matches(RegExp(r'^\d\d:\d\d$')));
      expect(set, matches(RegExp(r'^\d\d:\d\d$')));
      int mins(String c) => int.parse(c.substring(0, 2)) * 60 + int.parse(c.substring(3));
      final len = mins(set) - mins(rise);
      expect(len, inInclusiveRange(9 * 60 + 30, 10 * 60 + 30), reason: '商丘 in January');
      expect(words(t, 'skyLen'), '${len ~/ 60} 小时${len % 60 > 0 ? ' ${len % 60} 分' : ''}', reason: 'the three numbers agree to the minute');
      expect(inSheet(find.text('白天')), findsOneWidget);
      // the ring's colours: once round from the top, gold on top (the middle of the day), the season's ink at the foot
      expect(ring.tints.length, 97);
      expect(ring.tints.first, ring.tints.last);
      expect(ring.tints.first.computeLuminance(), greaterThan(.35));
      expect(ring.tints[48].computeLuminance(), lessThan(.06));
      // gold exactly where the sun is up: the colour at the two marks is in between, the quarter-hours well inside the day are gold
      final day = len / 60;
      for (var i = 0; i <= 96; i++) {
        final off = (i <= 48 ? i : 96 - i) * 24 / 96; // hours from the middle of the day
        if (off < day / 2 - 1) expect(ring.tints[i].computeLuminance(), greaterThan(.3), reason: 'step $i is day');
        if (off > day / 2 + 1) expect(ring.tints[i].computeLuminance(), lessThan(.12), reason: 'step $i is night');
      }
      // sunrise on the left, sunset on the right, the ring in the middle; the card keeps the sheet's 16 points
      final card = dayCard(t), at = t.getRect(k('skyRing'));
      expect(card.left, 16);
      expect(card.right, 393 - 16);
      expect(t.getRect(k('skyRise')).left, card.left + 16);
      expect(t.getRect(k('skySet')).right, card.right - 16);
      expect(at.center.dx, closeTo(card.center.dx, .5));
      expect(at.size, const Size(DayRing.size, DayRing.size));
      // (the tests' square letters are wider than the phone's, so here the times fill their side to the ring)
      expect(t.getRect(k('skyRise')).right, lessThanOrEqualTo(at.left));
      expect(t.getRect(k('skySet')).left, greaterThanOrEqualTo(at.right));
      expect(t.getRect(k('skyRise')).center.dy, closeTo(t.getRect(k('skySet')).center.dy, .5));
      // how long the day is stands in the middle of the ring, clear of its inner edge
      final lenAt = t.getRect(k('skyLen')), white = t.getRect(inSheet(find.text('白天')));
      expect(lenAt.center.dx, closeTo(at.center.dx, .5));
      expect(white.bottom, lessThanOrEqualTo(lenAt.top + .5));
      for (final c in [lenAt.topLeft, lenAt.topRight, lenAt.bottomLeft, lenAt.bottomRight, white.topLeft, white.topRight]) {
        expect((c - at.center).distance, lessThan(DayRing.room / 2 - 4), reason: 'inside the ring');
      }
      // in the season the numbers are in Song, as Today's are
      expect(t.widget<Text>(k('skyLen')).style!.fontFamily, 'QingbanSong');
      expect(t.widget<Text>(k('skyRise')).style!.fontFamily, 'QingbanSong');
      expect(t.takeException(), isNull);
    });

    testWidgets('by night the sun is a ring on the night\'s blue, and on an everyday page the sheet is the phone\'s own', (t) async {
      await openFast(t, at: DateTime(2027, 1, 10, 22, 0), season: false, place: shangqiu);
      await open(t, 'navSky');
      final ring = t.widget<DayRing>(k('skyRing')), pal = Palette.of(t.element(find.text('月亮和太阳')));
      final now = dayRingAt(ring.rise, ring.set, ring.hour);
      expect(now.up, false);
      expect(DayRing.spot(ring.rise, ring.set, ring.hour).dy, greaterThan(DayRing.size / 2), reason: 'in the lower half, where the night is');
      expect(frame(t), pal.bg);
      expect(ring.card, pal.card);
      // an everyday page: gold and the night's blue, the phone's own font
      final foot = ring.tints[48];
      expect(foot.b, greaterThan(foot.r + .1));
      expect(ring.tints.first.r, greaterThan(ring.tints.first.b + .3));
      expect(t.widget<Text>(k('skyLen')).style!.fontFamily, isNull);
      expect(t.takeException(), isNull);
    });

    testWidgets('where the sun does not rise there is no day to draw: the two rows stand, with a dash', (t) async {
      await openFast(t, at: DateTime(2027, 1, 10, 12, 0), place: svalbard);
      await open(t, 'navSky');
      expect(k('skyRing'), findsNothing);
      expect(find.byType(ValueRow), findsNWidgets(2));
      expect(find.text('–'), findsNWidgets(2));
      expect(t.takeException(), isNull);
    });

    testWidgets('narrow, wide and short phones, and the night\'s paper: nothing overflows', (t) async {
      for (final size in const [Size(360, 780), Size(430, 932), Size(375, 667)]) {
        await openFast(t, at: DateTime(2027, 1, 10, 22, 0), size: size, place: shangqiu);
        await open(t, 'navSky');
        expect(frame(t), SpringColors.nightPaper);
        final ring = t.widget<DayRing>(k('skyRing'));
        expect(ring.rim, SpringColors.nightSeal);
        expect(ring.tints[48], dayRingTint(-60, paper: true, dark: true));
        expect(dayCard(t).left, 16);
        expect(dayCard(t).right, size.width - 16);
        // the two times keep clear of the ring and inside the card
        final at = t.getRect(k('skyRing'));
        expect(t.getRect(k('skyRise')).left, greaterThanOrEqualTo(dayCard(t).left + 16 - .5));
        expect(t.getRect(k('skyRise')).right, lessThanOrEqualTo(at.left));
        expect(t.getRect(k('skySet')).left, greaterThanOrEqualTo(at.right));
        expect(t.getRect(k('skySet')).right, lessThanOrEqualTo(dayCard(t).right - 16 + .5));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('it stands still: nothing in the sheet moves once it is open', (t) async {
      await openFast(t, at: DateTime(2027, 1, 10, 22, 0), season: false, place: shangqiu);
      await open(t, 'navSky');
      final before = t.widget<DayRing>(k('skyRing'));
      await step(t, 3000);
      final after = t.widget<DayRing>(k('skyRing'));
      expect(after.tints, before.tints);
      expect(DayRing.spot(after.rise, after.set, after.hour), offsetMoreOrLessEquals(DayRing.spot(before.rise, before.set, before.hour), epsilon: .2));
      expect(find.descendant(of: k('skyDay'), matching: find.byWidgetPredicate((w) => w is AnimatedWidget || w is ImplicitlyAnimatedWidget)), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('Bluemoon has the picture of the day too (0.311.0), in English and the phone\'s own colours: the arc, until it is given the ring', (t) async {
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
    testWidgets('with the switch on Bluemoon gets the ring, in English', (t) async {
      skyRingAll = true;
      addTearDown(() => skyRingAll = false);
      await openFast(t, at: DateTime(2027, 1, 10, 22, 0), china: false, season: false, place: shangqiu);
      await open(t, 'navSky');
      expect(find.text('Moon and sun'), findsOneWidget);
      expect(k('skyArc'), findsNothing);
      final ring = t.widget<DayRing>(k('skyRing')), pal = Palette.of(t.element(find.text('Moon and sun')));
      expect(ring.card, pal.card);
      expect(ring.tints[48].b, greaterThan(ring.tints[48].r + .1), reason: 'the night\'s blue');
      for (final w in ['Sunrise', 'Sunset', 'Daylight']) {
        expect(inSheet(find.text(w)), findsOneWidget, reason: w);
      }
      final rise = words(t, 'skyRise'), set = words(t, 'skySet');
      int mins(String c) => int.parse(c.substring(0, 2)) * 60 + int.parse(c.substring(3));
      final len = mins(set) - mins(rise);
      expect(words(t, 'skyLen'), '${len ~/ 60} h${len % 60 > 0 ? ' ${len % 60} m' : ''}', reason: 'the three numbers agree to the minute');
      expect(t.widget<Text>(k('skyLen')).style!.fontFamily, isNull, reason: 'Bluemoon\'s own font, from the theme');
      final at = t.getRect(k('skyRing'));
      expect(t.getRect(k('skyRise')).right, lessThanOrEqualTo(at.left));
      expect(t.getRect(k('skySet')).left, greaterThanOrEqualTo(at.right));
      expect(t.takeException(), isNull);
    });
  });
}
