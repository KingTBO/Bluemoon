// 轻伴's 断食时挡外卖 (0.275.0; Tengbo, 2026-12-20: free, the whole fast, no limit on how many apps, to open one she ends
// the fast; the paid time windows come later): the row in Me, its sheet, and that the global Bluemoon carries none of it.
import 'dart:async';
import 'dart:io';

import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/native/takeout_shield.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'account_test.dart' show open;
import 'me_test.dart' show step, k;

void main() {
  const ch = MethodChannel('app.fasting/shield');
  final calls = <String>[];
  var phone = <String, Object>{'ok': true, 'auth': 'approved', 'on': false, 'count': 3};

  setUp(() {
    calls.clear();
    phone = {'ok': true, 'auth': 'approved', 'on': false, 'count': 3};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
      calls.add(c.method);
      if (c.method == 'setOn') phone['on'] = c.arguments == true;
      if (c.method == 'auth') phone['auth'] = 'approved';
      if (c.method == 'pick') phone['count'] = 2;
      return phone;
    });
  });
  tearDown(() {
    editionOverride = null;
    TakeoutShield.i.take(null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, null);
  });

  test('Me says off, how many she picked, or that the permission is missing', () {
    final t = TakeoutShield.i;
    t.take({'ok': true, 'auth': 'approved', 'on': false, 'count': 3});
    expect(t.value(), '关闭');
    t.take({'ok': true, 'auth': 'approved', 'on': true, 'count': 3});
    expect(t.value(), '已选 3 个');
    t.take({'ok': true, 'auth': 'approved', 'on': true, 'count': 0});
    expect(t.value(), '还没选');
    t.take({'ok': true, 'auth': 'denied', 'on': true, 'count': 3});
    expect(t.value(), '没有权限');
    t.take({'ok': false});
    expect(t.ready, isFalse, reason: 'Bluemoon, Android and iOS 15 answer ok: false');
  });

  test('turning it on asks Apple first, then opens the list when nothing is picked yet', () async {
    final t = TakeoutShield.i;
    phone = {'ok': true, 'auth': 'notDetermined', 'on': false, 'count': 0};
    t.take(Map.of(phone));
    await t.setOn(true);
    expect(calls, ['auth', 'pick', 'setOn']);
    expect(t.on, isTrue);
    expect(t.count, 2);
    calls.clear();
    await t.setOn(false);
    expect(calls, ['setOn'], reason: 'off needs no permission and no list');
    expect(t.on, isFalse);
  });

  testWidgets('Apple\'s permission sheet is slow to come: the switch moves at once and says it is asking (Tengbo, 2026-12-20)', (t) async {
    editionOverride = Edition.china;
    await open(t);
    final wait = Completer<void>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
      calls.add(c.method);
      if (c.method == 'auth') {
        await wait.future;
        phone['auth'] = 'approved';
      }
      if (c.method == 'setOn') phone['on'] = c.arguments == true;
      return phone;
    });
    phone = {'ok': true, 'auth': 'notDetermined', 'on': false, 'count': 3};
    TakeoutShield.i.take(Map.of(phone));
    await step(t, 300);
    await t.ensureVisible(k('me-takeout'));
    await t.tap(k('me-takeout'));
    await step(t, 700);
    await t.tap(find.descendant(of: k('to-switch'), matching: find.byType(CupertinoSwitch)));
    await t.pump(const Duration(milliseconds: 50));
    expect(t.widget<CupertinoSwitch>(find.descendant(of: k('to-switch'), matching: find.byType(CupertinoSwitch))).value, isTrue, reason: 'on at once');
    expect(find.text('正在请求屏幕使用时间权限…'), findsOneWidget);
    await t.tap(find.descendant(of: k('to-switch'), matching: find.byType(CupertinoSwitch)));
    await t.pump(const Duration(milliseconds: 50));
    expect(calls.where((c) => c == 'auth').length, 1, reason: 'a second tap while waiting asks nothing again');
    wait.complete();
    await step(t, 300);
    expect(calls.last, 'setOn');
    expect(TakeoutShield.i.on, isTrue);
    expect(find.text('进食窗口不挡'), findsOneWidget);
  });

  testWidgets('轻伴: the row sits in Me\'s 断食 group and opens the sheet with the switch, the pick and the privacy line', (t) async {
    editionOverride = Edition.china;
    final (s, _) = await open(t);
    phone['on'] = true; // the phone's own answer: the sheet asks it again when it opens
    TakeoutShield.i.take(Map.of(phone));
    await step(t, 300);
    expect(k('me-takeout'), findsOneWidget);
    expect(find.descendant(of: k('grpFasting'), matching: k('me-takeout')), findsOneWidget);
    expect(find.text('断食时挡外卖'), findsOneWidget);
    expect(find.text('已选 3 个'), findsOneWidget);
    await t.ensureVisible(k('me-takeout'));
    await t.tap(k('me-takeout'));
    await step(t, 700);
    expect(find.text('断食一开始就挡住，结束就放开。想打开，就先在轻伴里结束这次断食。'), findsOneWidget);
    expect(k('to-switch'), findsOneWidget);
    expect(k('to-pick'), findsOneWidget);
    expect(k('to-privacy'), findsOneWidget);
    expect(t.getSize(k('to-pick')).height, greaterThanOrEqualTo(44));
    await t.tap(find.descendant(of: k('to-switch'), matching: find.byType(CupertinoSwitch)));
    await step(t, 300);
    expect(calls, contains('setOn'));
    expect(TakeoutShield.i.on, isFalse);
    expect(s.care, isFalse);
  });

  testWidgets('never in Care mode, and never in Bluemoon', (t) async {
    editionOverride = Edition.china;
    await open(t, extra: {'profile': {'fastedBefore': true, 'safety': true, 'care': ['earlier']}});
    TakeoutShield.i.take({'ok': true, 'auth': 'approved', 'on': true, 'count': 3});
    await step(t, 300);
    expect(k('me-takeout'), findsNothing, reason: 'Care mode');
  });

  testWidgets('Bluemoon has no row even if a phone answered', (t) async {
    await open(t);
    TakeoutShield.i.take({'ok': false});
    await step(t, 300);
    expect(k('me-takeout'), findsNothing);
  });

  test('the global build carries no Screen Time: the extension is embedded and entitled only by apply_brand for 轻伴', () {
    final pbx = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    expect(pbx, contains('/* TakeoutShield */ = {\n\t\t\tisa = PBXNativeTarget;'), reason: 'the target is in the project');
    final embed = RegExp(r'/\* Embed Foundation Extensions \*/ = \{[^}]*\};').firstMatch(pbx)![0]!;
    expect(embed, isNot(contains('TakeoutShield.appex')), reason: 'Bluemoon does not embed it');
    final runner = RegExp(r'97C146ED1CF9000F007C117D /\* Runner \*/ = \{.*?productType', dotAll: true).firstMatch(pbx)![0]!;
    expect(runner, isNot(contains('A1B2C3D4E5F6000000000081')), reason: 'Bluemoon does not build it');
    expect(File('ios/Runner/Runner.entitlements').readAsStringSync(), isNot(contains('family-controls')));
    expect(File('design/brand.json').readAsStringSync(), contains('"shield": true'));
    final brand = File('tool/apply_brand.dart').readAsStringSync();
    expect(brand, contains('A1B2C3D4E5F6000000000077 /* TakeoutShield.appex in Embed Foundation Extensions */'));
    expect(brand, contains('A1B2C3D4E5F6000000000081 /* PBXTargetDependency */'));
    expect(brand, contains('RunnerTests|LightlyLive|TakeoutShield'));
    // the page reads the fast's goal from an App Group only 轻伴 has (its first try on a phone showed no time)
    expect(brand, contains('<string>group.\$iosId</string>'));
    expect(File('ios/TakeoutShield/TakeoutShield.entitlements').readAsStringSync(), contains('group.app.bluemoon.fasting.cn'));
    expect(File('ios/Runner/Runner.entitlements').readAsStringSync(), isNot(contains('application-groups')));
    // the page's buttons (前往轻伴, 我再等等) live in a second extension, built into 轻伴 alone like the page
    expect(pbx, contains('/* TakeoutShieldAction */ = {\n\t\t\tisa = PBXNativeTarget;'));
    expect(embed, isNot(contains('TakeoutShieldAction.appex')));
    expect(runner, isNot(contains('A1B2C3D4E5F600000000009F')));
    expect(brand, contains('A1B2C3D4E5F6000000000095 /* TakeoutShieldAction.appex in Embed Foundation Extensions */'));
    expect(brand, contains('A1B2C3D4E5F600000000009F /* PBXTargetDependency */'));
    expect(brand, contains('TakeoutShieldAction|TakeoutShield'));
    expect(File('ios/TakeoutShieldAction/TakeoutShieldAction.entitlements').readAsStringSync(), contains('family-controls'));
  });

  test('the shield page: 轻伴 logo, 前往轻伴 and 我再等等, and nothing that lets the app open', () {
    final page = File('ios/TakeoutShield/ShieldConfigurationExtension.swift').readAsStringSync();
    expect(page, contains('"ShieldLogo"'));
    expect(page, contains('text: "前往轻伴"'));
    expect(page, contains('text: "我再等等"'));
    expect(page, contains('backgroundBlurStyle: nil'));
    final act = File('ios/TakeoutShieldAction/ShieldActionExtension.swift').readAsStringSync();
    expect(act, isNot(contains('.defer')), reason: 'no button lifts or waits out the shield');
    expect(act, contains('done(.close)'));
    expect(File('ios/TakeoutShieldAction/Info.plist').readAsStringSync(), contains('com.apple.ManagedSettings.shield-action-service'));
  });
}
