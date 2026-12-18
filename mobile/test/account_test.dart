// Signing in and the backup (lib/cloud/cloud.dart, lib/screens/account.dart), against a pretend Supabase: email link, Google,
// Apple, the way back through the app's own link, the merge with the account's backup, sign out, delete account, and
// Erase everything while signed in. The sandbox can't reach Supabase, so the real thing is checked on the phones.
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'me_test.dart' show seeded, step, k, now0;

/// A pretend Supabase that remembers what it was asked and keeps one backup row.
class FakeSupabase {
  final calls = <http.Request>[];
  Map<String, dynamic>? row; // lightly_state.data
  bool google = true;
  int otpStatus = 200;
  int verifyStatus = 200; // the China edition's phone code (test/china_edition_test.dart)
  int oneTapStatus = 200; // the China edition's 本机号码一键登录 (/functions/v1/one-tap)
  int restStatus = 200; // anything else makes every read and write of the backup fail
  bool appleAcct = false; // an Apple account with Apple's key on the server: delete-account first asks for Apple's code

  static Map<String, dynamic> session([String name = '']) => {
    'access_token': 'acc',
    'refresh_token': 'ref',
    'expires_in': 3600,
    'user': {
      'id': 'u1',
      'email': 'tb@example.com',
      'user_metadata': {if (name.isNotEmpty) 'given_name': name, if (name.isNotEmpty) 'avatar_url': 'https://lh3.example.com/p=s96-c'},
    },
  };

  http.Client client() => MockClient((r) async {
    calls.add(r);
    final p = r.url.path, q = r.url.query;
    http.Response j(Object? o, [int s = 200]) => http.Response(jsonEncode(o), s, headers: {'content-type': 'application/json'});
    if (p == '/auth/v1/settings') return j({'external': {'google': google, 'apple': true, 'email': true}});
    if (p == '/auth/v1/otp') return j(otpStatus == 200 ? {} : {'msg': 'email rate limit exceeded'}, otpStatus);
    if (p == '/auth/v1/verify') {
      if (verifyStatus != 200) return j({'msg': 'Token has expired or is invalid', 'error_code': 'otp_expired'}, verifyStatus);
      final u = session()['user'] as Map;
      return j({...session(), 'user': {...u, 'email': '', 'phone': '8613800138000'}});
    }
    if (p == '/auth/v1/token' && q.contains('grant_type=pkce')) return j(session('Tengbo'));
    if (p == '/auth/v1/token' && q.contains('grant_type=id_token')) return j(session());
    if (p == '/auth/v1/token' && q.contains('grant_type=refresh_token')) return j({...session('Tengbo'), 'access_token': 'acc2'});
    if (p == '/auth/v1/user') return j(session('Tengbo')['user']);
    if (p == '/auth/v1/logout') return http.Response('', 204);
    if (p == '/functions/v1/delete-account') {
      final b = jsonDecode(r.body.isEmpty ? '{}' : r.body) as Map;
      if (appleAcct && b['ios'] == true && b['apple_code'] == null) return j({'apple': true});
      return j({'ok': true});
    }
    if (p == '/functions/v1/one-tap') {
      if (oneTapStatus != 200) return j({'error': 'one-tap', 'message': 'For security purposes, you can only request this after 59 seconds.'}, oneTapStatus);
      final u = session()['user'] as Map;
      return j({...session(), 'user': {...u, 'email': '', 'phone': '8613900008762'}});
    }
    if (restStatus != 200 && p.startsWith('/rest/v1/')) return j({'message': 'down'}, restStatus);
    if (p == '/rest/v1/rpc/trend_leave') return j(null);
    if (p == '/rest/v1/lightly_state' && r.method == 'GET') return j(row == null ? [] : [{'data': row, 'updated_at': 'x'}]);
    if (p == '/rest/v1/lightly_state' && r.method == 'POST') {
      row = (jsonDecode(r.body) as Map)['data'] as Map<String, dynamic>;
      return http.Response('', 201);
    }
    return j({'msg': 'not here'}, 404);
  });

  Iterable<http.Request> to(String path) => calls.where((c) => c.url.path == path);
}

