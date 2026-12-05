// Apple Health / Health Connect (lib/native/health.dart): the arithmetic, the weight in and out of About you, sleep and
// resting heart rate on each fast, the Me row and its sheet. The phone's Health is a fake here.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/health_math.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/native/health.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeHealth implements HealthSource {
  String st = 'ok';
  int asks = 0, installs = 0;
  List<(double, int)> w = [], hr = [];
  final written = <(double, int)>[];
  List<(int, int)> asleep = [], bed = [];
  @override
  Future<String> status() async => st;
  @override
  Future<void> install() async => installs++;
  @override
  Future<bool> ask({required bool readWeight, required bool writeWeight, required bool sleep, required bool heart}) async {
    asks++;
    return true;
  }

  @override
  Future<List<(double, int)>> weights(DateTime from, DateTime to) async => w;
  @override
  Future<bool> writeWeight(double kg, int at) async {
    written.add((kg, at));
    return true;
  }

  @override
  Future<(List<(int, int)>, List<(int, int)>)> sleep(DateTime from, DateTime to) async => (asleep, bed);
  @override
  Future<List<(double, int)>> resting(DateTime from, DateTime to) async => hr;
}

const mn = 60000;
final now0 = DateTime.now().millisecondsSinceEpoch;
final setupAt = now0 - 40 * D;

String seeded({Map<String, dynamic> extra = const {}}) => jsonEncode({
      'v': 1,
      'onboarded': true,
      'lang': 'en',
      'profile': {'fastedBefore': true, 'safety': false},
      'planId': '16',
      'customH': 16,
      'place': {'key': 'here', 'lat': 59.9, 'lon': 10.8, 'zone': 'Europe/Oslo'},
      'cur': null,
      'fasts': [
        for (var i = 1; i <= 3; i++) {'id': 'f$i', 'start': now0 - i * D - 17 * H, 'end': now0 - i * D - H, 'goalH': 16, 'plan': '16'},
      ],
      'startedAt': now0 - 40 * D,
      'body': {'age': 40, 'kg': 80.0, 'unit': 'kg', 'at': setupAt},
      ...extra,
    });

Future<(Store, FakeHealth)> boot({Map<String, dynamic> extra = const {}, Map<String, bool> health = const {}, String st = 'ok'}) async {
  SharedPreferences.setMockInitialValues({'lightly:v1': seeded(extra: extra)});
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  s.health = {...health};
  final f = FakeHealth()..st = st;
  HealthLink.source = f;
  HealthLink.i.reset();
  return (s, f);
}

