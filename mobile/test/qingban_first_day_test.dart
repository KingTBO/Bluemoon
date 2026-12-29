// 轻伴's Days before the first fast (Tengbo, 2026-12-27, after a friend's first minutes with the app: "对于一个新用户来说 …
// 没有任何的之前的记录 这个app对她来说 就是空的 … 她有点无从下手 … 尤其是在日子上 … 不要给人感觉就是 哦没了"). In place of the made-up
// week marked 示例 the page has one card until a fast is finished, 「可以先逛逛」: the things that are there before any
// fast, each a row that goes there. 0.325.0 had her plan as a line of time over three of the rows ("丙 两样都要"); with
// it built he found it "太多了 太杂了 … 还是做乙吧 … 多加一个 … 创建账号 然后登入 这样就可以备份你的断食" (0.326.0).
//
// Its limits, held here: nothing made up; the page of a stage says nothing "now" or "passed" before a fast has begun
// and never lists a stage beyond the plan; no row for the body in Care mode; the sky's row only while Today has stars,
// the widget's only on an iPhone, signing in only signed out; no button to start once a fast runs; no ticks or counts
// on the rows; gone for good once a fast is finished; Bluemoon's Days is as it was.
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/native/home_widgets.dart';
import 'package:fasting_app/screens/body_cn.dart';
import 'package:fasting_app/screens/body_sheet.dart';
import 'package:fasting_app/screens/days.dart';
import 'package:fasting_app/ui/moon_closeup.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:fasting_app/ui/qb_light.dart';
import 'package:fasting_app/ui/sky.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'me_test.dart' show step, k, r;
import 'qingban_days_test.dart' show openDays, txt, month, at0;

