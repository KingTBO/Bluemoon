// The Friends invite's round buttons (Tengbo picked "A · A row of round buttons", 9 Dec 2026): Bluemoon sends to
// WhatsApp and Messages with the invite written in, Messages first in the US and Canada, then Copy and More; 轻伴 has
// 微信 (copies the code and opens WeChat), 保存二维码, 复制 and 更多. Every row spans the margins on 360, 412 and 430
// point phones in English and 中文 without cutting a label.
import 'dart:convert';

import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/screens/friends_sheets.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/l10n.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'me_test.dart' show k, near, sizes;

const _link = 'https://bluemoonfast.com/join/?join=K7QM4XD9';

Future<void> pumpButtons(WidgetTester t, {bool zh = false, Size size = const Size(412, 915), bool dark = false}) async {
  await t.binding.setSurfaceSize(size);
  await t.pumpWidget(MediaQuery(
    data: MediaQueryData(size: size, platformBrightness: dark ? Brightness.dark : Brightness.light),
    child: CupertinoApp(
      home: Lang(
        zh: zh,
        child: CupertinoPageScaffold(child: Center(child: InviteButtons(s: Store(), link: _link, name: 'Oslo fasters', code: 'K7QM4XD9'))),
      ),
    ),
  ));
  await t.pump(const Duration(milliseconds: 100));
}

List<String> order(WidgetTester t, List<String> keys) {
  final xs = {for (final key in keys) key: t.getRect(k(key)).left};
  return [...keys]..sort((a, b) => xs[a]!.compareTo(xs[b]!));
}