const signedIn = {'access': 'acc', 'refresh': 'ref', 'exp': 9999999999, 'email': 'tb@example.com', 'uid': 'u1', 'photo': null, 'name': null};

Future<(Store, FakeSupabase)> open(WidgetTester t, {bool signed = false, Map<String, dynamic> extra = const {}, bool me = true}) async {
  final fake = FakeSupabase();
  Cloud.client = fake.client;
  SharedPreferences.setMockInitialValues({'lightly:v1': seeded(extra: extra), if (signed) 'lightly:auth': jsonEncode(signedIn)});
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(const Size(412, 915));
  await t.pumpWidget(App(store: s));
  await step(t, 600);
  if (me) {
    await t.tap(k('tab3'));
    await step(t, 800);
  }
  return (s, fake);
}

void main() {
  final browser = Cloud.openBrowser, appleSheet = Cloud.appleSheet;
  tearDown(() {
    Cloud.client = http.Client.new;
    Cloud.openBrowser = browser;
    Cloud.appleSheet = appleSheet;
    debugDefaultTargetPlatformOverride = null;
  });

  test('a phone save keeps what only the web app uses (Sound, Timeline, prayer times, an import tag)', () async {
    SharedPreferences.setMockInitialValues({
      'lightly:v1': seeded(extra: {
        'prefs': {'sound': false, 'tl': 'strip', 'haptics': true},
        'pray': {'m': 'isna', 'asr': 2, 'rem': ['fajr']},
        'fasts': [{'id': 'z1', 'start': now0 - 20 * H, 'end': now0 - 3 * H, 'goalH': 16, 'plan': '16', 'src': 'zero'}],
      }),
    });
    final s = Store();
    await s.load();
    s.set(() => s.d3 = false);
    final j = s.toJson();
    expect(j['prefs'], containsPair('sound', false));
    expect(j['prefs'], containsPair('tl', 'strip'));
    expect(j['prefs'], containsPair('d3', false));
    expect(j['pray'], {'m': 'isna', 'asr': 2, 'rem': ['fajr']});
    expect((j['fasts'] as List).first['src'], 'zero');
    expect(j['mod'], greaterThan(0));
    s.deleteFast('z1');
    expect(s.toJson()['del'], ['z1']);
  });

  testWidgets('signed out, Me offers Google and email; the iPhone also offers Apple, first', (t) async {
    await open(t);
    expect(k('google'), findsOneWidget);
    expect(k('email'), findsOneWidget);
    expect(k('apple'), findsNothing);
    expect(k('me-signout'), findsNothing);
    expect(k('me-delacct'), findsNothing);

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await t.pumpWidget(const SizedBox());
    await open(t);
    expect(k('apple'), findsOneWidget);
    expect(t.getRect(k('apple')).top, lessThan(t.getRect(k('google')).top));
    expect(t.getRect(k('apple')).height, 52);
    expect(t.getRect(k('apple')).width, t.getRect(k('google')).width);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('email: a link with a secret kept on the phone, then back through the app link, then the backup', (t) async {
    final (s, fake) = await open(t);
    await t.tap(k('email'));
    await step(t, 600);
    await t.enterText(k('emIn'), 'not-an-email');
    await t.tap(find.text('Send sign-in link'));
    await step(t, 300);
    expect(find.text('That doesn’t look like an email address.'), findsOneWidget);
    expect(fake.to('/auth/v1/otp'), isEmpty);

    await t.enterText(k('emIn'), 'tb@example.com');
    await t.tap(find.text('Send sign-in link'));
    await step(t, 300);
    final otp = fake.to('/auth/v1/otp').single;
    expect(otp.url.queryParameters['redirect_to'], 'app.bluemoon.fasting://auth');
    final body = jsonDecode(otp.body) as Map;
    expect(body['email'], 'tb@example.com');
    expect(body['create_user'], true);
    expect(body['code_challenge_method'], 's256');
    final verifier = s.prefs!.getString('lightly:pkce')!;
    expect(body['code_challenge'], base64UrlEncode(sha256.convert(utf8.encode(verifier)).bytes).replaceAll('=', ''));
    expect(k('emSent'), findsOneWidget);
    expect(find.text('Send again in 60 s'), findsOneWidget);

    // the person taps the link in the email: the phone opens on app.bluemoon.fasting://auth?code=...
    await s.cloud.handleLink(Uri.parse('app.bluemoon.fasting://auth?code=abc'));
    await step(t, 800);
    final tok = fake.to('/auth/v1/token').single;
    expect(jsonDecode(tok.body), {'auth_code': 'abc', 'code_verifier': verifier});
    expect(s.cloud.auth?.uid, 'u1');
    expect(s.prefs!.getString('lightly:pkce'), isNull);
    expect(k('emIn'), findsNothing, reason: 'the email sheet closes once the link signed you in');
    expect(find.text('Signed in.'), findsOneWidget);

    // first backup: nothing in the account yet, so this phone's fasts go up, without the precise location
    expect(fake.row, isNotNull);
    expect((fake.row!['fasts'] as List).length, 3);
    expect(fake.row!['place'], {'key': 'here', 'lat': null, 'lon': null});
    expect(fake.row!['cloudUid'], 'u1');
    expect(jsonDecode(fake.to('/rest/v1/lightly_state').last.body)['user_id'], 'u1');
    expect(s.place.lat, 59.9, reason: 'the coordinates stay on the phone');

    // the card: Google's first name, and "Backed up just now"
    expect(find.text('Tengbo'), findsOneWidget);
    expect(k('meBacked'), findsOneWidget);
    expect(k('me-signout'), findsOneWidget);
    await step(t, 5000);
  });

  testWidgets('first sign-in on a phone: the account’s settings win, and the fasts of both are kept', (t) async {
    final (s, fake) = await open(t);
    fake.row = {
      'v': 1, 'onboarded': true, 'lang': 'zh', 'theme': 'dark', 'planId': '16', 'customH': 16, 'mod': 1, 'cloudUid': 'u1',
      'fasts': [{'id': 'w1', 'start': now0 - 10 * D, 'end': now0 - 10 * D + 16 * H, 'goalH': 16, 'plan': '16'}],
      'del': ['f2'], 'prefs': {'sound': false, 'tl': 'strip'}, 'pray': {'m': 'isna'}, 'place': {'key': 'zone'},
    };
    Cloud.client = fake.client;
    await s.cloud.handleLink(Uri.parse('app.bluemoon.fasting://auth?code=abc')); // no secret kept: refused
    await step(t, 300);
    expect(s.cloud.signedIn, isFalse);
    expect(find.text('Open the sign-in link on the phone that asked for it.'), findsOneWidget);
    await step(t, 3000);

    s.prefs!.setString('lightly:pkce', 'v' * 64);
    await s.cloud.handleLink(Uri.parse('app.bluemoon.fasting://auth?code=abc'));
    await step(t, 800);
    expect(s.lang, 'zh');
    expect(s.theme, 'dark');
    expect(s.fasts.map((f) => f.id).toSet(), {'w1', 'f1', 'f3'}, reason: 'f2 was deleted on the other phone');
    expect((fake.row!['prefs'] as Map)['sound'], false, reason: 'the web app’s own settings survive the phone');
    expect(fake.row!['pray'], {'m': 'isna'});
    expect(find.text('退出登录'), findsOneWidget);
    await step(t, 5000);
  });

  testWidgets('a used or expired link says so, and nothing changes', (t) async {
    final (s, _) = await open(t);
    await s.cloud.handleLink(Uri.parse('app.bluemoon.fasting://auth#error=access_denied&error_code=otp_expired&error_description=Email+link+is+invalid'));
    await step(t, 300);
    expect(s.cloud.signedIn, isFalse);
    expect(find.text('That sign-in link has expired or was used already. Send a new one.'), findsOneWidget);
    expect(await s.cloud.handleLink(Uri.parse('https://example.com/auth?code=x')), isFalse);
    await step(t, 4500);
  });

  testWidgets('too many emails: the calm words, and Send works again', (t) async {
    final (_, fake) = await open(t);
    fake.otpStatus = 429;
    await t.tap(k('email'));
    await step(t, 600);
    await t.enterText(k('emIn'), 'tb@example.com');
    await t.tap(find.text('Send sign-in link'));
    await step(t, 300);
    expect(find.text('Too many emails just now. Wait a minute and try again.'), findsOneWidget);
    expect(find.text('Send sign-in link'), findsOneWidget);
  });

  testWidgets('Google opens its page in the browser with the secret’s hash; switched off, it says so', (t) async {
    final (s, fake) = await open(t);
    Uri? opened;
    Cloud.openBrowser = (u) async {
      opened = u;
      return true;
    };
    await t.tap(k('google'));
    await step(t, 300);
    expect(opened?.path, '/auth/v1/authorize');
    expect(opened?.queryParameters['provider'], 'google');
    expect(opened?.queryParameters['redirect_to'], 'app.bluemoon.fasting://auth');
    final v = s.prefs!.getString('lightly:pkce')!;
    expect(opened?.queryParameters['code_challenge'], Cloud.challenge(v));
    // Google shows its list of accounts every time, so a wrong account picked once is never picked again silently
    expect(opened?.queryParameters['prompt'], 'select_account');

    fake.google = false;
    opened = null;
    await t.tap(k('google'));
    await step(t, 300);
    expect(opened, isNull);
    expect(find.text('Google sign-in isn’t available right now. Email works.'), findsOneWidget);
    await step(t, 4500);
  });

  testWidgets('Apple: Apple’s sheet, then Supabase checks its token with the nonce; the first name is kept', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final (s, fake) = await open(t);
    String? hashed;
    Cloud.appleSheet = (nonce) async {
      hashed = nonce;
      return const AuthorizationCredentialAppleID(
        userIdentifier: 'a',
        givenName: 'Tengbo',
        familyName: 'Z',
        authorizationCode: 'c',
        email: null,
        identityToken: 'apple.jwt',
        state: null,
      );
    };
    await t.tap(k('apple'));
    await step(t, 800);
    final body = jsonDecode(fake.to('/auth/v1/token').single.body) as Map;
    expect(body['provider'], 'apple');
    expect(body['id_token'], 'apple.jwt');
    expect(sha256.convert(utf8.encode(body['nonce'] as String)).toString(), hashed);
    expect(s.cloud.auth?.uid, 'u1');
    expect(find.text('Tengbo'), findsOneWidget);
    expect(find.text('Signed in.'), findsOneWidget);

    // closing Apple's sheet is not an error
    s.cloud.signOut();
    await step(t, 300);
    Cloud.appleSheet = (_) async => throw const SignInWithAppleAuthorizationException(code: AuthorizationErrorCode.canceled, message: '');
    await t.tap(k('apple'));
    await step(t, 300);
    expect(s.cloud.signedIn, isFalse);
    await step(t, 5000);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('an old session is refreshed before the backup', (t) async {
    final (s, fake) = await open(t, signed: true);
    s.prefs!.setString('lightly:auth', jsonEncode({...signedIn, 'exp': 1}));
    await s.cloud.load(s.prefs!);
    await s.cloud.sync();
    await step(t, 300);
    expect(fake.to('/auth/v1/token').single.url.queryParameters['grant_type'], 'refresh_token');
    expect(jsonDecode(fake.to('/rest/v1/lightly_state').last.body)['user_id'], 'u1');
    expect(s.cloud.auth?.access, 'acc2');
    expect(find.text('Backed up.'), findsOneWidget);
    await step(t, 5000);
  });

  testWidgets('signed in: name sheet, Sign out at the end, Delete account in Your data', (t) async {
    final (s, fake) = await open(t, signed: true);
    expect(find.text('Add your name'), findsOneWidget);
    await t.tap(k('meName'));
    await step(t, 600);
    expect(find.text('Signed in as tb@example.com'), findsOneWidget);
    await t.enterText(k('nmIn'), '  Teebo ');
    await t.tap(find.text('Save'));
    await step(t, 600);
    expect(s.name, 'Teebo');
    expect(find.text('Teebo'), findsOneWidget);

    await t.scrollUntilVisible(k('me-signout'), 300, scrollable: find.descendant(of: k('meScroll'), matching: find.byType(Scrollable)));
    await step(t, 400);
    expect(k('me-delacct'), findsOneWidget);
    await t.tap(k('me-signout'));
    await step(t, 600);
    await t.tap(k('signOutOk'));
    await step(t, 600);
    expect(s.cloud.signedIn, isFalse);
    expect(s.name, isNull);
    expect(fake.to('/auth/v1/logout'), hasLength(1));
    expect(k('me-signout'), findsNothing);
    expect(s.fasts, hasLength(3), reason: 'signing out keeps the fasts on the phone');
    await step(t, 5000);
  });

  Future<void> holdDelete(WidgetTester t) async {
    await t.scrollUntilVisible(k('me-delacct'), 300, scrollable: find.descendant(of: k('meScroll'), matching: find.byType(Scrollable)));
    await t.tap(k('me-delacct'));
    await step(t, 3700);
    final g = await t.startGesture(t.getCenter(find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('delGo')).first));
    await step(t, 2200);
    await g.up();
    await step(t, 800);
  }

  testWidgets('Delete account with Apple (iPhone): Apple\'s sheet gives a code, the server revokes, then deletes', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final codes = <String?>['c-123'];
    Cloud.appleCode = () async => codes.removeAt(0);
    final (s, fake) = await open(t, signed: true);
    fake.appleAcct = true;
    await holdDelete(t);
    final sent = [for (final r in fake.to('/functions/v1/delete-account')) jsonDecode(r.body) as Map];
    expect(sent, [{'ios': true}, {'ios': true, 'apple_code': 'c-123'}]);
    expect(s.cloud.signedIn, isFalse);
    expect(find.text('Account deleted'), findsOneWidget);
    await t.tap(k('delKeep'));
    await step(t, 5000);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Delete account with Apple: closing Apple\'s sheet deletes nothing and says nothing went wrong', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    Cloud.appleCode = () async => null;
    final (s, fake) = await open(t, signed: true);
    fake.appleAcct = true;
    await holdDelete(t);
    expect(fake.to('/functions/v1/delete-account'), hasLength(1));
    expect(s.cloud.signedIn, isTrue);
    expect(find.text('Delete your account?'), findsOneWidget);
    expect(find.textContaining('Couldn’t delete'), findsNothing);
    await step(t, 5000);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Delete account: locked, then a hold; afterwards the fasts can stay', (t) async {
    final (s, fake) = await open(t, signed: true);
    await t.scrollUntilVisible(k('me-delacct'), 300, scrollable: find.descendant(of: k('meScroll'), matching: find.byType(Scrollable)));
    await t.tap(k('me-delacct'));
    await step(t, 600);
    expect(find.text('Delete your account?'), findsOneWidget);
    expect(find.text('Delete account · 3'), findsOneWidget);
    await step(t, 3100);
    final g = await t.startGesture(t.getCenter(k('delGo0')));
    await step(t, 2200);
    await g.up();
    await step(t, 800);
    expect(fake.to('/functions/v1/delete-account'), hasLength(1));
    expect(s.cloud.signedIn, isFalse);
    expect(find.text('Account deleted'), findsOneWidget);
    await t.tap(k('delKeep'));
    await step(t, 600);
    expect(s.fasts, hasLength(3));
    await step(t, 5000);
  });

  testWidgets('Erase everything while signed in also empties the backup', (t) async {
    final (s, fake) = await open(t, signed: true);
    await t.scrollUntilVisible(k('me-erase'), 300, scrollable: find.descendant(of: k('meScroll'), matching: find.byType(Scrollable)));
    await t.tap(k('me-erase'));
    await step(t, 600);
    await step(t, 3100);
    final g = await t.startGesture(t.getCenter(k('eraseGo')));
    await step(t, 2200);
    await g.up();
    await step(t, 800);
    expect(fake.to('/rest/v1/rpc/trend_leave'), hasLength(1));
    expect(fake.row?['fasts'], isEmpty);
    expect(fake.row?['onboarded'], false);
    expect(fake.row?['cloudUid'], 'u1');
    expect(s.fasts, isEmpty);
    await step(t, 5000);
  });
}
