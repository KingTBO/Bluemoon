// Qibla (0.189.0, step 5 of 7), the web app's Qibla sheet (0.122.0) on the phone's own compass, and the sun way for
// phones whose compass is missing or disturbed: face the sun (or the moon by night), then turn so many degrees; with a
// gyroscope the dial then turns with the phone. Run with TZ=Europe/Oslo (as CI does).
import 'dart:async';
import 'dart:convert';

import 'package:fasting_app/core/ramadan.dart' show ramadanOn;
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/qibla.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/native/compass.dart';
import 'package:fasting_app/screens/qibla_sheet.dart';
import 'package:fasting_app/screens/today.dart';
import 'package:fasting_app/ui/sheet.dart' show Pressable;
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder k(String key) => find.byKey(ValueKey(key));

int at(int m, int d, int h, [int min = 0]) => DateTime(2027, m, d, h, min).millisecondsSinceEpoch;

const oslo = {'key': 'here', 'lat': 59.91, 'lon': 10.75, 'zone': 'Europe/Oslo'};

final buzz = <String>[];
StreamController<Heading>? feed;
final modes = <String>[];

void phone({bool mag = true, bool gyro = true}) {
  Compass.fakeHas = (mag: mag, gyro: gyro);
  Compass.fake = (mode) {
    modes.add(mode);
    feed = StreamController<Heading>.broadcast();
    return feed!.stream;
  };
}

Future<Store> open(WidgetTester t, int now, {Map<String, dynamic> more = const {}, Size size = const Size(412, 915)}) async {
  TodayScreen.clock = () => now;
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      'ramOn': true,
      'why': ['ramadan'],
      'ramNext': '2027-02-08',
      'place': oslo,
      ...more,
    }),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(size);
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('app.fasting/haptics'), (c) async {
    buzz.add((c.arguments as Map)['kind'] as String);
    return null;
  });
  await t.pumpWidget(App(store: s));
  await settle(t);
  await t.tap(k('prayArc'));
  await settle(t);
  await t.ensureVisible(k('prQibla'));
  await settle(t, 400);
  await t.tap(k('prQibla'));
  await settle(t);
  return s;
}

String foot(WidgetTester t) => t.widget<Text>(k('qbFoot')).data!;

/// A compass reading that makes the phone point [trueDeg] from true north at Oslo.
Future<void> point(WidgetTester t, double trueDeg, {int acc = 3, bool flat = true}) async {
  final dec = magDecl(59.91, 10.75, decYear(TodayScreen.clock()));
  feed!.add((h: ((trueDeg - dec) % 360 + 360) % 360, acc: acc, flat: flat));
  await settle(t, 1500);
}

