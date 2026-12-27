// The ruler of 轻伴's setup (lib/ui/ruler.dart, 0.278.0; Tengbo, 2026-12-20: "可以像一个scaler一样 滑动来调整时间"): a scale
// you slide. Three shapes: the whole range on an arc with the mark moving (how long), the arc sliding under a still
// mark (what time, which goes round), and a straight scale (a weight).
import 'dart:math' as math;

import 'package:fasting_app/ui/ruler.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Finder k(String s) => find.byKey(ValueKey(s));

/// A ruler on a 393 pt wide page; [got] collects every value it reports.
Future<List<int>> put(WidgetTester t, RulerShape shape, {int min = 0, int max = 100, int value = 50, bool loop = false, List<int>? allowed, double gap = 10, bool reduce = false}) async {
  final got = <int>[];
  var v = value;
  await t.binding.setSurfaceSize(const Size(393, 400));
  await t.pumpWidget(MediaQuery(
    data: MediaQueryData(size: const Size(393, 400), disableAnimations: reduce),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: StatefulBuilder(
          builder: (c, set) => Ruler(
            key: const ValueKey('r'),
            shape: shape,
            min: min,
            max: max,
            value: v,
            loop: loop,
            allowed: allowed,
            gap: gap,
            label: (x) => x % 10 == 0 ? '$x' : null,
            ink: const Color(0xFF000000),
            ahead: const Color(0x80000000),
            mark: const Color(0xFFB7312C),
            semanticLabel: 'ruler',
            semanticValue: (x) => '$x units',
            onChanged: (x) => set(() {
              v = x;
              got.add(x);
            }),
          ),
        ),
      ),
    ),
  ));
  await t.pump();
  return got;
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 15; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

double pos(WidgetTester t) => t.state<RulerState>(k('r')).pos;

/// Slides the scale by [dx] points with a slow finger (no flick). The first few points only tell the phone it is a
/// drag, so they are spent before the measured move; returns where the scale was when that began.
Future<double> slide(WidgetTester t, double dx) async {
  final g = await t.startGesture(t.getCenter(k('r')));
  await g.moveBy(Offset(dx.sign * 30, 0));
  await t.pump(const Duration(milliseconds: 300));
  final from = pos(t);
  for (var i = 0; i < 8; i++) {
    await g.moveBy(Offset(dx / 8, 0));
    await t.pump(const Duration(milliseconds: 100));
  }
  await t.pump(const Duration(milliseconds: 400));
  await g.up();
  await t.pump();
  return from;
}

