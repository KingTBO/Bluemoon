// Edit fast and Add a fast, on one arc (0.327.0; Tengbo, 2026-12-27, of the sheet with three rows and a wheel: "这个UI
// window … 和我们整个app的布局完全不一样了 … 我们现在选择时间都是用弧尺 … 这个UI 有三个数据 可不可能merge成一个弧尺来做", and
// from two ways he could slide with a finger picked "乙 一条弧，左开始右结束"): the start stands over the arc's left
// mark and the end over its right one, the total under the middle, the goal is one line with a step down and a step
// up, Save is ink and Delete one quiet line at the foot.
//
// Its limits, held here: the left half moves only the start and the right half only the end; no time that has not
// come; the end stays after the start and the fast no longer than 72 hours; a step is one minute (0.329.0; it was five:
// "很多时候我是20:39 断食 这个我就选不了了") and a time that is not touched keeps its own second; the goal stays between
// 1 and 36 hours; with Reduce Motion nothing glides.
//
// "When did you start?" (0.329.0; "还有这个也是一样的") is the same arc with the start alone: its group is at the foot.
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/screens/today_sheets.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/sheet.dart';
import 'package:fasting_app/ui/span_arc.dart';
import 'package:fasting_app/ui/spring_look.dart' show SpringColors;
import 'package:fasting_app/ui/theme.dart';
import 'package:fasting_app/ui/wheel.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show CustomSemanticsAction, SemanticsAction;
import 'package:flutter_test/flutter_test.dart';

import 'days_test.dart' as bm show openDays, fast, now0;
import 'me_test.dart' show step, k, r;
import 'qingban_days_test.dart' as qb show openDays;
import 'qingban_today_test.dart' as td show openFast;

const min = 60000;

SpanArcState arc(WidgetTester t) => t.state<SpanArcState>(k('fsArc'));
String said(WidgetTester t, String key) => t.widget<Text>(find.descendant(of: k(key), matching: find.byType(Text)).last).data!;
String total(WidgetTester t) => t.widget<Text>(k('fsT')).textSpan!.toPlainText();
String goal(WidgetTester t) => t.widget<Text>(k('fsGoal')).textSpan!.toPlainText();

/// A point on the arc's left or right half, beside its mark.
Offset half(WidgetTester t, int i) {
  final b = r(t, 'fsArc');
  return Offset(b.left + b.width * (i == 0 ? .25 : .75), b.top + 60);
}

/// Slides a half of the arc by [dx] points, slowly, so no flick carries it on.
Future<void> slide(WidgetTester t, int i, double dx) async {
  await t.timedDragFrom(half(t, i), Offset(dx, 0), const Duration(milliseconds: 1600));
  await step(t, 1200);
}

Future<void> flick(WidgetTester t, int i, double dx) async {
  await t.flingFrom(half(t, i), Offset(dx, 0), 2600);
  await step(t, 1200);
}

/// Bluemoon's sheet for the fast "a": it began on the 13th at 20:30 and ended yesterday at 13:00, and now is 14:00.
Future<Store> open(WidgetTester t, {String lang = 'en', Size size = const Size(393, 852), List<Map<String, dynamic>>? fasts, String id = 'a'}) async {
  final s = await bm.openDays(t, lang: lang, size: size, fasts: fasts);
  fastSheet(t.element(k('tab1')), s, s.fasts.firstWhere((f) => f.id == id));
  await step(t, 900);
  return s;
}

