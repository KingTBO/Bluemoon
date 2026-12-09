// Send feedback (0.182.0, Tengbo picked "Form in Me, saved in our database", 2026-12-09): the row in Me > About, the
// short form, what one message carries (and what it never does), the way an error keeps the words, and 中文.
// The server side is supabase/functions/feedback (Bluemoon) and the China server's helper /feedback (轻伴).
import 'dart:convert';

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/feedback.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/sheet.dart';
import 'package:fasting_app/ui/version.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_test.dart' show signedIn;
import 'me_test.dart' show seeded, step, k;

/// A pretend server that answers /functions/v1/feedback with [status] and keeps what it got.
class FakeFeedback {
  final got = <http.Request>[];
  int status = 200;
  http.Client client() => MockClient((r) async {
    if (r.url.path == '/functions/v1/feedback') {
      got.add(r);
      return http.Response(jsonEncode(status == 200 ? {'ok': true} : {'error': 'nope'}), status, headers: {'content-type': 'application/json'});
    }
    return http.Response(jsonEncode({'msg': 'not here'}), 404, headers: {'content-type': 'application/json'});
  });
}

Future<(Store, FakeFeedback)> openForm(WidgetTester t, {String lang = 'en', bool signed = false}) async {
  final fake = FakeFeedback();
  Cloud.client = fake.client;
  SharedPreferences.setMockInitialValues({'lightly:v1': seeded(lang: lang), if (signed) 'lightly:auth': jsonEncode(signedIn)});
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(const Size(412, 915));
  await t.pumpWidget(App(store: s));
  await step(t, 600);
  await t.tap(k('tab3'));
  await step(t, 800);
  await t.scrollUntilVisible(k('me-feedback'), 300, scrollable: find.descendant(of: k('meScroll'), matching: find.byType(Scrollable)));
  await t.pump();
  await t.tap(k('me-feedback'));
  await step(t, 700);
  return (s, fake);
}

bool sendOn(WidgetTester t) => t.widget<Btn>(find.byKey(const ValueKey('fbSend'))).onTap != null;

