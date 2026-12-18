// Cheer notifications on the phone (lib/native/push.dart, docs/push.md), against a pretend Firebase and a pretend Supabase:
// nothing happens until Firebase is set up; signed in with permission the phone's token and language reach Supabase once;
// the language follows the app; the system is asked once, from Friends; Me's Notifications page; signing out takes the token back
// before the session ends; a tapped notification opens Friends on that group. The real delivery is checked on phones.
import 'dart:async';
import 'dart:convert';

import 'package:fasting_app/core/ramadan.dart' show ramadanOn;
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/core.dart' show deviceZoneName;
import 'package:fasting_app/main.dart';
import 'package:fasting_app/native/push.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'me_test.dart' show seeded, step, k, tapK;

class FakePort implements PushPort {
  String perm;
  String answer; // what the system says when asked
  String? tok;
  int asks = 0;
  final tokens = StreamController<String>.broadcast(), messages = StreamController<Map<String, dynamic>>.broadcast(), opens = StreamController<Map<String, dynamic>>.broadcast();
  Map<String, dynamic>? first;
  FakePort({this.perm = 'unknown', this.answer = 'granted', this.tok = 'tok-aaaaaaaaaaaaaaaaaaaaaaaa'});
  @override
  Future<void> init() async {}
  @override
  Future<String> permission() async => perm;
  @override
  Future<String> ask() async {
    asks++;
    return perm = answer;
  }

  @override
  Future<String?> token() async => tok;
  @override
  Stream<String> get onToken => tokens.stream;
  @override
  Stream<Map<String, dynamic>> get onMessage => messages.stream;
  @override
  Stream<Map<String, dynamic>> get onOpen => opens.stream;
  @override
  Future<Map<String, dynamic>?> initial() async => first;
}

const _auth = {'access': 'acc', 'refresh': 'ref', 'exp': 9999999999, 'email': 'tb@example.com', 'uid': 'u1', 'photo': null, 'name': null};

