// Today's moon rests (0.215.1): once nothing moves but the slow drift of its light, it stops asking for a frame on every
// refresh of the screen and steps the drift four times a second instead. Anything that moves wakes it.
import 'package:fasting_app/ui/orb.dart';
import 'package:fasting_app/ui/sky.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> step(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 16; i++) {
    await t.pump(const Duration(milliseconds: 16));
  }
}

Widget orb(double p, {bool full = false, int boost = 0}) => MediaQuery(
      data: const MediaQueryData(size: Size(393, 852)),
      child: CupertinoApp(
        home: SkyScope(
          c: SkyTheme.night,
          child: Center(child: Orb(key: const ValueKey('orb'), p: p, wane: false, moon: 1, night: true, full: full, boost: boost, label: 'moon')),
        ),
      ),
    );

/// Whether something still asks for a frame on every refresh (the moon's ticker is one of these).
bool ticking() => SchedulerBinding.instance.transientCallbackCount > 0;

void main() {
  testWidgets('the moon rests once it has settled, and wakes when the fast moves it', (t) async {
    await t.runAsync(OrbAssets.load);
    await t.pumpWidget(orb(.3));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await step(t, 600);
    final s = t.state<OrbState>(find.byKey(const ValueKey('orb')));
    expect(s.assets, isNotNull);
    expect(s.shownP, .3);
    expect(ticking(), isFalse, reason: 'at rest: no frame on every refresh');

    // the drift of the light still moves, four times a second
    final lx0 = s.lx;
    await step(t, 3000);
    expect(s.lx, isNot(lx0), reason: 'the light keeps drifting while it rests');
    expect(ticking(), isFalse);

    // a new fast takes the light back: the ticker draws every frame until the moon has eased there
    await t.pumpWidget(orb(0));
    await t.pump(const Duration(milliseconds: 16));
    expect(ticking(), isTrue, reason: 'awake while the light moves');
    await t.pump(const Duration(milliseconds: 16));
    expect(s.shownP, inExclusiveRange(0, .3), reason: 'it eases, it does not jump');
    await step(t, 2500);
    expect(s.shownP, 0);
    expect(ticking(), isFalse, reason: 'and rests again');

    // the goal's bloom wakes it and fades, then it rests
    await t.pumpWidget(orb(1, full: true, boost: 1));
    await t.pump(const Duration(milliseconds: 16));
    expect(ticking(), isTrue);
    expect(s.boost, greaterThan(0));
    await step(t, 4000);
    expect(s.boost, 0);
    expect(ticking(), isFalse);

    // a finger on the moon tilts it, and letting go brings it back
    final g = await t.startGesture(t.getCenter(find.byKey(const ValueKey('orb'))) + const Offset(60, 0));
    await t.pump(const Duration(milliseconds: 16));
    expect(ticking(), isTrue, reason: 'a finger wakes it');
    await step(t, 300);
    expect(s.tiltX, greaterThan(0));
    await g.up();
    await step(t, 1500);
    expect(s.tiltX, 0);
    expect(ticking(), isFalse);

    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a hidden moon (another tab) neither ticks nor steps its drift', (t) async {
    await t.runAsync(OrbAssets.load);
    await t.pumpWidget(TickerMode(enabled: false, child: orb(.5)));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await step(t, 600);
    final s = t.state<OrbState>(find.byKey(const ValueKey('orb')));
    final lx0 = s.lx;
    await step(t, 3000);
    expect(s.lx, lx0, reason: 'nothing is worked out for a page nobody sees');
    expect(ticking(), isFalse);
    await t.pumpWidget(const SizedBox());
  });
}
