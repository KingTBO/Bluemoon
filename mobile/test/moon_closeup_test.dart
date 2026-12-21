// The moon's close-up on Today at night (Tengbo picked it on 2026-12-02, after Apple's Astronomy wallpaper): a tap grows
// the moon past the edges of the screen, the time stays in view, a drag turns the Moon. This checks every frame of it.
import 'package:fasting_app/ui/l10n.dart';
import 'package:fasting_app/ui/moon_closeup.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:fasting_app/ui/sky.dart';
import 'package:fasting_app/ui/today_parts.dart' show Glass;
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import 'me_test.dart' show openMe, k;
import 'setup_test.dart' show step;

const info = MoonInfo(pill: 'Night · 5 h in · 31%', cap: 'Time left', time: '10:59:38', spoken: '10 hours 59 minutes');
const infoZh = MoonInfo(pill: '夜晚 · 已 5 小时 · 31%', cap: '还剩', time: '10:59:38', spoken: '10 小时 59 分');

/// Today's moon alone on a night sky, where Today puts it, with the close-up's words in [say].
Future<ValueNotifier<MoonInfo?>> moon(
  WidgetTester t, {
  Size size = const Size(393, 852),
  bool zh = false,
  bool reduce = false,
  double p = .31,
  bool wane = false,
  MoonInfo? say = info,
  double amt = 1,
  SkyTheme sky = SkyTheme.night,
  bool ink = false,
  double text = 1,
}) async {
  MoonCloseUp.reset();
  Orb.flat = false;
  await t.binding.setSurfaceSize(size);
  addTearDown(() => t.binding.setSurfaceSize(null));
  // the shader and the Moon's surface are read from the bundle for real; without them a tap opens nothing
  final a = await t.runAsync(OrbAssets.load);
  expect(a, isNotNull, reason: 'the moon shader and NASA\'s map load from the bundle');
  expect(a!.sun, isNotNull, reason: 'and NASA\'s map of the Sun, which Today\'s small sun is drawn from');
  final n = ValueNotifier<MoonInfo?>(say);
  addTearDown(n.dispose);
  await t.pumpWidget(
    Lang(
      zh: zh,
      child: MediaQuery(
        data: MediaQueryData(size: size, padding: const EdgeInsets.only(top: 59, bottom: 34), disableAnimations: reduce, textScaler: TextScaler.linear(text)),
        child: CupertinoApp(
          home: SkyScope(
            c: sky,
            child: Align(
              alignment: const Alignment(0, -.55),
              child: Orb(key: const ValueKey('orb'), p: p, wane: wane, moon: amt, night: sky.dark, full: false, boost: 0, label: 'Fast progress: 31%', closeUp: n, ink: ink),
            ),
          ),
        ),
      ),
    ),
  );
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await t.pump();
  await t.pump(const Duration(milliseconds: 600));
  return n;
}

({Offset c, double r}) disc() => MoonCloseUp.lastDisc!;
bool orbShown(WidgetTester t) => t.widget<Opacity>(find.descendant(of: k('orb'), matching: find.byType(Opacity))).opacity == 1;
double wordsShown(WidgetTester t) => t.widget<Opacity>(find.ancestor(of: k('moonPill'), matching: find.byType(Opacity)).first).opacity;