void main() {
  // Ramadan mode is switched off for the launch (0.269.0); these tests keep it working for when it comes back
  setUpAll(() => ramadanOn = true);
  tearDownAll(() => ramadanOn = false);
  setUp(() {
    buzz.clear();
    modes.clear();
    feed = null;
  });
  tearDown(() {
    TodayScreen.clock = Now.ms;
    Compass.fakeHas = null;
    Compass.fake = null;
  });

  group('the maths', () {
    test('known Qibla directions and distances', () {
      void q(double lat, double lon, double deg, double km) {
        final r = qibla(lat, lon);
        expect(r.deg, closeTo(deg, 1), reason: '$lat,$lon');
        expect(r.km, closeTo(km, km * .02));
      }

      q(51.5074, -0.1278, 119, 4790); // London
      q(40.7128, -74.006, 58.5, 10300); // New York
      q(-33.8688, 151.2093, 277.5, 13100); // Sydney
      q(59.91, 10.75, 138.9, 4800); // Oslo
      expect(qibla(kaabaLat, kaabaLon).km, lessThan(1));
    });

    test('words for a direction', () {
      expect(qbDir(138.9, false), '139° · southeast');
      expect(qbDir(138.9, true), '139° · 东南');
      expect(qbKm(4833), '4,830');
      expect(qbKm(42.4), '42');
      expect(turnBy(139, 100), 39);
      expect(turnBy(10, 350), 20);
      expect(turnBy(350, 10), -20);
    });

    test('true north: Oslo\'s compass is a few degrees east of true', () {
      final d = magDecl(59.91, 10.75, 2027.1);
      expect(d, inInclusiveRange(2, 8));
    });

    test('the sun at noon in Oslo stands in the south, low in February', () {
      final s = sunAzAlt(59.91, 10.75, at(2, 20, 12, 20));
      expect(s.az, closeTo(180, 6));
      expect(s.alt, inInclusiveRange(15, 25));
      expect(qbSky(59.91, 10.75, at(2, 20, 12, 20))!.body, 'sun');
    });

    test('the sun way in words', () {
      expect(qbSkySay('sun', 39.4, false), 'Face the sun, then turn 39° to your right.');
      expect(qbSkySay('moon', -20, false), 'Face the moon, then turn 20° to your left.');
      expect(qbSkySay('sun', 2, false), 'Face the sun. The Qibla is right there.');
      expect(qbSkySay('sun', 179, false), 'Turn your back to the sun. The Qibla is straight ahead.');
      expect(qbSkySay('sun', 39.4, true), '面向太阳，再向右转 39°。');
    });

    test('a rough place is one known only from the time zone', () {
      deviceZoneName = 'Europe/Oslo';
      expect(qbRough(Place.zoneOnly), isTrue);
      expect(qbRough(Place.fromJson(oslo)), isFalse);
    });
  });

  group('the sheet', () {
    testWidgets('a row in Prayer times names the direction', (t) async {
      phone();
      TodayScreen.clock = () => at(2, 20, 13);
      SharedPreferences.setMockInitialValues({
        'lightly:v1': jsonEncode({
          'v': 1,
          'onboarded': true,
          'ramOn': true,
          'why': ['ramadan'],
          'ramNext': '2027-02-08',
          'place': oslo,
        }),
      });
      deviceZoneName = 'Europe/Oslo';
      final s = Store();
      await s.load();
      await t.binding.setSurfaceSize(const Size(412, 915));
      await t.pumpWidget(App(store: s));
      await settle(t);
      await t.tap(k('prayArc'));
      await settle(t);
      await t.ensureVisible(k('prQibla'));
      expect(find.descendant(of: k('prQibla'), matching: find.text('139° · southeast')), findsOneWidget);
    });

    testWidgets('the compass: turn right, then Facing with one buzz', (t) async {
      phone();
      await open(t, at(2, 20, 13));
      expect(find.text('Qibla'), findsWidgets);
      expect(modes, ['mag']);
      expect(find.text('${qbKm(qibla(59.91, 10.75).km)} km away'), findsOneWidget);
      expect(qibla(59.91, 10.75).km, closeTo(4800, 100));
      await point(t, 100);
      expect(t.getSemantics(k('qbDial')).label, 'Turn right 39°');
      expect(foot(t), 'Hold the phone flat, away from metal.');
      buzz.clear();
      await point(t, 138);
      expect(t.getSemantics(k('qbDial')).label, 'Facing the Qibla');
      expect(buzz.where((b) => b == 'medium').length, 1);
      // a little wobble stays inside: no second buzz
      await point(t, 143);
      await point(t, 137);
      expect(t.getSemantics(k('qbDial')).label, 'Facing the Qibla');
      expect(buzz.where((b) => b == 'medium').length, 1);
      await point(t, 160);
      expect(t.getSemantics(k('qbDial')).label, 'Turn left 21°');
      expect(t.takeException(), isNull);
    });

    testWidgets('a disturbed compass asks for a figure 8 and offers the sun', (t) async {
      phone();
      await open(t, at(2, 20, 13));
      await point(t, 100, acc: 1);
      expect(foot(t), 'Move your phone in a figure 8 to steady the compass.');
      await point(t, 100, flat: false);
      expect(foot(t), 'Hold the phone flat.');
      await point(t, 100, acc: 0);
      await t.ensureVisible(k('qbUseSky'));
      await t.tap(k('qbUseSky'));
      await settle(t);
      expect(foot(t), startsWith('Face the sun, then turn '));
      expect(k('qbAlign'), findsOneWidget);
      expect(k('qbUseMag'), findsOneWidget);
    });

    testWidgets('no compass: the sun way in words, and with a gyroscope the dial turns', (t) async {
      phone(mag: false, gyro: true);
      final now = at(2, 20, 13);
      await open(t, now);
      final sun = sunAzAlt(59.91, 10.75, now), q = qibla(59.91, 10.75).deg, turn = turnBy(q, sun.az);
      expect(foot(t), qbSkySay('sun', turn, false));
      expect(k('qbUseMag'), findsNothing);
      await t.ensureVisible(k('qbAlign'));
      await t.tap(k('qbAlign'));
      await settle(t);
      expect(modes, ['gyro']);
      feed!.add((h: 0, acc: 3, flat: true));
      await settle(t, 1500);
      expect(t.getSemantics(k('qbDial')).label, contains(turn > 0 ? 'Turn right' : 'Turn left'));
      // turning the phone by the same angle faces the Qibla
      feed!.add((h: (turn + 360) % 360, acc: 3, flat: true));
      await settle(t, 1500);
      expect(t.getSemantics(k('qbDial')).label, 'Facing the Qibla');
      expect(k('qbRealign'), findsOneWidget);
    });

    testWidgets('a compass that never answers hands over to the sun', (t) async {
      phone();
      await open(t, at(2, 20, 13));
      await settle(t, 2000);
      expect(foot(t), startsWith('Face the sun, then turn '));
    });

    testWidgets('no compass and nothing in the sky: a still arrow and words', (t) async {
      phone(mag: false, gyro: false);
      // a night hour with the sun down and no moon high enough to face
      var now = at(2, 20, 0);
      while (qbSky(59.91, 10.75, now) != null) {
        now += 3600000;
      }
      await open(t, now);
      expect(foot(t), 'No compass on this phone. Face southeast, 139° from north.');
      expect(t.getSemantics(k('qbDial')).label, 'Qibla 139°, southeast');
      expect(k('qbAlign'), findsNothing);
    });

    testWidgets('a place from the time zone says it is rough', (t) async {
      phone();
      await open(
        t,
        at(2, 20, 13),
        more: {
          'place': {'key': 'zone'},
        },
      );
      await t.ensureVisible(k('qbRough'));
      expect(find.text('Only roughly placed'), findsOneWidget);
      expect(k('qbPlace'), findsOneWidget);
    });

    testWidgets('中文', (t) async {
      phone();
      await open(t, at(2, 20, 13), more: {'lang': 'zh'});
      expect(find.text('礼拜朝向'), findsWidgets);
      await point(t, 100);
      expect(t.getSemantics(k('qbDial')).label, '向右转 39°');
      expect(find.text('距离 ${qbKm(qibla(59.91, 10.75).km)} 公里'), findsOneWidget);
    });

    // the alignment audit (CLAUDE.md): dial centred, rows and buttons on the 16 pt margins, three phone sizes, both languages
    for (final sz in const [Size(412, 915), Size(360, 780), Size(430, 932)]) {
      for (final lang in const ['en', 'zh']) {
        testWidgets('aligned: $lang ${sz.width.toInt()}', (t) async {
          phone(mag: false, gyro: true);
          await open(
            t,
            at(2, 20, 13),
            more: {
              'lang': lang,
              'place': {'key': 'zone'},
            },
            size: sz,
          );
          Rect r(String key) => t.getRect(k(key));
          void near(double a, double b, String what) => expect((a - b).abs(), lessThanOrEqualTo(.5), reason: '$what: $a vs $b');
          near(r('qbDial').center.dx, sz.width / 2, 'dial centred');
          final btn = t.getRect(find.descendant(of: k('qbAlign'), matching: find.byType(Pressable)).first);
          near(btn.left, 16, 'button left');
          near(btn.right, sz.width - 16, 'button right');
          await t.ensureVisible(k('qbV'));
          await settle(t, 400);
          near(r('qbV').left, 16, 'rows left');
          near(r('qbRough').left, 16, 'note left');
          expect(r('qbV').height, greaterThanOrEqualTo(44));
          expect(r('qbPlace').height, greaterThanOrEqualTo(44));
          expect(t.takeException(), isNull);
        });
      }
    }
  });
}
