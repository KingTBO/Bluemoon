// 轻伴's Days before the first fast (0.325.0; Tengbo, 2026-12-27, after a friend's first minutes with the app: "对于一个
// 新用户来说 … 没有任何的之前的记录 这个app对她来说 就是空的 … 她有点无从下手 … 尤其是在日子上 … 不要给人感觉就是 哦没了"; from three
// ways on real pages he picked "丙 两样都要"). In place of the made-up week marked 示例 the page has two cards until a
// fast is finished: 「你的第一次断食」, her own plan as a line of time from the time she usually starts, each stage
// opening its page, and 「可以先逛逛」, three things that are there before any fast.
//
// Its limits, held here: her own plan and times only, nothing made up; never a stage beyond the plan and none in Care
// mode; nothing "now" or "passed" before a fast has begun; no button to start once it runs; the sky's row only while
// Today has stars, the widget's only on an iPhone; no ticks or counts on the rows; both gone for good once a fast is
// finished; Bluemoon's Days is as it was.
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/native/home_widgets.dart';
import 'package:fasting_app/screens/body_cn.dart';
import 'package:fasting_app/screens/body_sheet.dart';
import 'package:fasting_app/screens/days.dart';
import 'package:fasting_app/ui/moon_closeup.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'me_test.dart' show step, k, r;
import 'qingban_days_test.dart' show openDays, txt, month, at0;

/// The names and clock times down the line, as she reads them.
List<String> line(WidgetTester t) => [
      for (final e in find.descendant(of: k('firstPath'), matching: find.byType(Text)).evaluate()) (e.widget as Text).data!,
    ];

Future<void> tapKey(WidgetTester t, String key, [int ms = 1200]) async {
  await t.ensureVisible(k(key));
  await t.pump();
  await t.tap(k(key));
  await step(t, ms);
}