void main() {
  setUp(() => Orb.flat = false);

  testWidgets('a tap grows the moon out of its place on every frame, past the edges of the screen, and a tap brings it back', (t) async {
    await moon(t);
    final home = t.getRect(k('orb')), r0 = home.width * 84 / 236;
    expect(k('moonCloseUp'), findsNothing);
    await t.tap(k('orb'));
    await t.pump();
    expect(k('moonCloseUp'), findsOneWidget);
    expect((disc().c - home.center).distance, lessThan(.5), reason: 'the first frame: the large moon is exactly where Today\'s moon is');
    expect(disc().r, closeTo(r0, .5), reason: 'and exactly its size, so nothing jumps');
    await t.pump(const Duration(milliseconds: 16));
    expect(orbShown(t), isFalse, reason: 'Today\'s own moon steps aside: there is only ever one moon');

    var last = disc().r, frames = 0;
    for (var i = 0; i < 120; i++) {
      await t.pump(const Duration(milliseconds: 16));
      final now = disc().r;
      expect(now, greaterThanOrEqualTo(last - .01), reason: 'frame $i: the moon only grows');
      if (now < 380) {
        expect(now - last, greaterThan(0), reason: 'frame $i: and it grows on every frame');
        frames++;
      }
      expect(now - last, lessThan(60), reason: 'frame $i: never a jump');
      last = now;
    }
    expect(frames, inInclusiveRange(12, 60), reason: 'about a third of a second to most of the way: $frames frames');
    expect(disc().r, closeTo(393, .5), reason: 'the disc ends as wide as twice the screen');
    expect(disc().c.dx - disc().r, lessThan(0), reason: 'its dark side runs off the left edge');
    expect(disc().c.dx + disc().r, greaterThan(393), reason: 'and its lit side off the right');
    expect(wordsShown(t), 1);
    expect(find.text('Night · 5 h in · 31%'), findsOneWidget);
    expect(find.text('Time left'), findsOneWidget);
    expect(find.text('10:59:38'), findsOneWidget, reason: 'the time stays in view');
    expect(find.text('Drag to turn the Moon'), findsOneWidget);

    // back: a tap anywhere. The words go first, the moon shrinks on every frame into the place it came from
    await t.tapAt(const Offset(120, 420));
    await t.pump();
    last = disc().r;
    for (var i = 0; i < 120 && k('moonCloseUp').evaluate().isNotEmpty; i++) {
      await t.pump(const Duration(milliseconds: 16));
      if (k('moonCloseUp').evaluate().isEmpty) break;
      final now = disc().r;
      expect(now, lessThanOrEqualTo(last + .01), reason: 'frame $i: the moon only shrinks');
      if (now < 190) expect(wordsShown(t), lessThan(.05), reason: 'frame $i: the words are gone before the moon is small');
      last = now;
    }
    await t.pump(const Duration(milliseconds: 50));
    expect(k('moonCloseUp'), findsNothing, reason: 'the close-up is gone');
    expect(last, closeTo(r0, 1), reason: 'the last frame was the moon at its own size');
    expect((disc().c - home.center).distance, lessThan(1), reason: 'in its own place');
    expect(orbShown(t), isTrue, reason: 'and Today\'s moon is back');
  });

  testWidgets('轻伴\'s season: the ink painting turns into the real Moon as it grows, and back as it shrinks', (t) async {
    // Tengbo picked "甲 下拉时画变成真月" (2026-12-11): Today keeps the ink-wash moon and 金乌 sun, the close-up stays the real
    // Moon and Sun, and the way between them is the cross-fade, so nothing jumps between the two looks
    await moon(t, ink: true);
    await t.tap(k('orb'));
    await t.pump();
    expect(MoonCloseUp.lastInk, 1, reason: 'the first frame is Today\'s own painting');
    var last = MoonCloseUp.lastInk, fading = 0;
    for (var i = 0; i < 120; i++) {
      await t.pump(const Duration(milliseconds: 16));
      final now = MoonCloseUp.lastInk;
      expect(now, lessThanOrEqualTo(last + 1e-9), reason: 'frame $i: the ink only goes out on the way up');
      if (now > 0 && now < 1) fading++;
      last = now;
    }
    expect(MoonCloseUp.lastInk, 0, reason: 'the large moon is the real Moon');
    expect(fading, greaterThanOrEqualTo(4), reason: 'and the ink went out over several frames, not in one step: $fading');

    await t.tapAt(const Offset(120, 420));
    await t.pump();
    last = MoonCloseUp.lastInk;
    for (var i = 0; i < 120 && k('moonCloseUp').evaluate().isNotEmpty; i++) {
      await t.pump(const Duration(milliseconds: 16));
      if (k('moonCloseUp').evaluate().isEmpty) break;
      final now = MoonCloseUp.lastInk;
      expect(now, greaterThanOrEqualTo(last - 1e-9), reason: 'frame $i: the ink only comes back on the way down');
      last = now;
    }
    expect(last, 1, reason: 'the last frame was the painting again, as Today shows it');

    // Bluemoon and 轻伴 outside the season: never any ink
    await t.pumpWidget(const SizedBox());
    await moon(t);
    await t.tap(k('orb'));
    await t.pump();
    expect(MoonCloseUp.lastInk, 0);
    await t.pump(const Duration(seconds: 1));
    expect(MoonCloseUp.lastInk, 0);
  });

  testWidgets('a tap while it is still growing turns it round from where it is, and the close button closes it', (t) async {
    await moon(t);
    await t.tap(k('orb'));
    await t.pump();
    for (var i = 0; i < 9; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    final mid = disc().r;
    expect(mid, inExclusiveRange(100, 380), reason: 'part of the way: $mid');
    await t.tapAt(const Offset(200, 500));
    await t.pump();
    expect(disc().r, closeTo(mid, 1), reason: 'the tap itself moves nothing');
    await t.pump(const Duration(milliseconds: 16));
    expect((disc().r - mid).abs(), lessThan(30), reason: 'it turns round without a jump, still carrying its speed');
    await step(t, 900);
    expect(k('moonCloseUp'), findsNothing);
    expect(orbShown(t), isTrue);

    await t.tap(k('orb'));
    await step(t, 1200);
    expect(disc().r, closeTo(393, .5));
    await t.tap(k('moonClose'));
    await step(t, 900);
    expect(k('moonCloseUp'), findsNothing);
    expect(orbShown(t), isTrue);
  });

  testWidgets('a drag turns the Moon under the finger, it gives less and less past its limit, and comes back when let go', (t) async {
    await moon(t);
    await t.tap(k('orb'));
    await step(t, 1200);
    final r = disc().r;
    final g = await t.startGesture(const Offset(300, 400));
    await g.moveBy(const Offset(-30, 0)); // the swipe is recognised within these
    await t.pump(const Duration(milliseconds: 16));
    final a0 = MoonCloseUp.lastTurn;
    for (var i = 1; i <= 8; i++) {
      await g.moveBy(const Offset(-10, 5));
      await t.pump(const Duration(milliseconds: 16));
      expect(MoonCloseUp.lastTurn.dx - a0.dx, closeTo(10 * i / r, .0005), reason: 'move $i: the surface goes with the finger, left');
      expect(MoonCloseUp.lastTurn.dy - a0.dy, closeTo(-5 * i / r, .0005), reason: 'move $i: and down');
    }
    expect(disc().r, closeTo(r, .01), reason: 'the moon itself stays where it is');
    await t.pump(const Duration(milliseconds: 400));
    expect(wordsShown(t), 1);
    expect(
      t.widget<AnimatedOpacity>(find.ancestor(of: k('moonHint'), matching: find.byType(AnimatedOpacity))).opacity,
      0,
      reason: 'the hint goes once the Moon was turned',
    );

    // far past the limit of one radian: it still follows, less and less
    var before = MoonCloseUp.lastTurn.dx;
    final steps = <double>[];
    for (var i = 0; i < 30; i++) {
      await g.moveBy(const Offset(-20, 0));
      await t.pump(const Duration(milliseconds: 16));
      steps.add(MoonCloseUp.lastTurn.dx - before);
      before = MoonCloseUp.lastTurn.dx;
    }
    expect(MoonCloseUp.lastTurn.dx, greaterThan(1));
    expect(MoonCloseUp.lastTurn.dx, lessThan(1.5), reason: 'the far side never comes round');
    expect(steps.last, lessThan(steps.first * .5), reason: 'past the limit each move turns it less');
    expect(steps.last, greaterThan(0), reason: 'but it never stops dead');
    await g.up();
    await step(t, 1500);
    expect(MoonCloseUp.lastTurn.dx, closeTo(1, .005), reason: 'let go, it settles on its limit');

    // closing turns it back to the face Today shows
    await t.tap(k('moonClose'));
    await step(t, 900);
    expect(MoonCloseUp.lastTurn.distance, lessThan(.01));
  });

  testWidgets('the words follow Today, and the close-up leaves by itself when there is nothing to show', (t) async {
    final n = await moon(t);
    await t.tap(k('orb'));
    await step(t, 1200);
    n.value = const MoonInfo(pill: 'Night · 5 h in · 31%', cap: 'Time left', time: '10:59:37', spoken: '10 hours 59 minutes');
    await t.pump();
    expect(find.text('10:59:37'), findsOneWidget, reason: 'the time counts on');
    expect(t.getSemantics(find.text('10:59:37')).label, 'Time left, 10 hours 59 minutes');
    n.value = null; // the fast ended, or the sun came up
    await step(t, 900);
    expect(k('moonCloseUp'), findsNothing);
    expect(orbShown(t), isTrue);
    // and now a tap opens nothing
    await t.tap(k('orb'));
    await step(t, 300);
    expect(k('moonCloseUp'), findsNothing);
  });

  testWidgets('the system back gesture closes it', (t) async {
    await moon(t);
    await t.tap(k('orb'));
    await step(t, 1200);
    await t.binding.handlePopRoute();
    await step(t, 900);
    expect(k('moonCloseUp'), findsNothing);
    expect(orbShown(t), isTrue);
  });

  testWidgets('Reduce Motion: nothing grows; the close-up fades in where it is and fades out', (t) async {
    await moon(t, reduce: true);
    await t.tap(k('orb'));
    await t.pump();
    final fade = t.widget<FadeTransition>(find.ancestor(of: k('moonCloseUp'), matching: find.byType(FadeTransition)).first).opacity;
    expect(fade.value, 0);
    await t.pump(const Duration(milliseconds: 16));
    expect(fade.value, inExclusiveRange(0, .2));
    expect(disc().r, closeTo(393, .5), reason: 'already at its full size on the first frame it can be seen');
    await t.pump(const Duration(milliseconds: 90));
    expect(fade.value, inExclusiveRange(.2, .8));
    expect(disc().r, closeTo(393, .5));
    await step(t, 400);
    expect(fade.value, 1);
    expect(orbShown(t), isFalse);
    await t.tap(k('moonClose'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(disc().r, closeTo(393, .5), reason: 'it does not shrink either');
    await step(t, 400);
    expect(k('moonCloseUp'), findsNothing);
    expect(orbShown(t), isTrue);
  });

  test('the light fills the screen as far as the moon is lit; a thin moon shows all the light it has, up to half', () {
    for (final size in const [Size(360, 640), Size(393, 852), Size(430, 932), Size(820, 1180)]) {
      for (final wane in [false, true]) {
        for (var p = 0.0; p <= 1.0; p += .05) {
          final d = moonDisc(1, const Offset(200, 250), 80, size, p, wane);
          expect(d.r, closeTo(size.width < size.height * .5 ? size.width : size.height * .5, .01));
          // the light's edge crosses the disc's middle line at (1 - 2p) radii toward the lit side
          final edge = d.c.dx + (wane ? -1 : 1) * (1 - 2 * p) * d.r;
          // the light lies to the right during a fast, to the left in the eating window
          final lit = (wane ? edge : size.width - edge) / d.r, share = p > .5 ? p : (2 * p < .5 ? 2 * p : .5);
          expect(lit, closeTo(size.width / d.r / 2 + share - .5, .0001), reason: '$size p=$p wane=$wane: the light takes $lit of the width');
          if (d.r == size.width && p >= .5) expect(lit, closeTo(p, .0001), reason: 'on a phone, a moon $p lit shows $p light');
          // and a thin moon's lit band is all on the screen, out to its rim
          if (d.r == size.width && p <= .25) expect(lit, closeTo(2 * p, .0001));
          expect(d.c.dy, closeTo(size.height * .44, .01));
        }
      }
      // on the way there, the size grows by the same factor in equal steps and the centre keeps pace with it
      final a = moonDisc(.25, const Offset(200, 250), 80, size, .3, false),
          b = moonDisc(.5, const Offset(200, 250), 80, size, .3, false),
          c = moonDisc(.75, const Offset(200, 250), 80, size, .3, false);
      expect(b.r / a.r, closeTo(c.r / b.r, .0001));
      expect(moonDisc(0, const Offset(200, 250), 80, size, .3, false).c, const Offset(200, 250));
      // the sun has no edge of light to show: it sits to the right whatever the fast, so its rim curves down the left
      for (final p in [0.0, .3, 1.0]) {
        final s = moonDisc(1, const Offset(200, 250), 80, size, p, false, 0);
        expect(s.c.dx, closeTo(size.width / 2 + .36 * s.r, .01));
        expect(s.c.dx - s.r, inInclusiveRange(-size.width * .2, size.width * .1), reason: '$size: the sun\'s rim at its middle');
        expect(s.c.dx + s.r, greaterThan(size.width), reason: 'and it fills the right of the screen');
      }
    }
  });

  for (final zh in [false, true]) {
    for (final size in const [Size(360, 640), Size(430, 932)]) {
      testWidgets('everything fits and lines up at ${size.width.round()} wide${zh ? ', 中文' : ''}', (t) async {
        await moon(t, size: size, zh: zh, say: zh ? infoZh : info);
        await t.tap(k('orb'));
        await step(t, 1200);
        expect(t.takeException(), isNull);
        final pill = t.getRect(k('moonPill')), close = t.getRect(k('moonClose')), cap = t.getRect(k('moonCap')), time = t.getRect(k('moonTime')), hint = t.getRect(k('moonHint'));
        expect(pill.left, 16, reason: 'the pill on Today\'s left margin');
        expect(close.right, size.width - 16, reason: 'the close button on Today\'s right margin');
        expect(pill.top, 63, reason: 'under the status bar, where Today\'s own pills are');
        expect(pill.height, 44);
        // (the test font is as wide as it is tall, so the words only leave room at the wider size)
        if (size.width > 400) expect(pill.width, lessThan(size.width - 16 - 12 - 44 - 16), reason: 'as wide as its words, not the whole row');
        expect(close.size, const Size(44, 44), reason: 'a full touch target');
        expect(close.center.dy, pill.center.dy);
        expect(pill.right, lessThanOrEqualTo(close.left - 12));
        expect(cap.center.dx, closeTo(size.width / 2, .5));
        expect(time.center.dx, closeTo(size.width / 2, .5));
        expect(hint.center.dx, closeTo(size.width / 2, .5));
        expect(cap.bottom, lessThanOrEqualTo(time.top));
        expect(time.bottom, lessThanOrEqualTo(hint.top));
        expect(hint.bottom, lessThanOrEqualTo(size.height - 34 - 16), reason: 'clear of the home indicator');
        expect(find.text(zh ? '拖动月亮，转着看' : 'Drag to turn the Moon'), findsOneWidget);
        expect(t.getSemantics(k('moonClose')).label, zh ? '关闭' : 'Close');
      });
    }
  }

  // Tengbo, 2026-12-03: "instead of tap on the moon, users pull to increase the full size of the moon"
  testWidgets('a finger pulls the moon out by its lower edge: the edge goes as far as the finger, and letting go decides', (t) async {
    await moon(t);
    final orb = t.state<OrbState>(k('orb'));
    double edge() => disc().c.dy + disc().r;

    // a short pull, let go early: it goes back into its place
    expect(orb.pullOpen(), isTrue);
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(k('moonCloseUp'), findsOneWidget);
    final e0 = edge(), r0 = disc().r;
    expect(orbShown(t), isFalse, reason: 'one moon only');
    var last = r0;
    for (var dy = 10.0; dy <= 100; dy += 10) {
      MoonCloseUp.pull(dy);
      await t.pump(const Duration(milliseconds: 16));
      expect(edge() - e0, closeTo(dy, .5), reason: 'pulled $dy: the lower edge is under the finger');
      expect(disc().r, greaterThan(last), reason: 'pulled $dy: it grows');
      last = disc().r;
    }
    MoonCloseUp.release(0);
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(disc().r, lessThan(last), reason: 'let go before ${MoonCloseUp.commit}: on its way back');
    expect(disc().r, greaterThan(last - 30), reason: 'from where it was, with no jump');
    await step(t, 900);
    expect(k('moonCloseUp'), findsNothing);
    expect(orbShown(t), isTrue);

    // a long pull: all the way under the finger, then it carries on by itself
    expect(orb.pullOpen(), isTrue);
    await t.pump();
    for (var dy = 20.0; dy <= 200; dy += 20) {
      MoonCloseUp.pull(dy);
      await t.pump(const Duration(milliseconds: 16));
      expect(edge() - e0, closeTo(dy, .5), reason: 'pulled $dy');
    }
    final at = disc().r;
    MoonCloseUp.release(600);
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(disc().r, greaterThan(at), reason: 'it carries on at the finger\'s speed');
    expect(disc().r, lessThan(at + 40), reason: 'with no jump');
    await step(t, 1200);
    expect(disc().r, closeTo(393, .5));
    expect(wordsShown(t), 1);
    // the finger can go further than the moon can grow
    await t.tap(k('moonClose'));
    await step(t, 900);
    expect(orb.pullOpen(), isTrue);
    await t.pump();
    MoonCloseUp.pull(900);
    await t.pump(const Duration(milliseconds: 16));
    expect(disc().r, closeTo(393, .5), reason: 'never larger than the close-up');
    MoonCloseUp.pull(-50);
    await t.pump(const Duration(milliseconds: 16));
    expect(disc().r, closeTo(r0, .5), reason: 'and never smaller than Today\'s moon');
    MoonCloseUp.release(0);
    await step(t, 600);
    expect(k('moonCloseUp'), findsNothing);

    // a quick flick counts for where it was heading
    expect(orb.pullOpen(), isTrue);
    await t.pump();
    MoonCloseUp.pull(40);
    await t.pump(const Duration(milliseconds: 16));
    MoonCloseUp.release(1500);
    await step(t, 1200);
    expect(disc().r, closeTo(393, .5));
    await t.tap(k('moonClose'));
    await step(t, 900);

    // and a finger that let go before the first frame is not lost
    expect(orb.pullOpen(), isTrue);
    MoonCloseUp.pull(30);
    MoonCloseUp.release(0);
    await step(t, 900);
    expect(k('moonCloseUp'), findsNothing);
    expect(orbShown(t), isTrue);
  });

  testWidgets('in the close-up a swipe up sends the moon back under the finger; sideways and down still turn the Moon', (t) async {
    await moon(t);
    await t.tap(k('orb'));
    await step(t, 1200);
    double edge() => disc().c.dy + disc().r;
    final e1 = edge();

    // a short swipe up, let go early: it stays
    var g = await t.startGesture(const Offset(200, 600));
    await g.moveBy(const Offset(0, -40)); // recognised within these
    await t.pump(const Duration(milliseconds: 16));
    final e = edge();
    for (var i = 1; i <= 6; i++) {
      await g.moveBy(const Offset(2, -10));
      await t.pump(const Duration(milliseconds: 16));
      expect(edge() - e, closeTo(-10.0 * i, .5), reason: 'move $i: the lower edge goes up with the finger');
    }
    expect(MoonCloseUp.lastTurn, Offset.zero, reason: 'the Moon is not turned by it');
    await g.up();
    await step(t, 900);
    expect(k('moonCloseUp'), findsOneWidget);
    expect(edge(), closeTo(e1, .5), reason: 'back in the close-up');

    // down turns the Moon and closes nothing
    g = await t.startGesture(const Offset(200, 300));
    await g.moveBy(const Offset(0, 40));
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(0, 10));
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(disc().r, closeTo(393, .5));
    expect(MoonCloseUp.lastTurn.dy, isNot(0));
    await g.up();
    await step(t, 900);
    expect(k('moonCloseUp'), findsOneWidget);

    // a long swipe up: back to Today
    g = await t.startGesture(const Offset(200, 700));
    await g.moveBy(const Offset(0, -40));
    for (var i = 0; i < 20; i++) {
      await g.moveBy(const Offset(0, -10));
      await t.pump(const Duration(milliseconds: 16));
    }
    final mid = disc().r;
    expect(mid, lessThan(393));
    await g.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(disc().r, lessThan(mid + .5), reason: 'it goes on shrinking from where the finger left it');
    await step(t, 900);
    expect(k('moonCloseUp'), findsNothing);
    expect(orbShown(t), isTrue);
  });

  testWidgets('Reduce Motion: a clear swipe up closes the close-up, and nothing moves under the finger', (t) async {
    await moon(t, reduce: true);
    await t.tap(k('orb'));
    await step(t, 600);
    final g = await t.startGesture(const Offset(200, 600));
    await g.moveBy(const Offset(0, -40));
    for (var i = 0; i < 8; i++) {
      await g.moveBy(const Offset(0, -10));
      await t.pump(const Duration(milliseconds: 16));
      expect(disc().r, closeTo(393, .5));
    }
    await g.up();
    await step(t, 600);
    expect(k('moonCloseUp'), findsNothing);
    expect(orbShown(t), isTrue);
  });

  // Tengbo, 2026-12-03 at sunrise in Oslo: "why can't I tap the moon anymore?" It opens until the disc is all sun
  testWidgets('the moon opens while any of it is left at sunrise, in the dark with white words', (t) async {
    for (final amt in [.6, .05]) {
      await moon(t, amt: amt, sky: SkyTheme.dawn);
      expect(t.getSemantics(k('orb')).hint, amt > .5 ? 'Opens the moon large' : 'Opens the sun large', reason: 'moon $amt');
      await t.tap(k('orb'));
      await t.pump();
      for (var i = 0; i < 90; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(k('moonCloseUp'), findsOneWidget, reason: 'moon $amt');
      expect(disc().r, closeTo(393, 1));
      expect(t.widget<Text>(k('moonTime')).style!.color, const Color(0xFFFFFFFF), reason: 'Today is light at dawn; the close-up is not');
      expect(t.widget<Glass>(k('moonPill')).color, SkyTheme.first.glass);
      await t.tap(k('moonClose'));
      // the sun's surface never rests, so this counts frames
      for (var i = 0; i < 120; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(k('moonCloseUp'), findsNothing);
    }
  });

  // Tengbo, 2026-12-03: "Where is the sun close up?" By day the same tap and the same pull open the Sun
  for (final zh in [false, true]) {
    testWidgets('by day the sun opens large: the real Sun, all of it lit, with its rim down the left${zh ? ', 中文' : ''}', (t) async {
      await moon(
        t,
        amt: 0,
        sky: SkyTheme.day,
        p: .87,
        zh: zh,
        say: zh
            ? const MoonInfo(pill: '白天 · 已 14 小时 · 87%', cap: '还剩', time: '1:59:38', spoken: '1 小时 59 分')
            : const MoonInfo(pill: 'Day · 14 h in · 87%', cap: 'Time left', time: '1:59:38', spoken: '1 hour 59 minutes'),
      );
      expect(t.getSemantics(k('orb')).hint, zh ? '放大看太阳' : 'Opens the sun large');
      final home = t.getRect(k('orb'));
      await t.tap(k('orb'));
      await t.pump();
      expect(k('moonCloseUp'), findsOneWidget);
      expect((disc().c - home.center).distance, lessThan(.5), reason: 'the first frame: the large sun is exactly where Today\'s sun is');
      expect(MoonCloseUp.lastSun, 0, reason: 'and it is drawn from the small map Today uses, so nothing jumps');
      // NASA's map of the Sun is read from the bundle for real
      for (var i = 0; i < 40 && MoonCloseUp.lastSun < 1; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        for (var j = 0; j < 30; j++) {
          await t.pump(const Duration(milliseconds: 16));
        }
      }
      for (var i = 0; i < 90; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(MoonCloseUp.lastSun, 1, reason: 'the fine map of the Sun has taken over');
      expect(disc().r, closeTo(393, 1));
      expect(disc().c.dx - disc().r, inInclusiveRange(-80, 0), reason: 'the rim curves down the left, just past the edge at its middle');
      expect(disc().c.dy, closeTo(852 * .44, 1));
      expect(t.widget<Text>(k('moonHint')).data, zh ? '拖动太阳，转着看' : 'Drag to turn the Sun');
      expect(t.getSemantics(k('moonCloseUp')).label, isNot(contains('moon')));
      expect(find.bySemanticsLabel(zh ? '太阳特写' : 'The sun, close up'), findsOneWidget);
      expect(t.widget<Text>(k('moonTime')).style!.color, const Color(0xFFFFFFFF), reason: 'Today is light by day; the close-up is not');
      expect(t.takeException(), isNull);

      // it turns under the finger like the Moon, and a swipe up sends it back
      await t.drag(k('moonCloseUp'), const Offset(-120, 0));
      await t.pump();
      expect(MoonCloseUp.lastTurn.dx, greaterThan(.2));
      final g = await t.startGesture(const Offset(200, 700));
      await g.moveBy(const Offset(0, -40));
      for (var i = 0; i < 20; i++) {
        await g.moveBy(const Offset(0, -10));
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      for (var i = 0; i < 120; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(k('moonCloseUp'), findsNothing);
      expect(orbShown(t), isTrue, reason: 'Today has its sun back');
    });
  }

  testWidgets('by day a finger pulls the sun out by its lower edge, as it does the moon', (t) async {
    await moon(t, amt: 0, sky: SkyTheme.day, p: .87);
    final orb = t.state<OrbState>(k('orb'));
    expect(orb.pullOpen(), isTrue);
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    final e0 = disc().c.dy + disc().r;
    for (var i = 1; i <= 16; i++) {
      MoonCloseUp.pull(10.0 * i);
      await t.pump(const Duration(milliseconds: 16));
      expect(disc().c.dy + disc().r - e0, closeTo(10.0 * i, .6), reason: 'move $i');
    }
    MoonCloseUp.release(0);
    for (var i = 0; i < 120; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(disc().r, closeTo(393, 1), reason: 'past ${MoonCloseUp.commit}: it carried on to the close-up');
  });

  testWidgets('Reduce Motion: the sun fades in large where it is', (t) async {
    await moon(t, amt: 0, sky: SkyTheme.day, p: .87, reduce: true);
    await t.tap(k('orb'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(disc().r, closeTo(393, 1), reason: 'nothing grows');
    for (var i = 0; i < 40 && MoonCloseUp.lastSun < 1; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 16));
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(MoonCloseUp.lastSun, 1, reason: 'the fine map is read');
  });

  testWidgets('on Today the close-up opens during a fast by night and by day, and says the time Today says', (t) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await openMe(
      t,
      extra: {
        'cur': {'start': now - 5 * 3600000, 'goalH': 16, 'plan': '16'},
      },
    );
    await t.tap(k('tab0'));
    await step(t, 1200);
    final orb = t.widget<Orb>(k('orb'));
    final say = orb.closeUp!.value;
    // moon or sun, whichever is up as this runs
    expect(orb.moon, inInclusiveRange(0, 1));
    expect(say, isNotNull);
    expect(say!.pill, endsWith(' · 5 h in · 31%'));
    expect(say.cap, 'Time left');
    expect(RegExp(r'^1[01]:\d\d:\d\d$').hasMatch(say.time), isTrue, reason: say.time);
  });
}
