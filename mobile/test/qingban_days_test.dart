// 轻伴's new Days (0.317.0; Tengbo, 2026-12-26: "彻彻底底的大改日子这一页 … 一点也不热闹 一点不personal", then of three
// layouts on a page that moves: "我非常喜欢甲 … 我很喜欢 乙的这个就是选择这个日期 然后有这个大数字 在上面 … 两者结合一下").
// The top is "甲": a greeting with her name, the total and the count side by side, and four tiles that open where they
// stand (this week, fat burning, the average, her weight as a scale whose red needle swings and rests on her weight).
// Under them is "乙"'s calendar on the page itself: the chosen day large, the month as ink dots with the 农历 day
// under each, and that day's fast as a line of time.
//
// Its limits, held here: fat burning counts from the 12th hour and no further than her own goal, with no record and
// nothing to compare; none of it in Care mode or on a plan of 12 hours or less; an early end is never red and has no
// mark; her weight is kept only when she asks, once a day, never in Care mode, and never leaves the phone with a
// widget; Bluemoon's Days is as it was.
import 'dart:convert';
import 'dart:math' as math;

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/lunar.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/native/home_widgets.dart';
import 'package:fasting_app/screens/days.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/papercut.dart';
import 'package:fasting_app/ui/qb_light.dart';
import 'package:fasting_app/ui/ruler.dart';
import 'package:fasting_app/ui/scale_dial.dart';
import 'package:fasting_app/ui/roll.dart';
import 'package:fasting_app/ui/sky.dart';
import 'package:fasting_app/ui/spring_days.dart';
import 'package:fasting_app/ui/spring_look.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'account_test.dart' show FakeSupabase, signedIn;
import 'me_test.dart' show step, k, r;
import 'real_sky_test.dart' show skyIn;
import 'support/clock.dart';

/// Saturday 26 December 2026, 21:10: 冬月十八, in no season.
final at0 = DateTime(2026, 12, 26, 21, 10);

/// The same day at 13:10, with the sun up: the page goes by the sky since 0.332.0, not by the phone's light or dark.
final noon0 = DateTime(2026, 12, 26, 13, 10);

/// Where the sky is asked for: Shanghai, or for [noon0] a place where the sun is up at the tests' own (Oslo) clock.
double _lon = 121.5;

int _ms(int y, int m, int d, int h, int min) => DateTime(y, m, d, h, min).millisecondsSinceEpoch;

/// A fast that ended on [d] at 12:24 after [h] hours.
Map<String, dynamic> _f(String id, int m, int d, double h, [double goal = 16, int y = 2026]) {
  final end = _ms(y, m, d, 12, 24);
  return {'id': id, 'start': end - (h * H).round(), 'end': end, 'goalH': goal, 'plan': goal == 12 ? '12' : '16'};
}

/// A month she can be told about: this week (Monday 21 to Saturday 26) has four goals reached, one of them two hours
/// over, an early end on Thursday and nothing on Wednesday; the week before has seven; and two older ones, one of them
/// on a 12 hour plan.
List<Map<String, dynamic>> month() => [
      _f('n28', 11, 28, 16),
      _f('d01', 12, 1, 14, 12),
      for (var d = 14; d <= 20; d++) _f('d$d', 12, d, 16),
      _f('d21', 12, 21, 16),
      _f('d22', 12, 22, 18),
      _f('d24', 12, 24, 13),
      _f('d25', 12, 25, 16),
      _f('d26', 12, 26, 16),
    ];

const weight = {'age': 30, 'kg': 62.5, 'start': 64.3, 'unit': 'kg', 'goal': 58.0};

String _seed({List<Map<String, dynamic>>? fasts, Map<String, dynamic>? body, bool care = false, String plan = '16', int customH = 16, String? name = '小满', bool dark = false, String lang = 'zh', String? usual, Map<String, dynamic>? cur}) => jsonEncode({
      'v': 1,
      'onboarded': true,
      'lang': lang,
      'profile': {'fastedBefore': true, 'safety': care},
      'planId': plan,
      'customH': customH,
      'place': {'key': 'here', 'lat': 31.2, 'lon': _lon, 'zone': 'Asia/Shanghai'},
      'cur': cur,
      if (usual != null) 'prefs': {'usualStart': usual},
      'fasts': fasts ?? month(),
      'startedAt': _ms(2026, 11, 16, 9, 0),
      'flex': {'bank': 1, 'used': <String>[]},
      'ramOn': false,
      'theme': dark ? 'dark' : 'light',
      'name': ?name,
      // as About you keeps it: a weight changed after setup has the time of the change
      if (body != null) 'body': {...body, 'at': _ms(2026, 12, 1, 8, 0), if (body['start'] != null && body['log'] == null) 'kgAt': _ms(2026, 12, 20, 8, 0)},
    });

Future<Store> _store({List<Map<String, dynamic>>? fasts, Map<String, dynamic>? body = weight, bool care = false, String plan = '16', int customH = 16, String? name = '小满', bool dark = false, bool china = true, String? usual, Map<String, dynamic>? cur, bool signed = true}) async {
  editionOverride = china ? Edition.china : null;
  if (china) CloudCfg.cnForTests = ('https://cn.example.com', 'k');
  Cloud.client = FakeSupabase().client;
  SharedPreferences.setMockInitialValues({
    'lightly:v1': _seed(fasts: fasts, body: body, care: care, plan: plan, customH: customH, name: name, dark: dark, lang: china ? 'zh' : 'en', usual: usual, cur: cur),
    if (signed) 'lightly:auth': jsonEncode({...signedIn, 'email': '', 'phone': '8613800138000'}),
    // signed out, she has answered the first welcome's agreement
    if (!signed && china) 'qingban:consent': 'yes',
  });
  deviceZoneName = 'Asia/Shanghai';
  final s = Store();
  await s.load();
  return s;
}

/// Opens 轻伴's Days at [at] on a phone of [size].
Future<Store> openDays(WidgetTester t,
    {DateTime? at, List<Map<String, dynamic>>? fasts, Map<String, dynamic>? body = weight, bool care = false, String plan = '16', int customH = 16, String? name = '小满', bool dark = false, bool china = true, bool reduce = false, bool contrast = false, Size size = const Size(393, 852), String? usual, Map<String, dynamic>? cur, bool signed = true}) async {
  pinNow(at ?? at0, t);
  // the clock of these tests is Oslo's: by day the place stands there too, so that the sun is up over it
  _lon = at == noon0 || at == DateTime(2027, 2, 20, 13, 10) ? 15 : 121.5;
  final s = await _store(fasts: fasts, body: body, care: care, plan: plan, customH: customH, name: name, dark: dark, china: china, usual: usual, cur: cur, signed: signed);
  await t.binding.setSurfaceSize(size);
  t.view.physicalSize = size * t.view.devicePixelRatio;
  addTearDown(t.view.resetPhysicalSize);
  t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: reduce, highContrast: contrast);
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await t.pumpWidget(App(store: s));
  await step(t, 800);
  await t.tap(k('tab1'));
  await step(t, 2500);
  return s;
}

String txt(WidgetTester t, String key) => t.widget<Text>(k(key)).data!;

/// The card a tile is drawn on.
BoxDecoration tileBox(WidgetTester t, String id) => t.widget<Container>(find.ancestor(of: k('tile-$id'), matching: find.byType(Container)).first).decoration! as BoxDecoration;

