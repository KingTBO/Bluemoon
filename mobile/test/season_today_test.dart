// 轻伴's 「节后轻断季」 on Today (Tengbo, 2026-12-10): the card 「节后轻断 · 第 N 天」 with a dot for each of its 21 days
// stands where the streak card is and opens what that card opens. Since 0.211.0 (Tengbo picked "甲 水墨宣纸",
// 2026-12-11) the whole page is paper for the season: a 宣纸 sky by day and 黛 paper at night, an ink-wash moon and a
// 金乌 sun (gold; 朱砂 red until 0.232.0), Song digits, a small seal with the 农历 date beside the disc, a seal-red Start. Nothing else is added to the
// sky ("上面就不用加这个节气这个东西 太满了"). Not in Care mode, not with 节日外观 off, never in Bluemoon.
// Since 0.302.0 (Tengbo, 2026-12-23: "金月和红日 我比较喜欢", and of the paper, picked "现在的纸") the paper stays and
// the moon is a gold wash, the sun 朱砂 red again, with a solid 「福」 seal under the date and a gold 回纹 for the card's
// hairline; at night the seals take a warmer red. Since 0.305.0 the gold moon's face is a tenth darker ("暗一档").
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/season.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/today.dart' show TodayScreen, SkyNow;
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/state/season.dart';
import 'package:fasting_app/core/lunar.dart';
import 'package:fasting_app/ui/icons.dart' show SkyGlyph;
import 'package:fasting_app/ui/orb.dart';
import 'package:fasting_app/ui/sky.dart';
import 'package:fasting_app/ui/spring_card.dart';
import 'package:fasting_app/ui/spring_look.dart';
import 'package:fasting_app/ui/today_dial.dart' show QbToday;
import 'package:fasting_app/ui/today_parts.dart' show Glass;
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'account_test.dart' show FakeSupabase, signedIn;
import 'me_test.dart' show seeded, step, k, r;

