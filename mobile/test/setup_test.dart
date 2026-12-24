// Setup, built like the web app's: the flow and its answers, Back and the swipe back, Care mode, and the alignment audit
// (Tengbo, 2026-11-27: "always do the audit") on three phone sizes in English and 中文.
import 'dart:convert';
import 'dart:typed_data';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/screens/import_sheets.dart';
import 'package:fasting_app/screens/setup.dart';
import 'package:fasting_app/screens/today.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/clock.dart';

/// Three fasts from another app, a week back.
final csv3 = () {
  String f(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')} ${'${d.hour}'.padLeft(2, '0')}:00';
  final b = DateTime.now().subtract(const Duration(days: 9));
  final d0 = DateTime(b.year, b.month, b.day, 20);
  return 'start,end,goal_hours\n${[for (var i = 0; i < 3; i++) '${f(d0.add(Duration(days: i)))},${f(d0.add(Duration(days: i, hours: 16)))},16'].join('\n')}\n';
}();

const sizes = [Size(412, 915), Size(360, 780), Size(430, 932)];
const tol = .5;

Future<void> step(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// The night under the setup's moon on the last page: inside the moon's edge (84 from the middle of its 236 box,
/// ui/orb.dart), so none of it shows beside the moon, and close enough to it to stand behind the unlit part.
void expectNoRing(WidgetTester t) {
  final pad = t.widget<AnimatedPadding>(find.byKey(const ValueKey('obNight'))).padding.resolve(TextDirection.ltr);
  final night = 118 - pad.left;
  expect(pad, EdgeInsets.all(obFinNight));
  expect(night, lessThanOrEqualTo(84 - 1), reason: 'nothing of the night beside the moon, not even a hairline at its soft edge');
  expect(night, greaterThanOrEqualTo(84 - 4), reason: 'and it is still behind the part of the moon that is not lit yet');
  // 0.310.1: and it is there before the moon has come far, not travelling down with it as a rim
  final w = t.widget<AnimatedPadding>(find.byKey(const ValueKey('obNight')));
  expect(w.duration.inMilliseconds, lessThanOrEqualTo(250), reason: 'the moon itself takes 950 ms');
}

Future<Store> fresh(WidgetTester t, {Size size = const Size(412, 915), String? lang}) async {
  SharedPreferences.setMockInitialValues(lang == null ? {} : {'lightly:v1': '{"v":1,"lang":"$lang"}'});
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(size);
  await t.pumpWidget(App(store: s));
  await step(t);
  return s;
}

SetupState setup(WidgetTester t) => t.state<SetupState>(find.byType(SetupScreen));
Finder cta(String label) => find.descendant(of: find.byKey(const ValueKey('obCta')), matching: find.text(label));
Future<void> tapCta(WidgetTester t, String label) async {
  await t.tap(cta(label).last);
  await step(t);
}

void near(double a, double b, String what) => expect((a - b).abs(), lessThanOrEqualTo(tol), reason: '$what: $a vs $b');

/// The rules every step follows: the buttons and cards on the 16 pt margins, the moon exactly on its place, nothing off screen.
void audit(WidgetTester t, Size sz, String where) {
  final w = sz.width, st = setup(t), k = st.flow[st.step];
  for (final b in t.widgetList(find.byKey(const ValueKey('obCta'))).map((e) => t.getRect(find.byWidget(e)))) {
    near(b.left, 16, '$where $k buttons left');
    near(b.right, w - 16, '$where $k buttons right');
    expect(b.bottom, lessThanOrEqualTo(sz.height - 20 + tol), reason: '$where $k buttons above the bottom margin');
  }
  // the moon: centred on the screen, in the header between the steps and big on the welcome and You're set
  final m = st.moonRect, scale = m.width / 236;
  near(m.center.dx, w / 2, '$where $k moon centred');
  if (k != 'welcome' && k != 'summary') {
    near(m.width, 56, '$where $k header moon size');
    near(m.top, 14, '$where $k header moon top');
  } else {
    expect(scale, greaterThan(.6), reason: '$where $k big moon');
  }
  // Back sits on the margin, its chevron 4 pt in like the web app
  if (st.step > 0) near(t.getRect(find.byKey(const ValueKey('obBack'))).left, 16, '$where $k Back');
  for (final f in [find.byKey(const ValueKey('obTiles')), find.byKey(const ValueKey('obDay')), find.byKey(const ValueKey('obFasted')), find.byKey(const ValueKey('obUnit'))]) {
    if (f.evaluate().isEmpty) continue;
    final r = t.getRect(f);
    near(r.left, 16, '$where $k ${f.describeMatch(Plurality.one)} left');
    near(r.right, w - 16, '$where $k ${f.describeMatch(Plurality.one)} right');
  }
  // 斤 is offered in Chinese only
  final unit = find.byKey(const ValueKey('obUnit'));
  if (unit.evaluate().isNotEmpty) {
    final zh = find.descendant(of: unit, matching: find.text('公斤')).evaluate().isNotEmpty;
    expect(find.descendant(of: unit, matching: find.text('斤')), zh ? findsOneWidget : findsNothing, reason: '$where $k 斤');
  }
  for (final e in find.byWidgetPredicate((x) => x.key is ValueKey && '${(x.key as ValueKey).value}'.startsWith(RegExp('why-|safe-'))).evaluate()) {
    final r = t.getRect(find.byWidget(e.widget));
    near(r.left, 16, '$where $k card left');
    near(r.right, w - 16, '$where $k card right');
  }
  // the plan tiles: two to a row, the same width, 8 apart
  final a = find.byKey(const ValueKey('plan-13')), b = find.byKey(const ValueKey('plan-16'));
  if (a.evaluate().isNotEmpty && b.evaluate().isNotEmpty) {
    final ra = t.getRect(a), rb = t.getRect(b), l = ra.left < rb.left ? ra : rb, r = ra.left < rb.left ? rb : ra;
    near(l.width, r.width, '$where tile widths');
    near(r.left - l.right, 8, '$where tile gap');
    near(l.top, r.top, '$where tile tops');
  }
}

void main() {
  testWidgets('the whole flow, its answers kept on Open Bluemoon, then Today', (t) async {
    final s = await fresh(t);
    expect(s.onboarded, isFalse);
    expect(find.text('Bluemoon'), findsWidgets);
    expect(find.text('Drag the moon.'), findsOneWidget);
    await tapCta(t, 'Get started');
    expect(setup(t).flow[setup(t).step], 'why');
    // Continue waits for an answer
    await t.tap(cta('Continue'));
    await step(t);
    expect(setup(t).step, 1);
    await t.tap(find.byKey(const ValueKey('why-lose')));
    await step(t, 600);
    expect(find.text('Later, two quick questions about where you start.'), findsOneWidget);
    await tapCta(t, 'Continue');
    expect(setup(t).flow[setup(t).step], 'sky');
    await step(t, 3500);
    await tapCta(t, 'Not now');
    expect(setup(t).flow[setup(t).step], 'plan');
    expect(setup(t).ob.plan, '13'); // a first-timer starts at 13:11
    // Tengbo, 2026-12-10: 13:11 is the one recommended to a first-timer; 18:6 and 20:4 can be picked, with the steps up
    expect(find.descendant(of: find.byKey(const ValueKey('plan-13')), matching: find.text('Recommended')), findsOneWidget);
    expect(find.text('Recommended'), findsOneWidget);
    expect(find.byKey(const ValueKey('obStepNote')), findsNothing);
    await t.tap(find.byKey(const ValueKey('plan-18')));
    await step(t);
    expect(setup(t).ob.plan, '18');
    expect(find.text('New to fasting? Do 16:8 four or five times first, then try 18:6, then 20:4.'), findsOneWidget);
    await t.tap(find.text('I’ve fasted before'));
    await step(t);
    expect(find.descendant(of: find.byKey(const ValueKey('plan-16')), matching: find.text('Recommended')), findsOneWidget);
    expect(find.text('Advanced'), findsNothing);
    expect(find.byKey(const ValueKey('obStepNote')), findsNothing);
    await t.tap(find.text('New to fasting'));
    await step(t);
    await t.tap(find.byKey(const ValueKey('plan-16')));
    await step(t);
    expect(setup(t).ob.plan, '16');
    expect(find.text('The classic. Eat 12:00 to 20:00.'), findsOneWidget);
    await tapCta(t, 'Continue');
    await t.tap(find.byKey(const ValueKey('safe-none')));
    await step(t, 600);
    await tapCta(t, 'Continue');
    // the starting point: the birthday gives the age, and Continue waits until it has been given
    expect(setup(t).flow[setup(t).step], 'body');
    expect(find.text('Age'), findsNothing);
    await tapCta(t, 'Continue');
    expect(setup(t).flow[setup(t).step], 'body');
    await t.tap(find.byKey(const ValueKey('obBd')));
    await step(t, 600);
    final y0 = setup(t).ob.bdDraft.year;
    await t.drag(find.byKey(const ValueKey('dwY')), const Offset(0, -36 * 2 - 18));
    await step(t, 900);
    expect(setup(t).ob.bday?.year, y0 + 2);
    await tapCta(t, 'Continue');
    expect(setup(t).flow[setup(t).step], 'summary');
    // no dark ring round the moon on the last page (0.310.0; Tengbo, 2026-12-24: "bluemoon也去掉")
    expectNoRing(t);
    await step(t, 4000);
    // before 20:00 the first fast is tonight; after it, the moon is already waiting
    expect(
      find.text(DateTime.now().hour < 20 ? 'Tonight at 20:00, your first moon starts to fill.' : 'Your first moon is waiting. Start when you’re ready.'),
      findsOneWidget,
    );
    await tapCta(t, 'Open Bluemoon');
    await step(t, 1500);
    expect(s.onboarded, isTrue);
    expect(s.why, ['lose']);
    expect(s.planId, '16');
    expect(s.usualStart, '20:00');
    final born = DateTime(DateTime.now().year - 28, 1, 1);
    expect(s.bday, '${born.year}-01-01');
    expect(s.bdayAt, isNotNull);
    expect(s.body?['age'], ageOn(s.bday!, DateTime.now()));
    expect(find.byType(SetupScreen), findsNothing);
    expect(find.text('Start fast'), findsOneWidget);
    await step(t, 2000);
  });

  testWidgets('Back and the swipe back keep the answers', (t) async {
    await fresh(t);
    await tapCta(t, 'Get started');
    await t.tap(find.byKey(const ValueKey('why-snack')));
    await step(t, 600);
    await tapCta(t, 'Continue');
    await t.tap(find.byKey(const ValueKey('obBack')));
    await step(t);
    expect(setup(t).flow[setup(t).step], 'why');
    expect(setup(t).ob.why, ['snack']);
    await tapCta(t, 'Continue');
    // a swipe from the left edge to the right goes back too
    await t.dragFrom(const Offset(30, 500), const Offset(300, 0));
    await step(t);
    expect(setup(t).flow[setup(t).step], 'why');
    // a short swipe springs back
    await tapCta(t, 'Continue');
    await t.dragFrom(const Offset(30, 500), const Offset(40, 0));
    await step(t);
    expect(setup(t).flow[setup(t).step], 'sky');
  });

  testWidgets('a move between steps glides on every frame, both ways', (t) async {
    await fresh(t);
    Future<List<double>> track(Finder f) async {
      final xs = <double>[];
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 50));
        xs.add(t.getTopLeft(f).dx);
      }
      return xs;
    }

    await t.tap(cta('Get started').last);
    final inX = await track(find.byKey(const ValueKey('why-lose')));
    expect(inX.toSet().length, greaterThanOrEqualTo(6), reason: 'the step slides in, not jumps: $inX');
    for (var i = 1; i < inX.length; i++) {
      expect(inX[i], lessThanOrEqualTo(inX[i - 1] + tol), reason: 'only ever moves left: $inX');
    }
    near(inX.last, 16, 'why lands on the margin');
    await step(t);
    await t.tap(find.byKey(const ValueKey('why-lose')));
    await step(t, 600);
    await tapCta(t, 'Continue');
    await t.tap(find.byKey(const ValueKey('obBack')));
    final backX = await track(find.byKey(const ValueKey('why-lose')));
    expect(backX.toSet().length, greaterThanOrEqualTo(6), reason: 'back slides too: $backX');
    near(backX.last, 16, 'why back on the margin');
    await step(t);
  });

  testWidgets('a health answer turns on Care mode: 13:11, no weight questions', (t) async {
    final s = await fresh(t);
    await tapCta(t, 'Get started');
    await t.tap(find.byKey(const ValueKey('why-lose')));
    await step(t, 600);
    await tapCta(t, 'Continue');
    await tapCta(t, 'Not now');
    await t.tap(find.byKey(const ValueKey('plan-16')));
    await step(t, 600);
    await tapCta(t, 'Continue');
    await t.tap(find.byKey(const ValueKey('safe-diab')));
    await step(t, 600);
    expect(find.textContaining('Care mode keeps Bluemoon gentle'), findsOneWidget);
    await tapCta(t, 'Continue');
    expect(setup(t).flow[setup(t).step], 'summary'); // no starting point in Care mode
    await step(t, 4000);
    expect(find.text('Care mode is on. You start at 13:11.'), findsOneWidget);
    await tapCta(t, 'Open Bluemoon');
    await step(t, 1500);
    expect(s.care, isTrue);
    expect(s.careKeys, ['diab']);
    expect(s.planId, '13');
    expect(s.body, isNull);
    await step(t, 2000);
  });

  testWidgets('dragging the welcome moon full says what a full moon means', (t) async {
    await fresh(t);
    final m = setup(t).moonRect;
    final g = await t.startGesture(m.center);
    for (var i = 0; i < 20; i++) {
      await g.moveBy(const Offset(12, 0));
      await t.pump(const Duration(milliseconds: 30));
    }
    await step(t, 600);
    await g.up();
    await step(t, 900);
    expect(find.text('A full moon is a finished fast.'), findsOneWidget);
  });

  testWidgets('Pick your city finds a city and sets the sky to it', (t) async {
    final s = await fresh(t);
    await tapCta(t, 'Get started');
    await t.tap(find.byKey(const ValueKey('why-balance')));
    await step(t, 600);
    await tapCta(t, 'Continue');
    setup(t).refresh(() => setup(t).ob.geoWhy = 'denied');
    await step(t, 600);
    expect(find.text('Location is off for Bluemoon. Pick your city instead.'), findsOneWidget);
    await tapCta(t, 'Pick your city');
    await t.enterText(find.byKey(const ValueKey('cityQ')), 'chengdu');
    await step(t, 600);
    await t.tap(find.byKey(const ValueKey('city-chengdu')));
    await step(t);
    expect(s.place.key, 'chengdu');
    // the line is the city alone, as a weather app shows it (Tengbo, 2 Dec 2026)
    final say = find.byKey(const ValueKey('obSkySay'));
    expect(find.descendant(of: say, matching: find.text('Chengdu')), findsOneWidget);
    expect(find.byKey(const ValueKey('obSkyNear')), findsNothing, reason: 'the arrow is for a shared location');
    // a shared location: its city, with the arrow that marks where you are
    s.setPlace(const Place('here', lat: 59.91, lon: 10.75, zone: 'Europe/Oslo'));
    setup(t).refresh(() {});
    await step(t, 600);
    expect(find.descendant(of: say, matching: find.text('Oslo')), findsOneWidget);
    expect(find.byKey(const ValueKey('obSkyNear')), findsOneWidget);
    expect(find.text('Matched to where you are.'), findsNothing);
    // far from every listed city, the old words stay
    s.setPlace(const Place('here', lat: 63.43, lon: 10.39, zone: 'Europe/Oslo'));
    setup(t).refresh(() {});
    await step(t, 600);
    expect(find.text('Matched to where you are.'), findsOneWidget);
    expect(cta('Continue'), findsOneWidget);
  });

  for (final lang in ['en', 'zh']) {
    for (final sz in sizes) {
      testWidgets('setup is aligned: $lang ${sz.width.toInt()}x${sz.height.toInt()}, every step', (t) async {
        final zh = lang == 'zh';
        String l(String en, String z) => zh ? z : en;
        await fresh(t, size: sz, lang: lang);
        audit(t, sz, '$lang welcome');
        await tapCta(t, l('Get started', '开始'));
        await t.tap(find.byKey(const ValueKey('why-lose')));
        await step(t, 600);
        audit(t, sz, lang);
        await tapCta(t, l('Continue', '继续'));
        await step(t, 3500);
        audit(t, sz, lang);
        await tapCta(t, l('Not now', '暂时不用'));
        audit(t, sz, lang);
        await t.tap(find.byKey(const ValueKey('plan-custom')));
        await step(t);
        audit(t, sz, '$lang custom');
        // fasted before, so the last question is the import
        await t.ensureVisible(find.text(l('I’ve fasted before', '以前断食过')));
        await step(t, 400);
        await t.tap(find.text(l('I’ve fasted before', '以前断食过')));
        await step(t, 600);
        expect(setup(t).ob.before, isTrue);
        await tapCta(t, l('Continue', '继续'));
        await t.tap(find.byKey(const ValueKey('safe-none')));
        await step(t, 600);
        audit(t, sz, lang);
        await tapCta(t, l('Continue', '继续'));
        audit(t, sz, lang);
        await t.tap(find.byKey(const ValueKey('obBd')));
        await step(t, 600);
        await t.drag(find.byKey(const ValueKey('dwM')), const Offset(0, -36 * 3 - 18));
        await step(t, 900);
        audit(t, sz, '$lang birthday');
        await tapCta(t, l('Continue', '继续'));
        expect(setup(t).flow[setup(t).step], 'import');
        audit(t, sz, '$lang import');
        Importer.pick = () async => (name: 'zero.csv', bytes: Uint8List.fromList(utf8.encode(csv3)));
        await t.tap(find.byKey(const ValueKey('obImpChoose')));
        await step(t, 2500);
        expect(find.text(l('Your fasts came with you', '你的断食都带来了')), findsOneWidget);
        expect(find.textContaining(l('3 fasts, back to', '3 次断食，最早到')), findsOneWidget);
        audit(t, sz, '$lang imported');
        await tapCta(t, l('Continue', '继续'));
        await step(t, 4000);
        audit(t, sz, lang);
        await tapCta(t, l('Open Bluemoon', '打开轻伴'));
        await step(t, 2500);
      });
    }
  }

  // Tengbo, 2026-12-04: the moon on You're set "was not perfectly aligned with today tab one, it needs to be moved down
  // a bit". It now rests on Today's disc (measured behind setup), so Open Bluemoon hands it over without a jump.
  for (final sz in const [Size(393, 852), Size(412, 915), Size(430, 932)]) {
    testWidgets('You\'re set rests its moon exactly where Today\'s disc is ($sz)', (t) async {
      t.view.physicalSize = sz;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await fresh(t, size: sz);
      await tapCta(t, 'Get started');
      await t.tap(find.byKey(const ValueKey('why-lose')));
      await step(t, 600);
      await tapCta(t, 'Continue');
      await step(t, 3500);
      await tapCta(t, 'Not now');
      await tapCta(t, 'Continue');
      await t.tap(find.byKey(const ValueKey('safe-none')));
      await step(t, 600);
      await tapCta(t, 'Continue');
      while (setup(t).flow[setup(t).step] != 'summary') {
        await tapCta(t, 'Skip');
      }
      await step(t, 4000);
      final m = setup(t).moonRect;
      final disc = TodayScreen.orbSpot.currentContext!.findRenderObject() as RenderBox;
      final d = disc.localToGlobal(Offset.zero) & disc.size;
      near(m.left, d.left, '$sz moon left');
      near(m.top, d.top, '$sz moon top');
      near(m.width, d.width, '$sz moon size');
      audit(t, sz, '$sz');
    });
  }

  // Since 0.291.0 the page wears Today's own sky, light and dark, at noon and at midnight, so Open Bluemoon hands it over without a change of colour.
  for (final (dark, at) in [(false, DateTime(2026, 6, 10, 13)), (true, DateTime(2026, 6, 10, 13)), (false, DateTime(2026, 12, 10, 0, 5))]) {
    testWidgets('You\'re set wears Today\'s sky at ${at.hour}:00 (${dark ? 'dark' : 'light'})', (t) async {
      pinNow(at, t);
      t.platformDispatcher.platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      final s = await fresh(t);
      await tapCta(t, 'Get started');
      await t.tap(find.byKey(const ValueKey('why-lose')));
      await step(t, 600);
      await tapCta(t, 'Continue');
      await step(t, 3500);
      await tapCta(t, 'Not now');
      await tapCta(t, 'Continue');
      await t.tap(find.byKey(const ValueKey('safe-none')));
      await step(t, 600);
      await tapCta(t, 'Continue');
      while (setup(t).flow[setup(t).step] != 'summary') {
        await tapCta(t, 'Skip');
      }
      await step(t, 4000);
      final box = t.widget<DecoratedBox>(find.byKey(const ValueKey('finSky')));
      final want = SkyNow.look(s, setup(t).finAt, dim: dark);
      expect((box.decoration as BoxDecoration).gradient, want.gradient);
      expect(want.dark, dark || at.hour == 0, reason: 'the page\'s ink is white on a dark phone and at night, dark on a light one by day, and so is the sky\'s');
    });
  }
}
