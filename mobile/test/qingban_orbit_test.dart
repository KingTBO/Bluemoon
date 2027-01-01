// 轻伴's seals round the fasting moon can be touched (0.290.0; Tengbo, 2026-12-22: "加两个轨道 … 用户可以去interact",
// "用户可以转动这些小星体 但是还是最后会回到原点", "手机倾斜有一点视觉差 还挺感兴趣的"; picked "按住看 + 拖动 + 倾斜").
// They stand on two fine orbits; holding one says that stage in the card, a drag takes them all round the moon and
// they swing home, and they shift a few points as the phone leans. Each thing has its own switch. A tap still opens
// the stage's page, the rest of the page still pulls down and swipes, and Bluemoon has none of it.
import 'dart:math' as math;

import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/ui/moon_closeup.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:fasting_app/ui/today_dial.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'qingban_today_test.dart' show k, openFast, step, words;

/// Frames as a phone draws them (the dial's clock takes at most a thirtieth of a second at a time).
Future<void> frames(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 16; i++) {
    await t.pump(const Duration(milliseconds: 16));
  }
}

QbMotion motion(WidgetTester t) => t.widget<QbSeals>(find.byType(QbSeals)).motion;

/// Steps the model by itself until nothing moves, and says how many seconds that took.
double settle(QbMotion m, {double max = 20}) {
  var at = 0.0;
  while (m.busy && at < max) {
    m.tick(1 / 60);
    at += 1 / 60;
  }
  return at;
}

/// A finger from one seal round the moon's centre by [deg] degrees (clockwise on the screen), in small steps.
Future<TestGesture> dragRound(WidgetTester t, String id, double deg, {int steps = 12, int ms = 16}) async {
  final from = t.getCenter(k('qbSeal_$id')), mid = t.getCenter(k('qbDial'));
  final g = await t.startGesture(from);
  final r = (from - mid).distance, a0 = math.atan2(from.dy - mid.dy, from.dx - mid.dx);
  for (var i = 1; i <= steps; i++) {
    final a = a0 + deg * math.pi / 180 * i / steps;
    await g.moveTo(mid + Offset(math.cos(a), math.sin(a)) * r, timeStamp: Duration(milliseconds: ms * i));
    await t.pump(Duration(milliseconds: ms));
  }
  return g;
}

