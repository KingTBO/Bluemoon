// Bluemoon's Days of 0.339, which `newDaysAll = false` still brings back; the page people see since 0.340.0 is held in
// test/bluemoon_days_test.dart.
//
// Days, built like the web app: the total and the month's moon, the calendar that slides between months (arrows,
// a swipe, the month picker), the tapped day with Edit, Add a fast and Use a cheat day, the legend, Average fast,
// and the example before the first fast. Also the alignment audit (Tengbo, 2026-11-27: "always do the audit") on
// three phone sizes in English and 中文, and the smooth-motion rule: a month change glides on every frame.
import 'dart:convert';

import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/days.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/clock.dart';

const sizes = [Size(412, 915), Size(360, 780), Size(430, 932)];
const tol = .5;

Future<void> step(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// The moment the tests here run at (0.238.2), the middle of a month, so the calendar has days on both sides and the
/// answer is the same on any day CI runs. The tests that once failed on the first of a month or just after midnight
/// run again at such moments on purpose, at the end of main.
final _mid = DateTime(2026, 12, 15, 14);
var day0 = _mid;
int get now0 => day0.millisecondsSinceEpoch;

/// A fast that ended [daysAgo] days ago, [h] hours long, with a 16 h goal.
Map<String, dynamic> fast(String id, int daysAgo, double h, {String? feel}) {
  final e = now0 - daysAgo * D - H; // an hour back, so "today" never runs past now
  return {'id': id, 'start': e - (h * H).round(), 'end': e, 'goalH': 16, 'plan': '16', 'feel': ?feel};
}

String seeded({String lang = 'en', List<Map<String, dynamic>>? fasts, bool care = false}) => jsonEncode({
      'v': 1,
      'onboarded': true,
      'lang': lang,
      'profile': {'fastedBefore': true, 'safety': care},
      'planId': '16',
      'customH': 16,
      'place': {'key': 'here', 'lat': 59.9, 'lon': 10.8},
      'cur': null,
      'fasts': fasts ?? [fast('a', 1, 16.5, feel: 'easy'), fast('b', 2, 12), fast('c', 3, 17), fast('d', 40, 16), fast('e', 70, 18)],
      'startedAt': now0 - 80 * D,
      'flex': {'bank': 2, 'used': <String>[]},
    });

Future<Store> openDays(WidgetTester t, {String lang = 'en', List<Map<String, dynamic>>? fasts, Size size = const Size(412, 915), bool care = false}) async {
  pinNow(day0, t);
  SharedPreferences.setMockInitialValues({'lightly:v1': seeded(lang: lang, fasts: fasts, care: care)});
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(size);
  await t.pumpWidget(App(store: s));
  await step(t, 600);
  await t.tap(find.byKey(const ValueKey('tab1')));
  await step(t, 1500);
  return s;
}

Finder k(String key) => find.byKey(ValueKey(key));
Rect r(WidgetTester t, String key) => t.getRect(k(key));
void near(double a, double b, String what) => expect((a - b).abs(), lessThanOrEqualTo(tol), reason: '$what: $a vs $b');
int monthIdx(DateTime d) => d.year * 12 + d.month - 1;
String title(WidgetTester t) => (t.widget<Text>(k('calTitle'))).data!;

/// Shows the month of [day] in the calendar, stepping back with the arrow when needed.
Future<void> showMonthOf(WidgetTester t, String day) async {
  final want = monthIdx(keyToDate(day));
  for (var i = 0; i < 4 && k('day-$day').evaluate().isEmpty; i++) {
    final cur = monthIdx(Now.dt()) - i;
    if (cur <= want) break;
    // the page may have scrolled the arrow off the top (an open day, an edit sheet): bring it back first
    await t.ensureVisible(k('calPrev'));
    await t.pump();
    await t.tap(k('calPrev'));
    await step(t, 800);
  }
}

Future<void> tapDay(WidgetTester t, String day) async {
  await showMonthOf(t, day);
  await t.ensureVisible(k('day-$day'));
  await t.pump();
  await t.tap(k('day-$day'));
  await step(t, 800);
}

Future<void> tappedDay(WidgetTester t) async {
  final s = await openDays(t);
  final day = dayKey(s.fasts.firstWhere((f) => f.id == 'a').end!);
  await tapDay(t, day);
  expect(k('dd-a'), findsOneWidget);
  expect(find.textContaining('goal reached'), findsOneWidget);
  expect(find.textContaining('felt easy'), findsOneWidget);
  // the open day sits above the tab bar
  expect(t.getRect(k('dd-a')).bottom, lessThanOrEqualTo(r(t, 'tabBar').top));
  await t.tap(k('dd-a'));
  await step(t, 800);
  expect(find.text('Edit fast'), findsOneWidget);
  // the sheet scrolls, and How did it feel? can start below the fold (seen in a run just after midnight)
  await t.ensureVisible(find.descendant(of: k('fsFeel'), matching: find.text('Hard')));
  await t.pump();
  await t.tap(find.descendant(of: k('fsFeel'), matching: find.text('Hard')));
  await t.pump();
  // the goal is one line with a step down and a step up (0.327.0): two hours more
  await t.ensureVisible(k('fsGmore'));
  await t.pump();
  await t.tap(k('fsGmore'));
  await t.pump();
  await t.tap(k('fsGmore'));
  await t.pump();
  await t.ensureVisible(k('fsSave'));
  await t.pump();
  await t.tap(k('fsSave'));
  await step(t, 800);
  final a = s.fasts.firstWhere((f) => f.id == 'a');
  expect(a.feel, 'hard');
  expect(a.goalH, 18);
  expect(find.textContaining('felt hard'), findsOneWidget);
  await step(t, 3000); // the toast leaves
  // the early fast says so
  final bDay = dayKey(s.fasts.firstWhere((f) => f.id == 'b').end!);
  await tapDay(t, bDay);
  expect(k('dd-b'), findsOneWidget);
  expect(find.textContaining('ended early'), findsOneWidget);
  await t.tap(k('dd-b'));
  await step(t, 800);
  await t.ensureVisible(k('fsDel'));
  await t.pump();
  await t.tap(k('fsDel'));
  await step(t, 800);
  expect(s.fasts.where((f) => f.id == 'b'), isEmpty);
  expect(k('dd-b'), findsNothing);
}

Future<void> emptyDay(WidgetTester t) async {
  final s = await openDays(t);
  // the newest past day with nothing on it, this month
  final today = dayKey(now0);
  String? empty;
  for (var i = 4; i < 30; i++) {
    final d = dayKey(now0 - i * D);
    if (!d.startsWith(today.substring(0, 7))) break;
    // the new fast ends at noon that day: skip a day where a logged fast (one ending after midnight, early in the
    // morning) already covers that time, or the sheet will not save an overlap
    final noon = keyToMs(d) + 12 * H, from = noon - s.plan.fast * H;
    final clash = s.fasts.any((f) => f.start < noon && (f.end ?? now0) > from);
    if (!clash && dayStatus(d, s.fasts, s.flex.used, offKeys(s.off)) == 'none') {
      empty = d;
      break;
    }
  }
  expect(empty, isNotNull, reason: 'a past day with nothing on it this month (the pinned days all have one)');
  if (empty == null) return;
  await tapDay(t, empty);
  expect(find.text('Nothing logged'), findsOneWidget);
  expect(k('addDay'), findsOneWidget);
  // like the web app, a cheat day is only for today, or yesterday until noon
  final may = flexBlock(empty, flex: s.flex, fasts: s.fasts, off: s.off, cur: null, now: Now.ms()).isEmpty;
  expect(k('cheatDay'), may ? findsOneWidget : findsNothing);
  for (final p in ['addDay', if (may) 'cheatDay']) {
    expect(r(t, p).height, greaterThanOrEqualTo(44), reason: '$p tap target');
  }
  await t.tap(k('addDay'));
  await step(t, 800);
  expect(find.text('Add a fast'), findsWidgets);
  expect(k('fsDel'), findsNothing);
  await t.ensureVisible(k('fsSave'));
  await t.pump();
  await t.tap(k('fsSave'));
  await step(t, 800);
  expect(s.fasts.where((f) => dayKey(f.end!) == empty), hasLength(1));
  expect(find.textContaining('goal reached'), findsOneWidget, reason: 'the new fast shows on its day');
  await step(t, 3000);
}

Future<void> cheatToday(WidgetTester t) async {
  final s = await openDays(t);
  final today = dayKey(Now.ms());
  await tapDay(t, today);
  expect(find.text('Nothing logged'), findsOneWidget);
  await t.tap(k('cheatDay'));
  await step(t, 800);
  final g = await t.startGesture(t.getCenter(find.text('Hold to use a cheat day')));
  await step(t, 1500);
  await g.up();
  await step(t, 800);
  expect(s.flex.used, contains(today));
  expect(k('dd-flex'), findsOneWidget);
  expect(find.text('Your streak holds, and doesn’t grow.'), findsOneWidget);
  expect(k('addDay'), findsNothing);
  await step(t, 3000);
  // tapping the day again closes it
  await t.tap(k('day-$today'));
  await step(t, 600);
  expect(k('dd-flex'), findsNothing);
}

/// 0.321.1: nothing was forgotten today while a fast runs, and one added now would only clash with it.
Future<void> runningToday(WidgetTester t) async {
  final s = await openDays(t);
  s.cur = CurFast(start: Now.ms() - 5 * H, goalH: 16, planId: '16');
  s.refresh();
  await step(t, 400);
  await tapDay(t, dayKey(Now.ms()));
  expect(find.text('Fasting now. It’s logged when it ends.'), findsOneWidget);
  expect(k('addDay'), findsNothing);
  expect(k('cheatDay'), findsNothing);
  expect(s.saveFast(null, Now.ms() - 16 * H, Now.ms(), 16, null, Now.ms()), 'clash');
}

void main() {
  setUp(() => newDaysAll = false);
  tearDown(() => newDaysAll = true);
  testWidgets('while a fast runs, today offers nothing to add', runningToday);
  testWidgets('before the first fast: an example week, one sentence, and Start a fast goes to Today', (t) async {
    await openDays(t, fasts: []);
    expect(k('firstUse'), findsOneWidget);
    expect(find.text('Example'), findsOneWidget);
    expect(find.text('Fasts you finish show up here as filled days.'), findsOneWidget);
    expect(k('daysTotals'), findsNothing);
    expect(k('avgCard'), findsNothing);
    await t.tap(k('goToday'));
    await step(t, 800);
    expect(find.text('First fast'), findsOneWidget);
  });

  testWidgets('the first fast running: the example stays, Start a fast goes (Tengbo: "有点多余了"), in English and 中文', (t) async {
    for (final lang in ['en', 'zh']) {
      final s = await openDays(t, fasts: [], lang: lang);
      expect(k('goToday'), findsOneWidget);
      s.set(() => s.cur = CurFast(start: now0 - 2 * H, goalH: 16, planId: '16'));
      await step(t, 600);
      expect(k('firstUse'), findsOneWidget, reason: 'nothing is finished yet, so the example week still explains the tab');
      expect(k('goToday'), findsNothing);
      expect(find.text(lang == 'zh' ? '开始断食' : 'Start a fast'), findsNothing);
      // the button comes back if that fast is taken away again
      s.set(() => s.cur = null);
      await step(t, 600);
      expect(k('goToday'), findsOneWidget);
    }
  });

  testWidgets('the totals: hours with fasts and average under them, then this month with its moon and days fasted, as plain text', (t) async {
    final s = await openDays(t);
    final tt = totals(s.fasts);
    expect(tt.n, 5);
    expect(find.text('Total fasted'), findsOneWidget);
    expect(find.bySemanticsLabel('${numTxtT(tt.hours)} hours'), findsOneWidget);
    // each number has its own label, above it
    expect(find.descendant(of: k('stFasts'), matching: find.text('5', findRichText: true)), findsOneWidget);
    expect(find.descendant(of: k('stFasts'), matching: find.text('Fasts')), findsOneWidget);
    expect(find.descendant(of: k('stAvg'), matching: find.text('Average fast')), findsOneWidget);
    expect(find.descendant(of: k('stAvg'), matching: find.text('${numTxtT(tt.avg)} h', findRichText: true)), findsOneWidget);
    for (final x in ['stFasts', 'stAvg']) {
      final label = t.getRect(find.descendant(of: k(x), matching: find.byType(Text)).first), value = t.getRect(find.descendant(of: k(x), matching: find.byType(Text)).last);
      expect(label.bottom, lessThanOrEqualTo(value.top + tol), reason: '$x label above its number');
    }
    // this month: its name and the days fasted
    const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    expect(t.widget<Text>(k('monthName')).data, months[Now.dt().month - 1]);
    expect(t.widget<Text>(k('monthDays')).data, matches(RegExp(r'^\d+ of \d+ days fasted$')));
    expect(k('monthMoon'), findsOneWidget);
    // plain text: the streak lives on Today's card only, and the row opens nothing (Tengbo, 2026-12-01)
    expect(k('stStreak'), findsNothing);
    expect(k('monthChev'), findsNothing);
    expect(find.textContaining('streak'), findsNothing);
    await t.tap(k('monthRow'));
    await step(t, 800);
    expect(find.text('Your streak'), findsNothing);
  });

  testWidgets('Care mode: this month keeps its moon and days fasted, with no streak and nothing to open', (t) async {
    await openDays(t, care: true);
    expect(k('daysTotals'), findsOneWidget);
    expect(k('stFasts'), findsOneWidget);
    expect(k('stAvg'), findsOneWidget);
    expect(k('monthMoon'), findsOneWidget);
    expect(k('monthDays'), findsOneWidget);
    expect(k('stStreak'), findsNothing);
    expect(k('monthChev'), findsNothing);
    expect(find.textContaining('streak'), findsNothing);
    await t.tap(k('monthRow'));
    await step(t, 800);
    expect(find.text('Your streak'), findsNothing);
  });

  testWidgets('the arrows step a month, and a month change glides on every frame', (t) async {
    await openDays(t);
    final n = Now.dt(), cur = monthIdx(n);
    expect(title(t), monthNameT(cur));
    // no month after this one: the forward arrow is dimmed and does nothing
    await t.tap(k('calNext'));
    await step(t, 300);
    expect(title(t), monthNameT(cur));
    await t.tap(k('calPrev'));
    final xs = <double>[];
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 40));
      xs.add(t.getTopLeft(k('grid-${cur - 1}')).dx);
    }
    expect(xs.toSet().length, greaterThanOrEqualTo(8), reason: 'the month slides in, not jumps: $xs');
    for (var i = 1; i < xs.length; i++) {
      expect(xs[i], greaterThanOrEqualTo(xs[i - 1] - tol), reason: 'the previous month comes in from the left and only moves right: $xs');
    }
    await step(t, 600);
    expect(title(t), monthNameT(cur - 1));
    expect(k('grid-$cur'), findsNothing, reason: 'the old month leaves when the slide ends');
    final cardL = r(t, 'calCard').left;
    near(t.getTopLeft(k('grid-${cur - 1}')).dx, cardL + 16, 'the new month rests on the card padding');
    // and forward again
    await t.tap(k('calNext'));
    final ys = <double>[];
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 40));
      ys.add(t.getTopLeft(k('grid-$cur')).dx);
    }
    expect(ys.toSet().length, greaterThanOrEqualTo(8), reason: 'forward slides too: $ys');
    await step(t, 600);
    expect(title(t), monthNameT(cur));
  });

  testWidgets('a swipe changes the month and follows the finger; a short pull springs back', (t) async {
    await openDays(t);
    final cur = monthIdx(Now.dt());
    final g0 = t.getTopLeft(k('grid-$cur')).dx;
    // a short pull: the grid follows, then springs back to where it was
    final g = await t.startGesture(t.getCenter(k('grid-$cur')));
    await g.moveBy(const Offset(20, 0)); // past the touch slop, where the drag begins
    await t.pump();
    await g.moveBy(const Offset(15, 0));
    await t.pump();
    await g.moveBy(const Offset(15, 0));
    await t.pump();
    near(t.getTopLeft(k('grid-$cur')).dx, g0 + 30, 'follows the finger one to one');
    await g.up();
    await step(t, 800);
    near(t.getTopLeft(k('grid-$cur')).dx, g0, 'springs back');
    expect(title(t), monthNameT(cur));
    // a long swipe to the right shows the month before
    await t.dragFrom(t.getCenter(k('grid-$cur')), const Offset(160, 0));
    await step(t, 800);
    expect(title(t), monthNameT(cur - 1));
    // pulling left past this month
    await t.dragFrom(t.getCenter(k('grid-${cur - 1}')), const Offset(-160, 0));
    await step(t, 800);
    expect(title(t), monthNameT(cur));
    final h = await t.startGesture(t.getCenter(k('grid-$cur')));
    await h.moveBy(const Offset(-20, 0));
    await t.pump();
    await h.moveBy(const Offset(-80, 0));
    await t.pump();
    // no later month: the swipe goes on to the tabs, and the whole page follows the finger (test/tab_swipe_test.dart)
    near(t.getTopLeft(k('grid-$cur')).dx, g0 - 80, 'past this month the page itself goes with the finger');
    near(t.getRect(find.byType(DaysScreen)).left, -80, 'the Days page');
    await h.moveBy(const Offset(60, 0));
    await t.pump(const Duration(milliseconds: 300));
    await h.up();
    await step(t, 800);
    near(t.getRect(find.byType(DaysScreen)).left, 0, 'let go near its place, the page comes back');
    expect(title(t), monthNameT(cur));
  });

  testWidgets('the month picker jumps to a month', (t) async {
    await openDays(t);
    final cur = monthIdx(Now.dt()), to = cur - 2;
    await t.tap(k('calPick'));
    await step(t, 600);
    expect(find.text('Go to a month'), findsOneWidget);
    if (to ~/ 12 != cur ~/ 12) {
      await t.tap(k('pickY-${to ~/ 12}'));
      await step(t, 300);
    }
    await t.tap(k('pickM-${to % 12}'));
    await step(t, 1000);
    expect(find.text('Go to a month'), findsNothing);
    expect(title(t), monthNameT(to));
  });

  testWidgets('a tapped day shows its fast; Edit saves a new feeling and goal; Delete removes it', tappedDay);

  testWidgets('an empty day offers Add a fast and Use a cheat day', emptyDay);

  testWidgets('a cheat day from today', cheatToday);

  testWidgets('Average fast: weeks of the month, then the last six months', (t) async {
    await openDays(t);
    await t.ensureVisible(k('avgCard'));
    await step(t, 800);
    expect(find.descendant(of: k('avgCard'), matching: find.textContaining('per fast', findRichText: true)), findsOneWidget);
    // the dashed line is the average of the bars shown (no plan line), and the key counts the fasts
    expect(find.descendant(of: k('avgCard'), matching: find.textContaining('Plan')), findsNothing);
    // early in a month the weeks can still be empty, and then there's no key (the made-up fasts are in the past)
    if (k('avgLine').evaluate().isNotEmpty) {
      expect(t.widget<Text>(k('avgLine')).data, startsWith('Weekly average '));
      expect(t.widget<Text>(k('avgCount')).data, matches(RegExp(r'^\d+ fasts? in all$')));
    } else {
      expect(k('avgCount'), findsNothing);
    }
    await t.tap(find.descendant(of: k('avgSeg'), matching: find.text('Months')));
    await step(t, 1000);
    expect(find.descendant(of: k('avgCard'), matching: find.textContaining(RegExp(r'\d{4} · \d+ fasts?'))), findsOneWidget);
    expect(t.widget<Text>(k('avgLine')).data, startsWith('Monthly average '));
    expect(t.widget<Text>(k('avgCount')).data, matches(RegExp(r'^\d+ fasts? in all$')));
    // tapping the first bar picks that month
    final p = r(t, 'avgPlot');
    await t.tapAt(Offset(p.left + p.width * (30 + 47 * .5) / 320, p.center.dy));
    await step(t, 400);
  });

  for (final lang in ['en', 'zh']) {
    for (final sz in sizes) {
      testWidgets('Days is aligned: $lang ${sz.width.toInt()}x${sz.height.toInt()}', (t) async {
        final s = await openDays(t, lang: lang, size: sz);
        final w = sz.width;
        for (final c in ['daysTotals', 'calCard', 'avgCard']) {
          await t.ensureVisible(k(c));
          await t.pump();
          near(r(t, c).left, 16, '$lang $c left');
          near(r(t, c).right, w - 16, '$lang $c right');
        }
        await t.ensureVisible(k('calCard'));
        await step(t, 400);
        // the month title is centred between the arrows, and the arrows are full tap targets
        final cal = r(t, 'calCard'), title = r(t, 'calPick');
        near(title.center.dx, cal.center.dx, '$lang month title centred');
        for (final a in ['calPrev', 'calNext']) {
          expect(r(t, a).width, greaterThanOrEqualTo(44), reason: '$lang $a tap target');
          near(r(t, a).center.dy, title.center.dy, '$lang $a level with the title');
        }
        // the grid's seven columns fill the card's inner width, and each day's disc is centred in its column
        final pad = w <= 350 ? 8.0 : 16.0, colW = (cal.width - 2 * pad) / 7;
        final today = dayKey(now0), d0 = DateTime(Now.dt().year, Now.dt().month, 1);
        final first = dayKey(d0.millisecondsSinceEpoch), col = (d0.weekday + 6) % 7;
        near(r(t, 'day-$first').center.dx, cal.left + pad + colW * (col + .5), '$lang first day in its column');
        expect(r(t, 'day-$today').height, greaterThanOrEqualTo(44), reason: '$lang day tap target');
        // the two numbers start on the card's margin and at its middle, level with each other
        final tot = r(t, 'daysTotals');
        near(r(t, 'stFasts').left, tot.left + 16, '$lang fasts on the margin');
        near(r(t, 'stAvg').left, tot.center.dx + 6, '$lang average at the middle');
        near(r(t, 'stFasts').top, r(t, 'stAvg').top, '$lang numbers level');
        expect(r(t, 'stAvg').right, lessThanOrEqualTo(tot.right - 16 + tol), reason: '$lang average inside the margin');
        // this month's row: the moon on the left margin, with its two lines centred beside it
        final row = r(t, 'monthRow'), moon = r(t, 'monthMoon');
        near(moon.left, tot.left + 16, '$lang moon on the margin');
        near(moon.center.dy, row.center.dy, '$lang moon centred in its row');
        near((r(t, 'monthName').top + r(t, 'monthDays').bottom) / 2, row.center.dy, '$lang month text centred in its row');
        near(row.bottom, tot.bottom, '$lang month row ends the card');
        // an open day keeps inside the card
        final day = dayKey(s.fasts.first.end!);
        await tapDay(t, day);
        final dd = t.getRect(k('dd-${s.fasts.first.id}'));
        expect(dd.left, greaterThanOrEqualTo(r(t, 'calCard').left + 12 - tol), reason: '$lang day detail inside the card');
        expect(dd.right, lessThanOrEqualTo(r(t, 'calCard').right - 12 + tol), reason: '$lang day detail inside the card');
        // the plot keeps inside its card
        await t.ensureVisible(k('avgPlot'));
        await t.pump();
        expect(r(t, 'avgPlot').left, greaterThanOrEqualTo(r(t, 'avgCard').left), reason: '$lang plot inside');
        expect(r(t, 'avgPlot').right, lessThanOrEqualTo(r(t, 'avgCard').right), reason: '$lang plot inside');
        await step(t, 1000);
      });
    }
  }

  // the moments these tests failed on CI while they read the real clock, now tried on purpose: a new year just after
  // midnight (yesterday's fast is in last month and last year), and early in a month just after midnight
  for (final (at, why) in [(DateTime(2027, 1, 1, 0, 20), 'New Year, 00:20'), (DateTime(2026, 12, 6, 0, 20), 'the 6th, 00:20')]) {
    group('on $why', () {
      setUp(() => day0 = at);
      tearDown(() => day0 = _mid);
      testWidgets('a tapped day shows its fast; Edit saves a new feeling and goal; Delete removes it', tappedDay);
      if (at.day > 1) testWidgets('an empty day offers Add a fast and Use a cheat day', emptyDay);
      testWidgets('a cheat day from today', cheatToday);
    });
  }
}

// the screen's own formatting, so the test reads the same words
String numTxtT(double h) => numTxt(h);
String monthNameT(int idx) => monthName(idx ~/ 12, idx % 12, false);