Future<Store> openToday(WidgetTester t,
    {int? day = 7,
    bool festive = true,
    bool china = true,
    bool care = false,
    bool dark = false,
    Size size = const Size(412, 915),
    Map<String, dynamic> extra = const {}}) async {
  if (china) {
    editionOverride = Edition.china;
    CloudCfg.cnForTests = ('https://cn.example.com', 'k');
  }
  Cloud.client = FakeSupabase().client;
  final now = Now.ms();
  SharedPreferences.setMockInitialValues({
    'lightly:v1': seeded(lang: china ? 'zh' : 'en', extra: {
      'ramOn': false,
      'theme': dark ? 'dark' : 'light',
      if (care) 'profile': {'fastedBefore': true, 'safety': true},
      ...extra,
    }),
    'lightly:auth': jsonEncode({...signedIn, 'email': '', 'phone': '8613800138000'}),
    if (day != null) Store.springPreviewKey: addDays(dayKey(now), 1 - day),
    if (!festive) Store.festiveOffKey: true,
  });
  deviceZoneName = 'Asia/Shanghai';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(size);
  // the phone's own size, as MediaQuery gives it: Today places the 农历 seal by the screen's width
  t.view.physicalSize = size * t.view.devicePixelRatio;
  addTearDown(t.view.resetPhysicalSize);
  await t.pumpWidget(App(store: s));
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

  testWidgets('the card says the day, lights the days that have a fast and rings today; the streak row gives it its place', (t) async {
    final s = await openToday(t);
    expect(k('springCard'), findsOneWidget);
    expect(t.widget<Text>(k('springCardDay')).data, '节后轻断 · 第 7 天');
    final note = t.widget<Text>(k('springCardNote')).data!;
    expect(note, startsWith('今晚元宵 · '), reason: 'day 7 is 元宵');
    expect(note, contains('弹性日'), reason: 'and the cheat days are there, as under the everyday streak');
    final card = t.widget<SpringCard>(k('springCard'));
    expect(card.days, 21);
    // the three fasts of the seeded days, each on the day it ended
    final want = {for (final f in s.fasts) springDayOf(dayKey(f.end!), preview: s.springPreview)}.whereType<int>().toSet();
    expect(want, isNotEmpty);
    expect(card.lit, want);
    expect(k('streak'), findsNothing, reason: 'one card in that place');
    expect(t.takeException(), isNull);
  });

  testWidgets('on another day the note is the cheat days alone, the everyday streak row\'s own words', (t) async {
    final s = await openToday(t, day: 9);
    expect(t.widget<Text>(k('springCardDay')).data, '节后轻断 · 第 9 天');
    final b = s.flex.bank ?? 0;
    expect(t.widget<Text>(k('springCardNote')).data, b == 0 ? '弹性日已用完' : '还有 $b 个弹性日');
    expect(find.textContaining('元宵'), findsNothing);
  });

  testWidgets('in the real season, 20 February 2027 is day 7 and 元宵', (t) async {
    TodayScreen.clock = () => DateTime(2027, 2, 20, 12).millisecondsSinceEpoch;
    await openToday(t, day: null);
    expect(t.widget<Text>(k('springCardDay')).data, '节后轻断 · 第 7 天');
    expect(t.widget<Text>(k('springCardNote')).data, startsWith('今晚元宵 · '));
    expect(t.widget<SpringCard>(k('springCard')).lit, isEmpty, reason: 'the seeded fasts are not in February 2027');
  });

  testWidgets('a tap opens what the streak card opens', (t) async {
    await openToday(t);
    await t.tap(k('springCard'));
    await step(t, 800);
    expect(find.textContaining('弹性日'), findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets('the moon keeps its size: the card takes the streak row\'s place, nothing more', (t) async {
    await openToday(t, festive: false);
    final everyday = r(t, 'orb');
    expect(k('streak'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await openToday(t);
    final season = r(t, 'orb');
    expect(season.width, closeTo(everyday.width, 6));
  });

  testWidgets('not in Care mode, not with 节日外观 off, not outside the season, never in Bluemoon', (t) async {
    await openToday(t, care: true);
    expect(k('springCard'), findsNothing, reason: 'Care mode counts no days');
    await t.pumpWidget(const SizedBox());
    await openToday(t, festive: false);
    expect(k('springCard'), findsNothing);
    expect(k('streak'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await openToday(t, day: null);
    expect(k('springCard'), findsNothing);
    await t.pumpWidget(const SizedBox());
    editionOverride = null;
    CloudCfg.cnForTests = null;
    TodayScreen.clock = () => DateTime(2027, 2, 20, 12).millisecondsSinceEpoch;
    await openToday(t, china: false, day: 7);
    expect(k('springCard'), findsNothing);
    expect(k('streak'), findsOneWidget);
  });

  // since 0.289.0 the season's days are a row inside Today's own card (Tengbo, 2026-12-22, picked "丙 一张卡，圆点在卡里")
  testWidgets('alignment on three phones, light and dark: 16 pt margins, the dots inside the card, above the button', (t) async {
    for (final size in const [Size(360, 780), Size(412, 915), Size(430, 932)]) {
      for (final dark in [false, true]) {
        await openToday(t, size: size, dark: dark);
        final c = r(t, 'qbRest'), row = r(t, 'springCard'), dots = r(t, 'springDots'), act = r(t, 'act');
        expect(c.left, closeTo(16, .5), reason: '$size');
        expect(c.right, closeTo(size.width - 16, .5), reason: '$size');
        expect(row.top, greaterThan(c.top), reason: 'the season\'s row is inside the card');
        expect(row.bottom, lessThanOrEqualTo(c.bottom - 8), reason: '$size');
        expect(dots.left, greaterThanOrEqualTo(c.left + 18 - .5));
        expect(dots.right, lessThanOrEqualTo(c.right - 18 + .5));
        expect(c.bottom, lessThanOrEqualTo(act.top - 8), reason: 'clear of the button at $size');
        expect(r(t, 'springCardNote').right, lessThanOrEqualTo(c.right - 18 + .5));
        expect(r(t, 'springCardDay').left, greaterThanOrEqualTo(c.left + 18 - .5));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }
    }
  });

  group('甲 水墨宣纸: the page is paper for the season', () {
    SkyTheme sky(WidgetTester t) => SkyScope.of(t.element(k('orb')));

    testWidgets('paper sky, ink moon or 金乌 sun, Song digits and the 农历 seal, by day and by night', (t) async {
      for (final h in [12, 22]) {
        TodayScreen.clock = () => DateTime(2027, 2, 20, h).millisecondsSinceEpoch;
        final s = await openToday(t, day: null);
        await step(t, 1400);
        final c = sky(t);
        expect(c.paper, isTrue, reason: 'hour $h');
        // Today's sky id follows the phone's clock (home.dart), so the paper is dark exactly when the everyday sky is
        expect(c.dark, SkyTheme.of(SkyNow.of(s, DateTime.now().millisecondsSinceEpoch).sky.id).dark, reason: 'hour $h');
        expect(t.widget<Orb>(k('orb')).ink, isTrue);
        final digits = t.widgetList<Text>(find.descendant(of: k('digits'), matching: find.byType(Text)));
        expect(digits, isNotEmpty);
        expect(digits.every((w) => w.style?.fontFamily == 'QingbanSong'), isTrue, reason: 'Song digits at $h');
        expect(k('springSeal'), findsOneWidget);
        expect(find.descendant(of: k('springSeal'), matching: find.text('正')), findsOneWidget);
        final seal = lunarOf('2027-02-20')!.name;
        for (final ch in seal.split('')) {
          expect(find.descendant(of: k('springSeal'), matching: find.text(ch)), findsWidgets, reason: '$seal has $ch');
        }
        expect(find.textContaining('雨水'), findsNothing, reason: 'no 节气 on Today: "太满了"');
        // 0.302.0: a solid 「福」 seal under the date seal, as wide, in the same red; an ornament, silent to a screen reader
        final sr = r(t, 'springSeal'), fu = r(t, 'springFu');
        expect(find.descendant(of: k('springFu'), matching: find.text('福')), findsOneWidget);
        expect(fu.top - sr.bottom, inInclusiveRange(4, 6), reason: 'under the date seal at $h');
        expect(fu.center.dx, closeTo(sr.center.dx, .5));
        expect(fu.width, closeTo(sr.width, .5));
        // (the paper is dark by the phone's own clock, see above, so the colours are asked of the theme, not of the hour)
        final red = c.dark ? SpringColors.nightMark : SpringColors.seal;
        expect(SpringSeal.red(c), red, reason: 'the date seal and 福 at $h');
        expect((t.widget<Container>(k('springFu')).decoration! as BoxDecoration).color, red);
        expect(find.bySemanticsLabel('福'), findsNothing);
        // the stage seals: the paper's seal red by day, the warmer night red on the ink night
        expect(QbToday.lit(c), c.dark ? SpringColors.nightSeal : SpringColors.seal);
        // the small discs in the pill and beside the times are the large disc's gold moon and red sun
        final glyphs = t.widgetList<SkyGlyph>(find.byType(SkyGlyph));
        expect(glyphs, isNotEmpty);
        expect(glyphs.every((g) => g.ink), isTrue, reason: 'small discs at $h');
        // the card's hairline is the 回纹, in the hairline's own place
        final line = find.descendant(of: k('qbRestLine'), matching: find.byWidgetPredicate((w) => w is CustomPaint && w.painter is SpringKey));
        expect(line, findsOneWidget, reason: '回纹 at $h');
        expect((t.widget<CustomPaint>(line).painter! as SpringKey).color, c.dark ? SpringColors.keyNight : SpringColors.keyDay);
        expect(r(t, 'qbRestLine').height, closeTo(12.5, .01), reason: 'the hairline\'s own box, 12 above and half a point: the card does not move');
        // 0.293.0 put Start in the sky's ink on the everyday skies; the paper keeps its seal red
        expect(t.widget<Glass>(k('act')).color, SpringColors.seal, reason: 'seal-red Start at $h');
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the seal sits at the disc\'s right, inside the screen, on three phones', (t) async {
      TodayScreen.clock = () => DateTime(2027, 2, 20, 12).millisecondsSinceEpoch;
      for (final size in const [Size(360, 780), Size(412, 915), Size(430, 932)]) {
        await openToday(t, day: null, size: size);
        await step(t, 1400);
        // since 0.289.0 the moon is as large with no fast as while one runs, and the seal stands at the page's right
        // margin, level with the top of the room the moon has: clear of the disc itself (84/236 of its box)
        final o = r(t, 'orb'), seal = r(t, 'springSeal');
        expect(seal.left, greaterThanOrEqualTo(o.center.dx + o.width * 84 / 236 + 8), reason: '$size');
        expect(seal.right, lessThanOrEqualTo(size.width - 8), reason: 'inside the screen at $size');
        expect(seal.right, greaterThanOrEqualTo(size.width - 16 - 2), reason: 'at the right margin at $size');
        expect(seal.top, closeTo(o.top - 16, 1));
        expect(seal.width, lessThan(40));
        // the 「福」 seal under it stays inside the screen and above the card
        final fu = r(t, 'springFu');
        expect(fu.right, lessThanOrEqualTo(size.width - 8), reason: '福 inside the screen at $size');
        expect(fu.bottom, lessThan(r(t, 'qbRest').top - 8), reason: '福 above the card at $size');
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('everyday sky with 节日外观 off, outside the season and in Bluemoon', (t) async {
      TodayScreen.clock = () => DateTime(2027, 2, 20, 12).millisecondsSinceEpoch;
      await openToday(t, day: null, festive: false);
      await step(t, 1400);
      expect(sky(t).paper, isFalse);
      expect(t.widget<Orb>(k('orb')).ink, isFalse);
      expect(k('springSeal'), findsNothing);
      expect(k('springFu'), findsNothing);
      expect(t.widgetList<SkyGlyph>(find.byType(SkyGlyph)).any((g) => g.ink), isFalse);
      expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is SpringKey), findsNothing, reason: 'the plain hairline');
      await t.pumpWidget(const SizedBox());
      TodayScreen.clock = () => DateTime(2027, 3, 8, 12).millisecondsSinceEpoch;
      await openToday(t, day: null);
      await step(t, 1400);
      expect(sky(t).paper, isFalse, reason: 'after 惊蛰');
      expect(k('springSeal'), findsNothing);
      await t.pumpWidget(const SizedBox());
      editionOverride = null;
      CloudCfg.cnForTests = null;
      TodayScreen.clock = () => DateTime(2027, 2, 20, 12).millisecondsSinceEpoch;
      await openToday(t, china: false, day: 7);
      await step(t, 1400);
      expect(sky(t).paper, isFalse, reason: 'never in Bluemoon');
      expect(k('springSeal'), findsNothing);
      expect(k('springFu'), findsNothing);
      expect(t.widgetList<SkyGlyph>(find.byType(SkyGlyph)).any((g) => g.ink), isFalse);
      expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is SpringKey), findsNothing);
    });

    test('the gold moon is a tenth darker than the first one, and no darker (0.305.0)', () {
      // Tengbo, 2026-12-23, with the full gold moon on his phone: "我感觉比之前要亮一倍", and from three strengths on real
      // pages picked "暗一档" over "暗两档". The wash's colours live in the shader, so the test reads them there
      final src = File('shaders/orb.frag').readAsStringSync();
      final m = RegExp(r'vec3 wash=mix\(vec3\(([\d.]+),([\d.]+),([\d.]+)\),vec3\(([\d.]+),([\d.]+),([\d.]+)\),lum\)').allMatches(src).toList();
      expect(m, hasLength(1), reason: 'the season moon has one wash');
      final v = [for (var i = 1; i <= 6; i++) double.parse(m.single.group(i)!)];
      double lin(double c) => c <= .04045 ? c / 12.92 : math.pow((c + .055) / 1.055, 2.4).toDouble();
      double light(double r, double g, double b) => .2126 * lin(r) + .7152 * lin(g) + .0722 * lin(b);
      final pale = light(v[3], v[4], v[5]), seas = light(v[0], v[1], v[2]);
      // the first gold moon's pale gold was .82 of white's light and read as too bright; two steps down (.49) the gold
      // turns khaki
      expect(pale, inInclusiveRange(.58, .70), reason: 'the pale gold');
      expect(seas, inInclusiveRange(.12, .17), reason: 'the ochre seas');
      expect(v[3] > v[4] && v[4] > v[5], isTrue, reason: 'still gold: red over green over blue');
      // the disc drawn without the shader is the same gold
      final g = Orb.goldMoon.first;
      expect((g.r - v[3]).abs() < .012 && (g.g - v[4]).abs() < .012 && (g.b - v[5]).abs() < .012, isTrue, reason: 'Orb.goldMoon follows the shader');
    });

    test('each red where it belongs: seal red on the paper, the warmer reds on the ink night', () {
      final day = SkyTheme.spring('day'), night = SkyTheme.spring('night');
      expect(SpringSeal.red(day), SpringColors.seal);
      expect(SpringSeal.red(night), SpringColors.nightMark);
      expect(QbToday.lit(day), SpringColors.seal);
      expect(QbToday.lit(night), SpringColors.nightSeal);
      expect(SpringSeal.red(SkyTheme.night), SpringColors.seal, reason: 'only the paper night changes it');
    });

    test('the 回纹 is whole keys only', () {
      expect(SpringKey.keys(7.9), 0);
      expect(SpringKey.keys(8), 1);
      expect(SpringKey.keys(348), 43);
      expect(SpringKey.keys(349.9), 43, reason: 'never half a key');
    });

    test('the paper themes carry paper through the cross-fade and the seal red is the season\'s', () {
      expect(SkyTheme.spring('day').paper, isTrue);
      expect(SkyTheme.spring('day').dark, isFalse);
      expect(SkyTheme.spring('night').dark, isTrue);
      expect(SkyTheme.spring('evening').paper, isTrue);
      expect(SkyTheme.lerp(SkyTheme.of('day'), SkyTheme.spring('day'), .7).paper, isTrue);
      expect(SkyTheme.lerp(SkyTheme.of('day'), SkyTheme.spring('day'), .3).paper, isFalse);
      expect(SkyTheme.of('day').paper, isFalse);
      expect(SkyTheme.night.paper, isFalse);
    });
  });

  group('元宵 night', () {
    testWidgets('from noon of 元宵 to noon the next day, with the moon up, in the season\'s look only', (t) async {
      final s = await openToday(t, day: null);
      int at(int d, int h) => DateTime(2027, 2, d, h).millisecondsSinceEpoch;
      expect(s.springLanternNight(at(20, 21), true), isTrue);
      expect(s.springLanternNight(at(21, 4), true), isTrue, reason: 'after midnight it is still 元宵 night');
      expect(s.springLanternNight(at(20, 21), false), isFalse, reason: 'not by day');
      expect(s.springLanternNight(at(21, 21), true), isFalse);
      expect(s.springLanternNight(at(19, 21), true), isFalse);
      s.setFestive(false);
      expect(s.springLanternNight(at(20, 21), true), isFalse, reason: '节日外观 off');
      editionOverride = null;
      s.setFestive(true);
      expect(s.springLanternNight(at(20, 21), true), isFalse, reason: 'never in Bluemoon');
    });

  });
}