Future<void> step(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  group('arithmetic', () {
    test('asleep minutes: only inside the fast, overlaps once, whole nights only when no stages', () {
      const s = 1000 * mn, e = 2000 * mn;
      // 900..1100 is cut to 1000..1100 (100), 1050..1200 overlaps it (adds 100), 1500..1530 (30): 230
      expect(asleepMinutes([(900 * mn, 1100 * mn), (1050 * mn, 1200 * mn), (1500 * mn, 1530 * mn)], [], s, e), 230);
      expect(asleepMinutes([], [(1200 * mn, 1600 * mn)], s, e), 400);
      expect(asleepMinutes([(1200 * mn, 1210 * mn)], [(1200 * mn, 1600 * mn)], s, e), 10);
      expect(asleepMinutes([(2100 * mn, 2200 * mn)], [], s, e), 0);
    });
    test('newer weight: the newest sane one, only when newer than what Bluemoon has', () {
      expect(newerWeight([(80, 10), (79, 30), (400, 50), (78, 20)], 5), (79.0, 30));
      expect(newerWeight([(80, 10)], 10), isNull);
      expect(newerWeight([(80, 10)], null), (80.0, 10));
      expect(newerWeight([], null), isNull);
    });
    test('resting heart rate: the average of readings inside the fast', () {
      expect(restingDuring([(58, 15), (60, 18), (90, 40)], 10, 30), 59);
      expect(restingDuring([(58, 5)], 10, 30), isNull);
    });
  });

  group('weight', () {
    testWidgets('a newer scale weight replaces About you, keeps the setup time and the first weight', (t) async {
      final (s, f) = await boot(health: {'w': true});
      f.w = [(78.44, now0 - H), (81, now0 - 3 * D)];
      HealthLink.i.attach(s);
      await t.runAsync(() => HealthLink.i.refresh());
      expect(s.body!['kg'], 78.4);
      expect(s.body!['kgAt'], now0 - H);
      expect(s.body!['at'], setupAt, reason: 'the age counts from at, so Health never moves it');
      expect(s.body!['start'], 80.0);
      expect(s.body!['src'], 'health');
      expect(f.written, isEmpty);
    });

    testWidgets('Care mode reads and writes no weight', (t) async {
      final (s, f) = await boot(health: {'w': true, 'ww': true}, extra: {
        'profile': {'fastedBefore': true, 'safety': true, 'care': ['diab']},
      });
      expect(s.care, isTrue);
      f.w = [(70, now0 - H)];
      HealthLink.i.attach(s);
      await t.runAsync(() => HealthLink.i.refresh());
      expect(s.body!['kg'], 80.0);
      expect(f.written, isEmpty);
    });

    testWidgets('a typed weight is saved to Health once, a weight from Health never goes back', (t) async {
      final (s, f) = await boot(health: {'ww': true});
      HealthLink.i.attach(s);
      await t.runAsync(() => HealthLink.i.refresh());
      expect(f.written, [(80.0, setupAt)]);
      await t.runAsync(() => HealthLink.i.refresh());
      s.set(() => s.name = 'Ada'); // any other change
      expect(f.written.length, 1);
      s.set(() => s.body = {...s.body!, 'kg': 79.0, 'kgAt': now0});
      expect(f.written.last, (79.0, now0));
    });

    testWidgets('nothing is read while every switch is off', (t) async {
      final (s, f) = await boot();
      f.w = [(70, now0 - H)];
      HealthLink.i.attach(s);
      await t.runAsync(() => HealthLink.i.refresh());
      expect(s.body!['kg'], 80.0);
    });
  });

  testWidgets('sleep and resting heart rate on each fast', (t) async {
    final (s, f) = await boot(health: {'s': true, 'h': true});
    final f1 = s.fasts.firstWhere((x) => x.id == 'f1');
    f.asleep = [(f1.start + 2 * H, f1.start + 2 * H + 400 * mn)];
    f.hr = [(57, f1.start + 5 * H), (59, f1.start + 9 * H)];
    HealthLink.i.attach(s);
    await t.runAsync(() => HealthLink.i.refresh());
    expect(HealthLink.i.lineFor(f1, false), 'slept 6h 40m · resting heart rate 58');
    expect(HealthLink.i.lineFor(f1, true), '睡了 6小时40分 · 静息心率 58');
    final f2 = s.fasts.firstWhere((x) => x.id == 'f2');
    expect(HealthLink.i.lineFor(f2, false), isNull, reason: 'no sleep or heart rate saved during it');
    s.set(() => s.health = {'s': true});
    expect(HealthLink.i.lineFor(f1, false), 'slept 6h 40m');
  });

  group('Me', () {
    Future<Store> openMe(WidgetTester t, {String st = 'ok'}) async {
      final (s, f) = await boot(st: st);
      await t.binding.setSurfaceSize(const Size(412, 915));
      HealthLink.i.attach(s);
      await t.runAsync(() => HealthLink.i.refresh());
      await t.pumpWidget(App(store: s));
      await step(t, 600);
      await t.tap(find.byKey(const ValueKey('tab3')));
      await step(t, 800);
      return s;
    }

    testWidgets('the row opens the sheet; a switch asks the phone once', (t) async {
      final s = await openMe(t);
      final row = find.byKey(const ValueKey('me-health'));
      await t.scrollUntilVisible(row, 200, scrollable: find.descendant(of: find.byKey(const ValueKey('meScroll')), matching: find.byType(Scrollable)).first);
      expect(find.descendant(of: row, matching: find.text('Off')), findsOneWidget);
      await t.tap(row);
      await step(t, 800);
      expect(find.text('Sleep during fasts'), findsOneWidget);
      await t.tap(find.descendant(of: find.byKey(const ValueKey('hl-s')), matching: find.byType(CupertinoSwitch)));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await step(t, 400);
      expect(s.health['s'], isTrue);
      expect((HealthLink.source as FakeHealth).asks, 1);
      await t.binding.setSurfaceSize(null);
    });

    testWidgets('no row on a phone without Health', (t) async {
      await openMe(t, st: 'none');
      expect(find.byKey(const ValueKey('me-health')), findsNothing);
      await t.binding.setSurfaceSize(null);
    });
  });
}
