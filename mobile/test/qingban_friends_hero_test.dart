// 轻伴's Friends under a 节气 painting (0.344.0; Tengbo, 2027-01-01: "Friends is a supposed to be a really fun feature, but at the
// moment it is not really fun or stand out", picked "乙 节气画", and of the time of day: "搭子也需要这样 才能保证完全的统一"): the
// term's painting on top, in the sky of that minute, and one sheet of paper under it with the group's name, the seven days
// and the people. What a group shows did not change, and neither did Bluemoon.
import 'dart:convert';
import 'dart:math' as math;

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/solar_terms.dart';
import 'package:fasting_app/screens/friends_cheer.dart';
import 'package:fasting_app/screens/friends_hero.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/avatars.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:fasting_app/ui/sky.dart';
import 'package:fasting_app/ui/term_art.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'friends_ui_test.dart' show FakeFriends, openFriends, settle;
import 'me_test.dart' show step, k;
import 'support/clock.dart';

/// Oslo, 5 January 2027 (小寒): the sun is up at half past twelve and long down at nine in the evening.
final _day = DateTime(2027, 1, 5, 12, 30), _night = DateTime(2027, 1, 5, 21);

const _tipSeen = {'lightly:friends': '{"tip":1}'};

/// Everyone reached their goal.
const _all = {
  'u1': {'status': 'reached', 'progress': 1.0, 'still_fasting': true, 'goal_reached': true},
  'u3': {'status': 'reached', 'progress': 1.0, 'still_fasting': true, 'goal_reached': true},
  'u5': {'status': 'reached', 'progress': 1.0, 'still_fasting': true, 'goal_reached': true},
  'u6': {'status': 'fasted', 'progress': 1.0, 'goal_reached': true},
};

Future<Store> open(WidgetTester t, {DateTime? at, bool china = true, FakeFriends? fake, bool signed = true, Size size = const Size(393, 852), bool dark = false, Map<String, Object> prefs = _tipSeen}) async {
  pinNow(at ?? _day, t);
  editionOverride = china ? Edition.china : null;
  CloudCfg.cnForTests = china ? ('https://cn.example.com', 'k') : null;
  final s = await openFriends(t, fake: fake ?? FakeFriends(groups: [FakeFriends.g('g1', '早睡小队', 4)], size: 4), signed: signed, lang: 'zh', size: size, extra: {'ramOn': false, 'theme': dark ? 'dark' : 'light'}, prefs: prefs);
  await step(t, 1500);
  return s;
}

double _lum(Color c) => c.computeLuminance();
double _ratio(Color a, Color b) => (math.max(_lum(a), _lum(b)) + .05) / (math.min(_lum(a), _lum(b)) + .05);
Color _over(Color top, Color under) => Color.alphaBlend(top, under);

