// 轻伴's Friends sheets on the page's paper (0.345.0; Tengbo, 2027-01-01, asking for Friends to be redone: "the invite UI",
// and of another app's page: "I really like this big font of invite sent for example, very standing out"): the invite says
// how many seats are left in large words over the code and its QR code, 微信 answers with 「邀请已复制」 said as large, the
// join sheet asks its question as large, and every sheet opened from the painting's page is that page's paper, by the sky
// and not by the phone's light or dark. What an invite carries and what a group sees did not change, and neither did
// Bluemoon.
import 'dart:math' as math;

import 'package:fasting_app/screens/friends_hero.dart';
import 'package:fasting_app/screens/friends_sheets.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/sky.dart';
import 'package:fasting_app/ui/term_art.dart';
import 'package:fasting_app/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'friends_ui_test.dart' show FakeFriends, settle;
import 'me_test.dart' show step, k, tapK;
import 'qingban_friends_hero_test.dart' as hero;

final _day = DateTime(2027, 1, 5, 12, 30), _night = DateTime(2027, 1, 5, 21);

double _lum(Color c) => c.computeLuminance();
double _ratio(Color a, Color b) => (math.max(_lum(a), _lum(b)) + .05) / (math.min(_lum(a), _lum(b)) + .05);

FakeFriends _group([int invited = 2]) => FakeFriends(groups: [FakeFriends.g('g1', '早睡小队', 4)], size: 4, invited: invited);

/// What the clipboard was handed.
List<String> _clipboard(WidgetTester t) {
  final copied = <String>[];
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
    if (c.method == 'Clipboard.setData') copied.add((c.arguments as Map)['text'] as String);
    return null;
  });
  addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
  return copied;
}

/// Opens Friends on a phone of [size] whose screen says so (a test's screen is 800 x 600 to MediaQuery unless it is told).
Future<Store> open(WidgetTester t, {DateTime? at, bool china = true, FakeFriends? fake, Size size = const Size(393, 852), bool dark = false}) {
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  return hero.open(t, at: at, china: china, fake: fake, size: size, dark: dark);
}

String _say(WidgetTester t) {
  final w = t.widget(k('frSay'));
  return w is Text ? w.data! : (w as FrHeroLines).text;
}

