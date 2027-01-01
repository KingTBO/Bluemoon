// Sign in from the welcome (0.145.0). Tengbo, 2026-12-04: "we shall add an option for users who have already have the app
// and logged in before, so they don't need to go through the onboarding again", and picked "A · Line under the button"
// from /mnt/project-files/fasting-app/onboarding/sign-in-options.png. Signing in brings the account's backup back, which
// already says setup is done, so setup fades onto Today; an account with no backup yet carries on with setup, signed in.
import 'dart:convert';

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/screens/setup.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'account_test.dart' show FakeSupabase;
import 'me_test.dart' show seeded, k;
import 'setup_test.dart' show fresh, step, tapCta, audit;
import 'package:fasting_app/screens/today.dart';

/// The person comes back from Google or the email link signed in (the same way back the app uses for both).
Future<void> backSignedIn(WidgetTester t, Cloud c) async {
  await c.handleLink(Uri.parse('app.bluemoon.fasting://auth#access_token=acc&refresh_token=ref&expires_in=3600'));
  await step(t, 1500);
}

/// Through setup the shortest way, to You're set.
Future<void> toSummary(WidgetTester t) async {
  await t.tap(find.descendant(of: k('obCta'), matching: find.byType(Text)).first);
  await step(t);
  await t.tap(k('why-lose'));
  await step(t, 600);
  await t.tap(find.descendant(of: k('obCta'), matching: find.byType(Text)).first);
  await step(t, 3500);
  for (var n = 0; setup(t).flow[setup(t).step] != 'summary'; n++) {
    final st = setup(t), key = st.flow[st.step];
    if (n > 10) fail('stuck on $key: ${find.descendant(of: k('obCta'), matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data ?? (e.widget as Text).textSpan?.toPlainText()).toList()}');
    if (key == 'safety') {
      if (k('sex-x').evaluate().isNotEmpty) await t.tap(k('sex-x')); // 轻伴 asks 性别 here too (0.276.0)
      await t.tap(k('safe-none'));
      await step(t, 600);
    }
    // Not now or Skip where there is one, else Continue
    Finder b(String x) => find.descendant(of: k('obCta'), matching: find.text(x));
    final pick = [for (final x in ['Not now', '暂时不用', 'Skip', '跳过', 'Continue', '继续']) b(x)].firstWhere((f) => f.evaluate().isNotEmpty);
    await t.tap(pick.last);
    await step(t);
  }
  await step(t, 4000);
}