void main() {
  // the moon's shader and surface are read from the bundle for real, once, before any page asks for them: without
  // them the moon is flat and opens nothing, and the tests of the pull-down would prove nothing
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await OrbAssets.load();
  });

  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    QbToday.orbits = QbToday.peek = QbToday.spin = QbToday.tilt = true;
    debugDefaultTargetPlatformOverride = null;
  });

  group('the model', () {
    test('let go, the seals swing home and stay there', () {
      final m = QbMotion()..grab('sugar');
      m.turn(.9);
      expect(m.busy, isTrue, reason: 'the held seal is still rising');
      m.release(0);
      var far = 0.0;
      for (var i = 0; i < 600 && m.busy; i++) {
        m.tick(1 / 60);
        far = math.max(far, -m.off);
      }
      expect(m.off, 0);
      expect(m.busy, isFalse);
      expect(far, inInclusiveRange(.001, .2), reason: 'a little past home and back, as a thing that was thrown');
      expect(m.lift, 0);
      expect(m.lifted, isNull);
    });

    test('it is home within a second and a half from anywhere', () {
      for (final a in [-3.0, -.4, .2, 1.5, 3.1]) {
        final m = QbMotion()..grab('settle');
        m.turn(a);
        m.release(0);
        expect(settle(m), lessThan(1.5), reason: 'from $a');
        expect(m.off, 0);
      }
    });

    test('a quick flick goes one more turn round and then home, never further', () {
      final m = QbMotion()..grab('digest');
      m.turn(.5);
      m.release(14);
      var most = 0.0;
      for (var i = 0; i < 900 && m.busy; i++) {
        m.tick(1 / 60);
        most = math.max(most, m.off);
      }
      expect(most, inInclusiveRange(2 * math.pi - .2, 2 * math.pi + 1), reason: 'once round');
      expect(m.off, 0, reason: 'and home is home again, not a turn away');
      final wild = QbMotion()..grab('digest');
      wild.release(400);
      expect(settle(wild), lessThan(4), reason: 'however hard it is thrown');
    });

    test('a finger takes them mid-swing where they are, with no jump', () {
      final m = QbMotion()..grab('sugar');
      m.turn(2);
      m.release(0);
      for (var i = 0; i < 6; i++) {
        m.tick(1 / 60);
      }
      final at = m.off;
      expect(at, inExclusiveRange(0, 2));
      m.grab('settle');
      expect(m.off, at);
      m.tick(1 / 60);
      expect(m.off, at, reason: 'held: nothing moves by itself');
    });

    test('Reduce Motion: no swing, no lift on the way, no lean', () {
      final m = QbMotion()
        ..reduce = true
        ..grab('sugar');
      expect(m.lift, 1);
      m.turn(1.2);
      m.release(9);
      expect(m.off, 0);
      expect(m.busy, isFalse);
      m.feed(const Offset(0, -.7), 0);
      m.feed(const Offset(.5, -.7), 1 / 30);
      expect(m.lean, Offset.zero);
      expect(m.busy, isFalse);
    });

    test('the lean follows the phone, never past its end, and comes to rest level however she holds it', () {
      final m = QbMotion();
      m.feed(const Offset(0, -.7), 0);
      expect(m.busy, isFalse, reason: 'the way she holds it when the page opens is level');
      var most = 0.0;
      for (var i = 0; i < 30; i++) {
        m.feed(const Offset(.35, -.7), 1 / 30);
        m.tick(1 / 30);
        most = math.max(most, m.lean.dx);
        expect(m.lean.dx.abs(), lessThanOrEqualTo(1));
        expect(m.lean.dy.abs(), lessThan(.05), reason: 'it only leaned sideways');
      }
      expect(most, greaterThan(.5), reason: 'twenty degrees is most of the way');
      for (var i = 0; i < 30 * 20; i++) {
        m.feed(const Offset(.35, -.7), 1 / 30);
        m.tick(1 / 30);
      }
      expect(m.lean.distance, lessThan(.03), reason: 'held that way for twenty seconds, it is level again');
      m.feed(const Offset(-1, 1), 1 / 30);
      for (var i = 0; i < 60; i++) {
        m.tick(1 / 60);
        expect(m.lean.dx, inInclusiveRange(-1.0, 1.0));
        expect(m.lean.dy, inInclusiveRange(-1.0, 1.0));
      }
      m.feed(null, 0);
      settle(m);
      expect(m.lean, Offset.zero, reason: 'the phone asked for rest');
    });

    test('a phone held still costs nothing', () {
      final m = QbMotion();
      var told = 0;
      m.addListener(() => told++);
      for (var i = 0; i < 90; i++) {
        m.feed(Offset(.2 + .0004 * (i % 3), -.7), 1 / 30);
      }
      expect(told, 0);
      expect(m.busy, isFalse);
    });

    test('at rest the dial is where it always was; turned, every seal goes the same way round', () {
      const box = 300.0;
      final st = QbToday.stages(13.2, 16);
      final rest = QbToday.spots(box, st, 13.2 / 16), turned = QbToday.spots(box, st, 13.2 / 16, const QbPose(off: .7));
      expect(rest.length, turned.length);
      for (var i = 0; i < rest.length; i++) {
        final a = rest[i].at, b = turned[i].at;
        expect(b.distance, closeTo(a.distance, .001), reason: '${rest[i].id} stays on its orbit');
        final d = (math.atan2(b.dy, b.dx) - math.atan2(a.dy, a.dx) + 3 * math.pi) % (2 * math.pi) - math.pi;
        expect(d, closeTo(.7, .001));
      }
      final now = rest.firstWhere((g) => g.state == 2);
      expect((now.at - QbToday.at(Offset.zero, QbToday.nowR(box), 13.2 / 16)).distance, lessThan(.001));
    });

    test('two orbits: every seal on one of them, the stage now on the near one, all inside the room the page keeps', () {
      for (final box in [200.0, 262.0, 300.0, 316.0, 349.0, 350.0]) {
        final near = QbToday.orbR(box, 0), far = QbToday.orbR(box, 1), kk = QbToday.k(box);
        expect(near, QbToday.nowR(box));
        expect(far - near, closeTo(15 * kk, .001));
        expect(far + 12 * kk, lessThanOrEqualTo(QbToday.reach(box) + .001), reason: 'a far seal reaches no further than the stage now with its halo');
        for (final goal in [13.0, 16.0, 20.0, 24.0, 36.0]) {
          for (final sp in QbToday.spots(box, QbToday.stages(goal * .4, goal), .4)) {
            final r = sp.at.distance;
            expect((r - near).abs() < .001 || (r - far).abs() < .001, isTrue, reason: '${sp.id} at $r on a $goal h fast');
            if (sp.state == 2) expect(r, closeTo(near, .001));
          }
        }
        // leaning all the way moves the far orbit more than the near one, and only by a few points
        expect(QbToday.depth(box, near), closeTo(5 * kk, .001));
        expect(QbToday.depth(box, far), closeTo(9 * kk, .001));
      }
      QbToday.orbits = false;
      expect(QbToday.laneR(300, 1), 300 * 84 / 236 + 39, reason: 'switched off, each stands at its own distance as before');
    });
  });

  testWidgets('holding a seal says that stage in the card, by its usual hours and by her own clock, and letting go gives the card back', (t) async {
    await openFast(t);
    expect(words(t, 'qbStage'), '脂肪燃烧加快');
    final g = await t.startGesture(t.getCenter(k('qbSeal_sugar')));
    await t.pump(const Duration(milliseconds: 100));
    expect(k('qbPeekName'), findsNothing, reason: 'a touch this short may still be a tap');
    await t.pump(const Duration(milliseconds: 120));
    await step(t, 300);
    expect(words(t, 'qbPeekName'), '动用储存的糖');
    expect(words(t, 'qbPeekHours'), '通常在断食的第 8 到 12 小时');
    expect(words(t, 'qbPeekOwn'), '03:58 到 07:58 前后，这一段已经走过', reason: 'the fast began at 19:58 the evening before');
    expect(k('qbStage'), findsNothing);
    expect(t.getSemantics(k('qbBody')).label, '动用储存的糖。通常在断食的第 8 到 12 小时。03:58 到 07:58 前后，这一段已经走过');
    final card = t.getRect(k('qbCard'));
    for (final key in ['qbPeekHours', 'qbPeekName', 'qbPeekOwn']) {
      final r = t.getRect(k(key));
      expect(r.left, greaterThanOrEqualTo(card.left + 16), reason: key);
      expect(r.right, lessThanOrEqualTo(card.right - 16), reason: key);
      expect((r.center.dx - card.center.dx).abs(), lessThan(.6), reason: '$key is centred');
    }
    expect(motion(t).lifted, 'sugar');
    await g.up(timeStamp: const Duration(milliseconds: 700));
    await step(t, 600);
    expect(k('qbPeekName'), findsNothing);
    expect(words(t, 'qbStage'), '脂肪燃烧加快');
    expect(k('cnPages'), findsNothing, reason: 'a hold is not a tap: no page opened');
    expect(t.takeException(), isNull);
  });

  testWidgets('a stage still ahead says when she will come to it; the stage now changes nothing in the card', (t) async {
    await openFast(t, inH: 5.5);
    expect(words(t, 'qbStage'), '回落平稳');
    var g = await t.startGesture(t.getCenter(k('qbSeal_switch')));
    await step(t, 400);
    expect(words(t, 'qbPeekName'), '脂肪燃烧加快');
    expect(words(t, 'qbPeekOwn'), '大约 15:40 到这一段，还有 6 小时 30 分');
    expect(k('bodyFlame'), findsNothing, reason: 'no flame for a stage she has not come to');
    await g.up(timeStamp: const Duration(seconds: 1));
    await step(t, 400);
    g = await t.startGesture(t.getCenter(k('qbSeal_settle')));
    await step(t, 400);
    expect(k('qbPeekName'), findsNothing);
    expect(words(t, 'qbStage'), '回落平稳');
    await g.up(timeStamp: const Duration(seconds: 1));
    await step(t, 400);
  });

  testWidgets('a tap is still a tap: the stage opens in full and the card never changed', (t) async {
    await openFast(t);
    await t.tap(k('qbSeal_sugar'));
    await t.pump(const Duration(milliseconds: 50));
    expect(k('qbPeekName'), findsNothing);
    await step(t, 900);
    expect(k('cnPage2'), findsOneWidget);
    expect(motion(t).off, 0);
  });

  testWidgets('a drag takes every seal round the moon with the finger, the page stays put, and they swing home', (t) async {
    // with the moon's shader loaded (above), so that it could come down if the page took the drag
    MoonCloseUp.reset();
    await openFast(t);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await step(t, 600);
    final mid = t.getCenter(k('qbDial'));
    final home = {for (final id in ['digest', 'settle', 'sugar', 'switch']) id: t.getCenter(k('qbSeal_$id'))};
    final g = await dragRound(t, 'sugar', 50);
    expect(motion(t).off, closeTo(50 * math.pi / 180, .12), reason: 'one for one with the finger (less the few points before a touch is a drag)');
    for (final id in home.keys) {
      final was = home[id]! - mid, now = t.getCenter(k('qbSeal_$id')) - mid;
      expect(now.distance, closeTo(was.distance, .01), reason: '$id stays on its orbit');
      final d = (math.atan2(now.dy, now.dx) - math.atan2(was.dy, was.dx) + 3 * math.pi) % (2 * math.pi) - math.pi;
      expect(d, closeTo(motion(t).off, .001), reason: '$id turned with the rest');
    }
    expect(words(t, 'qbPeekName'), '动用储存的糖', reason: 'the card says the one under the finger');
    expect(k('moonCloseUp'), findsNothing, reason: 'the moon did not come down');
    expect(k('navSky'), findsOneWidget, reason: 'and the tab did not change');
    await g.up(timeStamp: const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 16));
    expect(motion(t).busy, isTrue);
    await frames(t, 1600);
    expect(motion(t).off, 0);
    for (final id in home.keys) {
      // (the stage now has meanwhile gone a few seconds further with the light)
      expect((t.getCenter(k('qbSeal_$id')) - home[id]!).distance, lessThan(id == 'switch' ? .2 : .01), reason: '$id is home');
    }
    expect(k('qbPeekName'), findsNothing);
    expect(words(t, 'qbStage'), '脂肪燃烧加快');
    expect(k('cnPages'), findsNothing, reason: 'a drag opens no page');
    expect(k('moonCloseUp'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a quick flick carries on round and comes home; a finger can take it again on the way', (t) async {
    await openFast(t);
    final g = await dragRound(t, 'settle', 60, steps: 4, ms: 12);
    await g.up(timeStamp: const Duration(milliseconds: 52));
    await t.pump(const Duration(milliseconds: 16));
    await t.pump(const Duration(milliseconds: 120));
    final flying = motion(t).off;
    expect(flying, greaterThan(1.2), reason: 'it went on the way it was thrown');
    final g2 = await t.startGesture(t.getCenter(k('qbSeal_digest')));
    await t.pump(const Duration(milliseconds: 16));
    final caught = motion(t).off;
    await t.pump(const Duration(milliseconds: 200));
    expect(motion(t).off, caught, reason: 'caught: it waits under the finger');
    await g2.up(timeStamp: const Duration(seconds: 2));
    await frames(t, 1600);
    expect(motion(t).off, 0);
  });

  testWidgets('the rest of the page is as it was: a pull on the moon still brings it down', (t) async {
    MoonCloseUp.reset();
    await openFast(t);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await step(t, 600);
    // from the sky just beside a seal, and from the moon itself
    final beside = t.getRect(k('qbSeal_settle'));
    for (final from in [Offset(beside.center.dx, beside.bottom + 6), t.getCenter(k('orb'))]) {
      final g = await t.startGesture(from);
      await g.moveBy(const Offset(0, 30));
      await g.moveBy(const Offset(0, 4));
      for (var i = 1; i <= 16; i++) {
        await g.moveBy(const Offset(1, 10));
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(k('moonCloseUp'), findsOneWidget, reason: 'from $from the moon is in the finger\'s hand');
      expect(motion(t).off, 0);
      expect(k('qbPeekName'), findsNothing);
      await g.up();
      await step(t, 1500);
      expect(k('moonPill'), findsOneWidget);
      await t.tap(k('moonClose'));
      await step(t, 1500);
      expect(k('moonCloseUp'), findsNothing);
    }
  });

  testWidgets('Reduce Motion: the seals follow the finger and are simply home when it lets go', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await openFast(t);
    final home = t.getCenter(k('qbSeal_sugar'));
    final g = await dragRound(t, 'sugar', 40);
    expect(motion(t).off, greaterThan(.5));
    await g.up(timeStamp: const Duration(milliseconds: 600));
    await t.pump();
    expect(motion(t).off, 0);
    expect(motion(t).busy, isFalse);
    expect((t.getCenter(k('qbSeal_sugar')) - home).distance, lessThan(.01));
  });

  testWidgets('each thing has its own switch', (t) async {
    QbToday.spin = false;
    await openFast(t);
    var g = await dragRound(t, 'sugar', 40);
    expect(motion(t).off, 0, reason: 'no turning');
    expect(words(t, 'qbPeekName'), '动用储存的糖', reason: 'holding still says the stage');
    await g.up(timeStamp: const Duration(milliseconds: 600));
    await step(t, 400);
    QbToday.spin = true;
    QbToday.peek = false;
    g = await dragRound(t, 'sugar', 40);
    expect(motion(t).off, greaterThan(.5));
    expect(k('qbPeekName'), findsNothing, reason: 'no words while it turns');
    await g.up(timeStamp: const Duration(milliseconds: 600));
    await frames(t, 1600);
    expect(motion(t).off, 0);
  });

  for (final size in const [Size(360, 800), Size(375, 667), Size(393, 852), Size(430, 932), Size(440, 956)]) {
    for (final dark in [false, true]) {
      testWidgets('on ${size.width.toInt()}x${size.height.toInt()}${dark ? ', dark' : ''}: turned all the way round and leaning, every seal stays on the screen and off the card', (t) async {
        await openFast(t, size: size, dark: dark);
        expect(t.takeException(), isNull);
        final dial = t.getRect(k('qbDial')), disc = t.getRect(k('orb')), card = t.getRect(k('qbCard'));
        final kk = QbToday.k(disc.width), st = QbToday.stages(13.2, 16);
        for (final lean in const [Offset.zero, Offset(1, 1), Offset(-1, 1), Offset(1, -1), Offset(-1, -1)]) {
          for (var a = 0.0; a < 2 * math.pi; a += math.pi / 36) {
            for (final sp in QbToday.spots(disc.width, st, 13.2 / 16, QbPose(off: a, lean: lean))) {
              final q = dial.center + sp.at, r = (sp.state == 2 ? 22.5 : 10.5) * kk;
              expect(q.dx - r, greaterThanOrEqualTo(0), reason: '${sp.id} at $a leaning $lean');
              expect(q.dx + r, lessThanOrEqualTo(size.width), reason: '${sp.id} at $a leaning $lean');
              if (lean == Offset.zero) expect(q.dy + r, lessThanOrEqualTo(card.top), reason: '${sp.id} at $a is clear of the card');
            }
          }
        }
        // and at rest each seal has its 44 points; where a seal stands at the dial's very side a strip of them lies
        // outside the dial's own box, never more than 7 points, so 37 across can always be reached
        for (final id in ['digest', 'settle', 'sugar', 'switch']) {
          final r = t.getRect(k('qbSeal_$id'));
          expect(r.width, closeTo(44, .001));
          expect(r.height, closeTo(44, .001));
          expect(r.left, greaterThanOrEqualTo(dial.left - 7), reason: id);
          expect(r.right, lessThanOrEqualTo(dial.right + 7), reason: id);
          expect(r.top, greaterThanOrEqualTo(dial.top - 7), reason: id);
          expect(r.bottom, lessThanOrEqualTo(dial.bottom + 7), reason: id);
        }
        // the stage now, with its halo, never touches the card wherever on its way round it is
        for (var e = 0.0; e <= 1; e += .01) {
          expect(dial.center.dy + QbToday.at(Offset.zero, QbToday.nowR(disc.width), e).dy + 27 * kk, lessThanOrEqualTo(card.top - 8), reason: 'at $e of the fast');
        }
      });
    }
  }

  testWidgets('the phone\'s lean is read on an iPhone only, shifts the seals a few points and the stars the other way, and stops with the page', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    var listening = 0;
    MockStreamHandlerEventSink? sink;
    t.binding.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('app.fasting/tilt'),
      MockStreamHandler.inline(
        onListen: (_, events) {
          listening++;
          sink = events;
        },
        onCancel: (_) => listening--,
      ),
    );
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockStreamHandler(const EventChannel('app.fasting/tilt'), null));
    await openFast(t, dark: true);
    expect(listening, 1);
    final home = t.getCenter(k('qbSeal_sugar'));
    sink!.success([0.0, -.7]);
    await step(t, 200);
    expect(motion(t).lean.distance, 0, reason: 'the way she holds it is level');
    sink!.success([.3, -.7]);
    await frames(t, 1500);
    final lean = motion(t).lean;
    expect(lean.dx, greaterThan(.5));
    final moved = t.getCenter(k('qbSeal_sugar')) - home;
    expect(moved.dx, inExclusiveRange(1, 9.5), reason: 'a few points, towards the side that is lower');
    final stars = t.widget<Transform>(find.ancestor(of: k('stars'), matching: find.byType(Transform)).first).transform.getTranslation();
    expect(stars.x, closeTo(-4 * lean.dx, .01), reason: 'the stars lie far behind and go the other way');
    sink!.success(<double>[]);
    await frames(t, 1500);
    expect(motion(t).lean.distance, 0, reason: 'Low Power Mode: level again');
    await t.pumpWidget(const SizedBox());
    expect(listening, 0, reason: 'nobody listens once Today is gone');
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('not listened to on Android, with Reduce Motion, when switched off, or in Care mode', (t) async {
    var listening = 0;
    t.binding.defaultBinaryMessenger.setMockStreamHandler(const EventChannel('app.fasting/tilt'), MockStreamHandler.inline(onListen: (_, _) => listening++));
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockStreamHandler(const EventChannel('app.fasting/tilt'), null));
    await openFast(t);
    expect(listening, 0, reason: 'Android');
    await t.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    QbToday.tilt = false;
    await openFast(t);
    expect(listening, 0, reason: 'switched off');
    await t.pumpWidget(const SizedBox());
    QbToday.tilt = true;
    await openFast(t, care: true);
    expect(k('qbDial'), findsOneWidget);
    expect(find.byType(QbSeals), findsNothing, reason: 'Care mode has no stages, so nothing to touch');
    expect(listening, 0, reason: 'Care mode');
    await t.pumpWidget(const SizedBox());
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await openFast(t);
    expect(listening, 0, reason: 'Reduce Motion');
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Bluemoon has the seals too (0.311.0): a drag takes them round the moon, and the card names the stage in English', (t) async {
    MoonCloseUp.reset();
    await openFast(t, china: false, season: false);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await step(t, 600);
    expect(find.byType(QbSeals), findsOneWidget);
    expect(k('qbDial'), findsOneWidget);
    expect(words(t, 'qbStage'), 'Fat burning speeds up');
    final g = await dragRound(t, 'sugar', 50);
    expect(motion(t).off, closeTo(50 * math.pi / 180, .12));
    expect(words(t, 'qbPeekName'), 'Stored sugar');
    expect(words(t, 'qbPeekHours'), 'Usually hours 8 to 12 of a fast');
    expect(k('moonCloseUp'), findsNothing, reason: 'the moon did not come down');
    await g.up(timeStamp: const Duration(milliseconds: 600));
    await frames(t, 1600);
    expect(motion(t).off, 0);
    expect(k('qbPeekName'), findsNothing);
    expect(words(t, 'qbStage'), 'Fat burning speeds up');
    expect(t.takeException(), isNull);
  });
}