void main() {
  final widgets0 = DaysFirst.widgets, ios0 = HomeWidgets.iosMajor;
  tearDown(() {
    editionOverride = null;
    newDaysOn = true;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    DaysFirst.widgets = widgets0;
    HomeWidgets.iosMajor = ios0;
  });

  group('her first fast, laid out ahead', () {
    testWidgets('her own plan from the time she usually starts: each stage inside it with its clock time, then 完成', (t) async {
      await openDays(t, fasts: const [], usual: '19:00');
      expect(k('firstUse'), findsNothing, reason: 'no made-up week');
      expect(find.text('示例'), findsNothing);
      expect(txt(t, 'firstLead'), '16 小时。从 19:00 开始的话，会这样过：');
      expect(line(t), [
        '你的第一次断食',
        '16 小时。从 19:00 开始的话，会这样过：',
        '消化中', '19:00',
        '回落平稳', '23:00',
        '动用储存的糖', '次日 03:00',
        '脂肪燃烧加快', '次日 07:00',
        '完成', '次日 11:00',
        '点一段，看看那时身体在做什么。',
        '开始断食',
      ]);
      expect(find.textContaining('开始燃'), findsNothing, reason: '"加快", never "开始"');
      expect(t.takeException(), isNull);
    });

    testWidgets('no stage beyond the plan: 12 hours end before fat burning speeds up', (t) async {
      await openDays(t, fasts: const [], usual: '20:30', plan: 'custom', customH: 12);
      expect(line(t).where((s) => s.contains('脂肪') || s.contains('新燃料')), isEmpty);
      expect(line(t).sublist(line(t).indexOf('完成')), containsAllInOrder(['完成', '次日 08:30']));
      expect(k('firstStage2'), findsOneWidget);
      expect(k('firstStage3'), findsNothing);
    });

    testWidgets('20 hours: the stage of the 18th hour is on the line', (t) async {
      await openDays(t, fasts: const [], usual: '20:30', plan: '20');
      expect(k('firstStage4'), findsOneWidget);
      expect(k('firstStage5'), findsNothing, reason: 'the 24th hour is beyond a plan of 20');
      expect(line(t), containsAllInOrder(['完成', '次日 16:30']));
    });

    testWidgets('with no usual start it is counted from now', (t) async {
      await openDays(t, fasts: const []);
      expect(txt(t, 'firstLead'), '16 小时。现在开始的话，会这样过：');
      expect(line(t), containsAllInOrder(['消化中', '21:10', '回落平稳', '次日 01:10', '完成', '次日 13:10']));
    });

    testWidgets('Care mode: the two clock times and the button, no stages', (t) async {
      await openDays(t, fasts: const [], usual: '19:00', care: true, body: null);
      expect(txt(t, 'firstLead'), '16 小时。从 19:00 开始的话，次日 11:00 完成。');
      expect(k('firstStage0'), findsNothing);
      expect(k('firstSay'), findsNothing);
      expect(line(t), ['你的第一次断食', '16 小时。从 19:00 开始的话，次日 11:00 完成。', '开始断食']);
    });

    testWidgets('开始断食 goes to Today', (t) async {
      await openDays(t, fasts: const [], usual: '19:00');
      expect(k('todayPull').hitTestable(), findsNothing);
      await tapKey(t, 'goToday');
      expect(k('todayPull').hitTestable(), findsOneWidget, reason: 'Today is the page on screen');
    });

    testWidgets('a tap on a stage opens its page for a fast that has not begun: nothing is now, nothing has passed', (t) async {
      await openDays(t, fasts: const [], usual: '19:00');
      await tapKey(t, 'firstStage3');
      expect(txt(t, 'cnTitle'), '断食时的身体');
      expect(txt(t, 'cnName'), '脂肪燃烧加快');
      expect(txt(t, 'cnHours'), '通常在断食的第 12 到 18 小时');
      expect(txt(t, 'cnOwn'), '19:00 开始的话，大约次日 07:00 到这一段');
      expect(k('cnChip'), findsNothing);
      expect(k('bodyBar'), findsNothing);
      expect(find.text('现在'), findsNothing);
      expect(find.text('已过'), findsNothing);
      expect(k('cnStep3'), findsOneWidget);
      expect(k('cnStep4'), findsNothing, reason: 'only the stages inside her plan');
      expect(FuelPainter.lastNow, -1, reason: 'the picture of the energy has no mark for now');
      // the first page
      await t.tap(k('cnStep0'));
      await step(t, 600);
      expect(txt(t, 'cnName'), '消化中');
      expect(txt(t, 'cnOwn'), '19:00 开始的话，一开始就是这一段');
      expect(find.byKey(const ValueKey('cnNote')), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    test('the page\'s own line, in both languages', () {
      final start = DateTime(2026, 12, 26, 19).millisecondsSinceEpoch;
      expect(cnStageAhead(2, start: start), '19:00 开始的话，大约次日 03:00 到这一段');
      expect(cnStageAhead(1, start: start), '19:00 开始的话，大约 23:00 到这一段');
      expect(cnStageAhead(1, start: start, fromNow: true), '现在开始的话，大约 23:00 到这一段');
      expect(cnStageAhead(0, start: start, zh: false), 'Starting at 19:00, a fast begins here');
      expect(cnStageAhead(3, start: start, zh: false), 'Starting at 19:00, about 07:00 the next day');
    });
  });

  group('while the first fast runs', () {
    Map<String, dynamic> cur(DateTime start) => {'id': 'c', 'start': start.millisecondsSinceEpoch, 'goalH': 16.0, 'plan': '16'};

    testWidgets('the line is counted from its real start and nothing offers to start', (t) async {
      await openDays(t, fasts: const [], usual: '19:00', cur: cur(DateTime(2026, 12, 26, 18, 42)));
      expect(txt(t, 'firstLead'), '16 小时。18:42 开始的，会这样过：');
      expect(line(t), containsAllInOrder(['消化中', '18:42', '回落平稳', '22:42', '脂肪燃烧加快', '次日 06:42', '完成', '次日 10:42']));
      expect(k('goToday'), findsNothing);
      expect(k('firstLook'), findsOneWidget);
    });

    testWidgets('a tap on a stage opens 身体此刻 itself, with what is now', (t) async {
      await openDays(t, fasts: const [], usual: '19:00', cur: cur(DateTime(2026, 12, 26, 18, 42)));
      await tapKey(t, 'firstStage1');
      expect(txt(t, 'cnTitle'), '身体此刻');
      expect(txt(t, 'cnName'), '回落平稳');
      expect(k('cnChip'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  group('可以先逛逛', () {
    List<String> rows(WidgetTester t) => [
          for (final e in find.descendant(of: k('firstLook'), matching: find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('firstRow_'))).evaluate())
            (e.widget.key! as ValueKey<String>).value.substring(9),
        ];

    testWidgets('at night on an iPhone: the Moon, the sky that can be held, the widget', (t) async {
      DaysFirst.widgets = () => true;
      await openDays(t, fasts: const [], usual: '19:00');
      expect(rows(t), ['orb', 'sky', 'widget']);
      expect(find.text('下拉今天的月亮'), findsOneWidget);
      expect(find.text('按住星空'), findsOneWidget);
      expect(find.text('把月亮放到桌面'), findsOneWidget);
    });

    testWidgets('by day there are no stars to hold: the Sun, the widget, 搭子', (t) async {
      DaysFirst.widgets = () => true;
      // the tests' clock is Oslo's and her city is Shanghai: 05:10 here is ten past noon there
      await openDays(t, at: DateTime(2026, 12, 26, 5, 10), fasts: const [], usual: '19:00');
      expect(rows(t), ['orb', 'widget', 'friends']);
      expect(find.text('下拉今天的太阳'), findsOneWidget);
      expect(find.text('按住星空'), findsNothing);
      expect(find.text('叫上一个搭子'), findsOneWidget);
    });

    testWidgets('not on an iPhone there is no widget to name', (t) async {
      DaysFirst.widgets = () => false;
      await openDays(t, fasts: const [], usual: '19:00');
      expect(rows(t), ['orb', 'sky', 'friends']);
    });

    testWidgets('they are not tasks: no tick, no count, nothing dimmed after a tap', (t) async {
      DaysFirst.widgets = () => true;
      await openDays(t, fasts: const [], usual: '19:00');
      await tapKey(t, 'firstRow_widget');
      await t.tap(k('widgetHowOk'));
      await step(t, 800);
      expect(k('widgetHow'), findsNothing);
      expect(find.descendant(of: k('firstLook'), matching: find.byType(Opacity)), findsNothing);
      expect(find.descendant(of: k('firstLook'), matching: find.textContaining(RegExp(r'\d'))), findsNothing);
    });

    testWidgets('the Moon\'s row turns to Today and asks it for the close-up', (t) async {
      final s = await openDays(t, fasts: const [], usual: '19:00');
      expect(s.showOrb, isNotNull, reason: 'Today listens');
      var asked = 0;
      s.showOrb = () => asked++;
      await tapKey(t, 'firstRow_orb');
      expect(asked, 1);
      expect(k('todayPull').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('the sky\'s row turns to Today and shows nothing by itself', (t) async {
      await openDays(t, fasts: const [], usual: '19:00');
      await tapKey(t, 'firstRow_sky', 2000);
      expect(k('todayPull').hitTestable(), findsOneWidget);
      expect(find.byType(MoonCloseUp), findsNothing);
    });

    testWidgets('the widget\'s row says how in a few plain steps, by the iPhone\'s system', (t) async {
      DaysFirst.widgets = () => true;
      HomeWidgets.iosMajor = () => 26;
      await openDays(t, fasts: const [], usual: '19:00');
      await tapKey(t, 'firstRow_widget');
      expect(k('widgetHow'), findsOneWidget);
      expect(find.text('点左上角的「编辑」。'), findsOneWidget);
      expect(find.text('点「添加小组件」，搜「轻伴」。'), findsOneWidget);
      expect(find.text('选一个大小，点「添加小组件」。'), findsOneWidget);
      // a step is one line on this phone: no word broken in two
      for (final st in DaysFirst.widgetSteps(26)) {
        expect(t.getSize(find.text(st)).height, lessThan(30), reason: st);
      }
      expect(r(t, 'widgetHowOk').height, greaterThanOrEqualTo(44));
      expect(t.takeException(), isNull);
    });

    test('before iOS 18 the list was behind a "+"', () {
      expect(DaysFirst.widgetSteps(17), ['长按桌面的空白处，直到图标抖动。', '点左上角的「+」，搜「轻伴」。', '选一个大小，点「添加小组件」。']);
      expect(DaysFirst.widgetSteps(16), DaysFirst.widgetSteps(17));
      expect(DaysFirst.widgetSteps(18), ['长按桌面的空白处，直到图标抖动。', '点左上角的「编辑」。', '点「添加小组件」，搜「轻伴」。', '选一个大小，点「添加小组件」。']);
      expect(DaysFirst.widgetSteps(0), DaysFirst.widgetSteps(26), reason: 'not known: the newer words');
    });
  });

  group('where it is not', () {
    testWidgets('once a fast is finished both cards are gone and the sums stand there', (t) async {
      await openDays(t, usual: '19:00');
      expect(k('firstPath'), findsNothing);
      expect(k('firstLook'), findsNothing);
      expect(k('daysTotals'), findsOneWidget);
    });

    testWidgets('an early end is a finished fast too', (t) async {
      final end = DateTime(2026, 12, 26, 9).millisecondsSinceEpoch;
      await openDays(t, usual: '19:00', fasts: [
        {'id': 'e', 'start': end - 9 * H, 'end': end, 'goalH': 16.0, 'plan': '16'},
      ]);
      expect(k('firstPath'), findsNothing);
      expect(k('daysTotals'), findsOneWidget);
    });

    testWidgets('Bluemoon keeps its Days', (t) async {
      await openDays(t, fasts: const [], china: false);
      expect(k('firstPath'), findsNothing);
      expect(k('firstLook'), findsNothing);
      expect(k('firstUse'), findsOneWidget);
    });
  });

  group('how it looks', () {
    for (final (size, dark) in [(const Size(360, 780), false), (const Size(393, 852), true), (const Size(412, 915), true), (const Size(430, 932), false), (const Size(375, 667), false)]) {
      testWidgets('${size.width.toInt()} x ${size.height.toInt()}${dark ? ', dark' : ''}: 16 points at the sides, rows a finger can hit, nothing cut', (t) async {
        DaysFirst.widgets = () => true;
        await openDays(t, fasts: const [], usual: '19:00', plan: '20', size: size, dark: dark);
        final w = size.width;
        for (final id in ['firstPath', 'firstLook']) {
          expect(r(t, id).left, 16, reason: id);
          expect(r(t, id).right, w - 16, reason: id);
        }
        for (var i = 0; i < 5; i++) {
          expect(r(t, 'firstStage$i').height, greaterThanOrEqualTo(44), reason: 'stage $i');
        }
        for (final id in ['orb', 'sky', 'widget']) {
          expect(r(t, 'firstRow_$id').height, greaterThanOrEqualTo(44), reason: id);
        }
        expect(r(t, 'goToday').height, greaterThanOrEqualTo(44));
        // every word inside its card
        for (final card in ['firstPath', 'firstLook']) {
          final box = r(t, card);
          for (final e in find.descendant(of: k(card), matching: find.byType(Text)).evaluate()) {
            final b = t.getRect(find.byWidget(e.widget));
            expect(b.left, greaterThanOrEqualTo(box.left + 12), reason: (e.widget as Text).data);
            expect(b.right, lessThanOrEqualTo(box.right - 12), reason: (e.widget as Text).data);
          }
        }
        expect(t.takeException(), isNull);
        await tapKey(t, 'firstStage4');
        expect(txt(t, 'cnName'), isNotEmpty);
        expect(t.takeException(), isNull, reason: 'the page ahead at $size');
      });
    }

    testWidgets('every word reads on its card, light and dark', (t) async {
      for (final dark in [false, true]) {
        await openDays(t, fasts: const [], usual: '19:00', dark: dark);
        final p = Palette.of(t.element(k('firstPath')));
        double reads(Color a, Color b) {
          final x = Color.alphaBlend(a, b).computeLuminance(), y = b.computeLuminance();
          return ((x > y ? x : y) + .05) / ((x > y ? y : x) + .05);
        }

        for (final card in ['firstPath', 'firstLook']) {
          for (final e in find.descendant(of: k(card), matching: find.byType(Text)).evaluate()) {
            final tx = e.widget as Text;
            if (tx.data == '开始断食') continue; // on its own button, below
            expect(reads(tx.style!.color!, p.card), greaterThanOrEqualTo(4.5), reason: '${tx.data} ${dark ? 'dark' : 'light'}');
          }
        }
        final btn = t.widget<Text>(find.text('开始断食'));
        expect(reads(btn.style!.color!, p.label), greaterThanOrEqualTo(4.5));
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('节后轻断季: the cards wear the season\'s paper and the rows no colour of the sky', (t) async {
      await openDays(t, at: DateTime(2027, 2, 20, 21, 10), fasts: const [], usual: '19:00');
      final p = Palette.of(t.element(k('firstPath')));
      expect(p.bg, const Color(0xFFFBF6EC));
      expect(txt(t, 'firstLead'), '16 小时。从 19:00 开始的话，会这样过：');
      expect(t.takeException(), isNull);
      await tapKey(t, 'firstStage0');
      expect(txt(t, 'cnTitle'), '断食时的身体');
      expect(t.takeException(), isNull);
    });
  });

  test('the month of the other tests still has finished fasts', () {
    expect(finished([for (final f in month()) Fast.fromJson(f)]), isNotEmpty);
    expect(at0.hour, 21);
  });
}