/// How well [a] reads on [b] (WCAG), with [a]'s own see-through laid on [b] first.
double reads(Color a, Color b) {
  final x = Color.alphaBlend(a, b).computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

Future<void> tapTile(WidgetTester t, String id) async {
  await t.ensureVisible(k('tile-$id'));
  await t.pump();
  await t.tap(k('tile-$id'));
  await step(t, 1200);
}

Future<void> see(WidgetTester t, String key) async {
  await t.ensureVisible(k(key));
  await step(t, 300);
}

void main() {
  tearDown(() {
    editionOverride = null;
    newDaysOn = true;
    DaysOnSky.on = true;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
  });

  group('the sums', () {
    Fast f(double h, double goal) => Fast(id: 'x', start: 0, end: (h * H).round(), goalH: goal);

    test('fat burning counts from the 12th hour, no further than her own goal, and not at all on a short plan', () {
      expect(burnHours(f(16, 16)), 4);
      expect(burnHours(f(13, 16)), 1, reason: 'an early end keeps what it came to');
      expect(burnHours(f(11, 16)), 0);
      expect(burnHours(f(12, 16)), 0);
      expect(burnHours(f(22, 16)), 4, reason: 'two hours or six hours over the goal earn nothing more');
      expect(burnHours(f(40, 36)), 24);
      expect(burnHours(f(14, 12)), 0, reason: 'a plan of 12 hours never lights the flame');
      expect(burnHours(const Fast(id: 'run', start: 0, goalH: 16)), 0, reason: 'a fast that still runs is not counted');
    });

    test('the total, the month and the week of the month she is told about', () {
      final fasts = [for (final j in month()) Fast.fromJson(j)], now = at0.millisecondsSinceEpoch;
      expect(burnTotal(fasts), 49);
      expect(burnTotal(fasts, from: DateTime(2026, 12).millisecondsSinceEpoch), 45);
      final w = weekOf(fasts, const [], const [], now);
      expect([for (final d in w) d.st], ['done', 'done', 'none', 'early', 'done', 'done', 'none']);
      expect([for (final d in w) d.h], [16, 18, 0, 13, 16, 16, 0]);
      expect([for (final d in w) d.burn], [4, 4, 0, 1, 4, 4, 0]);
      expect(burnShares(w), [1, 1, 0, .25, 1, 1, 0], reason: 'a hill a day, by its hours');
      expect([for (final d in w) d.ahead], [false, false, false, false, false, false, true]);
      expect(w.first.key, '2026-12-21');
    });

    test('the weeks behind her start with her first fast and keep a week with none', () {
      final fasts = [for (final j in month()) Fast.fromJson(j)], w = weeksBack(fasts, at0.millisecondsSinceEpoch);
      expect([for (final x in w) x.s], ['2026-11-23', '2026-11-30', '2026-12-07', '2026-12-14', '2026-12-21']);
      expect([for (final x in w) x.n], [1, 1, 0, 7, 5]);
      expect(w[3].h, 16);
      expect(w.last.h, closeTo(15.8, .001));
      expect(weeksBack(const [], at0.millisecondsSinceEpoch), isEmpty);
    });

    test('the needle comes in from the left, sways over and back once, and rests in the middle', () {
      expect(ScaleDial.needleAt(0), -24);
      expect(ScaleDial.needleAt(1), 0);
      // where it turns round: "最多晃个两三下就Ok了" (0.335.1; it turned six times before)
      final turns = <double>[];
      for (var i = 1; i < 200; i++) {
        final was = ScaleDial.needleAt((i - 1) / 200), a = ScaleDial.needleAt(i / 200), next = ScaleDial.needleAt((i + 1) / 200);
        expect(a.abs(), lessThan(24));
        if ((a - was) * (next - a) < 0) turns.add(a);
        if (i >= 180) expect(a.abs(), lessThan(.5), reason: 'it has settled before it stops');
      }
      expect(turns, hasLength(2), reason: 'in, over, back and at rest: two or three sways, never more');
      expect(turns.first, inInclusiveRange(8, 13), reason: 'over to the right, so it is seen to swing and does not slide');
      expect(turns.last, inInclusiveRange(-4, -1), reason: 'and a little back to the left');
      expect(ScaleDial.swing, const Duration(milliseconds: 1600), reason: 'fewer sways, and each of them slower');
    });
  });

  group('her weight', () {
    test('the list is the starting weight, what she kept, and About you when that is newer', () async {
      pinNow(at0);
      final s = await _store();
      expect([for (final e in s.weights) e.kg], [64.3, 62.5]);
      expect(s.weights.first.first, isTrue);
      final one = await _store(body: {'age': 30, 'kg': 60.0, 'unit': 'kg'});
      expect([for (final e in one.weights) e.kg], [60.0]);
      expect((await _store(body: null)).weights, isEmpty);
    });

    test('one entry a day: a second one on the same day takes its place, and About you follows', () async {
      pinNow(at0);
      final s = await _store(body: {'age': 30, 'kg': 64.3, 'unit': 'kg'}), now = at0.millisecondsSinceEpoch;
      s.logWeight(63.26, now - 2 * D);
      s.logWeight(62.9, now);
      s.logWeight(62.7, now + 20 * 60000);
      expect([for (final e in s.weights) e.kg], [64.3, 63.26, 62.7]);
      expect(s.body!['kg'], 62.7);
      expect(s.body!['start'], 64.3, reason: 'the starting weight is kept');
      expect(s.body!['kgAt'], now + 20 * 60000);
      expect((s.body!['log'] as List).length, 2);
    });

    test('never in Care mode, and never for someone who gave no weight', () async {
      pinNow(at0);
      final care = await _store(care: true, body: {'age': 30, 'kg': 60.0, 'unit': 'kg'});
      care.logWeight(59, at0.millisecondsSinceEpoch);
      expect(care.body?['log'], isNull);
      final none = await _store(body: null);
      none.logWeight(59, at0.millisecondsSinceEpoch);
      expect(none.body, isNull);
    });

    test('the list is cut at 400 entries, the oldest first', () async {
      pinNow(at0);
      final s = await _store(body: {'age': 30, 'kg': 64.0, 'unit': 'kg'});
      for (var i = 420; i >= 0; i--) {
        s.logWeight(60 + i / 100, at0.millisecondsSinceEpoch - i * D);
      }
      expect((s.body!['log'] as List).length, 400);
      expect(s.weights.last.kg, 60);
    });

    test('a widget is told nothing of it', () async {
      pinNow(at0);
      final s = await _store();
      s.logWeight(61.8, at0.millisecondsSinceEpoch);
      final out = jsonEncode(HomeWidgets.payload(s, at0.millisecondsSinceEpoch));
      for (final w in ['61.8', '62.5', '64.3', '"kg"', '"log"', '"goal"']) {
        expect(out.contains(w), isFalse, reason: '$w in the widgets\' snapshot');
      }
    });
  });

  group('the top of the page', () {
    testWidgets('a greeting with her name, the day with 轻伴, the total and the count each with its own label', (t) async {
      await openDays(t);
      expect(txt(t, 'daysHello'), '晚上好，小满');
      expect(txt(t, 'daysHelloSub'), '和轻伴的第 30 天 · 冬月十八');
      expect(find.descendant(of: k('stHours'), matching: find.text('累计断食')), findsOneWidget);
      expect(find.descendant(of: k('stHours'), matching: find.text('小时')), findsOneWidget);
      expect(find.descendant(of: k('stFasts'), matching: find.text('断食次数')), findsOneWidget);
      expect(find.descendant(of: k('stFasts'), matching: find.text('14')), findsOneWidget);
      expect(k('totSince'), findsNothing, reason: 'the greeting says since when');
      // written on the page itself, in line with the greeting and with no card round them (0.332.0)
      expect(r(t, 'stHours').left, r(t, 'daysHello').left);
      expect(find.descendant(of: k('daysTotals'), matching: find.byType(DecoratedBox)), findsNothing);
      expect(t.widget<Text>(find.descendant(of: k('stFasts'), matching: find.text('14'))).style!.fontSize, 58, reason: 'the page\'s one large thing');
      expect(r(t, 'stHours').right, lessThan(r(t, 'stFasts').left));
      expect(find.text('连续'), findsNothing, reason: 'Today has the days in a row; Days does not say them again');
    });

    testWidgets('the greeting goes by the hour, and stands without a name', (t) async {
      expect(daysHello(3, '小满', true), '夜深了，小满');
      expect(daysHello(7, '小满', true), '早上好，小满');
      expect(daysHello(12, '小满', true), '中午好，小满');
      expect(daysHello(15, '小满', true), '下午好，小满');
      expect(daysHello(23, '小满', true), '晚上好，小满');
      expect(daysHello(7, null, true), '早上好');
      expect(daysHello(7, '  ', true), '早上好');
      await openDays(t, at: DateTime(2026, 12, 26, 7, 30), name: null);
      expect(txt(t, 'daysHello'), '早上好');
    });

    testWidgets('before a first fast: the day alone, an example in ink, and no sums of nothing', (t) async {
      await openDays(t, fasts: const []);
      expect(txt(t, 'daysHelloSub'), '农历冬月十八');
      expect(k('daysTotals'), findsNothing);
      expect(k('tile-week'), findsNothing);
      expect(k('tile-weight'), findsOneWidget, reason: 'the weight of setup is hers already');
      expect(r(t, 'tile-weight').width, 393 - 32, reason: 'a tile alone is as wide as the page');
    });
  });

  group('fat burning is seven warm hills', () {
    // a day of the week with a fast of [h] hours on a goal of [goal], and the heights of the week's hills
    List<double> up(List<(int, double, double)> days) {
      final m = DateTime(2026, 12, 21, 20);
      return burnShares(weekOf([
        for (final (d, h, goal) in days)
          () {
            final end = m.add(Duration(days: d)).millisecondsSinceEpoch;
            return Fast(id: 'x$d-$h', start: end - (h * H).round(), end: end, goalH: goal);
          }(),
      ], const [], const [], DateTime(2026, 12, 27, 21).millisecondsSinceEpoch));
    }

    test('a hill is as high as its hours: 8 twice as high as 4', () {
      expect(up([(0, 16, 16), (1, 18, 18), (2, 16, 16), (3, 20, 20), (4, 16, 16), (5, 16, 16)]), [.5, .75, .5, 1, .5, .5, 0], reason: 'the week on his phone');
      expect(up([(0, 16, 16), (1, 16, 16)]), [1, 1, 0, 0, 0, 0, 0]);
    });

    test('the hours past her goal make no hill higher', () {
      expect(up([(0, 16, 16), (1, 22, 16)]), [1, 1, 0, 0, 0, 0, 0]);
    });

    test('an early end is part of a hill, also when it is the only one of the week', () {
      expect(up([(0, 14, 16)]), [.5, 0, 0, 0, 0, 0, 0]);
      expect(up([(0, 14, 16), (1, 16, 16)]), [.5, 1, 0, 0, 0, 0, 0]);
    });

    test('no hill without fat burning, and one that can be seen beside a very long fast', () {
      expect(up([]), everyElement(0));
      expect(up([(0, 11, 16), (1, 14, 12)]), everyElement(0));
      expect(up([(0, 13, 16), (2, 72, 72)]), [.06, 0, 1, 0, 0, 0, 0]);
    });

    test('two fasts in one day are one hill of their hours together, as the number over it says', () {
      final d = _ms(2026, 12, 23, 20, 0);
      final w = weekOf([
        Fast(id: 'a', start: d - 30 * H, end: d - 14 * H, goalH: 16),
        Fast(id: 'b', start: d - 3 * H, end: d, goalH: 16),
      ], const [], const [], at0.millisecondsSinceEpoch);
      expect(w[2].burn, 4);
      expect(burnShares(w)[2], 1);
    });

    BurnHills small(WidgetTester t) => t.widget<CustomPaint>(k('burnMini')).painter! as BurnHills;
    BurnHills large(WidgetTester t) => t.widget<CustomPaint>(k('burnHills')).painter! as BurnHills;

    testWidgets('the tile and the open one have a hill a day, as high as its hours', (t) async {
      await openDays(t, at: noon0);
      expect(small(t).share, [1, 1, 0, .25, 1, 1, 0]);
      expect(small(t).mini, isTrue);
      expect(small(t).warm, const Color(0xFFF28A1B), reason: 'the body\'s orange, the one colour of it');
      await tapTile(t, 'burn');
      final w = large(t);
      expect(w.share, [1, 1, 0, .25, 1, 1, 0]);
      expect(w.h, [4, 4, 0, 1, 4, 4, 0], reason: 'the hours stand over the hills');
      expect(w.under, ['一', '二', '三', '四', '五', '六', '日']);
      expect(w.bold, 5);
      expect(find.bySemanticsLabel(RegExp('周四 1.0 小时')), findsOneWidget);
      expect(txt(t, 'tileNum-burn'), '49.0', reason: 'the sums are what they were');
    });

    test('no hill leaves the picture, and the hours have their room over it', () {
      const p = BurnHills([1, .5, 0, 1.4, 1, 1, 1], [4, 2, 0, 60, 4, 4, 4], under: ['', '', '', '', '', '', ''], warm: Color(0xFFF28A1B), text: Color(0xFF000000), text2: Color(0xFF000000));
      const size = Size(329, BurnHills.height);
      expect(p.top(0, size).dy, 20);
      expect(p.top(1, size).dy, 75);
      expect(p.top(2, size).dy, 130);
      expect(p.top(3, size).dy, 20, reason: 'never over the top');
      expect(p.top(0, size).dy - 16, greaterThanOrEqualTo(0));
    });

    testWidgets('an early end is a lower hill in the same orange, never red', (t) async {
      await openDays(t, at: noon0, fasts: [...month().where((e) => e['id'] != 'd26'), _f('e', 12, 26, 14)]);
      expect(small(t).share[5], .5);
      expect(small(t).warm, const Color(0xFFF28A1B));
    });

    testWidgets('the average beside it keeps its bars, and the ring is gone', (t) async {
      await openDays(t);
      expect(find.descendant(of: k('tile-burn'), matching: k('burnMini')), findsOneWidget);
      expect(k('burnMini'), findsOneWidget);
      expect(k('burnRing'), findsNothing);
      expect(r(t, 'burnMini').top, greaterThanOrEqualTo(r(t, 'tileNum-burn').bottom), reason: 'the hills stand under the number');
      expect(r(t, 'tile-burn').height, r(t, 'tile-avg').height);
    });

    testWidgets('the first and the last hill are whole, in the tile\'s own margin', (t) async {
      final key = GlobalKey();
      const warm = Color(0xFFF28A1B), black = Color(0xFF000000);
      await t.pumpWidget(Center(
        child: RepaintBoundary(
          key: key,
          child: const SizedBox(
            width: 400,
            height: 190,
            child: Center(child: SizedBox(width: 329, height: BurnHills.height, child: CustomPaint(painter: BurnHills([1, 0, 0, 0, 0, 0, 1], [4, 0, 0, 0, 0, 0, 4], under: ['', '', '', '', '', '', ''], warm: warm, text: black, text2: black)))),
          ),
        ),
      ));
      await t.runAsync(() async {
        final im = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
        final px = (await im.toByteData())!;
        int a(double x, double y) => px.getUint8((y.round() * im.width + x.round()) * 4 + 3);
        // 20 over the foot, as far out on either side of the middle of the first and of the last day
        for (final c in [35.5 + 23.5, 35.5 + 329 - 23.5]) {
          for (final d in [-20.0, 20.0]) {
            expect(a(c + d, 20 + 130 - 10), greaterThan(20), reason: 'nothing of the hill at $c is cut at $d');
          }
        }
        im.dispose();
      });
    });
  });

  group('the tiles', () {
    testWidgets('three of them: fat burning and the average side by side, her weight a row under them, and no 这一周', (t) async {
      await openDays(t);
      expect(k('tile-week'), findsNothing);
      expect(find.text('这一周'), findsNothing);
      expect(txt(t, 'tileNum-burn'), '49.0');
      expect(txt(t, 'tileNum-avg'), '15.8');
      expect(txt(t, 'tileNum-weight'), '62.5');
      final a = r(t, 'tile-burn'), b = r(t, 'tile-avg'), c = r(t, 'tile-weight');
      expect(a.left, 16);
      expect(b.right, 393 - 16);
      expect(b.left - a.right, 10);
      expect(a.top, b.top);
      expect(a.height, b.height, reason: 'the two of a row are one height');
      expect(a.width, b.width);
      expect(c.top - a.bottom, 10);
      expect(c.width, 393 - 32);
      // in the row the scale stands beside the words, and the arrow where the other tiles have it
      expect(c.height, lessThan(a.height));
      expect(r(t, 'scaleMini').left, greaterThan(r(t, 'tileNum-weight').right));
      expect(r(t, 'scaleMini').right, lessThan(c.right - 14));
      expect(k('tileMore-weight'), findsNothing);
    });

    testWidgets('a tap opens a tile where it stands, as wide as the page, and a second tap closes it', (t) async {
      await openDays(t);
      await tapTile(t, 'burn');
      expect(k('tileMore-burn'), findsOneWidget);
      expect(r(t, 'tile-burn').width, 393 - 32);
      expect(find.descendant(of: k('burnWeek'), matching: find.textContaining('17.0', findRichText: true)), findsOneWidget);
      expect(find.descendant(of: k('burnMonth'), matching: find.textContaining('45.0', findRichText: true)), findsOneWidget);
      expect(txt(t, 'burnSay'), '从每次断食的第 12 小时算起，只算到你自己的目标为止。');
      for (final w in ['最长', '纪录', '记录', '超过', '排名']) {
        expect(find.descendant(of: k('tile-burn'), matching: find.textContaining(w)), findsNothing, reason: 'no record and nothing to compare: $w');
      }
      // the others keep their place in the order under it, each as wide as the page
      expect(r(t, 'tile-avg').top, greaterThan(r(t, 'tile-burn').bottom));
      expect(r(t, 'tile-avg').width, 393 - 32);
      expect(r(t, 'tile-weight').top, greaterThan(r(t, 'tile-avg').bottom));
      await tapTile(t, 'burn');
      expect(k('tileMore-burn'), findsNothing);
      expect(r(t, 'tile-burn').width, lessThan(200));
    });

    testWidgets('one tile is open at a time', (t) async {
      await openDays(t);
      await tapTile(t, 'weight');
      expect(k('tileMore-weight'), findsOneWidget);
      await tapTile(t, 'avg');
      expect(k('tileMore-weight'), findsNothing);
      expect(k('tileMore-avg'), findsOneWidget);
      expect(k('avgSay'), findsOneWidget);
    });

    testWidgets('an opened tile is brought above the tab bar', (t) async {
      await openDays(t, size: const Size(375, 667));
      await tapTile(t, 'weight');
      expect(r(t, 'tile-weight').bottom, lessThanOrEqualTo(667 - 60), reason: 'the whole card can be seen over the tab bar');
    });

    testWidgets('Care mode has the average only, as a row: no fat burning, no weight, no cheat day in the legend', (t) async {
      await openDays(t, care: true, body: null);
      expect(k('tile-avg'), findsOneWidget);
      expect(r(t, 'tile-avg').width, 393 - 32);
      expect(r(t, 'tile-avg').height, lessThan(90), reason: 'the bars stand beside the words');
      expect(k('tile-burn'), findsNothing);
      expect(k('tile-weight'), findsNothing);
      await see(t, 'legend');
      expect(find.descendant(of: k('legend'), matching: find.text('弹性日')), findsNothing);
      expect(find.descendant(of: k('legend'), matching: find.text('达成目标')), findsOneWidget);
      expect(k('ddStages-d26'), findsNothing, reason: 'no stages in Care mode, as everywhere');
      expect(k('ddHours-d26'), findsOneWidget);
    });

    testWidgets('a plan of 12 hours with no flame behind it has no fat burning tile', (t) async {
      await openDays(t, plan: 'custom', customH: 12, fasts: [for (var d = 20; d <= 26; d++) _f('s$d', 12, d, 12, 12)]);
      expect(k('tile-burn'), findsNothing);
      expect(r(t, 'tile-avg').width, 393 - 32);
      expect(r(t, 'tile-weight').width, 393 - 32);
      expect(r(t, 'tile-avg').height, r(t, 'tile-weight').height, reason: 'two rows of one height');
    });

    testWidgets('without a weight there is no weight tile, and nothing asks for one', (t) async {
      await openDays(t, body: null);
      expect(k('tile-weight'), findsNothing);
      expect(find.textContaining('体重'), findsNothing);
      expect(r(t, 'tile-avg').top, r(t, 'tile-burn').top);
    });
  });

  // 0.318.0 (Tengbo, 2026-12-26, with 0.317.0 on his phone: "就是黑白两道，但是很难去区分 … 不要做的就是一个颜色放在一块", then
  // "我们要不要试一下 用 那个天空的颜色变化", and from real pages picked "天色，拉开的这一版").
  // Since 0.332.0 the page stands on Today's sky and the four colours are switched off with it (the group after this
  // one); the page of 0.331 is kept behind the switch, and so are its rules.
  group('with the sky switched off, the tiles of 0.331 (雾色)', () {
    const ids = ['week', 'burn', 'avg', 'weight'];
    setUp(() => DaysOnSky.on = false);

    testWidgets('four tiles two by two, 这一周 among them, and the totals in their card', (t) async {
      await openDays(t);
      expect(txt(t, 'tileNum-week'), '5');
      expect(r(t, 'tile-week').top, r(t, 'tile-burn').top);
      expect(r(t, 'tile-avg').top, r(t, 'tile-weight').top);
      expect(txt(t, 'totSince'), '自 2026 年 11 月 27 日起');
      expect(k('daysSky'), findsNothing);
      await tapTile(t, 'week');
      expect(txt(t, 'weekSay'), '这一周一共断食 79.0 小时。');
    });

    for (final dark in [false, true]) {
      testWidgets('each tile has its own colour of Today\'s sky, growing towards its foot${dark ? ', dark' : ''}', (t) async {
        await openDays(t, dark: dark);
        final card = dark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
        final foots = <Color>[];
        for (final id in ids) {
          final g = tileBox(t, id).gradient;
          expect(g, isA<LinearGradient>(), reason: id);
          final lg = g! as LinearGradient;
          expect(lg.begin, Alignment.topCenter);
          expect(lg.end, Alignment.bottomCenter);
          expect(lg.colors, DaysSky.ground(id, dark, card), reason: id);
          // more of the sky at the foot than at the top, and the card under both
          double far(Color c) => (c.r - card.r).abs() + (c.g - card.g).abs() + (c.b - card.b).abs();
          expect(far(lg.colors[1]), greaterThan(far(lg.colors[0]) * 1.8), reason: id);
          foots.add(lg.colors[1]);
        }
        // told apart at a glance: no two tiles have the same colour at their foot, and since the page is one tone
        // (0.320.0) it is their hue that tells them apart: 40 degrees at least between any two
        for (var i = 0; i < foots.length; i++) {
          for (var j = i + 1; j < foots.length; j++) {
            final a = foots[i], b = foots[j], d = (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs();
            expect(d, greaterThan(.05), reason: '${ids[i]} and ${ids[j]}');
            final ha = HSLColor.fromColor(DaysSky.sky(ids[i], dark)).hue, hb = HSLColor.fromColor(DaysSky.sky(ids[j], dark)).hue, dh = (ha - hb).abs();
            expect(dh > 180 ? 360 - dh : dh, greaterThanOrEqualTo(40), reason: 'the hues of ${ids[i]} and ${ids[j]}');
          }
        }
      });

      testWidgets('on its sky every word reads and every picture can be seen${dark ? ', dark' : ''}', (t) async {
        await openDays(t, dark: dark);
        final card = dark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
        const names = {'week': '这一周', 'burn': '燃脂时长', 'avg': '平均时长', 'weight': '体重'};
        for (final id in ids) {
          final g = DaysSky.ground(id, dark, card);
          final num = t.widget<Text>(k('tileNum-$id')).style!.color!;
          final small = t.widget<Text>(find.descendant(of: k('tile-$id'), matching: find.text(names[id]!))).style!.color!;
          expect(num, dark ? const Color(0xFFFFFFFF) : const Color(0xFF000000), reason: 'the number stays ink on $id');
          for (final at in g) {
            expect(reads(num, at), greaterThan(6.5), reason: id);
            expect(reads(small, at), greaterThanOrEqualTo(4.5), reason: 'the small words on $id');
          }
        }
        // the pictures: this week's dots, the average's bars and the needle at 3 to 1 on the tile's foot; fat burning
        // keeps the body's own orange, as bright as it is everywhere in the app
        final warm = dark ? const Color(0xFFFF9F0A) : const Color(0xFFF28A1B), seal = dark ? const Color(0xFFFF7A6E) : const Color(0xFFB7312C);
        for (final id in ids) {
          final hue = DaysSky.hue(id, dark, warm, seal), foot = DaysSky.ground(id, dark, card)[1];
          expect(reads(hue, foot), greaterThanOrEqualTo(id == 'burn' ? 2.0 : 3.0), reason: id);
        }
        expect(DaysSky.hue('burn', dark, warm, seal), warm);
        expect(DaysSky.hue('weight', dark, warm, seal), seal, reason: 'the needle is the ruler\'s seal red');
        // this week's dots are drawn in the tile's blue
        final dots = t.widgetList<CustomPaint>(find.descendant(of: k('tile-week'), matching: find.byType(CustomPaint))).map((c) => c.painter).whereType<DayDot>().toList();
        expect(dots.length, 7);
        for (final d in dots) {
          expect(d.ink, DaysSky.hue('week', dark, warm, seal));
        }
        // and the scale's rings are cut out in the tile's own ground, not in white
        final dial = t.widget<ScaleDial>(k('scaleMini'));
        expect(dial.ground, isNot(card));
        expect(dial.mark, seal);
      });
    }

    test('the four are a blue, an apricot, a violet and a rose in one greyed tone, between a floor and a ceiling', () {
      expect(DaysSky.sky('week', false), const Color(0xFF8DABC9));
      expect(DaysSky.sky('burn', false), const Color(0xFFDDB38B));
      expect(DaysSky.sky('avg', false), const Color(0xFFA398BF));
      expect(DaysSky.sky('weight', false), const Color(0xFFCF9EAA));
      for (final dark in [false, true]) {
        final hsl = [for (final id in ids) HSLColor.fromColor(DaysSky.sky(id, dark))];
        // the hues the sky gave them: blue, orange, violet, rose
        expect(hsl[0].hue, inInclusiveRange(195, 225));
        expect(hsl[1].hue, inInclusiveRange(20, 40));
        expect(hsl[2].hue, inInclusiveRange(245, 270));
        expect(hsl[3].hue, inInclusiveRange(335, 360));
        // one depth: no tile lighter or darker than the next by more than a little
        final ls = [for (final h in hsl) h.lightness]..sort();
        expect(ls.last - ls.first, lessThan(.08), reason: 'dark $dark');
        // greyed, and still a colour: never as bright as the skies of 0.318 (blue .72, orange .91), never a grey
        for (final h in hsl) {
          expect(h.saturation, inInclusiveRange(.15, .6), reason: 'dark $dark');
        }
      }
      // a wash, never the sky itself: the card stays a card and the words stay ink
      expect(DaysSky.top, inInclusiveRange(.06, .16));
      expect(DaysSky.foot, inInclusiveRange(.24, .38));
      expect(DaysSky.topDark, inInclusiveRange(.1, .22));
      expect(DaysSky.footDark, inInclusiveRange(.3, .46));
      expect(DaysSky.on, isTrue);
    });

    testWidgets('an opened tile keeps its sky, and its bars their colour', (t) async {
      await openDays(t);
      await tapTile(t, 'avg');
      expect(tileBox(t, 'avg').gradient, isA<LinearGradient>());
      final say = t.widget<Text>(k('avgSay')).style!.color!;
      expect(reads(say, DaysSky.ground('avg', false, const Color(0xFFFFFFFF))[1]), greaterThanOrEqualTo(4.5), reason: 'the line at the foot, where the sky is strongest');
    });

    testWidgets('Care mode\'s two tiles wear theirs too', (t) async {
      await openDays(t, care: true, body: null);
      expect(tileBox(t, 'week').gradient, isA<LinearGradient>());
      expect(tileBox(t, 'avg').gradient, isA<LinearGradient>());
    });

    testWidgets('in 节后轻断季 the tiles have no sky: white, the season\'s ink, and the warm corner on fat burning', (t) async {
      await openDays(t, at: DateTime(2027, 2, 20, 21, 10), fasts: [for (var d = 14; d <= 20; d++) _f('s$d', 2, d, 16, 16, 2027)]);
      expect(tileBox(t, 'week').gradient, isNull);
      expect(tileBox(t, 'avg').gradient, isNull);
      expect(tileBox(t, 'weight').gradient, isNull);
      expect(tileBox(t, 'week').color, const Color(0xFFFFFFFF));
      expect(tileBox(t, 'burn').gradient, isA<RadialGradient>());
      final dots = t.widgetList<CustomPaint>(find.descendant(of: k('tile-week'), matching: find.byType(CustomPaint))).map((c) => c.painter).whereType<DayDot>();
      expect(dots, isNotEmpty);
      expect(dots.every((d) => d.ink == const Color(0xFF2A221C)), isTrue, reason: 'the paper\'s warm ink, not a sky and not black');
    });

    testWidgets('with Increase Contrast the tiles are as they were', (t) async {
      await openDays(t, contrast: true);
      expect(tileBox(t, 'week').gradient, isNull);
      expect(tileBox(t, 'burn').gradient, isA<RadialGradient>());
      expect((t.widget<CustomPaint>(k('burnMini')).painter! as BurnHills).strong, isTrue, reason: 'the hills and the dots are easier to see');
      expect(t.widget<ScaleDial>(k('scaleMini')).ground, const Color(0xFFFFFFFF));
    });

    for (final dark in [false, true]) {
      testWidgets('the calendar\'s dots are a grey blue of the same family, not black${dark ? ' and not white, dark' : ''}', (t) async {
        await openDays(t, dark: dark);
        await see(t, 'legend');
        DayDot dot(String key) => t.widget<CustomPaint>(k('dot-$key')).painter! as DayDot;
        final ink = dark ? const Color(0xFFFFFFFF) : const Color(0xFF000000), page = dark ? const Color(0xFF000000) : const Color(0xFFF2F2F7);
        final blue = DaysSky.dot(dark);
        expect(blue, dark ? const Color(0xFF5C6C90) : const Color(0xFF3F4D6C));
        // a goal reached: the grey blue with a white number that reads, and a dot that stands on the page
        final done = dot('2026-12-25');
        expect(done.st, 'done');
        expect(done.ink, blue);
        expect(done.onInk, const Color(0xFFFFFFFF));
        expect(reads(done.onInk, done.ink), greaterThanOrEqualTo(4.5));
        expect(reads(done.ink, page), greaterThanOrEqualTo(3));
        // it is of the tiles' family: the hue of this week's blue, a little to the violet, and as grey as they are
        final h = HSLColor.fromColor(blue);
        expect(h.hue, inInclusiveRange(205, 235));
        expect(h.saturation, inInclusiveRange(.15, .6));
        // an early end: the same blue from below on a pale ground of it, its number read on both parts
        final early = dot('2026-12-24');
        expect(early.st, 'early');
        expect(early.ink, blue);
        expect(early.soft, DaysSky.dotSoft(dark));
        final pale = Color.alphaBlend(early.soft, page);
        expect(reads(early.over ?? early.ink, pale), greaterThanOrEqualTo(4.5), reason: 'the upper part of the number');
        expect(reads(early.onInk, early.ink), greaterThanOrEqualTo(4.5), reason: 'the lower part');
        // a day without a fast keeps the page's ink, and so does the large number over the month
        final none = dot('2026-12-23');
        expect(none.st, 'none');
        expect(none.plain, ink);
        expect(t.widget<Text>(k('calDay')).style!.color, ink);
        // today's ring is the warm one, the chosen day's the dots' own
        expect(dot('2026-12-26').warm, dark ? const Color(0xFFFF9F0A) : const Color(0xFFF28A1B));
        // the legend says it in the same colour
        final legend = t.widgetList<CustomPaint>(find.descendant(of: k('legend'), matching: find.byType(CustomPaint))).map((c) => c.painter).whereType<DayDot>().toList();
        expect(legend, isNotEmpty);
        expect(legend.every((d) => d.ink == blue && d.soft == DaysSky.dotSoft(dark)), isTrue);
      });
    }

    test('the one bright colour on the page is the body\'s orange', () {
      for (final dark in [false, true]) {
        final warm = dark ? const Color(0xFFFF9F0A) : const Color(0xFFF28A1B), seal = dark ? const Color(0xFFFF7A6E) : const Color(0xFFB7312C);
        expect(HSLColor.fromColor(DaysSky.hue('burn', dark, warm, seal)).saturation, greaterThan(.8));
        for (final id in ['week', 'avg']) {
          expect(HSLColor.fromColor(DaysSky.hue(id, dark, warm, seal)).saturation, lessThan(.5), reason: '$id, dark $dark');
        }
        expect(HSLColor.fromColor(DaysSky.dot(dark)).saturation, lessThan(.5));
      }
    });

    testWidgets('with Increase Contrast the calendar\'s dots are ink, as they were', (t) async {
      await openDays(t, contrast: true);
      await see(t, 'legend');
      final done = t.widget<CustomPaint>(k('dot-2026-12-25')).painter! as DayDot;
      expect(done.ink, const Color(0xFF000000));
      expect(done.onInk, const Color(0xFFFFFFFF));
      final legend = t.widgetList<CustomPaint>(find.descendant(of: k('legend'), matching: find.byType(CustomPaint))).map((c) => c.painter).whereType<DayDot>();
      expect(legend.every((d) => d.ink == const Color(0xFF000000)), isTrue);
    });
  });

  // 0.332.0 (Tengbo, 2026-12-28, passing on that Days looks "有点花里胡哨 … 和今天的页面不是很搭 … 没有高级感了": "好的 我同意" to
  // one page with Today; of 这一周 "可以不要 因为它给的作用真的不多"; and from real pages picked "丙二 累计直接站在天上").
  group('the page stands on Today\'s sky', () {
    LinearGradient ground(WidgetTester t) => (t.widget<AnimatedContainer>(k('daysSky')).decoration! as BoxDecoration).gradient! as LinearGradient;
    SkyTheme sky(WidgetTester t) => SkyScope.of(t.element(k('daysTotals')));
    DayDot dot(WidgetTester t, String key) => t.widget<CustomPaint>(k('dot-$key')).painter! as DayDot;
    double far(Color a, Color b) => [(a.r - b.r).abs(), (a.g - b.g).abs(), (a.b - b.b).abs()].reduce(math.max) * 255;

    for (final (name, at, dark) in [('at noon', noon0, false), ('at night', at0, false), ('at noon on a dark phone', noon0, true)]) {
      testWidgets('$name: the ground is that sky, the cards Today\'s own, and the pictures one ink', (t) async {
        await openDays(t, at: at, dark: dark);
        final c = sky(t), deep = at == at0 || dark;
        expect(c.dark, deep);
        expect(ground(t).colors, DaysOnSky.bands(c));
        // the top of the sky, where the two pages meet the eye first, is Today's: to the point under white words, and a
        // hair lighter at noon, where dark ones would not quite read on the blue of the very top (0.333.0)
        expect(far(ground(t).colors.first, c.bands.first), lessThan(deep ? .01 : 12));
        for (final id in ['burn', 'avg', 'weight']) {
          expect(tileBox(t, id).gradient, QbLight.card(c).gradient, reason: '$id: no colour of its own');
          expect(find.ancestor(of: k('tile-$id'), matching: find.byWidgetPredicate((w) => w is QbLift && w.kind == QbLiftKind.card)), findsOneWidget, reason: id);
        }
        // the colours left: the body's orange, the needle's red and today's warm ring; all else is one ink
        final ink = DaysOnSky.ink(deep), warm = deep ? const Color(0xFFFF9F0A) : const Color(0xFFF28A1B);
        expect((t.widget<CustomPaint>(k('burnMini')).painter! as BurnHills).warm, warm);
        expect(t.widget<ScaleDial>(k('scaleMini')).mark, deep ? const Color(0xFFFF7A6E) : const Color(0xFFB7312C));
        await see(t, 'legend');
        for (final key in ['2026-12-25', '2026-12-24', '2026-12-26']) {
          expect(dot(t, key).ink, ink);
          expect(dot(t, key).onInk, DaysOnSky.inkOn(deep));
          expect(dot(t, key).warm, warm);
        }
        expect(t.widget<Text>(k('calDay')).style!.color, c.ink);
        final legend = t.widgetList<CustomPaint>(find.descendant(of: k('legend'), matching: find.byType(CustomPaint))).map((c) => c.painter).whereType<DayDot>();
        expect(legend.every((d) => d.ink == ink), isTrue);
      });
    }

    test('every word and picture reads on every part of it, at every hour, in four cities, light and dark', () {
      const cities = {'上海': PlaceInfo(31.23, 121.47, 8), '广州': PlaceInfo(23.13, 113.26, 8), '漠河': PlaceInfo(53.48, 122.37, 8), '乌鲁木齐': PlaceInfo(43.83, 87.62, 8)};
      for (final dim in [false, true]) {
        for (final c in cities.entries) {
          for (final mo in [3, 6, 9, 12]) {
            final day = DateTime.utc(2026, mo, 21).millisecondsSinceEpoch;
            for (var m = 0; m < 1440; m += 3) {
              final at = day + m * 60000, s = skyIn(c.value, at, dim: dim), alt = sunHeight(c.value, at).alt, why = '${c.key} month $mo minute $m dim $dim';
              // the few minutes in which a light phone's sky turns from dark to light, as on Today
              final turning = !dim && alt > -4.2 && alt < -2.2;
              final g = DaysOnSky.bands(s), quiet = DaysOnSky.quiet(s, g), ink = DaysOnSky.ink(s.dark), soft = DaysOnSky.inkSoft(s.dark);
              final cards = (QbLight.card(s).gradient! as LinearGradient).colors;
              for (final b in g) {
                expect(reads(s.ink, b), greaterThanOrEqualTo(turning ? 3.5 : 4.5), reason: why);
                expect(reads(quiet, b), greaterThanOrEqualTo(turning ? 3.5 : 4.5), reason: why);
                if (turning) continue;
                expect(reads(ink, b), greaterThanOrEqualTo(3), reason: 'a dot, $why');
                expect(reads(s.ink, Color.alphaBlend(soft, b)), greaterThanOrEqualTo(4), reason: 'the number of an early end over its line, $why');
                for (final x in cards) {
                  final on = Color.alphaBlend(x, b);
                  expect(reads(s.ink, on), greaterThanOrEqualTo(4.5), reason: 'on a card, $why');
                  expect(reads(quiet, on), greaterThanOrEqualTo(4.5), reason: 'quiet on a card, $why');
                  expect(reads(ink, on), greaterThanOrEqualTo(3), reason: 'a bar, $why');
                }
              }
            }
          }
        }
        expect(reads(DaysOnSky.inkOn(dim), DaysOnSky.ink(dim)), greaterThan(7));
      }
    });

    test('at night the ground is Today\'s sky and nothing else, at noon all but its very top', () {
      const p = PlaceInfo(31.23, 121.47, 8);
      for (final h in [12, 23]) {
        final s = skyIn(p, DateTime.utc(2026, 12, 26, h - 8).millisecondsSinceEpoch);
        final g = DaysOnSky.bands(s);
        expect(h == 23 ? g : g.sublist(2), h == 23 ? s.bands : s.bands.sublist(2), reason: '$h:00');
        // the top two of fourteen colours at noon, by less than the eye finds beside Today
        for (var i = 0; i < 2; i++) {
          expect(far(g[i], s.bands[i]), lessThan(12), reason: '$h:00 band $i');
        }
      }
    });

    test('the ground goes no faster than Today\'s own sky may (real_sky_test.dart)', () {
      const p = PlaceInfo(31.23, 121.47, 8);
      for (final dim in [false, true]) {
        final day = DateTime.utc(2026, 12, 21).millisecondsSinceEpoch;
        SkyTheme? was;
        for (var m = 0; m < 1440; m++) {
          final s = skyIn(p, day + m * 60000, dim: dim);
          if (was != null && was.dark == s.dark) {
            final a = DaysOnSky.bands(was), b = DaysOnSky.bands(s);
            for (var i = 0; i < a.length; i++) {
              expect([(a[i].r - b[i].r).abs(), (a[i].g - b[i].g).abs(), (a[i].b - b[i].b).abs()].reduce(math.max) * 255, lessThan(dim ? 10 : 60), reason: 'minute $m band $i dim $dim');
            }
          }
          was = s;
        }
      }
    });

    testWidgets('with Increase Contrast the same page is plain: the phone\'s ground, solid cards, ink', (t) async {
      await openDays(t, contrast: true);
      expect(k('daysSky'), findsNothing);
      expect(k('tile-week'), findsNothing);
      expect(k('totSince'), findsNothing);
      expect(tileBox(t, 'avg').color, const Color(0xFFFFFFFF));
      expect(tileBox(t, 'burn').gradient, isA<RadialGradient>());
      expect((t.widget<CustomPaint>(k('burnMini')).painter! as BurnHills).strong, isTrue, reason: 'the hills and the dots are easier to see');
      expect(t.widget<ScaleDial>(k('scaleMini')).ground, const Color(0xFFFFFFFF));
      await see(t, 'legend');
      expect(dot(t, '2026-12-25').ink, const Color(0xFF000000));
    });

    testWidgets('with its paper switched off 节后轻断季 has the page of 0.324: its four tiles and the totals in their card', (t) async {
      DaysSeason.sky = false;
      addTearDown(() => DaysSeason.sky = true);
      await openDays(t, at: DateTime(2027, 2, 20, 13, 10), fasts: [for (var d = 14; d <= 20; d++) _f('s$d', 2, d, 16, 16, 2027)]);
      expect(k('daysSky'), findsNothing);
      expect(k('tile-week'), findsOneWidget);
      expect(k('totSince'), findsOneWidget);
      expect(k('springCal'), findsOneWidget);
    });

    testWidgets('on a small phone and with seven hundred fasts behind her the two numbers stand side by side, uncut', (t) async {
      await openDays(t, size: const Size(320, 640), fasts: [for (var i = 0; i < 700; i++) {..._f('x$i', 12, 26, 16), 'start': _ms(2026, 12, 25, 20, 0) - i * 86400000, 'end': _ms(2026, 12, 26, 12, 0) - i * 86400000}]);
      expect(r(t, 'stHours').right, lessThan(r(t, 'stFasts').left));
      expect(r(t, 'stFasts').right, lessThanOrEqualTo(320 - 16));
      expect(t.takeException(), isNull);
    });
  });

  group('the name of each number', () {
    for (final dark in [false, true]) {
      testWidgets('is bold and in full ink, on the tiles and over the totals${dark ? ', dark' : ''}', (t) async {
        await openDays(t, at: noon0, dark: dark);
        final ink = dark ? const Color(0xFFFFFFFF) : const Color(0xFF1C1C1E);
        final where = {'tile-burn': '燃脂时长', 'tile-avg': '平均时长', 'tile-weight': '体重', 'stHours': '累计断食', 'stFasts': '断食次数'};
        for (final e in where.entries) {
          final st = t.widget<Text>(find.descendant(of: k(e.key), matching: find.text(e.value))).style!;
          expect(st.fontWeight, FontWeight.w600, reason: e.value);
          expect(st.color, ink, reason: '${e.value} is not greyed');
          expect(st.fontSize, 14, reason: e.value);
          // and it stays the name: the number under it is much larger
          final num = t.widget<Text>(find.descendant(of: k(e.key), matching: find.byWidgetPredicate((w) => w is Text && (w.style?.fontSize ?? 0) >= 24)).first).style!;
          expect(num.fontSize! / st.fontSize!, greaterThanOrEqualTo(1.7), reason: e.value);
        }
        // what is not a name stays quiet: the unit
        expect(t.widget<Text>(find.descendant(of: k('stHours'), matching: find.text('小时'))).style!.fontWeight, isNot(FontWeight.w600));
        expect(t.widget<Text>(find.descendant(of: k('tile-weight'), matching: find.text('公斤'))).style!.color, isNot(ink));
      });
    }

    testWidgets('is bold in the season and with Increase Contrast too', (t) async {
      await openDays(t, at: DateTime(2027, 2, 20, 19, 6));
      expect(t.widget<Text>(find.descendant(of: k('tile-avg'), matching: find.text('平均时长'))).style!.fontWeight, FontWeight.w600);
      await openDays(t, contrast: true);
      expect(t.widget<Text>(find.descendant(of: k('tile-avg'), matching: find.text('平均时长'))).style!.fontWeight, FontWeight.w600);
    });
  });

  group('the scale', () {
    testWidgets('the tile shows her weight in her unit; opened, the dial, what she kept and one button', (t) async {
      final s = await openDays(t, body: {...weight, 'unit': 'jin', 'log': [{'t': _ms(2026, 12, 15, 8, 0), 'kg': 63.2}, {'t': _ms(2026, 12, 25, 8, 0), 'kg': 62.5}]});
      expect(txt(t, 'tileNum-weight'), '125.0');
      expect(find.descendant(of: k('tile-weight'), matching: find.text('斤')), findsOneWidget);
      expect(k('scaleMini'), findsOneWidget);
      await tapTile(t, 'weight');
      expect(k('scaleBig'), findsOneWidget);
      expect(s.weights.length, 3);
      for (final e in s.weights) {
        expect(k('scaleRow-${e.t}'), findsOneWidget);
      }
      expect(find.descendant(of: k('scaleRow-${s.weights.first.t}'), matching: find.textContaining('起点')), findsOneWidget);
      expect(find.descendant(of: k('scaleAdd'), matching: find.text('记下今天的')), findsOneWidget);
      expect(r(t, 'scaleAdd').height, greaterThanOrEqualTo(44));
      expect(txt(t, 'scaleSay'), '想记的时候再记，不用每天。只有你自己看得到。');
      for (final w in ['减', '瘦', '掉了', '比起点', '趋势', 'BMI']) {
        expect(find.descendant(of: k('tile-weight'), matching: find.textContaining(w)), findsNothing, reason: 'her own numbers and no verdict on them: $w');
      }
    });

    test('the stretch she has come is filled from the start to the needle and no further than the dial', () {
      // 1 kilogram is ten ticks, 4.6 degrees on the small dial; the needle rests at 0
      expect(ScaleDial.passed(62.5, 64.3, jin: false, big: false, lim: 19), closeTo(1.8 * 4.6, 1e-6), reason: 'she started heavier: the start is on the right');
      expect(ScaleDial.passed(62.5, 61.1, jin: false, big: false, lim: 19), closeTo(-1.4 * 4.6, 1e-6), reason: 'she started lighter: on the left, and filled all the same');
      expect(ScaleDial.passed(125, 128.6, jin: true, big: false, lim: 19), closeTo(1.8 * 4.6, 1e-6), reason: 'the same weight in 斤 is the same stretch');
      expect(ScaleDial.passed(62.5, 62.5, jin: false, big: false, lim: 19), 0, reason: 'where she began: nothing to fill');
      expect(ScaleDial.passed(62.5, 62.54, jin: false, big: false, lim: 19), 0, reason: 'under half a tick is no change');
      expect(ScaleDial.passed(62.5, null, jin: false, big: false, lim: 19), 0);
      expect(ScaleDial.passed(62.5, 80, jin: false, big: false, lim: 19), 19, reason: 'a start beyond the dial fills it to its edge');
      expect(ScaleDial.passed(62.5, 40, jin: false, big: false, lim: 19), -19);
      expect(ScaleDial.band, inInclusiveRange(3, 5), reason: 'a band that can be seen beside the dial\'s line of 1.5, and no bar');
    });

    for (final up in [false, true]) {
      testWidgets('on the tile the dial is filled on the side of her start${up ? ', also when she weighs more than then' : ''}', (t) async {
        await openDays(t, body: {...weight, 'start': up ? 60.7 : 64.3});
        final dial = t.widget<ScaleDial>(k('scaleMini'));
        expect(dial.start, up ? 60.7 : 64.3);
        expect(dial.value, 62.5);
        // the picture itself: the ink of the dial's line, left and right of the needle
        final rb = t.renderObject<RenderRepaintBoundary>(find.descendant(of: k('scaleMini'), matching: find.byType(RepaintBoundary)).first);
        final bytes = (await t.runAsync(() async => (await (await rb.toImage(pixelRatio: 2)).toByteData())!))!;
        final w = (rb.size.width * 2).round(), h = (rb.size.height * 2).round();
        var left = 0, right = 0;
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            final i = (y * w + x) * 4;
            // ink: dark and not the needle's red
            if (bytes.getUint8(i + 3) > 200 && bytes.getUint8(i) < 90 && bytes.getUint8(i + 1) < 90) {
              if (x < w / 2 - 6) left++;
              if (x > w / 2 + 6) right++;
            }
          }
        }
        final filled = up ? left : right, plain = up ? right : left;
        expect(filled, greaterThan(plain * 2), reason: 'the side of her start carries the band: $left left, $right right');
        // and never a word or a number for it
        for (final word in ['减', '瘦', '掉了', '增', '比起点', '-1.8', '+1.8', '1.8']) {
          expect(find.descendant(of: k('tile-weight'), matching: find.textContaining(word)), findsNothing, reason: word);
        }
      });
    }

    testWidgets('a weight that never changed leaves the dial as it was, the same on both sides', (t) async {
      await openDays(t, body: {...weight, 'start': 62.5});
      final rb = t.renderObject<RenderRepaintBoundary>(find.descendant(of: k('scaleMini'), matching: find.byType(RepaintBoundary)).first);
      final bytes = (await t.runAsync(() async => (await (await rb.toImage(pixelRatio: 2)).toByteData())!))!;
      final w = (rb.size.width * 2).round(), h = (rb.size.height * 2).round();
      // away from the middle, where the needle and the ring of her start stand
      var dark = 0;
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final i = (y * w + x) * 4;
          if ((x - w / 2).abs() > 12 && bytes.getUint8(i + 3) > 200 && bytes.getUint8(i) < 90 && bytes.getUint8(i + 1) < 90) dark++;
        }
      }
      expect(dark, lessThan(10), reason: 'only the fine line and its ticks, which are see-through: no band');
    });

    testWidgets('the needle swings when the card opens and rests on her weight', (t) async {
      await openDays(t);
      await t.ensureVisible(k('tile-weight'));
      await t.pump();
      await t.tap(k('tile-weight'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      ScaleDialState big() => t.state<ScaleDialState>(k('scaleBig'));
      var moved = false;
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 60));
        if (big().needle.abs() > .5) moved = true;
      }
      expect(moved, isTrue);
      await step(t, 2500);
      expect(big().needle, 0);
      expect(t.widget<ScaleDial>(k('scaleBig')).value, 62.5);
    });

    testWidgets('with Reduce Motion the needle stands in the middle', (t) async {
      await openDays(t, reduce: true);
      await t.ensureVisible(k('tile-weight'));
      await t.pump();
      await t.tap(k('tile-weight'));
      await t.pump();
      expect(k('tileMore-weight'), findsOneWidget);
      expect(r(t, 'tile-weight').width, 393 - 32, reason: 'the tile is open at once, nothing slides');
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 60));
        final f = k('scaleBig');
        if (f.evaluate().isNotEmpty) expect(t.state<ScaleDialState>(f).needle, 0);
      }
      await step(t, 800);
      expect(k('scaleBig'), findsOneWidget);
    });

    testWidgets('记下今天的 turns the card into the arc of setup; 完成 keeps today\'s weight and the list has it', (t) async {
      final s = await openDays(t);
      await tapTile(t, 'weight');
      await t.ensureVisible(k('scaleAdd'));
      await t.pump();
      await t.tap(k('scaleAdd'));
      await step(t, 600);
      final ruler = t.widget<Ruler>(k('scaleRuler-kg'));
      expect(ruler.shape, RulerShape.arcSlide);
      expect(ruler.value, 625, reason: 'it starts on her weight, a tenth at a step');
      expect(k('scaleBig'), findsNothing);
      expect(k('scaleAdd'), findsNothing);
      // the tile's own number is the one that changes as she slides
      ruler.onChanged(618);
      await t.pump();
      expect(txt(t, 'tileNum-weight'), '61.8');
      expect(s.body!['kg'], 62.5, reason: 'nothing is kept until she says so');
      await t.ensureVisible(k('scaleSave'));
      await t.pump();
      await t.tap(k('scaleSave'));
      await t.pump();
      expect(s.body!['kg'], 61.8);
      expect(s.weights.last.kg, 61.8);
      expect(dayKey(s.weights.last.t), '2026-12-26');
      await step(t, 2600);
      expect(k('scaleRow-${s.weights.last.t}'), findsOneWidget);
      expect(txt(t, 'tileNum-weight'), '61.8');
      expect(t.state<ScaleDialState>(k('scaleBig')).needle, 0);
      await step(t, 5000); // the backup that follows a change
    });

    testWidgets('取消 keeps nothing', (t) async {
      final s = await openDays(t);
      await tapTile(t, 'weight');
      await t.ensureVisible(k('scaleAdd'));
      await t.pump();
      await t.tap(k('scaleAdd'));
      await step(t, 600);
      t.widget<Ruler>(k('scaleRuler-kg')).onChanged(700);
      await t.pump();
      await t.ensureVisible(k('scaleCancel'));
      await t.pump();
      await t.tap(k('scaleCancel'));
      await step(t, 600);
      expect(s.body!['kg'], 62.5);
      expect(s.body!['log'], isNull);
      expect(txt(t, 'tileNum-weight'), '62.5');
      expect(k('scaleAdd'), findsOneWidget);
    });
  });

  group('the calendar', () {
    testWidgets('the chosen day is large and starts on today; the month is in Song with the 农历 beside it', (t) async {
      await openDays(t);
      await see(t, 'calCard');
      expect(txt(t, 'calDay'), '26');
      expect(txt(t, 'calWeekday'), '周六 · 今天');
      expect(txt(t, 'calTitle'), '十二月');
      expect(t.widget<Text>(k('calTitle')).style!.fontFamily, 'QingbanSong');
      expect(t.widget<Text>(k('calLunar')).textSpan!.toPlainText(), '丙午年 · 冬月十八');
      expect(t.widget<Text>(k('calDay')).style!.fontSize, 84);
      expect(r(t, 'calDay').left, greaterThanOrEqualTo(16));
      // the arrows stand over the month's last two columns
      expect(r(t, 'calNext').center.dx, closeTo(r(t, 'day-2026-12-27').center.dx, .01));
      expect(r(t, 'calPrev').center.dx, closeTo(r(t, 'day-2026-12-26').center.dx, .01));
      for (final b in ['calPrev', 'calNext', 'calPick']) {
        expect(r(t, b).height, greaterThanOrEqualTo(44), reason: b);
        expect(r(t, b).width, greaterThanOrEqualTo(44), reason: b);
      }
    });

    testWidgets('a tap on a day makes it the large one and never puts it back to none', (t) async {
      await openDays(t);
      await see(t, 'day-2026-12-19');
      await t.tap(k('day-2026-12-19'));
      await step(t, 600);
      expect(txt(t, 'calDay'), '19');
      expect(txt(t, 'calWeekday'), '周六');
      await see(t, 'day-2026-12-19');
      await t.tap(k('day-2026-12-19'));
      await step(t, 600);
      expect(txt(t, 'calDay'), '19', reason: 'a second tap does not close the day: the large number always has a day');
      DayDot dot(String key) => t.widget<CustomPaint>(k('dot-$key')).painter! as DayDot;
      expect(dot('2026-12-19').sel, isTrue);
      expect(dot('2026-12-26').today, isTrue);
      expect(dot('2026-12-26').sel, isFalse);
    });

    testWidgets('each day is a dot of what it was: an early end is part filled and never red', (t) async {
      await openDays(t);
      await see(t, 'legend');
      DayDot dot(String key) => t.widget<CustomPaint>(k('dot-$key')).painter! as DayDot;
      expect(dot('2026-12-25').st, 'done');
      expect(dot('2026-12-24').st, 'early');
      expect(dot('2026-12-24').part, closeTo(13 / 16, .01));
      expect(dot('2026-12-23').st, 'none');
      expect(dot('2026-12-27').ahead, isTrue);
      for (final d in ['2026-12-24', '2026-12-25', '2026-12-23']) {
        final p = dot(d);
        for (final c in [p.ink, p.soft, p.onInk]) {
          expect(c.r - c.b, lessThan(.08), reason: 'ink, not red, on $d');
        }
      }
      expect(find.descendant(of: k('legend'), matching: find.text('提前结束')), findsOneWidget);
      expect(find.descendant(of: k('legend'), matching: find.text('弹性日')), findsOneWidget);
      expect(find.descendant(of: k('legend'), matching: find.text('休息')), findsOneWidget);
    });

    testWidgets('every day can be tapped, 44 points at least, with its 农历 day under it', (t) async {
      for (final w in [360.0, 393.0, 430.0]) {
        await openDays(t, size: Size(w, 852));
        await see(t, 'legend');
        for (var d = 1; d <= 31; d++) {
          final key = 'day-2026-12-${d.toString().padLeft(2, '0')}', box = r(t, key);
          expect(box.width, greaterThanOrEqualTo(44), reason: '$key at $w');
          expect(box.height, greaterThanOrEqualTo(44), reason: '$key at $w');
          expect(box.left, greaterThanOrEqualTo(8), reason: '$key at $w');
          expect(box.right, lessThanOrEqualTo(w - 8), reason: '$key at $w');
        }
        expect(find.descendant(of: k('day-2026-12-22'), matching: find.text('冬至')), findsOneWidget, reason: 'the 节气 stands where the 农历 day would');
        expect(find.descendant(of: k('day-2026-12-26'), matching: find.text('十八')), findsOneWidget);
      }
    });

    testWidgets('another month keeps the same day of the month, and never a day still to come', (t) async {
      await openDays(t);
      await see(t, 'calCard');
      await t.tap(k('calPrev'));
      await step(t, 900);
      expect(txt(t, 'calTitle'), '十一月');
      expect(txt(t, 'calDay'), '26');
      expect(txt(t, 'calWeekday'), '周四');
      await t.tap(k('calNext'));
      await step(t, 900);
      expect(txt(t, 'calTitle'), '十二月');
      expect(txt(t, 'calDay'), '26');
      // from the 30th of November there is no 30th to come in December yet: today takes its place
      await t.tap(k('calPrev'));
      await step(t, 900);
      await see(t, 'day-2026-11-30');
      await t.tap(k('day-2026-11-30'));
      await step(t, 600);
      expect(txt(t, 'calDay'), '30');
      await see(t, 'calCard');
      await t.tap(k('calNext'));
      await step(t, 900);
      expect(txt(t, 'calDay'), '26');
      expect(txt(t, 'calWeekday'), '周六 · 今天');
    });

    testWidgets('the month picker is ink where the yellow was', (t) async {
      await openDays(t);
      await see(t, 'calCard');
      await t.tap(k('calPick'));
      await step(t, 900);
      final done = k('pickDone');
      expect(done, findsOneWidget);
      final boxes = t.widgetList<DecoratedBox>(find.descendant(of: done, matching: find.byType(DecoratedBox))).toList() + [];
      final cols = <Color>[
        for (final b in boxes)
          if (b.decoration is BoxDecoration && (b.decoration as BoxDecoration).color != null) (b.decoration as BoxDecoration).color!,
        for (final c in t.widgetList<Container>(find.descendant(of: done, matching: find.byType(Container))))
          if (c.decoration is BoxDecoration && (c.decoration as BoxDecoration).color != null) (c.decoration as BoxDecoration).color!,
        for (final c in t.widgetList<ColoredBox>(find.descendant(of: done, matching: find.byType(ColoredBox)))) c.color,
      ];
      expect(cols, isNotEmpty);
      for (final c in cols) {
        expect(c.r - c.b, lessThan(.2), reason: 'no yellow on the button: $c');
      }
    });
  });

  group('the day under the calendar', () {
    testWidgets('a goal reached: the hours, an ink check, the times and the stages one under the other', (t) async {
      await openDays(t);
      await see(t, 'ddStages-d26');
      expect(txt(t, 'ddHours-d26'), '16 小时');
      expect(k('ddMark-d26'), findsOneWidget);
      expect(find.descendant(of: k('dd-d26'), matching: find.textContaining('达成目标 · 目标 16 小时')), findsOneWidget);
      expect(find.descendant(of: k('dd-d26'), matching: find.textContaining('20:24 → 12:24')), findsOneWidget);
      final names = ['消化中', '回落平稳', '动用储存的糖', '脂肪燃烧加快'];
      double? last;
      for (final n in names) {
        final f = find.descendant(of: k('ddStages-d26'), matching: find.text(n));
        expect(f, findsOneWidget, reason: n);
        final y = t.getTopLeft(f).dy;
        if (last != null) expect(y, greaterThan(last), reason: '$n under the one before');
        last = y;
      }
      expect(find.descendant(of: k('ddStages-d26'), matching: find.text('08:24')), findsOneWidget, reason: 'the 12th hour, as a clock time');
      expect(find.descendant(of: k('dd-d26'), matching: find.textContaining('千卡')), findsNothing);
      expect(find.descendant(of: k('dd-d26'), matching: find.textContaining('开始燃')), findsNothing);
    });

    testWidgets('an early end has no mark and no red; a stage it did not come to is not listed', (t) async {
      await openDays(t);
      await see(t, 'day-2026-12-24');
      await t.tap(k('day-2026-12-24'));
      await step(t, 700);
      await see(t, 'dd-d24');
      expect(txt(t, 'ddHours-d24'), '13 小时');
      expect(k('ddMark-d24'), findsNothing);
      expect(find.descendant(of: k('dd-d24'), matching: find.textContaining('提前结束 · 目标 16 小时')), findsOneWidget);
      // the hours and the lines under them are the page's own ink and grey (only the stage of fat burning is warm)
      final stages = find.descendant(of: k('ddStages-d24'), matching: find.byType(Text)).evaluate().map((e) => e.widget).toSet();
      for (final x in t.widgetList<Text>(find.descendant(of: k('dd-d24'), matching: find.byType(Text)))) {
        final c = x.style?.color;
        if (c != null && !stages.contains(x)) expect((c.r - c.b).abs(), lessThan(.08), reason: 'no red for an early end: ${x.data}');
      }
      expect(find.descendant(of: k('ddStages-d24'), matching: find.text('脂肪燃烧加快')), findsOneWidget, reason: 'it came to its 12th hour');
    });

    testWidgets('a fast past its goal says by how much once, and counts no more stages than its plan has', (t) async {
      await openDays(t);
      await see(t, 'day-2026-12-22');
      await t.tap(k('day-2026-12-22'));
      await step(t, 700);
      await see(t, 'dd-d22');
      expect(txt(t, 'ddHours-d22'), '18 小时');
      expect(find.descendant(of: k('dd-d22'), matching: find.textContaining('达成目标 · 目标 16 小时 · 多 2 小时')), findsOneWidget);
      expect(find.descendant(of: k('ddStages-d22'), matching: find.text('脂肪燃烧加快')), findsOneWidget);
      expect(find.descendant(of: k('ddStages-d22'), matching: find.textContaining('新燃料')), findsNothing, reason: 'never a stage beyond the plan');
    });

    testWidgets('a day without a fast says so in one line and offers to add one', (t) async {
      await openDays(t);
      await see(t, 'day-2026-12-23');
      await t.tap(k('day-2026-12-23'));
      await step(t, 700);
      await see(t, 'addDay');
      expect(txt(t, 'dayNote'), '这一天没有断食');
      expect(r(t, 'addDay').height, greaterThanOrEqualTo(44));
      expect(find.descendant(of: k('addDay'), matching: find.text('补记断食')), findsOneWidget);
      if (k('cheatDay').evaluate().isNotEmpty) {
        expect(r(t, 'cheatDay').top, r(t, 'addDay').top, reason: 'the two side by side');
        expect(r(t, 'cheatDay').width, closeTo(r(t, 'addDay').width, .5));
      }
    });

    // 0.321.1 (Tengbo, 2026-12-27 at 01:27, with a fast running and nothing on the 27th yet: "在这一天还没有到来的时候 就让
    // 用户去选择 补记断食 就现在我正在断食呢 我觉得不合理啊")
    testWidgets('while a fast runs today offers nothing to add; the days behind it still do', (t) async {
      final s = await openDays(t, at: DateTime(2026, 12, 27, 1, 27));
      s.cur = CurFast(start: DateTime(2026, 12, 26, 21, 50).millisecondsSinceEpoch, goalH: 16, planId: '16');
      s.refresh();
      await step(t, 400);
      await see(t, 'dayNote');
      expect(txt(t, 'dayNote'), '正在断食，结束后会自动记下来。');
      expect(k('addDay'), findsNothing);
      expect(k('cheatDay'), findsNothing);
      await see(t, 'day-2026-12-23');
      await t.tap(k('day-2026-12-23'));
      await step(t, 700);
      expect(txt(t, 'dayNote'), '这一天没有断食');
      expect(k('addDay'), findsOneWidget);
    });

    testWidgets('today with no fast running is not over: it has none yet, and one that was forgotten can be added', (t) async {
      await openDays(t, at: DateTime(2026, 12, 27, 10, 5));
      await see(t, 'dayNote');
      expect(txt(t, 'dayNote'), '今天还没有断食记录');
      expect(k('addDay'), findsOneWidget);
    });
  });

  group('where it is not', () {
    testWidgets('Bluemoon keeps its Days', (t) async {
      await openDays(t, china: false);
      expect(newDays, isFalse);
      expect(k('daysHello'), findsNothing);
      expect(k('cnTiles'), findsNothing);
      expect(k('calDay'), findsNothing);
      expect(k('stAvg'), findsOneWidget);
    });

    testWidgets('with the switch off 轻伴 has the page of 0.316', (t) async {
      newDaysOn = false;
      await openDays(t);
      expect(k('daysHello'), findsNothing);
      expect(k('calDay'), findsNothing);
      expect(k('stAvg'), findsOneWidget);
    });

  });

  // 节后轻断季 (0.324.0; Tengbo, 2026-12-27: "把这个设计成节后轻断季的模版和颜色和模式", and from three ways on real pages: "我更倾向于丙
  // 因为丙更有节日的感觉 不过 我觉得在日历上 二月下面 就直接写2027就好 不用再写别的了 不然太多了"; for the night: "暖墨色"). The same page
  // on the season's paper: the numbers in Song, a seal hairline round the cards, and the month as a 黄历 page with a red
  // head, the chosen day large and red, a lantern for each day of the season and 墨 dots for the others. Since 0.335.0
  // behind the switch `DaysSeason.sky`.
  //
  // Saturday 20 February 2027, 13:10: 正月十五 (元宵), the 7th day of the season (14 February to 6 March)
  final at = DateTime(2027, 2, 20, 13, 10), eve = DateTime(2027, 2, 20, 21, 10);
  List<Map<String, dynamic>> feb() => [for (final d in [1, 3, 5, 6, 8, 10, 11, 12, 13, 14, 16, 17, 18, 19]) _f('s$d', 2, d, 16, 16, 2027), _f('s4', 2, 4, 9, 16, 2027), _f('jan', 1, 20, 16, 16, 2027)];
  String key(int d, [int m = 2]) => dayKey(DateTime(2027, m, d, 12).millisecondsSinceEpoch);
  DayDot dot(WidgetTester t, String key) => t.widget<CustomPaint>(k('dot-$key')).painter! as DayDot;
  Palette pal(WidgetTester t) => Palette.of(t.element(k('daysTotals')));

  // 0.335.0 (Tengbo, 2026-12-29: "那我们的节后轻断季 日子也要改了吧", and from two ways on real pages "甲 月历直接在纸上"): the everyday
  // page on the season's Today, with Song, the large red day and the lanterns.
  group('节后轻断季 stands on the season\'s paper as every day does', () {
    LinearGradient ground(WidgetTester t) => (t.widget<AnimatedContainer>(k('daysSky')).decoration! as BoxDecoration).gradient! as LinearGradient;

    // the page goes by the sky and not by the phone's light or dark, as Today does
    for (final (name, clock, dark, paper) in [('by day', at, false, SkyTheme.paperDay), ('by day on a dark phone', at, true, SkyTheme.paperDay), ('at night', eve, true, SkyTheme.paperNight), ('at night on a light phone', eve, false, SkyTheme.paperNight)]) {
      testWidgets('$name: Today\'s paper and cards, Song, red on the day and the season alone', (t) async {
        await openDays(t, at: clock, fasts: feb(), dark: dark);
        final c = SkyScope.of(t.element(k('daysTotals'))), deep = paper.dark, p = pal(t);
        expect(c.paper, isTrue);
        expect(c.dark, deep);
        expect(ground(t).colors, DaysOnSky.bands(paper));
        expect(p.dark, deep);
        expect(p.label, paper.ink);
        // the season is said once, in the greeting's small line
        final sub = t.widget<Text>(k('daysHelloSub')).textSpan! as TextSpan;
        expect(sub.toPlainText(), '节后轻断 · 第 7 天 · 正月十五');
        expect((sub.children!.first as TextSpan).style!.color, deep ? SpringColors.nightWord : SpringColors.seal);
        // the totals on the paper itself, large and in Song; no 这一周
        final n = t.widget<Roll>(k('totN')).style;
        expect(n.fontFamily, 'QingbanSong');
        expect(n.fontSize, 58);
        expect(k('totSince'), findsNothing);
        expect(k('tile-week'), findsNothing);
        for (final id in ['burn', 'avg', 'weight']) {
          expect(t.widget<Text>(k('tileNum-$id')).style!.fontFamily, 'QingbanSong', reason: id);
          expect(tileBox(t, id).border, isNull, reason: '$id: no seal line');
          expect(tileBox(t, id).gradient, QbLight.card(paper).gradient, reason: '$id: Today\'s own card');
        }
        // the month on the paper: no card, no red head
        await see(t, 'legend');
        for (final gone in ['springCal', 'springHead', 'springTeeth', 'calYear']) {
          expect(k(gone), findsNothing, reason: gone);
        }
        expect(txt(t, 'calTitle'), '二月');
        expect(t.widget<Text>(k('calTitle')).style!.color, paper.ink);
        final day = t.widget<Text>(k('calDay')).style!;
        expect(day.fontFamily, 'QingbanSong');
        expect(day.color, deep ? SpringColors.nightSeal : SpringColors.seal);
        expect(t.widget<Text>(k('calLunar')).textSpan!.toPlainText(), '丁未年 · 正月十五 · 元宵');
        expect(find.byType(LanternCell), findsNWidgets(15));
        expect(t.widget<LanternCell>(k('lamp-${key(20)}')).look.dark, deep);
        expect(dot(t, key(13)).ink, DaysSeason.dot(deep));
        expect(dot(t, key(13)).onInk, DaysSeason.dotOn(deep));
        expect(dot(t, key(4)).st, 'early');
        expect(dot(t, key(4)).ink, DaysSeason.dot(deep), reason: 'an early end is never red');
        expect(k('springLine'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }

    test('every word, dot and lantern reads on the paper and on its cards, top to foot', () {
      for (final c in [SkyTheme.paperDay, SkyTheme.paperNight]) {
        final deep = c.dark, g = DaysOnSky.bands(c), quiet = DaysOnSky.quiet(c, g), look = SpringDays(SpringColors(deep), paper: true);
        final word = deep ? SpringColors.nightWord : SpringColors.seal, seal = deep ? SpringColors.nightSeal : SpringColors.seal;
        final cards = (QbLight.card(c).gradient! as LinearGradient).colors;
        for (final b in g) {
          for (final on in [b, for (final x in cards) Color.alphaBlend(x, b)]) {
            for (final w in [c.ink, quiet]) {
              expect(reads(w, on), greaterThanOrEqualTo(4.5), reason: '$w on $on');
            }
          }
          // the small red words stand on the paper itself: the greeting, a festival under a day, the line under the month
          for (final w in [word, look.lunarRed]) {
            expect(reads(w, b), greaterThanOrEqualTo(4.5), reason: '$w on $b');
          }
          expect(reads(look.lunarInk, b), greaterThanOrEqualTo(4.5), reason: 'the 农历 day under a lantern on $b');
          expect(reads(seal, b), greaterThanOrEqualTo(3), reason: 'the large day on $b');
          expect(reads(DaysSeason.dot(deep), b), greaterThanOrEqualTo(7), reason: 'a dot on $b');
          expect(reads(c.ink, Color.alphaBlend(DaysSeason.dotSoft(deep), b)), greaterThanOrEqualTo(4.5), reason: 'the number of an early end on $b');
          if (deep) expect(reads(look.strokeOff, b), greaterThanOrEqualTo(3), reason: 'the line of a lantern that is not lit on $b');
        }
      }
    });

    testWidgets('a sheet and the month picker opened from it are light or dark as the page is, not as the phone', (t) async {
      await openDays(t, at: eve, fasts: feb(), dark: false);
      await see(t, 'legend');
      await t.tap(k('calPick'));
      await step(t, 900);
      expect(Palette.of(t.element(k('pickDone'))).bg, SpringColors.nightPaper);
      await t.tap(k('pickM-0'));
      await step(t, 1200);
      expect(txt(t, 'calTitle'), '一月');
      expect(find.byType(LanternCell), findsNothing);
      expect(k('springLine'), findsNothing);
      await t.tap(k('day-${key(20, 1)}'));
      await step(t, 900);
      await t.ensureVisible(k('dd-jan'));
      await step(t, 300);
      await t.tap(k('dd-jan'));
      await step(t, 900);
      expect(Palette.of(t.element(find.text('编辑断食'))).bg, SpringColors.nightPaper);
      expect(t.takeException(), isNull);
    });

    testWidgets('with Increase Contrast the same page on a plain paper, light or dark as the phone', (t) async {
      await openDays(t, at: at, fasts: feb(), contrast: true);
      expect(k('daysSky'), findsNothing);
      expect(pal(t).bg, const Color(0xFFFBF6EC));
      expect(tileBox(t, 'avg').color, const Color(0xFFFFFFFF));
      expect(k('tile-week'), findsNothing);
      await see(t, 'legend');
      expect(k('springCal'), findsNothing);
      expect(t.widget<Text>(k('calDay')).style!.color, SpringColors.seal);
      expect(find.byType(LanternCell), findsNWidgets(15));
    });

    testWidgets('Care mode: the average alone as a row, the lanterns, no weight and no fat burning', (t) async {
      await openDays(t, at: at, fasts: feb(), care: true, body: null);
      expect(k('tile-burn'), findsNothing);
      expect(k('tile-weight'), findsNothing);
      expect(r(t, 'tile-avg').width, 393 - 32);
      await see(t, 'legend');
      expect(find.byType(LanternCell), findsNWidgets(15));
      expect(t.takeException(), isNull);
    });

    for (final (size, night) in [(const Size(320, 640), false), (const Size(360, 780), true), (const Size(393, 852), false), (const Size(430, 932), true), (const Size(375, 667), true)]) {
      testWidgets('${size.width.toInt()} x ${size.height.toInt()}${night ? ', night' : ''}: in its margins, the lanterns in their cells, nothing cut', (t) async {
        await openDays(t, at: night ? eve : at, fasts: feb(), size: size);
        final w = size.width, side = w <= 350 ? 8.0 : 16.0;
        expect(r(t, 'stFasts').right, lessThanOrEqualTo(w - 16));
        await see(t, 'legend');
        for (var d = 1; d <= 28; d++) {
          final cell = r(t, 'day-${key(d)}');
          expect(cell.left, greaterThanOrEqualTo(side - .01), reason: '$d');
          expect(cell.right, lessThanOrEqualTo(w - side + .01), reason: '$d');
          expect(cell.height, greaterThanOrEqualTo(44), reason: 'day $d can be tapped');
          expect(cell.width, greaterThanOrEqualTo(w <= 350 ? 43 : 44), reason: 'day $d can be tapped');
          if (d >= 14) {
            final lamp = r(t, 'lamp-${key(d)}');
            expect(cell.left <= lamp.left + .01 && lamp.right <= cell.right + .01, isTrue, reason: 'lantern $d in its cell');
          }
        }
        for (final id in ['calPrev', 'calNext', 'calPick']) {
          expect(r(t, id).height, greaterThanOrEqualTo(44), reason: id);
        }
        // the line of the season begins where the legend under it does
        expect(r(t, 'springLine').right, lessThanOrEqualTo(w));
        expect(t.getTopLeft(find.descendant(of: k('springLine'), matching: find.byType(PaperCut))).dx, 20);
        expect(t.takeException(), isNull);
      });
    }
  });

  group('with the paper switched off, 节后轻断季 is the 黄历 of 0.324', () {
    setUp(() => DaysSeason.sky = false);
    tearDown(() => DaysSeason.sky = true);

    testWidgets('the page is the season\'s paper: warm ink, the numbers in Song, a seal line round the cards, the season said once', (t) async {
      await openDays(t, at: at, fasts: feb());
      final p = pal(t);
      expect(p.bg, const Color(0xFFFBF6EC));
      expect(p.card, const Color(0xFFFFFFFF));
      expect(p.label, const Color(0xFF2A221C));
      // the small line under the greeting: the season in the red envelope's words, then the 农历 day, and not "和轻伴的第 N 天"
      final sub = t.widget<Text>(k('daysHelloSub')).textSpan! as TextSpan;
      expect(sub.toPlainText(), '节后轻断 · 第 7 天 · 正月十五');
      expect((sub.children!.first as TextSpan).style!.color, SpringColors.seal);
      expect(find.textContaining('和轻伴的第'), findsNothing);
      // Song for the numbers, the phone's font for their names and units
      expect(t.widget<Roll>(k('totN')).style.fontFamily, 'QingbanSong');
      for (final id in ['week', 'burn', 'avg', 'weight']) {
        expect(t.widget<Text>(k('tileNum-$id')).style!.fontFamily, 'QingbanSong', reason: id);
        expect((tileBox(t, id).border! as Border).top.color, DaysSeason.hair(false), reason: id);
      }
      expect(t.widget<Text>(find.descendant(of: k('tile-avg'), matching: find.text('平均时长'))).style!.fontFamily, isNot('QingbanSong'));
      expect(t.takeException(), isNull);
    });

    testWidgets('the month is a 黄历 page: a red head with the month over the year alone, the day large and red', (t) async {
      await openDays(t, at: at, fasts: feb());
      await see(t, 'calDay');
      expect(k('springCal'), findsOneWidget);
      expect(k('springHead'), findsOneWidget);
      expect(k('springTeeth'), findsOneWidget);
      final title = t.widget<Text>(k('calTitle'));
      expect(title.data, '二月');
      expect(title.style!.fontFamily, 'QingbanSong');
      expect(title.style!.color, springCream);
      // "二月下面 就直接写2027就好 不用再写别的了": the head says the month and the year, and nothing else
      expect(txt(t, 'calYear'), '2027');
      expect(t.widgetList<Text>(find.descendant(of: k('springHead'), matching: find.byType(Text))).map((x) => x.data).toList(), ['二月', '2027']);
      for (final id in ['calPrev', 'calNext', 'calPick']) {
        expect(find.descendant(of: k('springHead'), matching: k(id)), findsOneWidget, reason: id);
        expect(t.getSize(k(id)).height, greaterThanOrEqualTo(44), reason: id);
      }
      final day = t.widget<Text>(k('calDay'));
      expect(day.data, '20');
      expect(day.style!.color, SpringColors.seal);
      expect(day.style!.fontFamily, 'QingbanSong');
      // the 农历 stands beside the large day, as on every other day of the year
      expect(t.widget<Text>(k('calLunar')).textSpan!.toPlainText(), '丁未年 · 正月十五 · 元宵');
      expect(find.text('断食一天，点亮一盏灯'), findsOneWidget);
      expect(find.text('节后轻断季'), findsOneWidget);
      expect(k('legend'), findsOneWidget);
    });

    testWidgets('a lantern for each day of the season, lit by a fast; 墨 dots for the days before it', (t) async {
      await openDays(t, at: at, fasts: feb());
      await see(t, 'legend');
      expect(find.byType(LanternCell), findsNWidgets(15), reason: '14 to 28 February');
      LanternCell lamp(int d) => t.widget<LanternCell>(k('lamp-${key(d)}'));
      expect(lamp(14).state, LampState.lit);
      expect(lamp(15).state, LampState.pale, reason: 'a day of the season without a fast');
      expect(lamp(19).state, LampState.lit);
      expect(lamp(20).state, LampState.today);
      expect(lamp(20).selected, isTrue, reason: 'the page opens on today');
      expect(lamp(21).state, LampState.future);
      expect(lamp(14).look.paper, isTrue);
      expect(lamp(16).lunar!.text, lunarLabel(key(16))!.text, reason: 'the 农历 day stays under a lantern');
      expect(t.getSemantics(k('day-${key(14)}')).label, contains('灯已点亮'));
      expect(t.getSemantics(k('day-${key(15)}')).label, isNot(contains('灯已点亮')));
      // before the season: a goal reached is a full 墨 dot, an early end part of one and never red, no fast a number
      expect(k('lamp-${key(13)}'), findsNothing);
      expect(dot(t, key(13)).st, 'done');
      expect(dot(t, key(13)).ink, DaysSeason.dot(false));
      expect(dot(t, key(13)).onInk, DaysSeason.dotOn(false));
      expect(dot(t, key(4)).st, 'early');
      expect(dot(t, key(4)).ink, DaysSeason.dot(false));
      expect(dot(t, key(2)).st, isNot('done'));
      // a lantern is as large as the dot beside it and stands in its own cell
      final a = r(t, 'day-${key(13)}'), b = r(t, 'day-${key(14)}');
      expect(b.height, a.height);
      expect(b.width, a.width);
      expect(b.height, greaterThanOrEqualTo(44));
      // a tap on a lantern chooses the day, and its fast stands under the calendar as a line of time
      await t.tap(k('day-${key(16)}'));
      await step(t, 900);
      expect(lamp(16).selected, isTrue);
      expect(lamp(20).selected, isFalse);
      expect(txt(t, 'calDay'), '16');
      expect(k('dd-s16'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('at night the paper is warm ink ("暖墨色"), the head one seal line, and small red words read', (t) async {
      await openDays(t, at: at, fasts: feb(), dark: true);
      final p = pal(t);
      expect(p.bg, SpringColors.nightPaper);
      expect(p.card, const Color(0xFF302A22));
      expect(p.label, SpringColors.nightInk);
      await see(t, 'legend');
      // Tengbo, 2026-12-10, "乙 只留一条红线": no red band at night
      expect(k('springHead'), findsNothing);
      expect(k('springTeeth'), findsOneWidget);
      expect(txt(t, 'calTitle'), '二月');
      expect(txt(t, 'calYear'), '2027');
      expect(t.widget<Text>(k('calDay')).style!.color, SpringColors.nightSeal);
      expect(dot(t, key(13)).ink, DaysSeason.dot(true));
      final sub = t.widget<Text>(k('daysHelloSub')).textSpan! as TextSpan;
      expect((sub.children!.first as TextSpan).style!.color, SpringColors.nightWord);
      expect(t.widget<LanternCell>(k('lamp-${key(15)}')).look.lunarRed, SpringColors.nightWord);
      expect(t.takeException(), isNull);
    });

    test('every word and number of it reads, by day and at night (4.5 to 1)', () {
      for (final dark in [false, true]) {
        final page = dark ? SpringColors.nightPaper : const Color(0xFFFBF6EC), card = dark ? const Color(0xFF302A22) : const Color(0xFFFFFFFF);
        final look = SpringDays(SpringColors(dark), paper: true), word = dark ? SpringColors.nightWord : SpringColors.seal;
        expect(reads(DaysSeason.dotOn(dark), DaysSeason.dot(dark)), greaterThanOrEqualTo(4.5), reason: 'the number on a 墨 dot, dark $dark');
        // the month stands out from its card at night as well (0.324.1; 0.324.0's night dots were at 2.3 to 1:
        // Tengbo, 2026-12-27: "不突出了一下子")
        expect(reads(DaysSeason.dot(dark), card), greaterThanOrEqualTo(7), reason: 'a dot on the card, dark $dark');
        if (dark) expect(reads(look.strokeOff, card), greaterThanOrEqualTo(3), reason: 'the line of a lantern that is not lit');
        expect(reads(dark ? SpringColors.nightInk : DaysSeason.dot(false), Color.alphaBlend(DaysSeason.dotSoft(dark), card)), greaterThanOrEqualTo(4.5), reason: 'the upper part of an early day\'s number, dark $dark');
        expect(reads(word, page), greaterThanOrEqualTo(4.5), reason: 'the season in the greeting, dark $dark');
        expect(reads(word, card), greaterThanOrEqualTo(4.5), reason: '节后轻断季 under the month, dark $dark');
        expect(reads(look.lunarRed, card), greaterThanOrEqualTo(4.5), reason: 'a festival under a lantern, dark $dark');
        expect(reads(look.lunarInk, card), greaterThanOrEqualTo(4.5), reason: 'the 农历 day under a lantern, dark $dark');
        expect(reads(dark ? SpringColors.nightSeal : SpringColors.seal, card), greaterThanOrEqualTo(3), reason: 'the large day, dark $dark');
        expect(reads(look.number(LampState.lit), look.fill(LampState.lit)), greaterThanOrEqualTo(4.5), reason: 'the number on a lit lantern, dark $dark');
        expect(reads(look.number(LampState.today), look.fill(LampState.today)), greaterThanOrEqualTo(4.5), reason: 'today\'s number, dark $dark');
        expect(reads(look.number(LampState.pale), look.fill(LampState.pale)), greaterThanOrEqualTo(4.5), reason: 'a day without a fast, dark $dark');
      }
    });

    for (final (size, dark) in [(const Size(320, 640), false), (const Size(360, 780), true), (const Size(393, 852), false), (const Size(430, 932), true), (const Size(375, 667), false)]) {
      testWidgets('${size.width.toInt()} x ${size.height.toInt()}${dark ? ', dark' : ''}: the 黄历 card in its margins, the lanterns in their cells, nothing cut', (t) async {
        await openDays(t, at: at, fasts: feb(), size: size, dark: dark);
        await see(t, 'legend');
        final w = size.width, card = r(t, 'springCal'), side = w <= 350 ? 8.0 : 16.0;
        expect(card.left, side);
        expect(card.right, w - side);
        expect(r(t, 'daysTotals').left, 16);
        Rect? before;
        for (var d = 1; d <= 28; d++) {
          final cell = r(t, 'day-${key(d)}');
          expect(cell.left, greaterThanOrEqualTo(card.left), reason: '$d');
          expect(cell.right, lessThanOrEqualTo(card.right + .01), reason: '$d');
          expect(cell.height, greaterThanOrEqualTo(44), reason: 'day $d can be tapped');
          expect(cell.width, greaterThanOrEqualTo(w <= 350 ? 40 : 44), reason: 'day $d can be tapped');
          if (before != null && before.top == cell.top) expect(cell.left, greaterThanOrEqualTo(before.right - .01), reason: '$d does not lie over ${d - 1}');
          before = cell;
          if (d >= 14) {
            final lamp = r(t, 'lamp-${key(d)}');
            expect(cell.left <= lamp.left + .01 && lamp.right <= cell.right + .01, isTrue, reason: 'lantern $d in its cell');
          }
        }
        // the month's title stands in the middle of the head, the arrows at its ends
        expect((r(t, 'calTitle').center.dx - card.center.dx).abs(), lessThan(12));
        expect(r(t, 'calPrev').left, greaterThanOrEqualTo(card.left));
        expect(r(t, 'calNext').right, lessThanOrEqualTo(card.right));
        final line = r(t, 'springLine');
        expect(line.left, greaterThanOrEqualTo(card.left));
        expect(line.right, lessThanOrEqualTo(card.right));
        expect(r(t, 'calDay').left, greaterThanOrEqualTo(card.left + 12));
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('March keeps its lanterns to the 6th, and a month outside the season has none and no line about them', (t) async {
      await openDays(t, at: DateTime(2027, 3, 3, 13, 10), fasts: [...feb(), _f('m1', 3, 1, 16, 16, 2027), _f('m2', 3, 2, 16, 16, 2027)]);
      await see(t, 'legend');
      expect(txt(t, 'calTitle'), '三月');
      expect(find.byType(LanternCell), findsNWidgets(6));
      expect(k('lamp-${key(6, 3)}'), findsOneWidget);
      expect(k('lamp-${key(7, 3)}'), findsNothing);
      expect(k('springLine'), findsOneWidget);
      expect(t.widget<Text>(k('daysHelloSub')).textSpan!.toPlainText(), startsWith('节后轻断 · 第 18 天'));
      // January, through the picker, which wears the page's paper
      await t.tap(k('calPick'));
      await step(t, 900);
      expect(Palette.of(t.element(k('pickDone'))).bg, const Color(0xFFFBF6EC));
      expect(Palette.of(t.element(k('pickDone'))).tint, const Color(0xFF2A221C));
      await t.tap(k('pickM-0'));
      await step(t, 1200);
      expect(txt(t, 'calTitle'), '一月');
      expect(txt(t, 'calYear'), '2027');
      expect(find.byType(LanternCell), findsNothing);
      expect(k('springLine'), findsNothing);
      expect(k('springHead'), findsOneWidget, reason: 'the page is still the season\'s');
      expect(t.takeException(), isNull);
    });

    testWidgets('Care mode has the same page with its two tiles, and the day says only the hours and the times', (t) async {
      await openDays(t, at: at, fasts: feb(), care: true, body: null);
      expect(pal(t).bg, const Color(0xFFFBF6EC));
      expect(k('tile-burn'), findsNothing);
      expect(k('tile-weight'), findsNothing);
      await see(t, 'legend');
      expect(find.byType(LanternCell), findsNWidgets(15));
      await t.tap(k('day-${key(16)}'));
      await step(t, 900);
      expect(k('ddStages-s16'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('not with 节日外观 off, not outside the season and never in Bluemoon', (t) async {
      // outside the season 轻伴 has the page on the sky
      await openDays(t);
      expect(pal(t).bg, isNot(const Color(0xFFFBF6EC)));
      expect(k('springCal'), findsNothing);
      expect(find.byType(LanternCell), findsNothing);
      expect(txt(t, 'daysHelloSub'), '和轻伴的第 30 天 · 冬月十八');
      // Bluemoon in the same weeks has its own Days
      await openDays(t, at: at, fasts: feb(), china: false);
      expect(k('springCal'), findsNothing);
      expect(k('daysHello'), findsNothing);
      expect(find.byType(LanternCell), findsNothing);
      expect(find.textContaining('节后轻断'), findsNothing);
    });
  });

  group('on every phone', () {
    for (final (size, dark) in [(const Size(360, 780), false), (const Size(412, 915), true), (const Size(430, 932), false), (const Size(375, 667), true)]) {
      testWidgets('${size.width.toInt()} x ${size.height.toInt()}${dark ? ', dark' : ''}: 16 points at the sides, nothing cut, every tile opens', (t) async {
        await openDays(t, size: size, dark: dark, body: {...weight, 'unit': 'jin'});
        final w = size.width;
        expect(r(t, 'stHours').left, 20);
        expect(r(t, 'stFasts').right, lessThanOrEqualTo(w - 16));
        expect(r(t, 'tile-burn').left, 16);
        expect(r(t, 'tile-avg').right, w - 16);
        expect(r(t, 'daysAvatar').right, w - 16);
        expect(r(t, 'daysHello').left, greaterThanOrEqualTo(16));
        for (final id in ['burn', 'avg', 'weight']) {
          await tapTile(t, id);
          expect(k('tileMore-$id'), findsOneWidget);
          final box = r(t, 'tile-$id');
          expect(box.left, 16, reason: id);
          expect(box.right, w - 16, reason: id);
          expect(t.takeException(), isNull, reason: '$id opened at $size');
        }
        await t.ensureVisible(k('scaleAdd'));
        await t.pump();
        await t.tap(k('scaleAdd'));
        await step(t, 600);
        expect(k('scaleRuler-jin'), findsOneWidget);
        expect(r(t, 'scaleSave').height, greaterThanOrEqualTo(44));
        expect(r(t, 'scaleCancel').height, greaterThanOrEqualTo(44));
        expect(t.takeException(), isNull);
        await see(t, 'legend');
        expect(t.getRect(find.descendant(of: k('legend'), matching: find.text('达成目标'))).left, greaterThanOrEqualTo(16));
        expect(t.getRect(find.descendant(of: k('legend'), matching: find.text('休息'))).right, lessThanOrEqualTo(w - 16));
        expect(t.takeException(), isNull);
      });
    }
  });

  testWidgets('a drag scrolls the page past an open tile and does not close it', (t) async {
    await openDays(t);
    await tapTile(t, 'avg');
    final before = r(t, 'daysTotals').top;
    await t.drag(k('daysScroll'), const Offset(0, -300), kind: PointerDeviceKind.touch);
    await step(t, 600);
    expect(r(t, 'daysTotals').top, lessThan(before - 200));
    expect(k('tileMore-avg'), findsOneWidget, reason: 'a drag is the page\'s, it does not close the tile');
  });
}
