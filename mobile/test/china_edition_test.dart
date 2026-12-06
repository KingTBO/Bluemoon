// The China edition's groundwork (lib/core/edition.dart, the phone calls in lib/cloud/cloud.dart): which edition a build
// is, mainland numbers, a phone sign-in against a pretend Supabase, and the sign-in sheet Tengbo picked (A, the number
// in the sheet: lib/screens/phone_sign_in.dart).
import 'dart:convert';
import 'dart:io';

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/native/firebase_cfg.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'account_test.dart' show FakeSupabase, open;
import 'days_test.dart' show openDays;
import 'me_test.dart' show seeded, step, k;
import 'setup_test.dart' as setup show fresh, setup, tapCta;

void main() {
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    debugDefaultTargetPlatformOverride = null;
  });

  test('a plain build is the global edition, with its own server', () {
    expect(edition, Edition.global);
    expect(isChina, isFalse);
    expect(CloudCfg.url, 'https://eqvdxzbnumuudkqfkyyb.supabase.co');
    expect(CloudCfg.ready, isTrue);
  });

  test('the China edition never talks to the global server; with no China server yet it has no sign-in', () {
    editionOverride = Edition.china;
    expect(isChina, isTrue);
    expect(CloudCfg.url, isNot(contains('eqvdxzbnumuudkqfkyyb')));
    expect(CloudCfg.key, isNot(startsWith('sb_publishable_yU0h')));
    expect(CloudCfg.ready, isFalse);
  });

  test('the China edition has no Firebase (Google is blocked in mainland China), so no Cheer notifications for now', () {
    expect(FirebaseCfg.ok, isTrue);
    editionOverride = Edition.china;
    expect(FirebaseCfg.ok, isFalse);
  });

  // .github/workflows/ios-cn.yml makes the China edition with `dart run tool/apply_brand.dart --edition cn` on its
  // runner only: the repo must always hold the global app, or a plain build would come out as 轻伴 for China.
  test('the China edition is its own app id, and the repo keeps the global app', () {
    final brand = jsonDecode(File('design/brand.json').readAsStringSync()) as Map<String, dynamic>;
    final cn = brand['editions']['cn'] as Map<String, dynamic>;
    expect(cn['appId'], 'app.bluemoon.fasting.cn');
    expect(cn['name'], {'en': '轻伴', 'zh': '轻伴'});
    expect(CloudCfg.redirect, '${brand['appId']}://auth');
    final pbx = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    expect(pbx, contains('PRODUCT_BUNDLE_IDENTIFIER = ${brand['appId']};'));
    expect(pbx, isNot(contains('fasting.cn')));
    expect(File('ios/Runner/Info.plist').readAsStringSync(), isNot(contains('fasting.cn')));
    expect(File('android/app/build.gradle.kts').readAsStringSync(), contains('applicationId = "${brand['appId']}"'));
  });

  test('mainland mobile numbers, however they are typed', () {
    expect(cnPhone('13800138000'), '+8613800138000');
    expect(cnPhone('138 0013 8000'), '+8613800138000');
    expect(cnPhone('138-0013-8000'), '+8613800138000');
    expect(cnPhone('+86 138 0013 8000'), '+8613800138000');
    expect(cnPhone('0086 19912345678'), '+8619912345678');
    expect(cnPhone('8613800138000'), '+8613800138000');
    expect(cnPhone('12800138000'), isNull, reason: '12x is not a mobile prefix');
    expect(cnPhone('1380013800'), isNull, reason: 'ten digits');
    expect(cnPhone('138001380001'), isNull, reason: 'twelve digits');
    expect(cnPhone('+47 412 34 567'), isNull, reason: 'Alibaba texts reach mainland numbers only');
    expect(cnPhone(''), isNull);
  });

  test('numbers show 3-4-4 while typed, and with the middle hidden on Me', () {
    expect(cnPhoneGroups('138'), '138');
    expect(cnPhoneGroups('1380013'), '138 0013');
    expect(cnPhoneGroups('13800138000'), '138 0013 8000');
    expect(cnPhoneGroups('138001380009'), '138 0013 8000', reason: 'no twelfth digit');
    expect(cnPhoneMasked('8613800138000'), '+86 138 **** 8000');
    expect(cnPhoneMasked('+8613800138000'), '+86 138 **** 8000');
  });

  group('phone sign-in', () {
    late FakeSupabase fake;

    Future<Store> store() async {
      SharedPreferences.setMockInitialValues({'lightly:v1': seeded()});
      final s = Store();
      await s.load();
      return s;
    }

    setUp(() {
      fake = FakeSupabase();
      Cloud.client = fake.client;
    });

    test('asks for a code for the number, then swaps the typed code for a session and backs up', () async {
      final s = await store();
      await s.cloud.sendPhoneCode('+8613800138000');
      final otp = fake.to('/auth/v1/otp').single;
      expect(jsonDecode(otp.body), {'phone': '+8613800138000', 'create_user': true, 'channel': 'sms'});
      expect(otp.url.queryParameters, isEmpty, reason: 'no link comes back, so no redirect and no PKCE secret');
      expect(s.prefs!.getString('lightly:pkce'), isNull);

      final a = await s.cloud.verifyPhoneCode('+8613800138000', '482913');
      final v = fake.to('/auth/v1/verify').single;
      expect(jsonDecode(v.body), {'type': 'sms', 'phone': '+8613800138000', 'token': '482913'});
      expect(a.phone, '8613800138000');
      expect(s.cloud.signedIn, isTrue);
      expect(jsonDecode(s.prefs!.getString('lightly:auth')!)['phone'], '8613800138000', reason: 'kept across launches');
      expect(fake.row, isNotNull, reason: 'the first backup went up');
    });

    test('a wrong code leaves the phone signed out, and every failure has kind words in both languages', () async {
      final s = await store();
      fake.verifyStatus = 403;
      CloudError? err;
      try {
        await s.cloud.verifyPhoneCode('+8613800138000', '000000');
      } on CloudError catch (e) {
        err = e;
      }
      expect(s.cloud.signedIn, isFalse);
      expect(Cloud.phoneSay(err!).$2, '验证码不对或已过期，请检查或重新获取。');
      expect(Cloud.phoneSay(const CloudError('For security purposes, you can only request this after 52 seconds.', 429)).$1,
          'Wait a minute before asking for another code.');
      expect(Cloud.phoneSay(const CloudError('offline')).$2, '没有网络，请稍后再试。');
      expect(Cloud.phoneSay(const CloudError('Error sending sms', 500)).$1, 'Couldn’t send the code. Try again in a moment.');
    });

    test('an account from before keeps working: no phone stored means an empty phone', () {
      final a = Auth.fromJson({'access': 'a', 'refresh': 'r', 'exp': 1, 'email': 'tb@example.com', 'uid': 'u1'});
      expect(a.phone, '');
    });
  });

  group('the sign-in sheet (Tengbo picked A · Number in the sheet)', () {
    setUp(() {
      editionOverride = Edition.china;
      CloudCfg.cnForTests = ('https://cn.example.com', 'sb_publishable_cn');
    });

    testWidgets('Me offers the phone number instead of Google and email', (t) async {
      await open(t);
      expect(k('phone'), findsOneWidget);
      expect(k('google'), findsNothing);
      expect(k('email'), findsNothing);
      expect(k('apple'), findsNothing);
      await t.pumpWidget(const SizedBox());

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await open(t);
      expect(k('apple'), findsOneWidget, reason: 'Apple stays on iPhone');
      expect(t.getRect(k('apple')).top, lessThan(t.getRect(k('phone')).top));
      expect(t.getRect(k('phone')).height, 52);
      debugDefaultTargetPlatformOverride = null;
    });

    // Tengbo, 2026-12-06: "the Chinese one no need to include the English language"
    testWidgets('the China edition is 中文 only: no Language row, and English can never be chosen', (t) async {
      final lang = find.byKey(const ValueKey('me-lang'), skipOffstage: false);
      editionOverride = Edition.global;
      final (g, _) = await open(t);
      expect(lang, findsOneWidget);
      g.setLang('en');
      expect(g.lang, 'en');
      await t.pumpWidget(const SizedBox());

      editionOverride = Edition.china;
      final (s, _) = await open(t);
      expect(lang, findsNothing);
      expect(find.text('我的', skipOffstage: false), findsWidgets);
      expect(find.text('Sign in', skipOffstage: false), findsNothing);
      s.setLang('en');
      expect(s.lang, 'zh', reason: 'an old backup or a stray call cannot turn the China edition English');
    });

    testWidgets('agree, number, code: signed in at the sixth digit, and the sheet closes (in 中文, the only language)', (t) async {
      final (s, fake) = await open(t);
      await t.tap(k('phone'));
      await step(t, 600);
      expect(k('phNumberStep'), findsOneWidget);
      expect(find.text('+86'), findsOneWidget);

      // nothing is sent before the box is ticked, and it is never ticked for you
      await t.enterText(k('phIn'), '13800138000');
      await step(t, 100);
      expect(find.text('138 0013 8000'), findsOneWidget, reason: 'grouped 3-4-4 while typed');
      await t.tap(k('phSend'));
      await step(t, 300);
      expect(find.text('请先勾选同意《用户协议》和《隐私政策》。'), findsOneWidget);
      expect(fake.to('/auth/v1/otp'), isEmpty);

      await t.tap(k('phAgree'));
      await step(t, 200);
      expect(k('phErr'), findsNothing, reason: 'ticking clears the line');
      await t.enterText(k('phIn'), '1280013800');
      await t.tap(k('phSend'));
      await step(t, 300);
      expect(find.text('请输入 11 位中国大陆手机号。'), findsOneWidget);
      expect(fake.to('/auth/v1/otp'), isEmpty);

      await t.enterText(k('phIn'), '+86 138 0013 8000');
      await t.tap(k('phSend'));
      await step(t, 600);
      expect(jsonDecode(fake.to('/auth/v1/otp').single.body)['phone'], '+8613800138000');
      expect(fake.to('/auth/v1/otp').single.url.host, 'cn.example.com', reason: 'the China server, never the global one');
      expect(k('phCodeStep'), findsOneWidget);
      expect(find.textContaining('+86 138 0013 8000', findRichText: true), findsOneWidget);
      expect(find.text('60 秒后可重新发送'), findsOneWidget);

      await t.enterText(k('phCode'), '48291');
      await step(t, 200);
      expect(fake.to('/auth/v1/verify'), isEmpty, reason: 'waits for the sixth digit');
      await t.enterText(k('phCode'), '482913');
      await step(t, 900);
      expect(jsonDecode(fake.to('/auth/v1/verify').single.body), {'type': 'sms', 'phone': '+8613800138000', 'token': '482913'});
      expect(s.cloud.signedIn, isTrue);
      expect(k('phCodeStep'), findsNothing, reason: 'the sheet closes once signed in');
      expect(find.text('已登录。'), findsOneWidget);
      await step(t, 5000);
    });

    testWidgets('a wrong code says so in 中文, empties the boxes, and 改号码 goes back to the number', (t) async {
      final (s, fake) = await open(t, extra: {'lang': 'zh'});
      fake.verifyStatus = 403;
      await t.tap(k('phone'));
      await step(t, 600);
      expect(find.text('获取验证码'), findsOneWidget);
      await t.tap(k('phAgree'));
      await t.enterText(k('phIn'), '13800138000');
      await t.tap(k('phSend'));
      await step(t, 600);
      expect(find.text('输入验证码'), findsOneWidget);
      expect(find.text('60 秒后可重新发送'), findsOneWidget);
      await t.enterText(k('phCode'), '000000');
      await step(t, 600);
      expect(find.text('验证码不对或已过期，请检查或重新获取。'), findsOneWidget);
      expect(s.cloud.signedIn, isFalse);
      expect(k('phCodeStep'), findsOneWidget);
      expect(t.widget<CupertinoTextField>(k('phCode')).controller!.text, '');

      await t.tapOnText(find.textRange.ofSubstring('改号码'));
      await step(t, 400);
      expect(k('phNumberStep'), findsOneWidget);
      expect(find.text('138 0013 8000'), findsOneWidget);
      await step(t, 5000);
    });

    testWidgets('Apple in the sheet waits for the tick too', (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final (s, _) = await open(t);
      var asked = 0;
      final real = Cloud.appleSheet;
      Cloud.appleSheet = (n) async {
        asked++;
        throw const CloudError('closed');
      };
      await t.tap(k('phone'));
      await step(t, 600);
      expect(k('phApple'), findsOneWidget);
      expect(t.getRect(k('phApple')).top, greaterThan(t.getRect(k('phSend')).top), reason: 'the number first, Apple below');
      await t.tap(k('phApple'));
      await step(t, 300);
      expect(asked, 0);
      expect(k('phErr'), findsOneWidget);
      expect(s.cloud.signedIn, isFalse);
      Cloud.appleSheet = real;
      debugDefaultTargetPlatformOverride = null;
      await step(t, 3000);
    });

    testWidgets('fits a 360 pt phone in 中文: 16 pt sides, 44 pt tick, six boxes inside the margins', (t) async {
      await open(t, extra: {'lang': 'zh'});
      await t.binding.setSurfaceSize(const Size(360, 780));
      await step(t, 300);
      await t.tap(k('phone'));
      await step(t, 600);
      for (final key in ['phSend', 'phField']) {
        final r = t.getRect(find.descendant(of: k(key), matching: find.byType(DecoratedBox)).first);
        expect(r.left, greaterThanOrEqualTo(16 - .5), reason: key);
        expect(r.right, lessThanOrEqualTo(360 - 16 + .5), reason: key);
      }
      expect(t.getRect(k('phAgree')).height, greaterThanOrEqualTo(44));
      await t.tap(k('phAgree'));
      await t.enterText(k('phIn'), '13800138000');
      await t.tap(k('phSend'));
      await step(t, 600);
      for (var i = 0; i < 6; i++) {
        final r = t.getRect(k('phBox$i'));
        expect(r.left, greaterThanOrEqualTo(16 - .5));
        expect(r.right, lessThanOrEqualTo(360 - 16 + .5));
        expect(r.height, 56);
      }
      expect(t.takeException(), isNull);
      await step(t, 3000);
    });
  });

  // Tengbo, 2026-12-06: Import "won't work, cause zero and the other apps are not available in China", and Ramadan "I dont
  // think we need that for the Chinese version"
  group('no Import and no Ramadan in the China edition', () {
    testWidgets('setup has no Ramadan answer and no Import step, even for people who fasted before', (t) async {
      editionOverride = Edition.china;
      await setup.fresh(t);
      await setup.tapCta(t, '开始');
      expect(find.byKey(const ValueKey('why-lose')), findsOneWidget);
      expect(find.byKey(const ValueKey('why-ramadan')), findsNothing);
      final st = setup.setup(t);
      st.ob.why = ['ramadan', 'lose'];
      st.ob.fasted = 'before';
      expect(st.ob.flow(), isNot(contains('import')));
      editionOverride = null;
      expect(st.ob.flow(), contains('import'), reason: 'the global app keeps it');
    });

    testWidgets('Me and Days offer no Import, and Ramadan mode stays off', (t) async {
      editionOverride = Edition.china;
      final (s, _) = await open(t);
      expect(find.byKey(const ValueKey('me-import'), skipOffstage: false), findsNothing);
      expect(find.byKey(const ValueKey('me-export'), skipOffstage: false), findsOneWidget, reason: 'export stays: it is the person\'s own data');
      s.ramOn = true;
      expect(s.ramOn, isFalse);
      expect(s.impTipOn(DateTime.now().millisecondsSinceEpoch), isFalse);
      await t.pumpWidget(const SizedBox());
      await openDays(t, fasts: []);
      expect(find.byKey(const ValueKey('daysImport')), findsNothing);
      editionOverride = null;
      s.ramOn = true;
      expect(s.ramOn, isTrue, reason: 'the global app keeps Ramadan mode');
    });
  });
}