void main() {
  setUp(() => Orb.flat = false);
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    FrHero.on = true;
  });

  group('the paintings', () {
    test('every term has its four pictures, and the discs and the paper\'s textures are there', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      for (final n in ['moon.jpg', 'sun-day.jpg', 'sun-sunrise.jpg', 'sun-dusk.jpg', 'mottle.jpg', 'grain.png', for (final x in solarTerms) for (final time in termTimes) '${x.k}-$time.webp']) {
        final d = await rootBundle.load('assets/terms/$n');
        expect(d.lengthInBytes, greaterThan(2000), reason: n);
      }
      expect(solarTerms.length, 24);
    });

    test('the tones follow the sun, add up to one, and a dark phone\'s day is half in dusk', () {
      // the hour angle: 0 at noon, before it in the morning, after it in the evening
      expect(termTones(-30, 180), [1, 0, 0, 0], reason: 'night');
      expect(termTones(40, 0), [0, 0, 0, 1], reason: 'midday');
      expect(termTones(.5, -90)[2], 1, reason: 'sunrise, in the morning');
      expect(termTones(-5, 90)[1], 1, reason: 'dusk, in the evening');
      for (var alt = -30.0; alt <= 70; alt += .5) {
        for (final hour in [-150.0, -90.0, -20.0, 0.0, 20.0, 90.0, 150.0]) {
          for (final dim in [false, true]) {
            final x = termTones(alt, hour, dim: dim);
            expect(x.length, 4);
            expect(x.every((v) => v >= 0 && v <= 1), true, reason: '$alt $hour $x');
            expect(x.reduce((a, b) => a + b), closeTo(1, 1e-9), reason: '$alt $hour $x');
          }
        }
      }
      final dim = termTones(40, 0, dim: true);
      expect(dim[1], greaterThan(.4), reason: 'a dark phone has deep day skies: the land under them is not midday\'s');
      expect(dim[3], lessThan(.6));
    });

    test('the words on the painting and on the paper read at every height of the sun', () {
      var shaded = 0, all = 0;
      for (var alt = -30.0; alt <= 70; alt += .25) {
        for (final hour in [-150.0, -90.0, -10.0, 10.0, 90.0, 150.0]) {
          for (final dim in [false, true]) {
            final look = FrHeroLook(SkyTheme.real(alt, hour, dim: dim), termTones(alt, hour, dim: dim));
            final why = 'alt $alt hour $hour dim $dim';
            all++;
            if (look.shade > 0) shaded++;
            expect(look.shade, lessThanOrEqualTo(.5), reason: 'the shade behind the name stays a shade, $why');
            if (alt <= -9 || alt >= 12) expect(look.shade, 0, reason: 'none at night and by day, $why');
            // the term's name and its pentad, on the upper half of the sky
            for (var i = 1; i <= 7; i++) {
              expect(_ratio(look.onArt, _over(look.shadeColor.withValues(alpha: look.shade), look.sky.bands[i])), greaterThanOrEqualTo(4.5), reason: 'the name, band $i, $why');
            }
            // the glass buttons, at the top
            for (var i = 1; i <= 3; i++) {
              expect(_ratio(look.pillInk, _over(look.pillGlass, look.sky.bands[i])), greaterThanOrEqualTo(4.5), reason: 'the buttons, band $i, $why');
            }
            final p = look.palette;
            expect(_ratio(p.label, p.bg), greaterThanOrEqualTo(12), reason: 'the names');
            expect(_ratio(_over(p.label2, p.bg), p.bg), greaterThanOrEqualTo(4.5), reason: 'the quiet words, $why');
            expect(_ratio(p.onTint, p.tint), greaterThanOrEqualTo(12), reason: 'the chosen day and the buttons');
            expect(look.dark, look.sky.dark, reason: 'dark paper under a dark sky, cream under a light one');
          }
        }
      }
      expect(shaded / all, lessThan(.08), reason: 'the shade is for the few minutes of dusk and dawn');
    });
  });

  group('the group', () {
    testWidgets('the painting on top, the term in brush, and the paper with the name, the days and the people', (t) async {
      final s = await open(t);
      final term = termOfDay(s.friends.today());
      expect(term.term.zh, '小寒');
      expect(t.widget<TermArt>(find.byType(TermArt)).term, 'xiaohan');
      expect(k('frSky'), findsNothing, reason: 'no second sky: nobody stands in the painting');
      expect(find.descendant(of: k('frTerm'), matching: find.text('小')), findsOneWidget);
      expect(find.descendant(of: k('frTerm'), matching: find.text('寒')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^小寒，')), findsOneWidget, reason: 'the term and its pentad read out once');
      expect(t.widget<Text>(k('frName')).data, '早睡小队');
      for (var i = 0; i < 7; i++) {
        expect(k('frDay$i'), findsOneWidget);
      }
      for (final u in ['u1', 'u2', 'u3', 'u4']) {
        expect(k('frRow-$u'), findsOneWidget);
      }
      expect(k('frCheer-u2'), findsOneWidget, reason: 'Cheer is where it was');
      expect(find.byKey(const ValueKey('crown')), findsWidgets, reason: 'and so is the crown');
      // the day is said once, under the name
      expect(t.widget<Text>(k('frSub')).data, startsWith('今天 · '));
      expect(k('frSum'), findsNothing);
      // the paper is the day's, cream with ink words
      final paper = t.widget<Container>(k('frPaper')).decoration! as BoxDecoration;
      expect(paper.color, const Color(0xFFF6F1E8));
      expect(t.widget<Text>(k('frName')).style!.color, const Color(0xFF14183A));
      expect(t.takeException(), isNull);
      await settle(t);
    });

    testWidgets('at night the paper is dark and the words cream, whatever the phone\'s own mode', (t) async {
      await open(t, at: _night);
      expect((t.widget<Container>(k('frPaper')).decoration! as BoxDecoration).color, const Color(0xFF15181C));
      expect(t.widget<Text>(k('frName')).style!.color, const Color(0xFFEFE9DC));
      expect(t.widget<TermArt>(find.byType(TermArt)).tones, [1, 0, 0, 0]);
      await settle(t);
    });

    for (final size in const [Size(360, 780), Size(393, 852), Size(412, 915), Size(430, 932), Size(375, 667)]) {
      testWidgets('laid out on ${size.width.toInt()} by ${size.height.toInt()}: margins, fingers, nothing cut off', (t) async {
        await open(t, size: size);
        expect(t.takeException(), isNull);
        final w = size.width, kx = w / 393;
        // the paper begins where the design has it, or at the disc's foot on a short phone
        final top = t.getTopLeft(k('frPaper')).dy;
        if (size.height >= 780) {
          expect(top, (356 * kx).roundToDouble());
        } else {
          expect(top, inInclusiveRange((226 + 104 - 20) * kx - 1, 356 * kx));
        }
        expect(t.getSize(k('frPaper')).width, w);
        expect(t.getBottomLeft(k('frPaper')).dy, greaterThanOrEqualTo(size.height), reason: 'the paper reaches the foot of the screen');
        // the term's name stands on the painting, clear of the paper and of the buttons
        final mark = t.getRect(k('frSign'));
        expect(mark.left, greaterThanOrEqualTo(12));
        expect(t.getRect(k('frTerm')).bottom, lessThan(top));
        expect(mark.right, lessThan(t.getRect(k('frInvite')).left));
        // the glass buttons: 44 points to the finger, 16 from the side
        for (final b in ['frInvite', 'frMore']) {
          final r = t.getRect(k(b));
          expect(r.height, greaterThanOrEqualTo(44), reason: b);
          expect(r.width, greaterThanOrEqualTo(44), reason: b);
        }
        expect(w - t.getRect(k('frMore')).right, closeTo(16, .01));
        // on the paper everything begins 24 points in: the name, the faces
        expect(t.getTopLeft(k('frName')).dx, 24);
        expect(t.getTopLeft(k('frSub')).dx, 24);
        final face = t.getRect(find.descendant(of: k('frRow-u1'), matching: find.byType(SkyAvatar)));
        expect(face.left, closeTo(24, .01));
        expect(t.getRect(k('frDay0')).left, closeTo(16, .01));
        expect(w - t.getRect(k('frDay6')).right, closeTo(16, .01));
        expect(t.getRect(k('frDay0')).height, greaterThanOrEqualTo(44));
        final cheer = t.getRect(k('frCheer-u2'));
        expect(cheer.height, greaterThanOrEqualTo(44), reason: 'Cheer');
        expect(w - cheer.right, greaterThanOrEqualTo(24));
        await settle(t);
      });
    }

    testWidgets('another day of the week says its own date under the name', (t) async {
      await open(t);
      await t.tap(k('frDay4'));
      await step(t, 900);
      expect(t.widget<Text>(k('frSub')).data, startsWith('1 月 3 日 · '));
      expect(k('frRow-u1'), findsOneWidget);
      await settle(t);
    });

    testWidgets('今夜同辉: the line says so in red, the day keeps its dot and the painting a second seal', (t) async {
      final s = await open(t, at: _night, fake: FakeFriends(groups: [FakeFriends.g('g1', '早睡小队', 6)], more: _all, cheers: []));
      expect(find.textContaining('今夜同辉', findRichText: true), findsOneWidget);
      expect(k('frLitSeal'), findsOneWidget);
      expect(find.descendant(of: k('frDay6'), matching: k('frLitDot')), findsOneWidget);
      expect(s.friends.litSeen['g1'], s.friends.today(), reason: 'its moment was played once');
      expect(find.bySemanticsLabel(RegExp('今夜同辉')), findsWidgets);
      await t.tap(k('frDay5'));
      await step(t, 900);
      expect(k('frLitSeal'), findsNothing, reason: 'another day: the painting is as always');
      await settle(t);
    });

    testWidgets('not lit: no seal, and nothing says who', (t) async {
      await open(t, at: _night, fake: FakeFriends(groups: [FakeFriends.g('g1', '早睡小队', 6)], more: {..._all, 'u3': const {}}, cheers: []));
      expect(find.textContaining('同辉', findRichText: true), findsNothing);
      expect(k('frLitSeal'), findsNothing);
      expect(k('frLitDot'), findsNothing);
      await settle(t);
    });

    testWidgets('a cheer flies to the face in the row, and its tiny star stays by that face', (t) async {
      final fake = FakeFriends(groups: [FakeFriends.g('g1', '早睡小队', 4)], size: 4, cheers: []);
      await open(t, fake: fake);
      expect(k('frCheerFlights'), findsOneWidget);
      final flights = t.widget<CheerFlights>(k('frCheerFlights'));
      expect(flights.at.keys.toSet(), {'u1', 'u2', 'u3', 'u4'});
      // each end is the middle of that person's face
      final box = t.getTopLeft(k('frRows'));
      for (final u in ['u1', 'u2', 'u3', 'u4']) {
        final face = t.getCenter(find.descendant(of: k('frRow-$u'), matching: find.byType(SkyAvatar)));
        expect((flights.at[u]! + box - face).distance, lessThan(.6), reason: u);
      }
      await t.tap(k('frCheer-u2'));
      var flew = false;
      for (var i = 0; i < 26; i++) {
        await t.pump(const Duration(milliseconds: 100));
        flew = flew || k('frCheerFlight').evaluate().isNotEmpty;
      }
      expect(flew, true, reason: 'a star on its way');
      expect(fake.to('send_cheer').length, 1);
      final glints = t.widget<CustomPaint>(k('frCheerGlints')).painter! as CheerGlints;
      expect(glints.tight, true, reason: 'close by the face, clear of the rows above and below');
      expect(glints.n['u2'], 1);
      expect(t.takeException(), isNull);
      await step(t, 6000);
      await settle(t);
    });

    testWidgets('Reduce Motion: nothing flies over the paper, and a tap still cheers', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final fake = FakeFriends(groups: [FakeFriends.g('g1', '早睡小队', 4)], size: 4, cheers: []);
      await open(t, at: _night, fake: fake);
      expect(k('termArt'), findsOneWidget);
      await t.tap(k('frCheer-u2'));
      for (var i = 0; i < 26; i++) {
        await t.pump(const Duration(milliseconds: 100));
        expect(k('frCheerFlight'), findsNothing, reason: 'no star on its way');
      }
      expect(fake.to('send_cheer').single['p_to'], 'u2');
      expect(t.takeException(), isNull);
      await step(t, 6000);
      await settle(t);
    });

    testWidgets('the term\'s name opens the 24 terms, and the three dots the group\'s settings', (t) async {
      await open(t);
      await t.tap(k('frSign'));
      await step(t, 900);
      expect(k('termRing'), findsOneWidget);
      expect(k('termCard-xiaohan'), findsOneWidget);
      await settle(t);
    });

    testWidgets('the one-time tip hangs under the three dots', (t) async {
      await open(t, prefs: const {});
      expect(find.text('更多小组'), findsOneWidget);
      final tip = t.getRect(find.text('更多小组')), more = t.getRect(k('frMore'));
      expect(tip.top, greaterThan(more.bottom));
      expect(tip.top - more.bottom, lessThan(40));
      await settle(t);
    });

    testWidgets('a group of one: the invitation is the page', (t) async {
      await open(t, fake: FakeFriends(groups: [FakeFriends.g('g1', '早睡小队', 1)], size: 1));
      expect(find.byType(TermArt), findsOneWidget);
      expect(k('frSky'), findsNothing);
      expect(k('frInv2'), findsOneWidget);
      expect(t.widget<Text>(k('frSub')).data, '现在只有你');
      expect(k('frInvite'), findsNothing, reason: 'the invitation is already on the page');
      expect(k('frDay0'), findsNothing);
      expect(t.takeException(), isNull);
      await settle(t);
    });

    testWidgets('two groups: the cards are as they were, and an opened group has its way back on the painting', (t) async {
      await open(t, fake: FakeFriends(groups: [FakeFriends.g('g1', '早睡小队', 6), FakeFriends.g('g2', '周末轻断', 3, 'member')]));
      expect(find.byType(TermArt), findsNothing, reason: 'the list of groups keeps the phone\'s own ground');
      await t.tap(find.text('周末轻断'), warnIfMissed: false); // the card is one picture: the tap is the card's
      await step(t, 1800);
      expect(find.byType(TermArt), findsOneWidget);
      final back = t.getRect(k('frBack'));
      expect(back.size, const Size(44, 44));
      expect(back.left, 16);
      expect(t.getRect(k('frSign')).top, greaterThan(back.bottom), reason: 'the term\'s name steps down under the way back');
      await t.tap(k('frBack'));
      await step(t, 1800);
      expect(find.byType(TermArt), findsNothing);
      expect(find.text('早睡小队'), findsOneWidget);
      expect(t.takeException(), isNull);
      await settle(t);
    });
  });

  group('before there is a group', () {
    for (final size in const [Size(360, 780), Size(393, 852), Size(430, 932), Size(375, 667)]) {
      testWidgets('signed out on ${size.width.toInt()} by ${size.height.toInt()}: the painting, the page\'s own words, and 登录 over the bar', (t) async {
        await open(t, signed: false, size: size);
        expect(find.byType(TermArt), findsOneWidget);
        expect(find.text('示例'), findsNothing, reason: 'the painting stands where the made-up group stood');
        expect(find.text('和搭子一起断食'), findsOneWidget);
        expect(find.text('私密小组，仅限邀请。看看今天谁在断食，互相加油。'), findsOneWidget);
        expect(find.text('轻伴里只有搭子功能需要账号。'), findsOneWidget);
        final btn = t.getRect(k('frSignIn'));
        expect(btn.height, greaterThanOrEqualTo(44));
        expect(btn.bottom, lessThanOrEqualTo(size.height - 96), reason: 'clear of the tab bar');
        expect(t.getTopLeft(find.text('和搭子一起断食')).dx, 24);
        final top = t.getTopLeft(k('frPaper')).dy, kx = size.width / 393;
        expect(top, greaterThanOrEqualTo((226 + 104) * kx), reason: 'the paper never covers the Moon or the Sun');
        expect(top, lessThanOrEqualTo(452 * kx + 1));
        expect(t.getBottomLeft(k('frPaper')).dy, greaterThanOrEqualTo(size.height));
        expect(t.getRect(k('frTerm')).bottom, lessThan(top));
        expect(t.takeException(), isNull);
        await settle(t);
      });
    }

    testWidgets('signed in with no group yet: 建一个小组 and 我有邀请码', (t) async {
      await open(t, at: _night, fake: FakeFriends(groups: []));
      expect(find.byType(TermArt), findsOneWidget);
      expect(find.text('想有人陪的时候，\n就一起断食。'), findsOneWidget);
      expect(t.getRect(k('frNew')).height, greaterThanOrEqualTo(44));
      expect(t.getRect(k('frCode')).height, greaterThanOrEqualTo(44));
      expect(t.getRect(k('frCode')).bottom, lessThanOrEqualTo(852 - 96));
      expect((t.widget<Container>(k('frPaper')).decoration! as BoxDecoration).color, const Color(0xFF15181C));
      await settle(t);
    });
  });

  group('where the page before stays', () {
    testWidgets('the switch off: the term\'s paper sky with its people, as in 0.343', (t) async {
      FrHero.on = false;
      await open(t);
      expect(find.byType(TermArt), findsNothing);
      expect(k('frSky'), findsOneWidget);
      expect(k('frSum'), findsOneWidget);
      await settle(t);
    });

    testWidgets('Bluemoon is untouched: its star-sign sky, in 中文 too', (t) async {
      await open(t, china: false);
      expect(find.byType(TermArt), findsNothing);
      expect(k('frPaper'), findsNothing);
      expect(k('frSky'), findsOneWidget);
      expect(k('frSum'), findsOneWidget);
      await settle(t);
    });

    testWidgets('Bluemoon signed out keeps its example sky', (t) async {
      await open(t, china: false, signed: false);
      expect(find.byType(TermArt), findsNothing);
      expect(find.text('示例'), findsOneWidget);
      await settle(t);
    });

    testWidgets('节后轻断季 keeps its night of 花灯', (t) async {
      await open(t, at: DateTime(2027, 2, 20, 21));
      expect(find.byType(TermArt), findsNothing);
      expect(k('frSky'), findsOneWidget);
      await settle(t);
    });

    testWidgets('Increase Contrast: the plain page', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(highContrast: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await open(t);
      expect(find.byType(TermArt), findsNothing);
      expect(k('frSky'), findsOneWidget);
      await settle(t);
    });
  });

  test('the tip\'s memory is JSON the app reads', () => expect(jsonDecode(_tipSeen['lightly:friends']!), {'tip': 1}));
}
