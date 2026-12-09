// 轻伴's Cheer notifications without Firebase (lib/native/push_apns.dart, 0.178.0): the iPhone's own channel to Apple's
// push service. Checked here against a pretend iPhone side (ios/Runner/AppDelegate.swift, ApnsBridge); the real delivery
// is checked on phones, and the server side in a container (docs/china-server.md).

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/native/firebase_cfg.dart';
import 'package:fasting_app/native/push.dart';
import 'package:fasting_app/native/push_apns.dart';
import 'package:fasting_app/native/push_impl.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const ch = MethodChannel('app.fasting/apns');
  final calls = <String>[];
  String perm = 'unknown';
  String? token;
  Object? initial;

  Future<void> fromIphone(String method, Object? args) async {
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage('app.fasting/apns', const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)), (_) {});
  }

  setUp(() {
    calls.clear();
    perm = 'unknown';
    token = null;
    initial = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
      calls.add(c.method);
      switch (c.method) {
        case 'permission':
          return perm;
        case 'ask':
          perm = 'granted';
          token = 'ab' * 32;
          return perm;
        case 'token':
          return token;
        case 'initial':
          return initial;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, null);
    editionOverride = null;
    CloudCfg.cnForTests = null;
  });

  test('asks, then hands over the device token Apple gave', () async {
    final p = ApnsPort();
    await p.init();
    expect(calls, ['init']);
    expect(await p.permission(), 'unknown');
    expect(await p.ask(), 'granted');
    expect(await p.token(), 'ab' * 32);
  });

  test('a new token, a cheer while open and a tapped cheer come through as events', () async {
    final p = ApnsPort();
    await p.init();
    final got = <Object>[];
    p.onToken.listen(got.add);
    p.onMessage.listen((m) => got.add('msg ${m['kind']} ${m['gid']}'));
    p.onOpen.listen((m) => got.add('open ${m['gid']}'));
    await fromIphone('token', 'cd' * 32);
    await fromIphone('message', {'kind': 'cheer', 'gid': 'g1'});
    await fromIphone('open', {'kind': 'cheer', 'gid': 'g2'});
    await Future<void>.delayed(Duration.zero);
    expect(got, ['cd' * 32, 'msg cheer g1', 'open g2']);
    expect(await p.token(), 'cd' * 32, reason: 'the token Apple sent is the one saved');
  });

  test('a cheer tapped while the app was closed opens it once', () async {
    initial = {'kind': 'cheer', 'gid': 'g3'};
    final p = ApnsPort();
    await p.init();
    expect(await p.initial(), {'kind': 'cheer', 'gid': 'g3'});
  });

  test('no permission: no token, after a short wait', () async {
    final p = ApnsPort();
    await p.init();
    expect(await p.token(), isNull);
  });

  test('轻伴 uses Apple directly, never Firebase; Bluemoon keeps Firebase', () {
    expect(makePushPort(), isNot(isA<ApnsPort>()));
    editionOverride = Edition.china;
    expect(FirebaseCfg.ok, isFalse);
    expect(makePushPort(), isA<ApnsPort>());
    CloudCfg.cnForTests = ('https://cn.example.com', 'sb_publishable_cn');
    final os = Push.os;
    Push.os = () => 'ios';
    expect(Push.enabled(), isTrue, reason: '轻伴 on iPhone with its China server');
    Push.os = () => 'android';
    expect(Push.enabled(), isFalse, reason: '轻伴 is iPhone only');
    Push.os = os;
  });
}