/// The rows of the card, in their order.
List<String> rows(WidgetTester t) => [
      for (final e in find.descendant(of: k('firstLook'), matching: find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('firstRow_'))).evaluate())
        (e.widget.key! as ValueKey<String>).value.substring(9),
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

  group('可以先逛逛', () {
    testWidgets('one card in place of the made-up week: the things that are there before any fast', (t) async {
      DaysFirst.widgets = () => true;
      await openDays(t, fasts: const [], usual: '19:00', signed: false);
      expect(k('firstUse'), findsNothing, reason: 'no made-up week');
      expect(find.text('示例'), findsNothing);
      expect(k('firstPath'), findsNothing, reason: 'no second card (0.325.0)');
      expect(find.text('可以先逛逛'), findsOneWidget);
      expect(txt(t, 'firstLead'), '这些现在就能看，不用等断食。');
      expect(rows(t), ['orb', 'sky', 'widget', 'body', 'friends', 'account']);
      for (final w in ['下拉今天的月亮', '按住星空', '把月亮放到桌面', '断食时身体会经过什么', '叫上一个搭子', '登录，备份你的断食', '换手机也带得走', '开始断食']) {
        expect(find.text(w), findsOneWidget, reason: w);
      }
      expect(t.takeException(), isNull);
    });

    testWidgets('by day there are no stars to hold, and the Sun is named', (t) async {
      DaysFirst.widgets = () => true;
      // the tests' clock is Oslo's and her city is Shanghai: 05:10 here is ten past noon there
      await openDays(t, at: DateTime(2026, 12, 26, 5, 10), fasts: const [], usual: '19:00', signed: false);
      expect(rows(t), ['orb', 'widget', 'body', 'friends', 'account']);
      expect(find.text('下拉今天的太阳'), findsOneWidget);
      expect(find.text('按住星空'), findsNothing);
    });

    testWidgets('not on an iPhone there is no widget to name', (t) async {
      DaysFirst.widgets = () => false;
      await openDays(t, fasts: const [], usual: '19:00');
      expect(rows(t), ['orb', 'sky', 'body', 'friends']);
    });

    testWidgets('signed in, nothing asks her to sign in', (t) async {
      DaysFirst.widgets = () => true;
      await openDays(t, fasts: const [], usual: '19:00');
      expect(rows(t), ['orb', 'sky', 'widget', 'body', 'friends']);
      expect(find.text('登录，备份你的断食'), findsNothing);
    });

    testWidgets('Care mode: no row for the body\'s stages', (t) async {
      DaysFirst.widgets = () => true;
      await openDays(t, fasts: const [], usual: '19:00', care: true, body: null);
      expect(rows(t), ['orb', 'sky', 'widget', 'friends']);
      expect(find.text('断食时身体会经过什么'), findsNothing);
      expect(k('goToday'), findsOneWidget);
    });

    testWidgets('they are rows, not a checklist: no tick, no count, nothing dimmed after a tap', (t) async {
      DaysFirst.widgets = () => true;
      await openDays(t, fasts: const [], usual: '19:00');
      await tapKey(t, 'firstRow_widget');
      await t.tap(k('widgetHowOk'));
      await step(t, 800);
      expect(k('widgetHow'), findsNothing);
      expect(find.descendant(of: k('firstLook'), matching: find.byType(Opacity)), findsNothing);
      expect(find.descendant(of: k('firstLook'), matching: find.textContaining(RegExp(r'\d'))), findsNothing);
    });

    testWidgets('开始断食 goes to Today', (t) async {
      await openDays(t, fasts: const [], usual: '19:00');
      expect(k('todayPull').hitTestable(), findsNothing);
      await tapKey(t, 'goToday');
      expect(k('todayPull').hitTestable(), findsOneWidget, reason: 'Today is the page on screen');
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

    testWidgets('the body\'s row opens the stages for a fast that has not begun: nothing is now, nothing has passed', (t) async {
      await openDays(t, fasts: const [], usual: '19:00');
      await tapKey(t, 'firstRow_body');
      expect(txt(t, 'cnTitle'), '断食时的身体');
      expect(txt(t, 'cnName'), '消化中');
      expect(txt(t, 'cnOwn'), '19:00 开始的话，一开始就是这一段');
      expect(k('cnChip'), findsNothing);
      expect(k('bodyBar'), findsNothing);
      expect(find.text('现在'), findsNothing);
      expect(find.text('已过'), findsNothing);
      expect(k('cnStep3'), findsOneWidget);
      expect(k('cnStep4'), findsNothing, reason: 'only the stages inside her plan of 16 hours');
      expect(FuelPainter.lastNow, -1, reason: 'the picture of the energy has no mark for now');
      await t.tap(k('cnStep3'));
      await step(t, 600);
      expect(txt(t, 'cnName'), '脂肪燃烧加快');
      expect(txt(t, 'cnHours'), '通常在断食的第 12 到 18 小时');
      expect(txt(t, 'cnOwn'), '19:00 开始的话，大约次日 07:00 到这一段');
      expect(find.textContaining('开始燃'), findsNothing, reason: '"加快", never "开始"');
      expect(find.byKey(const ValueKey('cnNote')), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('no stage beyond the plan: 12 hours end before fat burning speeds up, 20 reach the 18th hour', (t) async {
      await openDays(t, fasts: const [], usual: '20:30', plan: 'custom', customH: 12);
      await tapKey(t, 'firstRow_body');
      expect(k('cnStep2'), findsOneWidget);
      expect(k('cnStep3'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await openDays(t, fasts: const [], usual: '20:30', plan: '20');
      await tapKey(t, 'firstRow_body');
      expect(k('cnStep4'), findsOneWidget);
      expect(k('cnStep5'), findsNothing, reason: 'the 24th hour is beyond a plan of 20');
    });

    testWidgets('with no usual start the pages count from now', (t) async {
      await openDays(t, fasts: const []);
      await tapKey(t, 'firstRow_body');
      await t.tap(k('cnStep1'));
      await step(t, 600);
      expect(txt(t, 'cnOwn'), '现在开始的话，大约次日 01:10 到这一段');
    });

    test('the page\'s own line, in both languages', () {
      final start = DateTime(2026, 12, 26, 19).millisecondsSinceEpoch;
      expect(cnStageAhead(2, start: start), '19:00 开始的话，大约次日 03:00 到这一段');
      expect(cnStageAhead(1, start: start), '19:00 开始的话，大约 23:00 到这一段');
      expect(cnStageAhead(1, start: start, fromNow: true), '现在开始的话，大约 23:00 到这一段');
      expect(cnStageAhead(0, start: start, zh: false), 'Starting at 19:00, a fast begins here');
      expect(cnStageAhead(3, start: start, zh: false), 'Starting at 19:00, about 07:00 the next day');
    });

    testWidgets('signing in opens the sheet that says what it is for', (t) async {
      await openDays(t, fasts: const [], usual: '19:00', signed: false);
      await tapKey(t, 'firstRow_account');
      expect(k('phNumberStep'), findsOneWidget, reason: '轻伴 signs in with a phone number');
      expect(find.textContaining('备份'), findsWidgets);
      expect(t.takeException(), isNull);
    });
  });

  group('while the first fast runs', () {
    Map<String, dynamic> cur(DateTime start) => {'id': 'c', 'start': start.millisecondsSinceEpoch, 'goalH': 16.0, 'plan': '16'};

    testWidgets('the card stays and nothing offers to start', (t) async {
      await openDays(t, fasts: const [], usual: '19:00', cur: cur(DateTime(2026, 12, 26, 18, 42)));
      expect(k('firstLook'), findsOneWidget);
      expect(txt(t, 'firstLead'), '这些现在就能看。');
      expect(k('goToday'), findsNothing);
    });

    testWidgets('the body\'s row opens 身体此刻 itself, with what is now', (t) async {
      await openDays(t, fasts: const [], usual: '19:00', cur: cur(DateTime(2026, 12, 26, 18, 42)));
      await tapKey(t, 'firstRow_body');
      expect(txt(t, 'cnTitle'), '身体此刻');
      expect(k('cnChip'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  group('where it is not', () {
    testWidgets('once a fast is finished the card is gone and the sums stand there', (t) async {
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
        await openDays(t, fasts: const [], usual: '19:00', plan: '20', size: size, dark: dark, signed: false);
        final w = size.width, box = r(t, 'firstLook');
        expect(box.left, 16);
        expect(box.right, w - 16);
        for (final id in rows(t)) {
          expect(r(t, 'firstRow_$id').height, greaterThanOrEqualTo(44), reason: id);
        }
        expect(rows(t).length, 6);
        expect(r(t, 'goToday').height, greaterThanOrEqualTo(44));
        // every word inside the card, and no title cut short
        for (final e in find.descendant(of: k('firstLook'), matching: find.byType(Text)).evaluate()) {
          final tx = e.widget as Text, b = t.getRect(find.byWidget(tx));
          expect(b.left, greaterThanOrEqualTo(box.left + 12), reason: tx.data);
          expect(b.right, lessThanOrEqualTo(box.right - 12), reason: tx.data);
          final para = t.renderObject<RenderParagraph>(find.byWidget(tx));
          expect(para.didExceedMaxLines, isFalse, reason: '${tx.data} at $size');
        }
        expect(t.takeException(), isNull);
        await tapKey(t, 'firstRow_body');
        expect(txt(t, 'cnName'), isNotEmpty);
        expect(t.takeException(), isNull, reason: 'the page ahead at $size');
      });
    }

    testWidgets('every word reads on its card, light and dark', (t) async {
      for (final dark in [false, true]) {
        await openDays(t, fasts: const [], usual: '19:00', dark: dark, signed: false);
        final p = Palette.of(t.element(k('firstLook')));
        // the card is a lift of white on Today's sky (0.332.0): what is under a word is the two together, at the
        // card's top and at its foot
        final c = SkyScope.of(t.element(k('firstLook'))), lifts = (QbLight.card(c).gradient! as LinearGradient).colors;
        final under = [for (final b in DaysOnSky.bands(c)) for (final x in lifts) Color.alphaBlend(x, b)];
        double reads(Color a, Color b) {
          final x = Color.alphaBlend(a, b).computeLuminance(), y = b.computeLuminance();
          return ((x > y ? x : y) + .05) / ((x > y ? y : x) + .05);
        }

        for (final e in find.descendant(of: k('firstLook'), matching: find.byType(Text)).evaluate()) {
          final tx = e.widget as Text;
          if (tx.data == '开始断食') continue; // on its own button, below
          for (final on in under) {
            expect(reads(tx.style!.color!, on), greaterThanOrEqualTo(4.5), reason: '${tx.data} ${dark ? 'dark' : 'light'}');
          }
        }
        final btn = t.widget<Text>(find.text('开始断食'));
        expect(reads(btn.style!.color!, p.label), greaterThanOrEqualTo(4.5));
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('节后轻断季: the card wears the season\'s paper', (t) async {
      await openDays(t, at: DateTime(2027, 2, 20, 21, 10), fasts: const [], usual: '19:00');
      final p = Palette.of(t.element(k('firstLook')));
      // since 0.335.0 the page is the season's Today, by the sky: its ink night at nine in the evening
      expect(p.dark, isTrue);
      expect(p.label, SkyTheme.paperNight.ink);
      expect(t.takeException(), isNull);
      await tapKey(t, 'firstRow_body');
      expect(txt(t, 'cnTitle'), '断食时的身体');
      expect(t.takeException(), isNull);
    });
  });

  test('the month of the other tests still has finished fasts', () {
    expect(finished([for (final f in month()) Fast.fromJson(f)]), isNotEmpty);
    expect(at0.hour, 21);
  });
}
