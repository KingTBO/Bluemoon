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
import 'setup_test.dart' show fresh, step, tapCta;

/// The person comes back from Google or the email link signed in (the same way back the app uses for both).
Future<void> backSignedIn(WidgetTester t, Cloud c) async {
  await c.handleLink(Uri.parse('app.bluemoon.fasting://auth#access_token=acc&refresh_token=ref&expires_in=3600'));
  await step(t, 1500);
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
}

SetupState setup(WidgetTester t) => t.state<SetupState>(find.byType(SetupScreen));