void main() {
  late Future<bool> Function(Uri) open0;
  setUp(() => open0 = FrShare.open);
  tearDown(() {
    FrShare.open = open0;
    FrHero.sheets = true;
    FrHero.on = true;
  });

  group('the invite', () {
    testWidgets('says how many seats are left, large, over the code and its QR code, and keeps the four ways to send it', (t) async {
      await open(t, fake: _group());
      await tapK(t, 'frInvite', 1200);
      expect(_say(t), '还有\n2 个位子', reason: 'two lines on a tall phone');
      expect(t.widget<Text>(k('frSay')).style!.fontSize, 46);
      expect(find.text('7 天内有效，请只发给你认识的人。'), findsOneWidget);
      expect(find.text('邀请搭子'), findsNothing, reason: 'the large words are the title');
      // the people who are in it, then the free seat
      expect(k('frSeatFree'), findsOneWidget);
      expect(find.descendant(of: find.byType(FrFaces), matching: find.byType(Container)), findsNWidgets(3));
      // the code on two lines beside its QR code, in one card
      expect(t.widget<Text>(k('frCodeBig')).data, 'K7QM\n4XD9');
      final code = t.getRect(k('frCodeBig')), qr = t.getRect(k('frQr'));
      expect(qr.size, const Size(116, 116));
      expect(code.right, lessThanOrEqualTo(qr.left));
      expect((code.center.dy - qr.center.dy).abs(), lessThan(14));
      // one wide button and three pills under it
      final wx = t.getRect(k('frWx'));
      expect(find.text('发给微信好友'), findsOneWidget);
      expect(wx.left, closeTo(24, .01));
      expect(wx.right, closeTo(393 - 24, .01));
      expect(wx.height, greaterThanOrEqualTo(52));
      for (final b in ['frSaveQr', 'frCopy', 'frShare']) {
        final r = t.getRect(k(b));
        expect(r.height, greaterThanOrEqualTo(44), reason: b);
        expect(r.top, greaterThan(wx.bottom), reason: b);
      }
      expect(t.getRect(k('frSaveQr')).left, closeTo(24, .01));
      expect(t.getRect(k('frShare')).right, closeTo(393 - 24, .01));
      // the words begin where the page's words begin, and the close is a finger wide
      expect(t.getRect(k('frSay')).left, closeTo(24, .01));
      expect(t.getSize(k('frPaperClose')), const Size(44, 44));
      expect(393 - t.getRect(k('frPaperClose')).right, closeTo(17, .01), reason: 'its 30-point circle ends 24 from the side');
      await tapK(t, 'frPaperClose', 900);
      expect(k('frSay'), findsNothing);
      await settle(t);
    });

    testWidgets('one seat left is said as one', (t) async {
      await open(t, fake: _group(3));
      await tapK(t, 'frInvite', 1200);
      expect(_say(t), '还有\n1 个位子');
      await settle(t);
    });

    testWidgets('a full group still gets the sentence and no code', (t) async {
      await open(t, fake: _group(4));
      await tapK(t, 'frInvite', 1200);
      expect(k('frQr'), findsNothing);
      expect(k('frSay'), findsNothing);
      expect(find.text('这个小组已满员。每个小组最多 4 人。'), findsOneWidget);
      await step(t, 4000);
      await settle(t);
    });

    testWidgets('复制 copies the same invitation as before, with the download link and the code, and never our invite link', (t) async {
      final copied = _clipboard(t);
      await open(t, fake: _group());
      await tapK(t, 'frInvite', 1200);
      await tapK(t, 'frCopy', 300);
      expect(copied.single, cnInviteText('K7QM4XD9'));
      expect(copied.single.contains('join/?join='), false);
      expect(find.text('已复制'), findsOneWidget);
      await step(t, 1800);
      expect(find.text('复制'), findsOneWidget);
      await settle(t);
    });
  });

  group('「邀请已复制」', () {
    testWidgets('微信 copies the invitation and says so large; WeChat opens only from 打开微信', (t) async {
      final copied = _clipboard(t), opened = <Uri>[];
      FrShare.open = (u) async {
        opened.add(u);
        return true;
      };
      await open(t, fake: _group());
      await tapK(t, 'frInvite', 1200);
      await tapK(t, 'frWx', 1500);
      expect(copied.single, cnInviteText('K7QM4XD9'));
      expect(k('frCopied'), findsOneWidget);
      expect(_say(t), '邀请\n已复制');
      expect(find.text('到微信选朋友，长按粘贴。'), findsOneWidget);
      expect(k('frCodeBig'), findsNothing, reason: 'the invite sheet made way for it');
      await step(t, 3000);
      expect(opened, isEmpty, reason: 'it waits for her: WeChat does not open by itself');
      expect(t.getRect(k('frWxOpen')).left, closeTo(24, .01));
      expect(t.getRect(k('frWxOpen')).height, greaterThanOrEqualTo(52));
      expect(t.getRect(k('frWxBack')).height, greaterThanOrEqualTo(44));
      await tapK(t, 'frWxOpen', 900);
      expect(opened.single, Uri.parse('weixin://'));
      expect(k('frCopied'), findsNothing);
      expect(find.text('早睡小队'), findsOneWidget);
      await settle(t);
    });

    testWidgets('回到小组 closes it and opens nothing; a phone without WeChat says the invite is copied', (t) async {
      _clipboard(t);
      final opened = <Uri>[];
      FrShare.open = (u) async {
        opened.add(u);
        return false;
      };
      await open(t, fake: _group());
      await tapK(t, 'frInvite', 1200);
      await tapK(t, 'frWx', 1500);
      await tapK(t, 'frWxBack', 900);
      expect(k('frCopied'), findsNothing);
      expect(opened, isEmpty);
      await tapK(t, 'frInvite', 1200);
      await tapK(t, 'frWx', 1500);
      await tapK(t, 'frWxOpen', 900);
      expect(find.text('邀请已复制，可以粘贴给朋友。'), findsOneWidget);
      await step(t, 4000);
      await settle(t);
    });

    testWidgets('a group that is just you: 微信 on the page answers with the same sheet', (t) async {
      _clipboard(t);
      await open(t, fake: FakeFriends(groups: [FakeFriends.g('g1', '早睡小队', 1)], size: 1, invited: 1));
      expect(k('frInvite'), findsNothing, reason: 'the invitation is on the page');
      await t.ensureVisible(k('frWx'));
      await t.pump();
      await t.tap(k('frWx'));
      await step(t, 1500);
      expect(k('frCopied'), findsOneWidget);
      expect(_say(t), '邀请\n已复制');
      await settle(t);
    });
  });

  group('joining', () {
    Future<Store> toConsent(WidgetTester t, FakeFriends fake, {DateTime? at}) async {
      final s = await open(t, fake: fake, at: at);
      await tapK(t, 'frCode');
      await t.enterText(k('frCodeIn'), 'k7qm-4xd9');
      await tapK(t, 'frCodeGo', 1200);
      return s;
    }

    testWidgets('the question is the large line, with who is in it, what the group sees and what it never sees', (t) async {
      final fake = FakeFriends(groups: [], previewed: 3);
      await toConsent(t, fake);
      expect(_say(t), '加入“Morning crew”？');
      expect(t.getRect(k('frSay')).left, closeTo(24, .01));
      expect(find.text('邀请人 Maya · 3 / 4 人'), findsOneWidget);
      expect(find.descendant(of: find.byType(FrFaces), matching: find.byType(Container)), findsNWidgets(3));
      expect(k('frSeatFree'), findsNothing);
      expect(find.text('小组能看到'), findsOneWidget);
      expect(find.text('小组看不到'), findsOneWidget);
      expect(find.text('已断食的时长、时间、你的位置或体重。'), findsOneWidget);
      expect(find.text('你可以随时停止分享或退出。'), findsOneWidget);
      expect(k('frPaperClose'), findsNothing, reason: '暂不加入 is its way out, as before');
      expect(t.getRect(k('frJoin')).left, closeTo(8, .01), reason: 'a button keeps 16 points of its own inside, so its shape begins at 24');
      expect(t.getRect(k('frJoinNo')).height, greaterThanOrEqualTo(44));
      await tapK(t, 'frJoin', 2500);
      expect(fake.to('join_group').single, {'p_code': 'K7QM4XD9'});
      expect(find.text('Morning crew'), findsOneWidget);
      await settle(t);
    });

    testWidgets('暂不加入 turns the invite down, and a full group is still refused before it is tried', (t) async {
      final fake = FakeFriends(groups: [], previewed: 4);
      await toConsent(t, fake);
      expect(find.text('邀请人 Maya · 4 / 4 人'), findsOneWidget);
      await tapK(t, 'frJoin', 1000);
      expect(fake.to('join_group'), isEmpty);
      expect(find.text('这个小组已满员。每个小组最多 4 人。'), findsOneWidget);
      await step(t, 6000);
      await settle(t);
      // an invite that waits: 暂不加入 drops it
      final s2 = await toConsent(t, FakeFriends(groups: [], previewed: 3));
      s2.friends.joinCode = 'K7QM4XD9';
      await tapK(t, 'frJoinNo', 900);
      expect(s2.friends.joinCode, '');
      expect(k('frSay'), findsNothing);
      await settle(t);
    });
  });

  group('the paper', () {
    testWidgets('a sheet is the page\'s paper by the sky: dark at night on a phone kept light, cream by day on a dark phone', (t) async {
      await open(t, fake: _group(), at: _night);
      await tapK(t, 'frInvite', 1200);
      var pal = Palette.of(t.element(k('frSay')));
      expect(FrPaper.of(t.element(k('frSay')))!.dark, true);
      expect(pal.bg, const Color(0xFF15181C));
      expect(pal.label, const Color(0xFFEFE9DC));
      await settle(t);
      await open(t, fake: _group(), at: _day, dark: true);
      await tapK(t, 'frInvite', 1200);
      pal = Palette.of(t.element(k('frSay')));
      // a dark phone's midday sky is a dimmed one: the page says which paper, and the sheet is the same
      expect(pal.bg, FrHero.page!.paper);
      expect(pal.label, FrHero.page!.ink);
      await settle(t);
    });

    testWidgets('the other sheets of Friends take it too, laid out as they were', (t) async {
      await open(t, fake: _group(), at: _night);
      await tapK(t, 'frMore', 1200);
      final row = t.element(k('frSharing'));
      expect(FrPaper.of(row), isNotNull);
      expect(Palette.of(row).bg, const Color(0xFF15181C));
      // the switch's track is the ink, cream at night: its knob is the paper, not white on cream
      final sw = t.widget<CupertinoSwitch>(k('frSharing'));
      expect(sw.activeTrackColor, const Color(0xFFEFE9DC));
      expect(_ratio(sw.thumbColor!, sw.activeTrackColor!), greaterThanOrEqualTo(3));
      expect(find.text('退出小组'), findsOneWidget);
      await settle(t);
    });

    testWidgets('the 24 terms at night: the winter character and the small red words can be read', (t) async {
      await open(t, fake: _group(), at: _night);
      await t.tap(k('frTerm'), warnIfMissed: false); // the whole mark is the button
      await step(t, 1200);
      expect(find.text('二十四节气'), findsOneWidget);
      final card = const Color(0xFF22201D);
      final winter = t.widget<Text>(find.text('冬')).style!.color!;
      expect(_ratio(winter, const Color(0xFF15181C)), greaterThanOrEqualTo(4.5));
      final now = t.widgetList<Text>(find.textContaining('候')).map((x) => x.style?.color).whereType<Color>().where((c) => c.r > .8 && c.g < .6).toList();
      expect(now, isNotEmpty, reason: 'these days\' 候 is marked in red');
      for (final c in now) {
        expect(_ratio(c, card), greaterThanOrEqualTo(4.5));
      }
      await settle(t);
    });

    test('its words read on both papers at every height of the sun', () {
      for (var alt = -30.0; alt <= 70; alt += .5) {
        for (final hour in [-150.0, -90.0, -10.0, 10.0, 90.0, 150.0]) {
          for (final dim in [false, true]) {
            final look = FrHeroLook(SkyTheme.real(alt, hour, dim: dim), termTones(alt, hour, dim: dim)), pal = look.palette;
            final why = 'alt $alt hour $hour dim $dim';
            expect(look.sheet.bg, look.paper, reason: why);
            expect(_ratio(pal.label, pal.bg), greaterThanOrEqualTo(7), reason: 'the large words, $why');
            expect(_ratio(Color.alphaBlend(pal.label2, pal.bg), pal.bg), greaterThanOrEqualTo(4.5), reason: 'the quiet words, $why');
            expect(_ratio(Color.alphaBlend(pal.label2, pal.card), pal.card), greaterThanOrEqualTo(4.5), reason: 'the quiet words on the card, $why');
            expect(_ratio(pal.label, pal.card), greaterThanOrEqualTo(7), reason: 'the code, $why');
            expect(_ratio(pal.onTint, pal.tint), greaterThanOrEqualTo(7), reason: 'the main button, $why');
            expect(_ratio(pal.label, Color.alphaBlend(pal.fill, pal.bg)), greaterThanOrEqualTo(7), reason: 'the pills, $why');
          }
        }
      }
    });
  });

  group('its limits', () {
    testWidgets('FrHero.sheets off: the phone\'s own sheets, the round buttons and the sentence, as in 0.344', (t) async {
      final copied = _clipboard(t), opened = <Uri>[];
      FrShare.open = (u) async {
        opened.add(u);
        return true;
      };
      FrHero.sheets = false;
      await open(t, fake: _group());
      await tapK(t, 'frInvite', 1200);
      expect(k('frSay'), findsNothing);
      expect(find.text('邀请搭子'), findsOneWidget);
      expect(t.widget<Text>(k('frCodeBig')).data, 'K7QM 4XD9');
      expect(FrPaper.of(t.element(k('frCodeBig'))), isNull);
      await tapK(t, 'frWx', 300);
      expect(copied.single, cnInviteText('K7QM4XD9'));
      expect(find.text('邀请已复制。到微信选朋友，长按粘贴。'), findsOneWidget);
      expect(k('frCopied'), findsNothing);
      await step(t, 1600);
      expect(opened.single, Uri.parse('weixin://'));
      await step(t, 4000);
      await settle(t);
    });

    testWidgets('节后轻断季 keeps its sheets', (t) async {
      await open(t, fake: _group(), at: DateTime(2027, 2, 20, 21));
      expect(FrHero.page, isNull);
      await tapK(t, 'frInvite', 1200);
      expect(k('frSay'), findsNothing);
      expect(t.widget<Text>(k('frCodeBig')).data, 'K7QM 4XD9');
      await settle(t);
    });

    testWidgets('Increase Contrast: the plain sheets', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(highContrast: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await open(t, fake: _group());
      expect(FrHero.page, isNull);
      await tapK(t, 'frInvite', 1200);
      expect(k('frSay'), findsNothing);
      expect(k('frQr'), findsOneWidget);
      await settle(t);
    });

    testWidgets('Bluemoon\'s sheets are as they were', (t) async {
      await open(t, china: false, fake: FakeFriends(groups: [FakeFriends.g('g1', '早睡小队', 4)], size: 4));
      expect(FrHero.page, isNull);
      await tapK(t, 'frInvite', 1200);
      expect(k('frSay'), findsNothing);
      expect(find.text('邀请朋友'), findsOneWidget);
      expect(find.text('K7QM 4XD9'), findsWidgets);
      expect(FrPaper.of(t.element(k('frQr'))), isNull);
      await settle(t);
    });

    testWidgets('another tab has no paper: a sheet opened from there is the phone\'s own', (t) async {
      await open(t, fake: _group());
      expect(FrHero.page, isNotNull);
      await tapK(t, 'tab0', 900);
      expect(FrHero.page, isNull);
      await settle(t);
    });
  });

  group('fits', () {
    for (final (w, h) in [(360.0, 780.0), (393.0, 852.0), (412.0, 915.0), (430.0, 932.0), (375.0, 667.0)]) {
      testWidgets('the three sheets on ${w.toInt()}x${h.toInt()}', (t) async {
        _clipboard(t);
        final tall = h >= 760;
        await open(t, fake: _group(), size: Size(w, h));
        await tapK(t, 'frInvite', 1200);
        expect(_say(t), tall ? '还有\n2 个位子' : '还有 2 个位子');
        final say = t.getRect(k('frSay'));
        expect(say.top, greaterThanOrEqualTo(h * .08), reason: 'the sheet is no taller than a sheet may be');
        expect(say.right, lessThanOrEqualTo(w - 24 + .01));
        expect(t.getRect(k('frCodeBig')).right, lessThanOrEqualTo(t.getRect(k('frQr')).left));
        expect(t.getRect(k('frShare')).right, closeTo(w - 24, .01));
        expect(t.getRect(k('frShare')).bottom, lessThanOrEqualTo(h), reason: 'every way to send it is on the screen without a scroll');
        await tapK(t, 'frWx', 1500);
        expect(_say(t), tall ? '邀请\n已复制' : '邀请已复制');
        expect(t.getRect(k('frWxBack')).bottom, lessThanOrEqualTo(h));
        await tapK(t, 'frWxBack', 900);
        await settle(t);
        // the join sheet, for someone with no group yet
        await open(t, fake: FakeFriends(groups: [], previewed: 3), size: Size(w, h));
        await tapK(t, 'frCode');
        await t.enterText(k('frCodeIn'), 'K7QM4XD9');
        await tapK(t, 'frCodeGo', 1200);
        expect(t.getRect(k('frSay')).right, lessThanOrEqualTo(w - 24 + .01));
        expect(t.getRect(k('frJoinNo')).bottom, lessThanOrEqualTo(h));
        expect(t.getRect(k('frJoin')).right, closeTo(w - 8, .01));
        await settle(t);
      });
    }

    testWidgets('large text: the headline is one line and nothing is cut', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await open(t, fake: _group());
      await tapK(t, 'frInvite', 1200);
      expect(_say(t), '还有 2 个位子');
      expect(t.getRect(k('frSay')).right, lessThanOrEqualTo(393 - 24 + .01));
      expect(t.getRect(k('frCodeBig')).right, lessThanOrEqualTo(t.getRect(k('frQr')).left));
      await settle(t);
    });
  });
}