void main() {
  const ch = MethodChannel('app.fasting/device');
  setUp(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    ch,
    (c) async => c.method == 'model' ? 'iPhone17,1 · iOS 26.1' : null,
  ));
  tearDown(() {
    Cloud.client = http.Client.new;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, null);
  });

  group('what one message carries', () {
    test('kind, the words, version, phone and language; nothing else', () {
      final b = feedbackBody(kind: 1, text: '  Dark mode on Days, please  ', app: '0.182.0', device: 'iPhone17,1 · iOS 26.1', zh: false);
      expect(b, {'kind': 'idea', 'text': 'Dark mode on Days, please', 'app': '0.182.0', 'device': 'iPhone17,1 · iOS 26.1', 'lang': 'en'});
      expect(feedbackBody(kind: 0, text: 'abc', app: 'x', device: 'd', zh: true)['lang'], 'zh');
      expect(feedbackBody(kind: 0, text: 'abc', app: 'x', device: 'd', zh: true)['kind'], 'bug');
      expect(feedbackBody(kind: 2, text: 'abc', app: 'x', device: 'd', zh: true)['kind'], 'other');
    });

    test('long words and a long phone name are cut short', () {
      final b = feedbackBody(kind: 9, text: 'a' * 1500, app: 'x', device: 'd' * 90, zh: false);
      expect(b['text']!.length, feedbackMax);
      expect(b['device']!.length, 60);
      expect(b['kind'], 'other'); // out of range lands on the last kind, never an error
    });

    test('Send needs three characters that are not spaces', () {
      expect(feedbackOk(''), isFalse);
      expect(feedbackOk('  hi   '), isFalse);
      expect(feedbackOk('hey'), isTrue);
      expect(feedbackOk('好用的'), isTrue);
    });
  });

  testWidgets('Me > About has Send feedback at the top; the form opens with Bug picked and Send off', (t) async {
    await openForm(t);
    expect(find.text('Send feedback'), findsWidgets);
    expect(find.text('The team reads every message.'), findsOneWidget);
    expect(find.text('Bug'), findsOneWidget);
    expect(find.text('Idea'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget);
    expect(find.text('What happened, and what did you expect?'), findsOneWidget);
    expect(find.textContaining('Never your fasts or health details'), findsOneWidget);
    expect(sendOn(t), isFalse);
    await t.enterText(k('fbIn'), 'hi');
    await t.pump();
    expect(sendOn(t), isFalse, reason: 'two letters are not a message');
    await t.enterText(k('fbIn'), 'The wheel skips a minute');
    await t.pump();
    expect(sendOn(t), isTrue);
  });

  testWidgets('the hint follows the kind', (t) async {
    await openForm(t);
    await t.tap(find.text('Idea'));
    await t.pump();
    expect(find.text('What would make Bluemoon better for you?'), findsOneWidget);
    await t.tap(find.text('Other'));
    await t.pump();
    expect(find.text('Anything you want to tell the team.'), findsOneWidget);
  });

  testWidgets('Send posts the kind, words, version, phone and language, without the account; then thanks', (t) async {
    final (_, fake) = await openForm(t, signed: true);
    await t.tap(find.text('Idea'));
    await t.pump();
    await t.enterText(k('fbIn'), '  A widget for the lock screen  ');
    await t.pump();
    await t.tap(k('fbSend'));
    await step(t, 600);
    expect(fake.got, hasLength(1));
    final r = fake.got.single;
    expect(r.method, 'POST');
    expect(r.headers.containsKey('Authorization'), isFalse, reason: 'feedback is never tied to the account');
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    expect(body.keys.toSet(), {'kind', 'text', 'app', 'device', 'lang'});
    expect(body['kind'], 'idea');
    expect(body['text'], 'A widget for the lock screen');
    expect(body['app'], appVersion);
    expect(body['lang'], 'en');
    expect(body['device'], 'iPhone17,1 · iOS 26.1');
    expect(r.body.contains('tb@example.com'), isFalse);
    expect(r.body.contains('fasts'), isFalse);
    expect(k('fbIn'), findsNothing, reason: 'the sheet closed');
    expect(find.text('Sent. Thank you.'), findsOneWidget);
    await step(t, 3000);
  });

  testWidgets('works signed out', (t) async {
    final (_, fake) = await openForm(t);
    await t.enterText(k('fbIn'), 'Love the moon');
    await t.pump();
    await t.tap(k('fbSend'));
    await step(t, 600);
    expect(fake.got, hasLength(1));
    expect(find.text('Sent. Thank you.'), findsOneWidget);
    await step(t, 3000);
  });

  testWidgets('when sending fails, the words stay and Send comes back', (t) async {
    final (_, fake) = await openForm(t);
    fake.status = 500;
    await t.enterText(k('fbIn'), 'Days tab is blank after restore');
    await t.pump();
    await t.tap(k('fbSend'));
    await step(t, 600);
    expect(find.text('Couldn’t send. Check your connection and try again.'), findsOneWidget);
    expect(k('fbIn'), findsOneWidget);
    expect(t.widget<CupertinoTextField>(find.byKey(const ValueKey('fbIn'))).controller!.text, 'Days tab is blank after restore');
    expect(sendOn(t), isTrue);
    fake.status = 200;
    await step(t, 3000);
    await t.tap(k('fbSend'));
    await step(t, 600);
    expect(fake.got, hasLength(2));
    expect(find.text('Sent. Thank you.'), findsOneWidget);
    await step(t, 3000);
  });

  testWidgets('中文', (t) async {
    final (_, fake) = await openForm(t, lang: 'zh');
    expect(find.text('意见反馈'), findsWidgets);
    expect(find.text('团队会认真看每一条。'), findsOneWidget);
    expect(find.text('问题'), findsOneWidget);
    expect(find.text('发生了什么？你本来希望怎样？'), findsOneWidget);
    await t.tap(find.text('建议'));
    await t.pump();
    expect(find.text('怎样能让轻伴更好用？'), findsOneWidget);
    await t.enterText(k('fbIn'), '希望加一个锁屏小组件');
    await t.pump();
    await t.tap(k('fbSend'));
    await step(t, 600);
    final body = jsonDecode(fake.got.single.body) as Map<String, dynamic>;
    expect(body['lang'], 'zh');
    expect(body['kind'], 'idea');
    expect(find.text('已发送，谢谢你。'), findsOneWidget);
    await step(t, 3000);
  });
}