void main() {
  tearDown(() => editionOverride = null);

  group('one arc', () {
    testWidgets('the start over its left mark, the end over its right one, the total under the middle', (t) async {
      await open(t);
      expect(find.text('Edit fast'), findsOneWidget);
      expect(said(t, 'fsS'), 'Dec 13, 20:30');
      expect(said(t, 'fsE'), 'Yesterday, 13:00');
      expect(total(t), '16 h 30 m');
      expect(goal(t), 'Goal 16 h');
      expect(k('fsReached'), findsOneWidget, reason: 'it reached its goal');
      // said once: no line under the title, no rows, no wheel
      expect(find.textContaining('Fix a start'), findsNothing);
      expect(find.byType(DateTimeWheel), findsNothing);
      expect(find.byType(PkField), findsNothing);
      expect(find.text('Total'), findsNothing);
      // each time is centred over its mark, a quarter of the width from the middle, and the total under the middle
      final b = r(t, 'fsArc');
      for (final (i, key) in ['fsS', 'fsE'].indexed) {
        expect((r(t, key).center.dx - (b.left + b.width * (i == 0 ? .25 : .75))).abs(), lessThan(.6), reason: key);
        expect(r(t, key).bottom, lessThanOrEqualTo(b.top + 4), reason: '$key stands over the arc');
      }
      expect((r(t, 'fsT').center.dx - b.center.dx).abs(), lessThan(.6));
      expect((r(t, 'fsT').center.dy - (b.top + SpanArc.childAt)).abs(), lessThan(1));
      expect(t.takeException(), isNull);
    });

    testWidgets('the left half moves the start and only the start', (t) async {
      final s = await open(t);
      final f = s.fasts.firstWhere((x) => x.id == 'a');
      await slide(t, 0, 140); // the scale goes right under the mark: an earlier time
      final a = arc(t);
      expect(a.widget.end, f.end, reason: 'the end did not move');
      expect(a.widget.start, lessThan(f.start));
      expect(a.widget.start % (SpanArc.step * min), 0, reason: 'on a whole minute');
      // a point of sliding is as many minutes as the scale has there, less the points it took to begin
      final went = (f.start - a.widget.start) / min;
      expect(went, inInclusiveRange(100 * a.perPx, 140 * a.perPx + SpanArc.step));
      expect(total(t), isNot('16 h 30 m'));
      expect(said(t, 'fsE'), 'Yesterday, 13:00');
      expect(a.pos(0) * min, a.widget.start, reason: 'the scale came to rest on the time it says');
    });

    testWidgets('the right half moves the end and only the end, and the check goes when the goal is not reached', (t) async {
      final s = await open(t);
      final f = s.fasts.firstWhere((x) => x.id == 'a');
      await slide(t, 1, 120); // an earlier end: twice, for half an hour and more
      await slide(t, 1, 120);
      final a = arc(t);
      expect(a.widget.start, f.start);
      expect(a.widget.end, lessThan(f.end!));
      expect(a.widget.end! % min, 0);
      expect((a.widget.end! - a.widget.start) / H, lessThan(16));
      expect(k('fsReached'), findsNothing, reason: 'under its goal now: no mark, and nothing in its place');
      expect(said(t, 'fsS'), 'Dec 13, 20:30');
    });

    testWidgets('a tap beside a mark is one step that way', (t) async {
      final s = await open(t);
      final f = s.fasts.firstWhere((x) => x.id == 'a');
      await t.tapAt(half(t, 1) + const Offset(40, 0));
      await step(t, 600);
      expect(arc(t).widget.end, f.end! + SpanArc.step * min);
      await t.tapAt(half(t, 0) - const Offset(40, 0));
      await step(t, 600);
      expect(arc(t).widget.start, f.start - SpanArc.step * min);
      // on the mark itself nothing moves
      await t.tapAt(half(t, 0));
      await step(t, 600);
      expect(arc(t).widget.start, f.start - SpanArc.step * min);
    });
  });

  group('what a time may be', () {
    testWidgets('never a time that has not come', (t) async {
      await open(t);
      for (var i = 0; i < 6; i++) {
        await flick(t, 1, -300);
      }
      final a = arc(t), now = Now.ms();
      expect(a.widget.end, lessThanOrEqualTo(now));
      expect(a.widget.end, now - now % min, reason: 'the minute it is now');
      expect(said(t, 'fsE'), 'Today, 14:00');
    });

    testWidgets('the end stays after the start, and the start a step before it', (t) async {
      final s = await open(t);
      final f = s.fasts.firstWhere((x) => x.id == 'a');
      for (var i = 0; i < 6; i++) {
        await flick(t, 0, -300); // later and later
      }
      expect(arc(t).widget.start, f.end! - SpanArc.step * min);
      expect(total(t), '1 m');
      for (var i = 0; i < 4; i++) {
        await flick(t, 1, 300); // the end, earlier and earlier
      }
      expect(arc(t).widget.end, greaterThan(arc(t).widget.start));
    });

    testWidgets('no fast longer than 72 hours', (t) async {
      final s = await open(t);
      final f = s.fasts.firstWhere((x) => x.id == 'a');
      for (var i = 0; i < 24; i++) {
        await flick(t, 0, 300); // earlier and earlier
      }
      expect(arc(t).widget.start, f.end! - 72 * H);
      expect(total(t), '72 h');
      await t.ensureVisible(k('fsSave'));
      await t.pump();
      await t.tap(k('fsSave'));
      await step(t, 800);
      // the days before it had fasts of their own, so this one may not lie over them
      expect(find.text('That overlaps another fast.'), findsOneWidget);
      await step(t, 3000);
    });

    testWidgets('a time that is not touched keeps its own minute', (t) async {
      final odd = bm.fast('a', 1, 16.5)
        ..['start'] = bm.now0 - D - H - (16.5 * H).round() + 9 * min + 40000
        ..['end'] = bm.now0 - D - H + 4 * min + 5000;
      final s = await open(t, fasts: [odd]);
      final f = s.fasts.single;
      expect(said(t, 'fsS'), 'Dec 13, 20:39');
      await slide(t, 1, -60); // only the end, some minutes later
      await t.ensureVisible(k('fsSave'));
      await t.pump();
      await t.tap(k('fsSave'));
      await step(t, 800);
      final g = s.fasts.single;
      expect(g.start, f.start, reason: 'to the second');
      expect(g.end, greaterThan(f.end!));
      expect(g.end! % (SpanArc.step * min), 0, reason: 'the one that moved rests on a whole minute');
      await step(t, 3000);
    });
  });

  group('the goal', () {
    testWidgets('one hour at a time, saved with the fast', (t) async {
      final s = await open(t);
      for (final key in ['fsGless', 'fsGmore']) {
        expect(r(t, key).width, greaterThanOrEqualTo(44), reason: key);
        expect(r(t, key).height, greaterThanOrEqualTo(44), reason: key);
      }
      await t.tap(k('fsGmore'));
      await t.pump();
      expect(goal(t), 'Goal 17 h');
      expect(k('fsReached'), findsNothing, reason: '16 h 30 m is under 17 hours');
      await t.tap(k('fsGmore'));
      await t.pump();
      await t.ensureVisible(k('fsSave'));
      await t.pump();
      await t.tap(k('fsSave'));
      await step(t, 800);
      expect(s.fasts.firstWhere((f) => f.id == 'a').goalH, 18);
      await step(t, 3000);
    });

    testWidgets('never under an hour and never over 36', (t) async {
      await open(t);
      for (var i = 0; i < 40; i++) {
        await t.tap(k('fsGmore'));
      }
      await t.pump();
      expect(goal(t), 'Goal 36 h');
      for (var i = 0; i < 40; i++) {
        await t.tap(k('fsGless'));
      }
      await t.pump();
      expect(goal(t), 'Goal 1 h');
      expect(k('fsReached'), findsOneWidget);
    });
  });

  group('the rest of the sheet', () {
    testWidgets('Save is ink and Delete one quiet line under it', (t) async {
      final s = await open(t);
      final pal = Palette.of(t.element(k('fsSave')));
      final box = t.widget<Container>(find.descendant(of: k('fsSave'), matching: find.byType(Container)).first).decoration! as BoxDecoration;
      expect(box.color, pal.label, reason: 'ink where the yellow was');
      expect(t.widget<Text>(find.text('Save')).style!.color, pal.bg);
      expect(r(t, 'fsDel').top, greaterThanOrEqualTo(r(t, 'fsSave').bottom));
      expect(r(t, 'fsDel').height, greaterThanOrEqualTo(44));
      expect(t.widget<Text>(find.text('Delete this fast')).style!.color, pal.red);
      expect(find.ancestor(of: k('fsDel'), matching: find.byType(Group)), findsNothing, reason: 'no card round it');
      await t.ensureVisible(k('fsDel'));
      await t.pump();
      await t.tap(k('fsDel'));
      await step(t, 800);
      expect(s.fasts.any((f) => f.id == 'a'), isFalse);
    });

    testWidgets('Add a fast is the same sheet without Delete', (t) async {
      final s = await bm.openDays(t);
      fastSheet(t.element(k('tab1')), s, null);
      await step(t, 900);
      expect(find.descendant(of: find.ancestor(of: k('fsArc'), matching: find.byType(Column)).last, matching: find.text('Add a fast')), findsWidgets);
      expect(k('fsArc'), findsOneWidget);
      expect(k('fsDel'), findsNothing);
      expect(said(t, 'fsE'), 'Today, 14:00', reason: 'it ends now');
      expect(total(t), '16 h');
    });

    testWidgets('for a screen reader each half is a slider that steps a minute', (t) async {
      final handle = t.ensureSemantics();
      final s = await open(t);
      final f = s.fasts.firstWhere((x) => x.id == 'a');
      final start = t.getSemantics(find.bySemanticsLabel('Started').last), end = t.getSemantics(find.bySemanticsLabel('Ended').last);
      expect(start.value, 'Dec 13, 20:30');
      expect(end.value, 'Yesterday, 13:00');
      expect(end.increasedValue, 'Yesterday, 13:01');
      end.owner!.performAction(end.id, SemanticsAction.increase);
      await step(t, 600);
      expect(arc(t).widget.end, f.end! + SpanArc.step * min);
      start.owner!.performAction(start.id, SemanticsAction.decrease);
      await step(t, 600);
      expect(arc(t).widget.start, f.start - SpanArc.step * min);
      handle.dispose();
    });

    testWidgets('with Reduce Motion the scale stands where the finger leaves it', (t) async {
      final s = await qb.openDays(t, reduce: true);
      final end = Now.ms() - 3 * H, f = Fast(id: 'x', start: end - 16 * H, end: end, goalH: 16, plan: '16');
      fastSheet(t.element(k('tab1')), s, f);
      await step(t, 900);
      await t.flingFrom(half(t, 0), const Offset(120, 0), 2600);
      await t.pump();
      final a = arc(t);
      expect(a.pos(0) % SpanArc.step, 0, reason: 'at rest at once, on a step');
      final at = a.pos(0);
      await step(t, 800);
      expect(a.pos(0), at, reason: 'no glide after it');
    });
  });

  // 节后轻断季 (轻伴): the sheet is the season's paper like the page it stands on. Days goes by the phone's light or dark;
  // Today by the sky.
  group('in 节后轻断季', () {
    final night = DateTime(2027, 2, 20, 22, 10);
    for (final dark in [false, true]) {
      testWidgets('from Days it is the paper of the page, ${dark ? 'dark' : 'light'}, at night', (t) async {
        final s = await qb.openDays(t, at: night, dark: dark);
        final end = Now.ms() - 9 * H, f = Fast(id: 'x', start: end - 16 * H, end: end, goalH: 16, plan: '16', feel: 'ok');
        fastSheet(t.element(k('tab1')), s, f, days: true);
        await step(t, 900);
        final pal = Palette.of(t.element(k('fsSave')));
        expect(pal.bg, dark ? SpringColors.nightPaper : const Color(0xFFFBF6EC));
        expect((t.widget<Container>(find.descendant(of: k('fsSave'), matching: find.byType(Container)).first).decoration! as BoxDecoration).color, pal.label, reason: 'warm ink, not black');
        expect(arc(t).widget.ink, pal.label);
        expect(t.widget<Seg>(k('fsFeel')).thumb, dark ? isNotNull : isNull);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('from Today it goes by the sky, as 上次断食 does', (t) async {
      final s = await qb.openDays(t, at: night);
      final end = Now.ms() - 9 * H, f = Fast(id: 'x', start: end - 16 * H, end: end, goalH: 16, plan: '16');
      editFastSheet(t.element(k('tab1')), s, f);
      await step(t, 900);
      expect(Palette.of(t.element(k('fsSave'))).bg, SpringColors.nightPaper);
    });
  });

  group('how it looks', () {
    for (final (size, lang, china, dark) in [
      (const Size(360, 780), 'en', false, false),
      (const Size(393, 852), 'zh', false, false),
      (const Size(430, 932), 'en', false, false),
      (const Size(320, 640), 'zh', false, false),
      (const Size(375, 667), 'en', false, false),
      (const Size(393, 852), 'zh', true, false),
      (const Size(360, 780), 'zh', true, true),
    ]) {
      testWidgets('${size.width.round()}x${size.height.round()} $lang${china ? ' 轻伴' : ''}${dark ? ' dark' : ''}: margins, tap targets, nothing cut off', (t) async {
        late Store s;
        if (china) {
          s = await qb.openDays(t, size: size, dark: dark);
        } else {
          s = await bm.openDays(t, lang: lang, size: size);
        }
        expect(t.takeException(), isNull, reason: 'the page behind the sheet');
        // a fast that began on another day, so the longest words stand over the marks
        final end = Now.ms() - 2 * D - 3 * H - 7 * min, f = Fast(id: 'x', start: end - 23 * H - 55 * min, end: end, goalH: 20, plan: 'custom');
        fastSheet(t.element(k('tab1')), s, f);
        await step(t, 900);
        expect(t.takeException(), isNull);
        final w = size.width, b = r(t, 'fsArc');
        expect(b.left, 0);
        expect(b.width, w, reason: 'the arc crosses the sheet');
        expect(total(t), china || lang == 'zh' ? '23 小时 55 分' : '23 h 55 m');
        // the words over the marks stay inside their halves and the total between the hours on the arc
        for (final (i, key) in ['fsS', 'fsE'].indexed) {
          final box = t.getRect(find.descendant(of: k(key), matching: find.byType(FittedBox)));
          expect(box.left, greaterThanOrEqualTo(i * w / 2), reason: key);
          expect(box.right, lessThanOrEqualTo((i + 1) * w / 2), reason: key);
        }
        expect(r(t, 'fsT').width, lessThanOrEqualTo(w * .56 + .01));
        for (final p in find.descendant(of: find.byType(SheetHead), matching: find.byType(RichText)).evaluate()) {
          expect((p.renderObject! as RenderParagraph).didExceedMaxLines, isFalse);
        }
        for (final key in ['fsGless', 'fsGmore', 'fsDel', 'fsSave']) {
          await t.ensureVisible(k(key));
          await t.pump();
          expect(r(t, key).height, greaterThanOrEqualTo(44), reason: '$key tap target');
        }
        final save = t.getRect(find.descendant(of: k('fsSave'), matching: find.byType(Container)).first);
        expect(save.left, 16);
        expect(save.right, w - 16);
        expect((r(t, 'fsG').center.dx - w / 2).abs(), lessThan(.6), reason: 'the goal line is centred');
        final pal = Palette.of(t.element(k('fsSave')));
        expect(pal.dark, dark);
        expect((t.widget<Container>(find.descendant(of: k('fsSave'), matching: find.byType(Container)).first).decoration! as BoxDecoration).color, pal.label);
      });
    }
  });

  // Every minute can be chosen: the last fast began at 20:39 and could not be put right with five minutes at a time.
  testWidgets('any minute: 20:30 becomes 20:39, a minute at a time', (t) async {
    await open(t);
    for (var i = 0; i < 9; i++) {
      await t.tapAt(half(t, 0) + const Offset(40, 0));
      await step(t, 300);
    }
    expect(said(t, 'fsS'), 'Dec 13, 20:39');
    expect(total(t), '16 h 21 m');
    // two minutes stand far enough apart to stop a finger between them
    expect(1 / arc(t).perPx, greaterThan(4));
    // and hours are not far: one good flick is hours, not minutes
    final was = arc(t).widget.start;
    await flick(t, 0, 200);
    expect((was - arc(t).widget.start) / H, inInclusiveRange(2, 6));
  });

  group('When did you start?', () {
    SpanArcState one(WidgetTester t) => t.state<SpanArcState>(k('seArc'));
    List<String> words(WidgetTester t, String key) => [for (final x in t.widgetList<Text>(find.descendant(of: k(key), matching: find.byType(Text)))) x.data ?? x.textSpan!.toPlainText()];
    Offset mid(WidgetTester t) => Offset(r(t, 'seArc').center.dx, r(t, 'seArc').top + 60);

    /// 轻伴's (or Bluemoon's) Today at 00:57, a fast that began at 21:31; its sheet opened by a tap on the start.
    Future<Store> openStart(WidgetTester t, {bool china = true, bool season = false, Size size = const Size(393, 852), bool dark = false}) async {
      final s = await td.openFast(t, inH: 3 + 26 / 60, china: china, season: season, size: size, dark: dark, at: DateTime(2026, 12, 28, 0, 57));
      await t.tapAt(t.getRect(k('qbStart')).centerLeft + const Offset(24, 0));
      await step(t, 900);
      return s;
    }

    testWidgets('one arc with the start alone, the time over its mark and how long under it', (t) async {
      await openStart(t);
      expect(find.text('你是什么时候开始的？'), findsOneWidget);
      expect(words(t, 'seV'), ['昨天', '21:31']);
      expect(words(t, 'seT'), ['已断食', '3 小时 26 分']);
      expect(find.byType(DateTimeWheel), findsNothing);
      expect(find.textContaining('忘了按开始'), findsNothing, reason: 'the question says it');
      expect(find.text('取消'), findsNothing, reason: 'the cross and a swipe close it');
      final b = r(t, 'seArc');
      expect((r(t, 'seV').center.dx - b.center.dx).abs(), lessThan(.6));
      expect((r(t, 'seT').center.dx - b.center.dx).abs(), lessThan(.6));
      final pal = Palette.of(t.element(k('seSave')));
      expect((t.widget<Container>(find.descendant(of: k('seSave'), matching: find.byType(Container)).first).decoration! as BoxDecoration).color, pal.label, reason: 'ink where the yellow was');
    });

    testWidgets('slid to 20:39 and saved, the fast began at 20:39', (t) async {
      final s = await openStart(t);
      // 52 minutes earlier: most of it with the finger, the last ones a tap at a time
      await t.timedDragFrom(mid(t), const Offset(200, 0), const Duration(milliseconds: 1600));
      await step(t, 900);
      for (var i = 0; i < 30 && words(t, 'seV').last != '20:39'; i++) {
        await t.tapAt(mid(t) + Offset(words(t, 'seV').last.compareTo('20:39') > 0 ? -60 : 60, 0));
        await step(t, 300);
      }
      expect(words(t, 'seV'), ['昨天', '20:39']);
      expect(words(t, 'seT').last, '4 小时 18 分');
      await t.tap(k('seSave'));
      await step(t, 900);
      expect(s.cur!.start, DateTime(2026, 12, 27, 20, 39).millisecondsSinceEpoch);
      expect(k('seArc'), findsNothing);
      expect(find.text('20:39'), findsOneWidget, reason: 'and Today says it');
      await step(t, 8000);
    });

    testWidgets('never after now, and no further back than 72 hours', (t) async {
      final s = await openStart(t);
      for (var i = 0; i < 3; i++) {
        await t.flingFrom(mid(t), const Offset(-300, 0), 2600);
        await step(t, 1700);
      }
      expect(words(t, 'seV'), ['今天', '00:57']);
      for (var i = 0; i < 24; i++) {
        await t.flingFrom(mid(t), const Offset(300, 0), 2600);
        await step(t, 1700);
      }
      expect(words(t, 'seV'), ['12月25日', '00:58'], reason: '72 hours back from some seconds past 00:57 is the next whole minute');
      await t.tap(k('seSave'));
      await step(t, 900);
      expect(find.text('这已经超过 72 小时了。'), findsNothing);
      expect(s.cur!.start, DateTime(2026, 12, 27, 21, 31).millisecondsSinceEpoch, reason: 'other fasts lie there, so it keeps its start');
      await step(t, 3000);
    });

    testWidgets('a screen reader has a minute and an hour', (t) async {
      final handle = t.ensureSemantics();
      await openStart(t);
      final node = t.getSemantics(find.bySemanticsLabel('开始').last);
      expect(node.value, '昨天 21:31');
      expect(node.decreasedValue, '昨天 21:30');
      node.owner!.performAction(node.id, SemanticsAction.customAction, CustomSemanticsAction.getIdentifier(const CustomSemanticsAction(label: '早一小时')));
      await step(t, 700);
      expect(words(t, 'seV'), ['昨天', '20:31']);
      handle.dispose();
    });

    testWidgets("in 节后轻断季 it is the season's paper", (t) async {
      await openStart(t, season: true);
      expect(Palette.of(t.element(k('seSave'))).bg, SpringColors.nightPaper);
    });

    for (final (size, china, dark) in [(const Size(320, 640), true, false), (const Size(375, 667), true, true), (const Size(360, 780), false, false), (const Size(430, 932), false, true)]) {
      testWidgets('${size.width.round()}x${size.height.round()} ${china ? '轻伴' : 'Bluemoon'}${dark ? ' dark' : ''}: margins, nothing cut off', (t) async {
        await openStart(t, china: china, size: size, dark: dark);
        expect(t.takeException(), isNull);
        expect(words(t, 'seV').first, china ? '昨天' : 'Yesterday');
        expect(words(t, 'seT'), china ? ['已断食', '3 小时 26 分'] : ['Fasted', '3 h 26 m']);
        final b = r(t, 'seArc'), save = t.getRect(find.descendant(of: k('seSave'), matching: find.byType(Container)).first);
        expect((b.left, b.width), (0, size.width));
        expect((save.left, save.right), (16, size.width - 16));
        expect(r(t, 'seV').bottom, lessThanOrEqualTo(b.top));
        expect(r(t, 'seT').width, lessThanOrEqualTo(size.width * .56 + .01));
        expect(one(t).widget.end, isNull);
      });
    }
  });
}