void main() {
  // Ramadan mode is switched off for the launch (0.269.0); these tests keep it working for when it comes back
  setUpAll(() => ramadanOn = true);
  tearDownAll(() => ramadanOn = false);
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<(String, Map)> calls;
  final channel = <String>[];

  setUp(() {
    calls = [];
    channel.clear();
    Push.i.reset();
    Cloud.client = () => MockClient((r) async {
      calls.add((r.url.path, r.body.isEmpty ? {} : jsonDecode(r.body) as Map));
      if (r.url.path == '/rest/v1/rpc/my_groups') return http.Response(jsonEncode([{'group_id': 'g1', 'name': 'Morning crew', 'role': 'member', 'member_count': 3}]), 200);
      return http.Response('null', 200, headers: {'content-type': 'application/json'});
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('app.fasting/push'), (c) async {
      channel.add('${c.method} ${(c.arguments as Map)['lang']}');
      return null;
    });
  });
  tearDown(() {
    Cloud.client = http.Client.new;
    Push.enabled = () => false;
  });

  Future<(Store, FakePort)> boot({bool signed = true, String perm = 'granted', String lang = 'en', Map<String, Object> prefs = const {}, FakePort? port}) async {
    SharedPreferences.setMockInitialValues({'lightly:v1': seeded(lang: lang), if (signed) 'lightly:auth': jsonEncode(_auth), ...prefs});
    final s = Store();
    await s.load();
    final p = port ?? FakePort(perm: perm);
    Push.port = () => p;
    Push.enabled = () => true;
    await Push.i.attach(s);
    await pumpEventQueue();
    return (s, p);
  }

  Iterable<Map> saved() => calls.where((c) => c.$1 == '/rest/v1/rpc/save_push_token').map((c) => c.$2);

  test('until Firebase is set up for the app, nothing happens and Me has no switch', () async {
    SharedPreferences.setMockInitialValues({'lightly:v1': seeded(), 'lightly:auth': jsonEncode(_auth)});
    final s = Store();
    await s.load();
    Push.enabled = () => false;
    await Push.i.attach(s);
    expect(Push.i.ready, isFalse);
    await Push.i.askOnce();
    expect(calls, isEmpty);
  });

  test('signed in with permission: the token and language reach Supabase once, and again when the language changes', () async {
    final (s, _) = await boot();
    expect(saved().single, {'p_token': 'tok-aaaaaaaaaaaaaaaaaaaaaaaa', 'p_platform': 'android', 'p_lang': 'en', 'p_cheers': true, 'p_suhoor': false});
    expect(channel, ['channel en'], reason: 'Android names the "cheers" channel in the app\'s language');
    s.refresh();
    await pumpEventQueue();
    expect(saved().length, 1, reason: 'nothing changed, nothing sent');
    s.lang = 'zh';
    s.refresh();
    await pumpEventQueue();
    expect(saved().last['p_lang'], 'zh');
    expect(channel.last, 'channel zh');
  });

  test('a new token from Firebase replaces the old one', () async {
    final (_, p) = await boot();
    p.tokens.add('tok-bbbbbbbbbbbbbbbbbbbbbbbb');
    await pumpEventQueue();
    expect(saved().map((m) => m['p_token']), ['tok-aaaaaaaaaaaaaaaaaaaaaaaa', 'tok-bbbbbbbbbbbbbbbbbbbbbbbb']);
  });

  test('signed out or without permission, Supabase hears nothing', () async {
    await boot(signed: false);
    expect(saved(), isEmpty);
    Push.i.reset();
    await boot(perm: 'unknown');
    expect(saved(), isEmpty);
    Push.i.reset();
    await boot(perm: 'denied');
    expect(saved(), isEmpty);
  });

  test('Friends asks the system once; a yes sends the token', () async {
    final (_, p) = await boot(perm: 'unknown');
    await Push.i.askOnce();
    await Push.i.askOnce();
    expect(p.asks, 1);
    expect(saved().length, 1);
    expect(jsonDecode((await SharedPreferences.getInstance()).getString('bluemoon:push')!)['asked'], isTrue, reason: 'kept on the phone, out of the backup');
  });

  test('a no is never asked again from Friends', () async {
    final (_, p) = await boot(prefs: {'bluemoon:push': jsonEncode({'asked': true})}, perm: 'unknown');
    await Push.i.askOnce();
    expect(p.asks, 0);
  });

  test('Me\'s switch: off tells Supabase this phone wants no cheers; on again asks if needed', () async {
    final (_, p) = await boot(perm: 'unknown', port: FakePort(answer: 'granted'));
    await Push.i.setOn(false);
    expect(p.asks, 0, reason: 'turning it off never asks');
    await Push.i.setOn(true);
    expect(p.asks, 1);
    expect(saved().last['p_cheers'], isTrue);
    await Push.i.setOn(false);
    expect(saved().last['p_cheers'], isFalse);
  });

  test('Wake me for suhoor: off by default, the switch tells Supabase, and an older database still saves the rest', () async {
    final (_, p) = await boot(perm: 'unknown', port: FakePort(answer: 'granted'));
    expect(Push.i.suhoor, isFalse);
    await Push.i.setSuhoor(true);
    expect(p.asks, 1, reason: 'turning it on asks the system when it was never asked');
    expect(saved().last['p_suhoor'], isTrue);
    expect(saved().last['p_cheers'], isTrue);
    await Push.i.setSuhoor(false);
    expect(saved().last['p_suhoor'], isFalse);

    // a database without supabase/ramadan_push.sql: the five-argument call fails, the old four-argument one saves the token
    Push.i.reset();
    calls.clear();
    Cloud.client = () => MockClient((r) async {
      final b = r.body.isEmpty ? {} : jsonDecode(r.body) as Map;
      calls.add((r.url.path, b));
      if (r.url.path == '/rest/v1/rpc/save_push_token' && b.containsKey('p_suhoor')) {
        return http.Response(jsonEncode({'code': 'PGRST202', 'message': 'Could not find the function'}), 404, headers: {'content-type': 'application/json'});
      }
      return http.Response('null', 200, headers: {'content-type': 'application/json'});
    });
    await boot();
    expect(saved().map((m) => m.containsKey('p_suhoor')), [true, false]);
  });

  test('a tapped suhoor wake-up or Eid greeting opens that group too', () async {
    final tabs = <int>[];
    final (s, p) = await boot();
    s.goTab = tabs.add;
    p.opens.add({'kind': 'suhoor', 'gid': 'g1'});
    await pumpEventQueue();
    p.opens.add({'kind': 'eid', 'gid': 'g1'});
    await pumpEventQueue();
    expect(tabs, [2, 2]);
    expect(s.friends.view?.id, 'g1');
  });

  test('signing out takes this phone\'s token back before the session ends', () async {
    final (s, _) = await boot();
    s.cloud.signOut();
    await pumpEventQueue();
    final paths = calls.map((c) => c.$1).toList();
    final drop = paths.indexOf('/rest/v1/rpc/drop_push_token'), out = paths.indexOf('/auth/v1/logout');
    expect(drop, greaterThan(-1));
    expect(out, greaterThan(drop));
    expect(calls[drop].$2, {'p_token': 'tok-aaaaaaaaaaaaaaaaaaaaaaaa'});
  });

  test('a tapped notification opens Friends on that group; one that opened the app too', () async {
    final tabs = <int>[];
    final (s, p) = await boot();
    s.goTab = tabs.add;
    p.opens.add({'kind': 'cheer', 'gid': 'g1'});
    await pumpEventQueue();
    expect(tabs, [2]);
    expect(s.friends.view?.id, 'g1');
    p.opens.add({'kind': 'other'});
    await pumpEventQueue();
    expect(tabs, [2], reason: 'only cheers');

    Push.i.reset();
    final (s2, _) = await boot(port: FakePort(perm: 'granted')..first = {'kind': 'cheer', 'gid': 'g1'});
    expect(s2.friends.view?.id, 'g1');
  });

  test('one that arrives while the app is open shows nothing by itself: Friends reads the groups again', () async {
    final (_, p) = await boot();
    calls.clear();
    p.messages.add({'kind': 'cheer', 'gid': 'g1'});
    await pumpEventQueue();
    expect(calls.map((c) => c.$1), contains('/rest/v1/rpc/my_groups'));
  });

  testWidgets('Me, Notifications: Cheers only signed in, on by default; off in the phone\'s settings says so', (t) async {
    Future<Store> me({required bool signed, String perm = 'granted'}) async {
      await t.pumpWidget(const SizedBox()); // a fresh app, without the sheet left open
      Push.i.reset();
      SharedPreferences.setMockInitialValues({'lightly:v1': seeded(), if (signed) 'lightly:auth': jsonEncode(_auth)});
      deviceZoneName = 'Europe/Oslo';
      final s = Store();
      await s.load();
      Push.port = () => FakePort(perm: perm);
      Push.enabled = () => true;
      await t.runAsync(() => Push.i.attach(s));
      await t.binding.setSurfaceSize(const Size(412, 915));
      await t.pumpWidget(App(store: s));
      await step(t, 600);
      await t.tap(k('tab3'));
      await step(t, 800);
      await t.ensureVisible(k('me-notify'));
      await step(t, 300);
      return s;
    }

    CupertinoSwitch cheer(WidgetTester t) => t.widget<CupertinoSwitch>(find.descendant(of: k('nt-cheer'), matching: find.byType(CupertinoSwitch)));

    await me(signed: false);
    await tapK(t, 'me-notify');
    expect(k('nt-cheer'), findsNothing, reason: 'cheers need an account');
    await me(signed: true);
    expect(find.descendant(of: k('me-notify'), matching: find.text('On')), findsOneWidget);
    await tapK(t, 'me-notify');
    expect(find.text('Cheers'), findsOneWidget);
    expect(cheer(t).value, isTrue);
    // Ramadan mode (on in this phone's data): Wake me for suhoor, off until turned on (0.200.0)
    final wake = find.descendant(of: k('nt-suhoor'), matching: find.byType(CupertinoSwitch));
    expect(t.widget<CupertinoSwitch>(wake).value, isFalse);
    await t.tap(wake);
    await step(t, 400);
    expect(Push.i.suhoor, isTrue);
    await t.tap(find.descendant(of: k('nt-cheer'), matching: find.byType(CupertinoSwitch)));
    await step(t, 400);
    expect(Push.i.on, isFalse);
    expect(cheer(t).value, isFalse);
    await me(signed: true, perm: 'denied');
    expect(find.descendant(of: k('me-notify'), matching: find.text('Off')), findsOneWidget);
    await tapK(t, 'me-notify');
    expect(cheer(t).value, isFalse);
    expect(find.text("Notifications are off for Bluemoon in the phone's Settings."), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await step(t, 1000);
  });
}