void main() {
  group('the straight scale', () {
    testWidgets('it is as wide as the page and 96 pt high', (t) async {
      await put(t, RulerShape.flat);
      final r = t.getRect(k('r'));
      expect(r.width, 393);
      expect(r.height, 96);
    });

    testWidgets('sliding it left raises the value, one report a step, and it rests on a whole step', (t) async {
      final got = await put(t, RulerShape.flat);
      final from = await slide(t, -64); // 6.4 steps of 10 pt
      await settle(t);
      final to = (from + 6.4).round();
      expect(pos(t), to);
      expect(got.last, to);
      expect(got, [for (var v = 51; v <= to; v++) v], reason: 'every step on the way is reported once, like a wheel');
    });

    testWidgets('it stops at its ends', (t) async {
      final got = await put(t, RulerShape.flat, min: 40, max: 55, value: 50);
      await t.drag(k('r'), const Offset(-300, 0));
      await settle(t);
      expect(got.last, 55);
      expect(pos(t), 55, reason: 'it gives a little past the end and comes back');
      await t.drag(k('r'), const Offset(380, 0));
      await settle(t);
      expect(got.last, 40);
      expect(pos(t), 40);
    });

    testWidgets('a tap beside the mark moves one step that way', (t) async {
      final got = await put(t, RulerShape.flat);
      final r = t.getRect(k('r'));
      await t.tapAt(r.center + const Offset(80, 0));
      await settle(t);
      expect(got, [51]);
      await t.tapAt(r.center + const Offset(-80, 0));
      await settle(t);
      expect(got, [51, 50]);
      await t.tapAt(r.center);
      await settle(t);
      expect(got, [51, 50], reason: 'a tap on the mark changes nothing');
    });

    testWidgets('when its owner changes the value it goes there', (t) async {
      await put(t, RulerShape.flat, value: 50);
      await put(t, RulerShape.flat, value: 70);
      await settle(t);
      expect(pos(t), 70);
    });
  });

  group('the sliding arc (a clock time)', () {
    testWidgets('it goes round: one step past the last value is the first', (t) async {
      final got = await put(t, RulerShape.arcSlide, min: 0, max: 95, value: 94, loop: true, gap: 2.4);
      final sem = t.ensureSemantics();
      final o = t.getSemantics(k('r')).owner!, id = t.getSemantics(k('r')).id;
      o.performAction(id, SemanticsAction.increase);
      await settle(t);
      o.performAction(id, SemanticsAction.increase);
      await settle(t);
      expect(got, [95, 0]);
      o.performAction(id, SemanticsAction.decrease);
      await settle(t);
      expect(got, [95, 0, 95]);
      sem.dispose();
    });

    testWidgets('sliding it moves by the arc: 2.4° a step on a circle of 336 pt', (t) async {
      final got = await put(t, RulerShape.arcSlide, min: 0, max: 95, value: 80, loop: true, gap: 2.4);
      final from = await slide(t, -70); // 70 pt is 11.94° of the circle, 4.97 steps
      await settle(t);
      expect(got.last, (from + 4.97).round());
      expect(got.last, greaterThan(80));
      expect(t.getRect(k('r')).height, 150);
    });
  });

  group('the sliding arc with ends and closed values (how long, 0.286.0)', () {
    // Tengbo, 2026-12-21: "那个选择 断食多少小时滑动那个弧尺的动画 最好和几点不吃饭一样 保持一致性"
    const open = [10, 11, 12, 13, 14, 15, 16, 18, 20];

    testWidgets('it slides under the still mark like the clock time, an hour 9.6° apart, and rests on an open value', (t) async {
      final got = await put(t, RulerShape.arcSlide, min: 10, max: 20, value: 13, allowed: open, gap: 9.6);
      final from = await slide(t, -112.6); // 19.2° of the circle: two hours
      await settle(t);
      expect(got.last, (from + 2).round(), reason: 'two hours further');
      expect(got.last, greaterThan(13));
      expect(pos(t), got.last, reason: 'it rests on the value');
      expect(t.getRect(k('r')).height, 150);
    });

    testWidgets('it passes over the hours that are not open, and never reports them', (t) async {
      final got = await put(t, RulerShape.arcSlide, min: 10, max: 20, value: 16, allowed: open, gap: 9.6);
      await slide(t, -260);
      await settle(t);
      expect(got, isNot(contains(17)));
      expect(got, isNot(contains(19)));
      expect(got.last, 20, reason: 'it stops at its end');
      expect(pos(t), 20);
    });

    testWidgets('a screen reader steps through the open values', (t) async {
      final got = await put(t, RulerShape.arcSlide, min: 10, max: 20, value: 16, allowed: open, gap: 9.6);
      final sem = t.ensureSemantics();
      final n = t.getSemantics(k('r'));
      n.owner!.performAction(n.id, SemanticsAction.increase);
      await settle(t);
      expect(got, [18]);
      expect(pos(t), 18);
      sem.dispose();
    });
  });

  group('the range arc (how long)', () {
    const hours = [10, 11, 12, 13, 14, 15, 16, 18, 20];

    testWidgets('the mark goes to the finger and rests only on the values that are open', (t) async {
      final got = await put(t, RulerShape.arcRange, min: 10, max: 20, value: 13, allowed: hours);
      final r = t.getRect(k('r'));
      await t.tapAt(Offset(r.center.dx, r.top + 40)); // the middle of the range is 15
      await settle(t);
      expect(got, [15]);
      await t.tapAt(Offset(r.right - 30, r.top + 60));
      await settle(t);
      expect(got.last, 20);
      await t.tapAt(Offset(r.left + 30, r.top + 60));
      await settle(t);
      expect(got.last, 10);
      for (final v in got) {
        expect(hours, contains(v));
      }
      expect(r.height, 172);
    });

    testWidgets('a drag across it never reports 17 or 19', (t) async {
      final got = await put(t, RulerShape.arcRange, min: 10, max: 20, value: 13, allowed: hours);
      final r = t.getRect(k('r'));
      final g = await t.startGesture(Offset(r.center.dx - 60, r.top + 50));
      for (var i = 0; i < 20; i++) {
        await g.moveBy(const Offset(12, 0));
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await settle(t);
      expect(got, isNotEmpty);
      expect(got, isNot(contains(17)));
      expect(got, isNot(contains(19)));
      expect(got.last, 20);
    });

    testWidgets('the mark stays under the finger while it slides, and rests on the value when it lifts', (t) async {
      // Tengbo's phone, 2026-12-20 ("这个动画实在是卡到不想用"): the number changed while the mark waited at the end of
      // the arc, because its glide was started again on every move of the finger and never got past its first frame
      final got = await put(t, RulerShape.arcRange, min: 10, max: 20, value: 20, allowed: hours);
      final r = t.getRect(k('r'));
      const radius = 336.0;
      final step = 2 * math.asin((393 / 2 - 30) / radius) / 10; // the whole range between the side margins
      double under(double x) => (15 + math.asin((x - 393 / 2) / radius) / step).clamp(10.0, 20.0);
      var x = r.right - 40;
      final g = await t.startGesture(Offset(x, r.top + 50));
      for (var i = 0; i < 40; i++) {
        await g.moveBy(const Offset(-6, 0));
        x -= 6;
        await t.pump(const Duration(milliseconds: 8)); // a move of the finger on every frame
        if (i < 4) continue; // the first points only tell the phone it is a drag
        expect(pos(t), closeTo(under(x), .02), reason: 'move $i: the mark is under the finger');
        expect(got.last, hours.reduce((a, b) => (a - under(x)).abs() <= (b - under(x)).abs() ? a : b), reason: 'the open value nearest to it');
      }
      expect(pos(t) % 1, isNot(0), reason: 'between two values while the finger is down');
      await g.up();
      await settle(t);
      expect(pos(t), got.last.toDouble(), reason: 'at rest on the value it stands for');
    });

    testWidgets('with Reduce Motion the mark steps from value to value under the finger', (t) async {
      final got = await put(t, RulerShape.arcRange, min: 10, max: 20, value: 20, allowed: hours, reduce: true);
      final r = t.getRect(k('r'));
      final g = await t.startGesture(Offset(r.right - 40, r.top + 50));
      for (var i = 0; i < 30; i++) {
        await g.moveBy(const Offset(-6, 0));
        await t.pump(const Duration(milliseconds: 8));
        if (i > 4) expect(pos(t), got.last.toDouble());
      }
      await g.up();
      await t.pump();
      expect(pos(t), got.last.toDouble());
    });

    testWidgets('a screen reader steps through the open values', (t) async {
      final got = await put(t, RulerShape.arcRange, min: 10, max: 20, value: 16, allowed: hours);
      final sem = t.ensureSemantics();
      final n = t.getSemantics(k('r'));
      expect(n.label, 'ruler');
      expect(n.value, '16 units');
      n.owner!.performAction(n.id, SemanticsAction.increase);
      await settle(t);
      expect(got, [18]);
      expect(t.getSemantics(k('r')).value, '18 units');
      sem.dispose();
    });
  });

  // 0.324.2 (Tengbo's friend, 2026-12-27, in setup: "她点了一下屏幕 弧尺不见了 要到之前一步 然后再重新来一次"): a quick tap reaches
  // the ruler first as a slide that did not happen, and on the first touch the ruler had not measured itself yet, so
  // the scale ran off: the clock's arc to no number at all (it was not drawn again), the hours to the longest fast.
  group('a quick tap as the very first touch', () {
    for (final (name, shape, loop, allowed) in [
      ('the clock time', RulerShape.arcSlide, true, null),
      ('how long, with closed hours', RulerShape.arcSlide, false, <int>[10, 11, 12, 13, 14, 15, 16, 18, 20]),
      ('a weight on the arc', RulerShape.arcSlide, false, null),
      ('the straight scale', RulerShape.flat, false, null),
    ]) {
      testWidgets('$name: a tap on the mark changes nothing and the scale is still drawn', (t) async {
        final got = await put(t, shape, min: loop ? 0 : 10, max: loop ? 95 : 20, value: 13, loop: loop, allowed: allowed, gap: 9.6);
        await t.tapAt(t.getCenter(k('r')));
        await settle(t);
        expect(t.takeException(), isNull);
        expect(pos(t), 13);
        expect(got, isEmpty);
      });

      testWidgets('$name: a tap beside the mark moves one step and no further', (t) async {
        final got = await put(t, shape, min: loop ? 0 : 10, max: loop ? 95 : 20, value: 13, loop: loop, allowed: allowed, gap: 9.6);
        await t.tapAt(t.getCenter(k('r')) + const Offset(80, 0));
        await settle(t);
        expect(t.takeException(), isNull);
        expect(pos(t), 14);
        expect(got, [14]);
      });
    }

    testWidgets('a tap still stops a scale that is gliding, on a whole step', (t) async {
      await put(t, RulerShape.arcSlide, min: 0, max: 95, value: 13, loop: true, gap: 2.4);
      await t.fling(k('r'), const Offset(-120, 0), 1800);
      await t.pump(const Duration(milliseconds: 60));
      await t.tapAt(t.getCenter(k('r')));
      await t.pump(const Duration(milliseconds: 20));
      final at = pos(t);
      await settle(t);
      expect((pos(t) - at).abs(), lessThan(1), reason: 'it comes to rest where it was touched');
      expect(pos(t), pos(t).roundToDouble());
    });
  });

  group('Reduce Motion', () {
    testWidgets('nothing glides: the scale is where the finger left it, on a whole step, at once', (t) async {
      final got = await put(t, RulerShape.flat, reduce: true);
      final from = await slide(t, -64);
      expect(pos(t), (from + 6.4).round());
      expect(got.last, pos(t));
    });
  });
}