void main() {
  tearDown(() => Cloud.client = http.Client.new);

  testWidgets('an account with a backup: Sign in under Get started, and Today opens with the fasts', (t) async {
    final fake = FakeSupabase()..row = {...(jsonDecode(seeded()) as Map<String, dynamic>), 'mod': 5};
    Cloud.client = fake.client;
    final s = await fresh(t);
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(find.bySemanticsLabel('Already have an account? Sign in'), findsOneWidget);
    final btn = t.getRect(find.text('Get started')), line = t.getRect(k('obSignIn'));
    expect(line.top, greaterThan(btn.bottom), reason: 'the line sits under the button');
    expect(line.height, greaterThanOrEqualTo(44), reason: 'a full-size target');
    await t.tap(k('obSignIn'));
    await step(t, 800);
    expect(find.text('Your fasts and settings come back from your backup.'), findsOneWidget);
    expect(k('frGoogle'), findsOneWidget);
    expect(k('frEmail'), findsOneWidget);
    Navigator.of(t.element(k('frGoogle'))).pop();
    await step(t, 600);
    await backSignedIn(t, s.cloud);
    expect(s.onboarded, isTrue);
    expect(s.fasts.length, 3);
    expect(find.byType(SetupScreen), findsNothing, reason: 'setup faded away onto Today');
    expect(find.text('Welcome back.'), findsOneWidget);
    expect(k('tab0'), findsOneWidget);
    await step(t, 6000);
  });

  testWidgets('an account with no backup yet: setup carries on, signed in, and says so', (t) async {
    Cloud.client = FakeSupabase().client;
    final s = await fresh(t);
    await t.tap(k('obSignIn'));
    await step(t, 800);
    Navigator.of(t.element(k('frGoogle'))).pop();
    await step(t, 600);
    await backSignedIn(t, s.cloud);
    expect(s.cloud.signedIn, isTrue);
    expect(s.onboarded, isFalse);
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(find.text('Nothing saved on this account yet. Let’s set up.'), findsOneWidget);
    expect(k('obSignIn'), findsNothing, reason: 'already signed in');
    // and setup goes on as usual, without taking its own finish for a backup
    await tapCta(t, 'Get started');
    expect(setup(t).step, 1);
    await step(t, 6000);
  });

  testWidgets('中文: 已有账号？登录', (t) async {
    Cloud.client = FakeSupabase().client;
    await fresh(t, lang: 'zh');
    expect(find.bySemanticsLabel('已有账号？登录'), findsOneWidget);
    await t.tap(k('obSignIn'));
    await step(t, 800);
    expect(find.text('你的断食记录和设置会从备份中恢复。'), findsOneWidget);
    Navigator.of(t.element(k('frGoogle'))).pop();
    await step(t, 600);
  });

  // Tengbo, 2026-12-08, after picking B (the card after the first fast): "I think we can also do A as well btw, just last
  // one at the onboarding". One quiet line under Open Bluemoon on You're set; never a step of its own.
  testWidgets('You\'re set: a backup line under Open Bluemoon; a new account stays and says so', (t) async {
    Cloud.client = FakeSupabase().client;
    final s = await fresh(t);
    await toSummary(t);
    expect(find.bySemanticsLabel('Want a backup of your fasts? Sign in'), findsOneWidget);
    final btn = t.getRect(k('obDone')), line = t.getRect(k('obSaveLine'));
    expect(line.top, greaterThan(btn.bottom), reason: 'the line sits under Open Bluemoon');
    expect(line.height, greaterThanOrEqualTo(44), reason: 'a full-size target');
    await t.tap(k('obSaveLine'));
    await step(t, 800);
    expect(find.text('Your fasts are backed up and come with you to a new phone. Everything works without an account too.'), findsOneWidget);
    Navigator.of(t.element(k('frGoogle'))).pop();
    await step(t, 600);
    await backSignedIn(t, s.cloud);
    expect(s.cloud.signedIn, isTrue);
    expect(find.byType(SetupScreen), findsOneWidget, reason: 'a new account stays on You\'re set');
    expect(find.text('Signed in. Your fasts will be backed up.'), findsOneWidget);
    expect(find.text('Nothing saved on this account yet. Let’s set up.'), findsNothing);
    expect(k('obSaveLine'), findsNothing, reason: 'already signed in');
    await t.tap(k('obDone'));
    await step(t, 3000);
    expect(s.onboarded, isTrue);
    expect(find.byType(SetupScreen), findsNothing);
    await step(t, 6000);
  });

  testWidgets('You\'re set: an account with a backup fades onto Today with its fasts', (t) async {
    final fake = FakeSupabase()..row = {...(jsonDecode(seeded()) as Map<String, dynamic>), 'mod': 5};
    Cloud.client = fake.client;
    final s = await fresh(t);
    await toSummary(t);
    await t.tap(k('obSaveLine'));
    await step(t, 800);
    Navigator.of(t.element(k('frGoogle'))).pop();
    await step(t, 600);
    await backSignedIn(t, s.cloud);
    expect(s.onboarded, isTrue);
    expect(s.fasts.length, 3);
    expect(find.byType(SetupScreen), findsNothing);
    expect(find.text('Welcome back.'), findsOneWidget);
    await step(t, 6000);
  });

  testWidgets('You\'re set signed in already: no line', (t) async {
    Cloud.client = FakeSupabase().client;
    final s = await fresh(t);
    await t.tap(k('obSignIn'));
    await step(t, 800);
    Navigator.of(t.element(k('frGoogle'))).pop();
    await step(t, 600);
    await backSignedIn(t, s.cloud);
    await step(t, 4000);
    await toSummary(t);
    expect(k('obDone'), findsOneWidget);
    expect(k('obSaveLine'), findsNothing);
  });

  // the moon still rests on Today's disc, and the foot keeps its margins, with the extra line, in both languages
  for (final zh in [false, true]) {
    for (final sz in const [Size(360, 780), Size(412, 915), Size(430, 932)]) {
      testWidgets('You\'re set with the line: layout ${zh ? '中文' : 'English'} $sz', (t) async {
        Cloud.client = FakeSupabase().client;
        t.view.physicalSize = sz;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await fresh(t, size: sz, lang: zh ? 'zh' : null);
        // Today underneath already overflows on a 360 × 780 phone before setup is done (launch audit item, not this line)
        t.takeException();
        await toSummary(t);
        expect(find.bySemanticsLabel(zh ? '想给断食留个备份？登录' : 'Want a backup of your fasts? Sign in'), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'no overflow');
        final line = t.getRect(k('obSaveLine'));
        expect(line.left, greaterThanOrEqualTo(16 - .5));
        expect(line.right, lessThanOrEqualTo(sz.width - 16 + .5));
        // the foot of the pages since 0.312.0 ends 12 pt above the bottom (plus the phone's own safe area)
        expect(line.bottom, lessThanOrEqualTo(sz.height - 12 + .5), reason: 'above the bottom margin');
        final m = setup(t).moonRect;
        final disc = TodayScreen.orbSpot.currentContext!.findRenderObject() as RenderBox;
        final d = disc.localToGlobal(Offset.zero) & disc.size;
        // on a 360 × 780 phone Today's disc sits 2 pt above the header's foot, so the moon stops at the header there,
        // with or without the line (as before 0.176.0)
        if (sz.width > 360) expect((m.top - d.top).abs(), lessThanOrEqualTo(.5), reason: 'moon on Today\'s disc');
        // the moon's text stays clear of the foot
        final first = t.getRect(k('obFirst'));
        expect(first.bottom, lessThanOrEqualTo(t.getRect(k('obDone')).top), reason: 'the sentence clears the buttons');
        audit(t, sz, '$sz');
      });
    }
  }
}

SetupState setup(WidgetTester t) => t.state<SetupState>(find.byType(SetupScreen));
