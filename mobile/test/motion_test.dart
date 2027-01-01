// The four bugs in Tengbo's screen recording (27 Nov 2026), checked frame by frame:
// Today showing through setup as a page slides, the two-part switch flashing grey, half digits in the rolling number,
// and wheels that stop between two rows instead of on one.
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/screens/setup.dart';
import 'package:fasting_app/ui/roll.dart';
import 'package:fasting_app/ui/sheet.dart';
import 'package:fasting_app/ui/wheel.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import 'setup_test.dart' show fresh, setup, step, tapCta;

/// A wheel is centred when its scroll offset is a whole number of rows.
void centred(WidgetTester t, Finder wheel, double extent, String what) {
  final c = t.state<KeptPickerState>(wheel).controller;
  final rows = c.offset / extent;
  expect((rows - rows.round()).abs(), lessThan(.01), reason: '$what stopped at ${rows.toStringAsFixed(3)} rows');
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 40; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

class _Host extends StatefulWidget {
  final bool looping;
  const _Host({this.looping = false});
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int v = 5, builds = 0;
  void setV(int x) => setState(() => v = x);
  @override
  Widget build(BuildContext context) {
    builds++;
    return CupertinoApp(
      home: Center(
        child: SizedBox(
          height: 180,
          child: KeptPicker(
            key: const ValueKey('w'),
            index: v,
            itemExtent: 36,
            looping: widget.looping,
            // like every wheel in the app: each pick redraws the screen around the wheel
            onSelectedItemChanged: (i) => setState(() => v = i % 24),
            children: [for (var i = 0; i < 24; i++) Center(child: Text('$i'))],
          ),
        ),
      ),
    );
  }
}

void main() {
  for (final looping in [false, true]) {
    testWidgets('a wheel lands on a row after a fling while the screen redraws (looping: $looping)', (t) async {
      await t.pumpWidget(_Host(looping: looping));
      final host = t.state<_HostState>(find.byType(_Host));
      for (final dy in [-130.0, 95.0, -47.0, 300.0]) {
        await t.fling(find.byKey(const ValueKey('w')), Offset(0, dy), 900);
        await settle(t);
        centred(t, find.byKey(const ValueKey('w')), 36, 'fling $dy');
        final c = t.state<KeptPickerState>(find.byKey(const ValueKey('w'))).controller;
        expect(c.selectedItem % 24, host.v, reason: 'the row in the middle is the saved value');
      }
      expect(host.builds, greaterThan(4), reason: 'the screen did redraw during the flings');
    });
  }

  testWidgets('a value changed from outside moves a still wheel to it', (t) async {
    await t.pumpWidget(const _Host());
    final host = t.state<_HostState>(find.byType(_Host));
    host.setV(11);
    await settle(t);
    centred(t, find.byKey(const ValueKey('w')), 36, 'outside change');
    expect(t.state<KeptPickerState>(find.byKey(const ValueKey('w'))).controller.selectedItem, 11);
  });

  // The plan page of the setup before 0.312.0, which is still there behind newSetupAll (core/edition.dart): the new
  // pages ask the time on a ruler (setup_test.dart, qingban_setup_test.dart).
  testWidgets('setup before 0.312.0: the Stop eating at clock settles with the time in the middle', (t) async {
    newSetupAll = false;
    addTearDown(() => newSetupAll = true);
    await fresh(t);
    await tapCta(t, 'Get started');
    await t.tap(find.byKey(const ValueKey('why-lose')));
    await step(t, 600);
    await tapCta(t, 'Continue');
    await step(t, 3500);
    await tapCta(t, 'Not now');
    expect(setup(t).flow[setup(t).step], 'plan');
    await t.ensureVisible(find.byKey(const ValueKey('obStart')));
    await t.tap(find.byKey(const ValueKey('obStart')));
    await step(t, 800);
    for (final k in ['timeWheel24', 'timeWheel60']) {
      final w = find.byKey(ValueKey(k));
      expect(w, findsOneWidget);
      for (final dy in [-110.0, 75.0]) {
        await t.fling(w, Offset(0, dy), 800);
        await settle(t);
        centred(t, w, 36, '$k fling $dy');
      }
    }
    // the saved time is the one in the middle of the wheels
    final h = t.state<KeptPickerState>(find.byKey(const ValueKey('timeWheel24'))).controller.selectedItem % 24;
    final m = t.state<KeptPickerState>(find.byKey(const ValueKey('timeWheel60'))).controller.selectedItem % 60;
    expect(setup(t).ob.start, '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}');
  });

  testWidgets('setup: the page underneath dims but never turns see-through, so Today never shows', (t) async {
    await fresh(t);
    await tapCta(t, 'Get started');
    await t.tap(find.byKey(const ValueKey('why-lose')));
    await step(t, 600);
    // forward, then back, checking every frame of both moves
    for (final go in ['Continue', 'Back']) {
      if (go == 'Continue') {
        await t.tap(find.descendant(of: find.byKey(const ValueKey('obCta')), matching: find.text('Continue')).last);
      } else {
        await t.tap(find.byKey(const ValueKey('obBack')));
      }
      var veiled = 0;
      for (var f = 0; f < 40; f++) {
        await t.pump(const Duration(milliseconds: 16));
        final ops = t.widgetList<Opacity>(find.descendant(of: find.byType(SetupScreen), matching: find.byType(Opacity)));
        for (final o in ops) {
          // the only fades left inside setup are the moon's and a step's own words, never a whole page
          if (o.opacity >= 1) continue;
          final pages = find.descendant(of: find.byWidget(o), matching: find.byWidgetPredicate((w) => w is RepaintBoundary && w.key is GlobalKey));
          expect(pages, findsNothing, reason: '$go frame $f: a whole page at opacity ${o.opacity}');
        }
        if (find.byKey(const ValueKey('veil')).evaluate().isNotEmpty) veiled++;
        expect(find.byKey(const ValueKey('setupFloor')), findsOneWidget, reason: '$go frame $f: the solid floor is there');
      }
      expect(veiled, greaterThan(5), reason: '$go: the page underneath is dimmed while it moves');
      await step(t, 1500);
      expect(find.byKey(const ValueKey('veil')), findsNothing, reason: '$go: no veil left once the move ends');
    }
  });

  testWidgets('the two-part switch slides its thumb and never goes grey', (t) async {
    int? sel = 0;
    late StateSetter set;
    await t.pumpWidget(CupertinoApp(
      home: Center(
        child: SizedBox(
          width: 360,
          child: StatefulBuilder(builder: (c, s) {
            set = s;
            return Seg(labels: const ['New to fasting', 'I’ve fasted before'], selected: sel, onTap: (i) => s(() => sel = i));
          }),
        ),
      ),
    ));
    final thumb = find.byKey(const ValueKey('segThumb'));
    final x0 = t.getRect(thumb).left;
    await t.tap(find.text('I’ve fasted before'));
    final xs = <double>[];
    for (var f = 0; f < 30; f++) {
      await t.pump(const Duration(milliseconds: 16));
      expect(thumb, findsOneWidget, reason: 'one solid thumb the whole way');
      xs.add(t.getRect(thumb).left);
    }
    expect(xs[2], greaterThan(x0), reason: 'the thumb is on its way within two frames');
    for (var i = 1; i < xs.length; i++) {
      expect(xs[i], greaterThanOrEqualTo(xs[i - 1] - .01), reason: 'the thumb only moves forward');
    }
    expect(xs.last, closeTo(x0 + 178, 1), reason: 'it lands on the second half');
    expect(xs.where((x) => x > x0 + 1 && x < x0 + 177).length, greaterThan(5), reason: 'it glides over several frames');
    // a cleared choice shows no thumb, and a first pick lands in place
    set(() => sel = null);
    await t.pump();
    expect(thumb, findsNothing);
    set(() => sel = 0);
    await t.pump();
    expect(t.getRect(thumb).left, closeTo(x0, .5));
  });

  testWidgets('with Reduce Motion the switch thumb moves at once', (t) async {
    int? sel = 0;
    await t.pumpWidget(MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: CupertinoApp(
        home: Center(
          child: SizedBox(
            width: 360,
            child: StatefulBuilder(builder: (c, s) => Seg(labels: const ['A', 'B'], selected: sel, onTap: (i) => s(() => sel = i))),
          ),
        ),
      ),
    ));
    final thumb = find.byKey(const ValueKey('segThumb'));
    final x0 = t.getRect(thumb).left;
    await t.tap(find.text('B'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(t.getRect(thumb).left, closeTo(x0 + 178, 1));
  });

  testWidgets('the rolling number fades half digits at the window edges', (t) async {
    var play = 0;
    late StateSetter set;
    await t.pumpWidget(CupertinoApp(
      home: Center(
        child: StatefulBuilder(builder: (c, s) {
          set = s;
          return Roll(text: '16', play: play, style: const TextStyle(fontSize: 72, height: 1.05));
        }),
      ),
    ));
    set(() => play++);
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byType(ShaderMask), findsNWidgets(2), reason: 'each rolling digit is masked');
    await t.pump(const Duration(milliseconds: 1500));
    expect(find.byType(ShaderMask), findsNothing, reason: 'the resting number is plain text');
    expect(find.text('16'), findsOneWidget);
  });
}