void main() {
  final opened = <Uri>[], copied = <String>[], saved = <Uint8List>[];
  late bool Function(Uri) takes;
  setUp(() {
    opened.clear();
    copied.clear();
    saved.clear();
    takes = (_) => true;
    FrShare.open = (u) async {
      opened.add(u);
      return takes(u);
    };
    FrShare.region = () => 'NO';
    FrShare.savePhoto = (b) async => saved.add(b);
    editionOverride = Edition.global;
  });
  tearDown(() {
    editionOverride = null;
    debugDefaultTargetPlatformOverride = null;
  });

  void clipboard(WidgetTester t) => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'Clipboard.setData') copied.add((c.arguments as Map)['text'] as String);
        return null;
      });

  const all = ['frWa', 'frSms', 'frCopy', 'frShare'];
  const cn = ['frWx', 'frSaveQr', 'frCopy', 'frShare'];

  testWidgets('Bluemoon: WhatsApp first in most of the world, Messages first in the US and Canada', (t) async {
    await pumpButtons(t);
    expect(order(t, all), all);
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);
    for (final r in ['US', 'CA', 'us']) {
      FrShare.region = () => r;
      await pumpButtons(t);
      expect(order(t, all), ['frSms', 'frWa', 'frCopy', 'frShare'], reason: r);
    }
    FrShare.region = () => null;
    await pumpButtons(t);
    expect(order(t, all), all, reason: 'no region: WhatsApp first');
    expect(messagesFirst('GB'), isFalse);
  });

  testWidgets('WhatsApp opens the app with the invite written in, or WhatsApp\'s page when the app is not there', (t) async {
    const msg = 'Fast with me on Bluemoon: “Oslo fasters” $_link';
    await pumpButtons(t);
    await t.tap(k('frWa'));
    await t.pump(const Duration(milliseconds: 300));
    expect(opened.single.scheme, 'whatsapp');
    expect(opened.single.queryParameters['text'], msg);

    opened.clear();
    takes = (u) => u.scheme != 'whatsapp';
    await t.tap(k('frWa'));
    await t.pump(const Duration(milliseconds: 300));
    expect(opened.map((u) => u.scheme), ['whatsapp', 'https']);
    expect(opened.last.host, 'wa.me');
    expect(opened.last.queryParameters['text'], msg);
  });

  testWidgets('Messages: the iPhone\'s and Android\'s way of writing the body, and its name in 中文', (t) async {
    const msg = '来轻伴和我一起断食：“Oslo fasters” $_link';
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await pumpButtons(t, zh: true);
    expect(find.text('信息'), findsOneWidget);
    await t.tap(k('frSms'));
    await t.pump(const Duration(milliseconds: 300));
    expect(opened.single.toString(), 'sms:&body=${Uri.encodeComponent(msg)}');

    opened.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await pumpButtons(t, zh: true);
    expect(find.text('短信'), findsOneWidget);
    await t.tap(k('frSms'));
    await t.pump(const Duration(milliseconds: 300));
    expect(opened.single.toString(), 'sms:?body=${Uri.encodeComponent(msg)}');
    expect(Uri.decodeComponent(opened.single.toString().split('body=').last), msg);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Copy still copies the link, and says Copied for a moment', (t) async {
    clipboard(t);
    await pumpButtons(t);
    await t.tap(k('frCopy'));
    await t.pump(const Duration(milliseconds: 300));
    expect(copied.single, _link);
    expect(find.text('Copied'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1800));
    expect(find.text('Copy'), findsOneWidget);
  });

  group('轻伴 (China edition)', () {
    setUp(() => editionOverride = Edition.china);

    testWidgets('微信, 保存二维码, 复制, 更多, and no WhatsApp or Messages', (t) async {
      FrShare.region = () => 'US';
      await pumpButtons(t, zh: true);
      expect(order(t, cn), cn);
      expect(k('frWa'), findsNothing);
      expect(k('frSms'), findsNothing);
      for (final w in ['微信', '保存二维码', '复制', '更多']) {
        expect(find.text(w), findsOneWidget);
      }
    });

    testWidgets('微信 copies the invite (where to get 轻伴 + the code), says how to paste, then opens WeChat', (t) async {
      clipboard(t);
      await pumpButtons(t, zh: true);
      await t.tap(k('frWx'));
      await t.pump(const Duration(milliseconds: 300));
      expect(copied.single, cnInviteText('k7qm4xd9'));
      expect(find.text('邀请已复制。到微信选朋友，长按粘贴。'), findsOneWidget);
      expect(find.text('已复制'), findsOneWidget);
      expect(opened, isEmpty); // the words show first
      await t.pump(const Duration(milliseconds: 1200));
      expect(opened.single.toString(), 'weixin://');
      await t.pump(const Duration(seconds: 5));

      // 复制 copies the same words
      copied.clear();
      await t.tap(k('frCopy'));
      await t.pump(const Duration(milliseconds: 300));
      expect(copied.single, cnInviteText('k7qm4xd9'));
      expect(find.text('已复制'), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('no WeChat on the phone: the invite is still copied, and the toast says so', (t) async {
      clipboard(t);
      takes = (_) => false;
      await pumpButtons(t, zh: true);
      await t.tap(k('frWx'));
      await t.pump(const Duration(milliseconds: 1600));
      expect(copied, hasLength(1));
      expect(find.text('邀请已复制，可以粘贴给朋友。'), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('保存二维码 puts a picture of the QR code in Photos and says 已保存', (t) async {
      await pumpButtons(t, zh: true);
      await t.runAsync(() async {
        await t.tap(k('frSaveQr'));
        for (var i = 0; i < 50 && saved.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await t.pump(const Duration(milliseconds: 100));
      expect(saved, hasLength(1));
      expect(saved.single.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10], reason: 'a PNG');
      expect(find.text('已保存'), findsOneWidget);
      // the check went back on a real clock (the picture is drawn outside the test's own clock)
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1700)));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('保存二维码'), findsOneWidget);
    });

    testWidgets('a refused Photos access keeps the button and explains', (t) async {
      FrShare.savePhoto = (_) async => throw Exception('denied');
      await pumpButtons(t, zh: true);
      await t.runAsync(() async {
        await t.tap(k('frSaveQr'));
        await Future<void>.delayed(const Duration(milliseconds: 600));
      });
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('没能保存。请在“设置”里允许轻伴添加照片。'), findsOneWidget);
      expect(find.text('保存二维码'), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
    });
  });

  // the alignment audit (CLAUDE.md: 360, 412 and 430 points, English and 中文, light and dark)
  for (final ed in [Edition.global, Edition.china]) {
    for (final zh in [false, true]) {
      if (ed == Edition.china && !zh) continue; // 轻伴 is 中文 only
      for (final sz in sizes) {
        testWidgets('the round buttons line up: ${ed.name} ${zh ? 'zh' : 'en'} ${sz.width.toInt()}', (t) async {
          editionOverride = ed;
          FrShare.region = () => 'US';
          await pumpButtons(t, zh: zh, size: sz, dark: zh);
          final keys = ed == Edition.china ? cn : ['frSms', 'frWa', 'frCopy', 'frShare'];
          final row = t.getRect(k('frSend'));
          near(row.left, 16, 'row left');
          near(row.right, sz.width - 16, 'row right');
          for (final (i, key) in keys.indexed) {
            final b = t.getRect(k(key));
            near(b.center.dx, 16 + (sz.width - 32) * (2 * i + 1) / 8, '$key centred in its quarter');
            expect(b.height, greaterThanOrEqualTo(44), reason: '$key tap target');
            final label = find.descendant(of: k(key), matching: find.byType(Text));
            // (the test font draws every letter as a square, so a long label only shrinks here; the screenshots in the
            // pull request check the real font)
            final lr = t.getRect(find.ancestor(of: label, matching: find.byType(FittedBox)));
            expect(lr.width, lessThanOrEqualTo(b.width), reason: '$key label fits its quarter');
            near(lr.center.dx, b.center.dx, '$key label centred under its circle');
          }
          expect(t.takeException(), isNull);
        });
      }
    }
  }

  test('the 轻伴 words carry the code in groups of four', () {
    expect(cnInviteText('k7qm4xd9', get: ''), '来轻伴和我一起断食吧！\n① 在 App Store 搜索「轻伴断食」下载\n② 打开轻伴 › 朋友 › 我有邀请码，输入 K7QM 4XD9');
    expect(cnInviteText('k7qm4xd9', get: 'https://testflight.apple.com/join/AbCd1234'),
        '来轻伴和我一起断食吧！\n① 下载轻伴：https://testflight.apple.com/join/AbCd1234\n② 打开轻伴 › 朋友 › 我有邀请码，输入 K7QM 4XD9');
    expect(cnInviteText('k7qm4xd9'), contains('① 下载轻伴：https://testflight.apple.com/join/')); // 内部粉丝群 while in testing
    expect(inviteMessage(false, '', _link), 'Fast with me on Bluemoon: $_link');
    expect(jsonEncode(smsUri('a b&c', ios: true).toString()), contains('a%20b%26c'));
  });
}
