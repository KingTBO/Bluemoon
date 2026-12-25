// The China edition's groundwork (lib/core/edition.dart, the phone calls in lib/cloud/cloud.dart): which edition a build
// is, mainland numbers, a phone sign-in against a pretend Supabase, and the sign-in sheet Tengbo picked (A, the number
// in the sheet: lib/screens/phone_sign_in.dart).
import 'dart:convert';
import 'dart:io';

import 'package:fasting_app/core/ramadan.dart' show ramadanOn;
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/cn/one_tap.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/fasts.dart' show isDone, weightUnits;
import 'package:fasting_app/core/plans.dart';
import 'package:fasting_app/screens/setup.dart' show SetupScreen;
import 'package:fasting_app/native/firebase_cfg.dart';
import 'package:fasting_app/state/stats.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'account_test.dart' show FakeSupabase, open;
import 'days_test.dart' show openDays;
import 'me_test.dart' show seeded, step, k;
import 'setup_test.dart' as setup show fresh, setup, tapCta, cta;

/// 轻伴's first welcome asks for the agreement once (0.271.0, lib/screens/cn_consent.dart): agree and go on.
Future<void> agree(WidgetTester t) async {
  await t.tap(k('cnConsentYes'));
  await step(t, 600);
}

void main() {
  // Ramadan mode is switched off for the launch (0.269.0); these tests keep it working for when it comes back
  setUpAll(() => ramadanOn = true);
  tearDownAll(() => ramadanOn = false);
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    debugDefaultTargetPlatformOverride = null;
    oneTap = const OneTapNone();
  });

  test('weight units: 轻伴 offers 斤 and 公斤 only, Bluemoon keeps pounds (Tengbo, 2026-12-14)', () {
    expect(weightUnits(false), ['kg', 'lb']);
    expect(weightUnits(true), ['kg', 'lb', 'jin']);
    editionOverride = Edition.china;
    expect(weightUnits(true), ['jin', 'kg']);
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

  test('轻伴 writes plans 16+8, the way they are named in China; Bluemoon keeps 16:8 in every language', () {
    expect(planLabel(planById('16')), '16:8');
    expect(ratio(13, 11), '13:11');
    expect(planLabel(planById('24')), '24h');
    editionOverride = Edition.china;
    expect([for (final id in ['13', '16', '18', '20', '23']) planLabel(planById(id))], ['13+11', '16+8', '18+6', '20+4', '23+1']);
    expect(planLabel(planById('custom', 15)), '15+9');
    expect(planLabel(planById('36')), '36h');
  });

  test('轻伴 calls Friends 搭子; Bluemoon\'s 中文 keeps 朋友 (Tengbo picked "搭子", 2026-12-20)', () {
    expect(dz('邀请朋友'), '邀请朋友');
    editionOverride = Edition.china;
    expect(dz('邀请朋友'), '邀请搭子');
    expect(dz('只有朋友功能需要账号。'), '只有搭子功能需要账号。');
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
      // 轻伴's server says "not yet" for a second text within the minute through Supabase Auth's hook error
      expect(Cloud.phoneSay(const CloudError('Invalid payload sent to hook', 500)).$2, '请稍等一分钟再获取验证码。');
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

    testWidgets('Me offers the phone number instead of Google and email (before the China server exists, so no gate)', (t) async {
      CloudCfg.cnForTests = null;
      await open(t);
      expect(k('phone'), findsOneWidget);
      expect(k('google'), findsNothing);
      expect(k('email'), findsNothing);
      expect(k('apple'), findsNothing);
      await t.pumpWidget(const SizedBox());

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await open(t);
      expect(k('apple'), findsNothing, reason: 'no Apple on iPhone either: the phone number only (Tengbo, 7 Dec 2026)');
      expect(t.getRect(k('phone')).height, 52);
      debugDefaultTargetPlatformOverride = null;
    });

    test('轻伴 opens its own 隐私政策 and 用户协议 on qingbanapp.com; Bluemoon keeps its pages', () {
      expect(legalUrl('privacy', true), 'https://qingbanapp.com/privacy/');
      expect(legalUrl('terms', false), 'https://qingbanapp.com/terms/');
      editionOverride = null;
      expect(legalUrl('privacy', true), 'https://bluemoonfast.com/privacy/?lang=zh');
      expect(legalUrl('terms', false), 'https://bluemoonfast.com/terms/?lang=en');
    });

    test("the filing number is the app's own, not the website's", () => expect(cnFiling, matches(r'^沪ICP备\d+号-\d+A$')));

    testWidgets('Me ends with the APP备案号 and the address to look it up, in 轻伴 only and only once there is one', (t) async {
      addTearDown(() => cnFilingForTests = null);
      cnFilingForTests = '';
      await open(t);
      expect(k('meFiling'), findsNothing);
      await t.pumpWidget(const SizedBox());

      cnFilingForTests = '沪ICP备1234567890号-9A';
      await open(t);
      await t.ensureVisible(k('meFiling'));
      await t.pump();
      expect(find.text('APP备案号：沪ICP备1234567890号-9A\nbeian.miit.gov.cn'), findsOneWidget);
      expect(t.getRect(k('meFiling')).height, greaterThanOrEqualTo(44));
      expect(t.getRect(k('meFiling')).top, greaterThanOrEqualTo(t.getRect(k('meVersion')).bottom));
      await t.pumpWidget(const SizedBox());

      editionOverride = null;
      await open(t);
      expect(k('meFiling'), findsNothing, reason: 'Bluemoon has no 备案');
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
      CloudCfg.cnForTests = null; // no server, so no sign-in gate in front of Me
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

    testWidgets('the sheet on iPhone has the number only, no Apple', (t) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await open(t);
      await t.tap(k('phone'));
      await step(t, 600);
      expect(k('phNumberStep'), findsOneWidget);
      expect(k('phApple'), findsNothing);
      expect(find.text('Continue with Apple'), findsNothing);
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

  // Tengbo, 2026-12-06, had 轻伴 open only signed in ("A · Sign in first, on the welcome"). Since 0.271.0 it opens like
  // Bluemoon (Tengbo, 2026-12-15, picked "先用后登"): China's rules on necessary personal information and App Review 5.1.1(v)
  // ask that the timer work without an account. The phone number is asked only for Friends and the backup
  // (/mnt/project-files/fasting-app/china/sign-in-optional/sign-in-optional-real-v0.271.0.png).
  group('轻伴 opens without signing in (先用后登)', () {
    late FakeSupabase fake;
    tearDown(() async {
      // the counting keeps its own handle on the phone's settings: give it a clean one for the tests after these
      SharedPreferences.setMockInitialValues({});
      await Stats.load(await SharedPreferences.getInstance());
    });
    setUp(() {
      editionOverride = Edition.china;
      CloudCfg.cnForTests = ('https://cn.example.com', 'sb_publishable_cn');
      fake = FakeSupabase();
      Cloud.client = fake.client;
    });

    Future<void> signInFromWelcome(WidgetTester t) async {
      await t.tap(k('obSignIn'));
      await step(t, 600);
      await t.tap(k('phAgree'));
      await t.enterText(k('phIn'), '13800138000');
      await t.tap(k('phSend'));
      await step(t, 600);
      await t.enterText(k('phCode'), '482913');
      await step(t, 2500);
    }

    testWidgets('a new person: 开始 goes straight to the questions, with no sign-in on the way', (t) async {
      final s = await setup.fresh(t);
      await agree(t);
      expect(s.consent, 'yes');
      expect(k('obPhone'), findsNothing, reason: 'no 手机号登录 button in front of the app any more');
      expect(k('obLang'), findsNothing); // 中文 only: no English switch on the welcome (seen on a phone, 2026-12-09)
      expect(setup.cta('开始'), findsOneWidget);
      expect(find.text('已有账号？登录', findRichText: true), findsOneWidget, reason: 'one quiet line for someone with an account');
      await setup.tapCta(t, '开始');
      expect(setup.setup(t).flow[setup.setup(t).step], 'why');
      expect(s.cloud.signedIn, isFalse);
      expect(fake.to('/auth/v1/otp'), isEmpty, reason: 'nothing was asked of the person');
      await step(t, 6000);
    });

    testWidgets('the first welcome asks for the agreement once; 不同意 still lets the person in, without counting', (t) async {
      final s = await setup.fresh(t);
      await Stats.load(s.prefs!);
      expect(k('cnConsent'), findsOneWidget);
      expect(find.text('欢迎使用轻伴'), findsOneWidget);
      expect(find.textContaining('《隐私政策》', findRichText: true), findsOneWidget);
      final card = t.getRect(k('cnConsent'));
      expect(card.left, greaterThanOrEqualTo(16));
      expect(t.getRect(k('cnConsentYes')).height, greaterThanOrEqualTo(44));
      expect(t.getRect(k('cnConsentNo')).height, greaterThanOrEqualTo(44));
      await t.tap(setup.cta('开始'), warnIfMissed: false);
      await step(t, 300);
      expect(setup.setup(t).step, 0, reason: 'the welcome waits behind the card');
      await t.tap(k('cnConsentNo'));
      await step(t, 600);
      expect(k('cnConsent'), findsNothing);
      expect(s.consent, 'no');
      expect(s.prefs!.getString(Store.consentKey), 'no', reason: 'kept on this phone, never asked again');
      expect(Stats.on, isFalse, reason: 'no counting without the agreement');
      await setup.tapCta(t, '开始');
      expect(setup.setup(t).flow[setup.setup(t).step], 'why', reason: 'the timer needs no personal information');
      await step(t, 6000);
    });

    testWidgets('同意并继续 starts the anonymous counting; the card never shows signed in, without a server, or in Bluemoon', (t) async {
      final s = await setup.fresh(t);
      await Stats.load(s.prefs!);
      await t.tap(k('cnConsentYes'));
      await step(t, 600);
      expect(s.consent, 'yes');
      expect(Stats.on, isTrue);
      expect(k('cnConsent'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await step(t, 300);

      CloudCfg.cnForTests = null;
      await setup.fresh(t);
      expect(k('cnConsent'), findsNothing, reason: 'no server, no counting, nothing to agree to yet');
      await t.pumpWidget(const SizedBox());
      editionOverride = null;
      await setup.fresh(t);
      expect(k('cnConsent'), findsNothing, reason: 'Bluemoon');
      await t.pumpWidget(const SizedBox());
      await step(t, 6000);
    });

    testWidgets('the line under 开始 opens the phone sheet; someone with a backup goes straight to Today', (t) async {
      fake.row = {...(jsonDecode(seeded()) as Map<String, dynamic>), 'mod': 5};
      final s = await setup.fresh(t);
      await agree(t);
      await t.tap(k('obSignIn'));
      await step(t, 600);
      expect(find.text('你的断食记录和设置会从备份中恢复。'), findsOneWidget);
      Navigator.of(t.element(k('phNumberStep'))).pop();
      await step(t, 600);
      expect(setup.setup(t).flow[setup.setup(t).step], 'welcome', reason: 'closing the sheet stays on the welcome');
      await signInFromWelcome(t);
      expect(s.onboarded, isTrue);
      expect(s.fasts.length, 3);
      expect(find.byType(SetupScreen), findsNothing);
      expect(k('tab0'), findsOneWidget);
      await step(t, 6000);
    });

    testWidgets('signing out keeps the app open with every fast on the phone, and Me offers the phone number again', (t) async {
      final (s, _) = await open(t, signed: true);
      expect(find.byType(SetupScreen), findsNothing);
      s.cloud.signOut();
      await step(t, 900);
      expect(find.byType(SetupScreen), findsNothing, reason: 'no welcome in front of the app after signing out');
      expect(s.fasts, isNotEmpty, reason: 'nothing on the phone was lost');
      expect(k('phone'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await step(t, 6000);
    });

    testWidgets('signed out, Friends asks for the phone number only there, and the backup is offered after a fast', (t) async {
      final (s, _) = await open(t, me: false);
      expect(s.cloud.signedIn, isFalse);
      expect(find.text('搭子'), findsWidgets, reason: '轻伴 calls Friends 搭子 (Tengbo, 2026-12-20)');
      expect(find.text('朋友'), findsNothing);
      await t.tap(k('tab2'));
      await step(t, 900);
      expect(find.text('轻伴里只有搭子功能需要账号。', findRichText: true), findsOneWidget);
      await t.tap(k('frSignIn'));
      await step(t, 600);
      expect(k('phNumberStep'), findsOneWidget, reason: 'the phone number, never Google or email');
      expect(find.text('只有搭子功能需要账号。'), findsOneWidget);
      final f = s.fasts.firstWhere((f) => f.end != null && isDone(f));
      expect(s.saveAskDue(f, f.end!), isTrue, reason: 'the offer after a finished fast, as in Bluemoon (0.176.0)');
      await t.pumpWidget(const SizedBox());
      await step(t, 6000);
    });
  });

  // Tengbo, 2026-12-07: "本机号码直接读取 不需要用户自己再去填写了", picked "A · 弹窗里一键登录"
  // (/mnt/project-files/fasting-app/china/one-tap/one-tap-options.png). The carrier's sheet itself is Alibaba's SDK, only in
  // the China build (lib/cn/one_tap_ali.dart); here a stand-in plays it.
  group("本机号码一键登录 (A · in the sheet, the text code when it can't)", () {
    late FakeSupabase fake;
    late _FakeOneTap ft;
    setUp(() {
      editionOverride = Edition.china;
      CloudCfg.cnForTests = ('https://cn.example.com', 'sb_publishable_cn');
      fake = FakeSupabase();
      Cloud.client = fake.client;
      oneTap = ft = _FakeOneTap();
    });

    test("every build but 轻伴's own has no one-tap: the text code as before", () async {
      expect(await const OneTapNone().run(_look), isA<OneTapResult>().having((r) => r.end, 'end', OneTapEnd.unavailable));
      expect(File('lib/cn/one_tap_impl.dart').readAsStringSync(), contains('OneTapNone()'), reason: 'the repo keeps the no-SDK file');
      expect(File('pubspec.yaml').readAsStringSync(), isNot(contains('ali_auth')), reason: 'Bluemoon never carries the SDK');
      final cn = (jsonDecode(File('design/brand.json').readAsStringSync())['editions'] as Map)['cn'] as Map;
      expect(cn['oneTap'], isTrue, reason: 'the China build adds it (tool/apply_brand.dart)');
    });

    testWidgets('one tap on 本机号码一键登录 signs in without a text, and the welcome stays', (t) async {
      ft.next = const OneTapResult(OneTapEnd.token, 'carrier-token');
      final s = await setup.fresh(t);
      await agree(t);
      await t.tap(k('obSignIn'));
      await step(t, 900);
      expect(ft.runs, 1);
      expect(ft.look!.button, '本机号码一键登录');
      expect(ft.look!.other, '其他手机号登录');
      // the sheet's own line and the app's look go along, for the native sheet (ios/Runner/OneTapSkin.swift)
      expect(ft.look!.lede, '你的断食记录和设置会从备份中恢复。');
      expect(ft.look!.dark, isFalse); // tests run in the light look
      expect(ft.look!.mustAgree, '请阅读并同意协议');
      expect(ft.look!.termsUrl, 'https://qingbanapp.com/terms/');
      expect(ft.look!.privacyUrl, 'https://qingbanapp.com/privacy/');
      expect(jsonDecode(fake.to('/functions/v1/one-tap').single.body), {'token': 'carrier-token'});
      expect(fake.to('/auth/v1/otp'), isEmpty, reason: 'no text was sent');
      expect(s.cloud.signedIn, isTrue);
      expect(s.cloud.auth!.phone, '8613900008762');
      expect(ft.closed, isTrue, reason: 'the carrier sheet is closed after signing in');
      expect(k('phNumberStep'), findsNothing, reason: 'our own sheet never opened');
      expect(setup.setup(t).flow[setup.setup(t).step], 'welcome', reason: 'no backup yet: the person goes on with 开始, as in Bluemoon');
      await step(t, 6000);
    });

    testWidgets("其他手机号登录, or a phone where the number can't be read, opens the number + code sheet", (t) async {
      for (final end in [OneTapEnd.other, OneTapEnd.unavailable]) {
        ft.next = OneTapResult(end, '', '600024 600008 蜂窝网络未开启');
        await setup.fresh(t);
        await agree(t);
        await t.tap(k('obSignIn'));
        await step(t, 900);
        expect(k('phNumberStep'), findsOneWidget, reason: '$end');
        expect(find.text('一键登录这次没有成功，请用短信验证码登录。'), findsNothing, reason: 'nothing failed: the usual line');
        expect(k('phOneTapNote'), findsNothing, reason: "why one-tap didn't come up shows only in test builds (CN_ONETAP_DIAG)");
        expect(fake.to('/functions/v1/one-tap'), isEmpty);
        await t.pumpWidget(const SizedBox());
        await step(t, 300);
      }
    });

    testWidgets('closing the carrier sheet stays on the welcome', (t) async {
      ft.next = const OneTapResult(OneTapEnd.cancel);
      await setup.fresh(t);
      await agree(t);
      await t.tap(k('obSignIn'));
      await step(t, 900);
      expect(k('phNumberStep'), findsNothing);
      expect(k('obSignIn'), findsOneWidget);
    });

    testWidgets("when the server can't sign the number in (a second try within a minute), the code sheet takes over", (t) async {
      ft.next = const OneTapResult(OneTapEnd.token, 'carrier-token');
      fake.oneTapStatus = 429;
      final s = await setup.fresh(t);
      await agree(t);
      await t.tap(k('obSignIn'));
      await step(t, 900);
      expect(s.cloud.signedIn, isFalse);
      expect(ft.closed, isTrue);
      expect(k('phNumberStep'), findsOneWidget);
      expect(find.text('一键登录这次没有成功，请用短信验证码登录。'), findsOneWidget, reason: 'says why the number has to be typed after all');
      expect(k('oneTapWait'), findsNothing, reason: 'the "signing in" note is gone');
    });

    // Tengbo's friend in China, 2026-12-09: "一键登入之后 还是要自己输入手机号". Whatever goes wrong after the account is
    // open (a slow first sync) must never send a signed-in person to the text code.
    testWidgets('signed in stays signed in when the first sync fails', (t) async {
      ft.next = const OneTapResult(OneTapEnd.token, 'carrier-token');
      fake.restStatus = 500;
      final s = await setup.fresh(t);
      await agree(t);
      await t.tap(k('obSignIn'));
      await step(t, 900);
      expect(s.cloud.signedIn, isTrue);
      expect(k('phNumberStep'), findsNothing);
      expect(k('oneTapWait'), findsNothing);
      fake.restStatus = 200; // the backup tries again by itself a minute later
      await step(t, 61000);
      await step(t, 6000);
    });
  });
}

const _look = OneTapLook(
  title: '', button: '', other: '', agreeBefore: '', terms: '', termsUrl: '', privacy: '', privacyUrl: '', mustAgree: '', width: 390);

class _FakeOneTap implements OneTap {
  OneTapResult next = const OneTapResult(OneTapEnd.unavailable);
  OneTapLook? look;
  int runs = 0;
  bool closed = false;
  @override
  Future<OneTapResult> run(OneTapLook l) async {
    runs++;
    look = l;
    closed = false;
    return next;
  }

  @override
  Future<void> close() async => closed = true;
}
