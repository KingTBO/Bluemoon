// A phone with little memory (0.241.1, Tengbo: "我们要预防那些用 low-end device ... 不要有 crashes"): a low-RAM phone
// gets the flat moon and sun until the person turns 3D on (and that choice is kept), and a small phone opens the
// close-up's fine maps at half the points.
import 'package:fasting_app/native/device.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const ch = MethodChannel('app.fasting/device');

  tearDown(() {
    Device.lowRam = false;
    Device.smallMem = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, null);
  });

  void phone(Map<String, Object> m) => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(ch, (c) async => c.method == 'memory' ? m : null);

  test('the phone says how much room it has', () async {
    phone({'lowRam': true, 'small': true});
    await Device.loadMemory();
    expect(Device.lowRam, isTrue);
    expect(Device.smallMem, isTrue);
    phone({'lowRam': false, 'small': true});
    await Device.loadMemory();
    expect(Device.lowRam, isFalse);
    expect(Device.smallMem, isTrue);
    phone({'lowRam': false, 'small': false});
    await Device.loadMemory();
    expect(Device.smallMem, isFalse);
  });

  test('a phone that cannot say keeps the full 3D moon', () async {
    await Device.loadMemory(); // no handler: as in tests and the web build
    expect(Device.lowRam, isFalse);
    expect(Device.smallMem, isFalse);
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.load();
    expect(s.d3, isTrue);
  });

  test('a low-RAM phone starts flat, and a 3D turned on stays on', () async {
    Device.lowRam = Device.smallMem = true;
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.load();
    expect(s.d3, isFalse);
    expect(s.toJson()['prefs'], isNot(contains('d3')));
    s.set(() => s.d3 = true);
    expect(s.toJson()['prefs'], containsPair('d3', true));
    final again = Store();
    await again.load();
    expect(again.d3, isTrue);
  });

  test('on any other phone off is kept as before, and on is the default', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.load();
    expect(s.d3, isTrue);
    expect(s.toJson()['prefs'], isNot(contains('d3')));
    s.set(() => s.d3 = false);
    expect(s.toJson()['prefs'], containsPair('d3', false));
    final again = Store();
    await again.load();
    expect(again.d3, isFalse);
  });

  test('a small phone opens the close-up maps at half the points', () async {
    Device.smallMem = true;
    final f = await OrbAssets.fine();
    final sun = await OrbAssets.sunFine();
    expect(f, isNotNull);
    expect([f!.albedo.width, f.albedo.height, f.relief.width, f.relief.height], [2048, 1024, 2048, 1024]);
    expect([sun!.width, sun.height], [2048, 1024]);
    f.albedo.dispose();
    f.relief.dispose();
    sun.dispose();
    Device.smallMem = false;
    final full = await OrbAssets.fine();
    expect(full!.albedo.width, 4096);
    full.albedo.dispose();
    full.relief.dispose();
  });
}
