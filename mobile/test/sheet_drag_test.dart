// A sheet goes down with a finger (Tengbo, 2026-12-04, about "Your body now": "I can swipe up but I can't swipe down.
// So please fix that"). Once what is in a sheet is at its top, a drag down moves the whole sheet with the finger; let
// go far enough, or with a flick, and it closes; let go early and it springs back. A wheel inside a sheet keeps its
// own drags. With Reduce Motion nothing follows the finger and a clear swipe down closes the sheet.
import 'package:fasting_app/screens/body_sheet.dart';
import 'package:fasting_app/ui/sheet.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import 'me_test.dart' show k, step;
import 'today_pull_test.dart' show today;

final frame = find.byKey(const ValueKey('sheetFrame'));
// the sheet's own title: Today's card says "Your body now" too since 0.311.0
final title = find.descendant(of: frame, matching: find.text('Your body now'));

/// "Your body now", open over Today five hours into a fast.
Future<void> bodySheet(WidgetTester t) async {
  final s = await today(t);
  nowSheet(t.element(k('todayPull')), s);
  await step(t, 900);
  expect(title, findsOneWidget);
}

/// A plain sheet over an empty page, holding [child].
Future<void> plainSheet(WidgetTester t, Widget child) async {
  await t.binding.setSurfaceSize(const Size(393, 852));
  await t.pumpWidget(CupertinoApp(home: Builder(builder: (c) => GestureDetector(key: const ValueKey('opener'), behavior: HitTestBehavior.opaque, onTap: () => showSheet(c, (_) => child), child: const SizedBox.expand()))));
  await t.tapAt(const Offset(200, 100));
  await step(t, 900);
  expect(frame, findsOneWidget);
}

void main() {
  double top(WidgetTester t) => t.getTopLeft(frame).dy;
  double scrolled(WidgetTester t) => t.state<ScrollableState>(find.descendant(of: frame, matching: find.byType(Scrollable)).first).position.pixels;

  testWidgets('drawn down by its title the sheet follows the finger point for point, and far enough it closes', (t) async {
    await bodySheet(t);
    final top0 = top(t);
    final g = await t.startGesture(Offset(120, top0 + 50));
    await g.moveBy(const Offset(0, 30)); // the first points only tell a drag from a tap
    await t.pump();
    final base = top(t);
    expect(base, greaterThan(top0), reason: 'it has left its place');
    for (var i = 1; i <= 9; i++) {
      await g.moveBy(const Offset(0, 20));
      await t.pump(const Duration(milliseconds: 16));
      expect(top(t) - base, closeTo(20.0 * i, .6), reason: 'move $i: the sheet\'s top goes down with the finger');
    }
    expect(scrolled(t), 0, reason: 'what is in the sheet stays where it was');
    final at = top(t);
    await g.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(top(t), greaterThanOrEqualTo(at), reason: 'it carries on down from where the finger left it');
    await step(t, 900);
    expect(title, findsNothing);
    expect(frame, findsNothing);
  });

  testWidgets('let go early it springs back, and a short flick still closes it', (t) async {
    await bodySheet(t);
    final top0 = top(t);
    var g = await t.startGesture(Offset(120, top0 + 50));
    await g.moveBy(const Offset(0, 30));
    await g.moveBy(const Offset(0, 50));
    await t.pump(const Duration(milliseconds: 16));
    expect(top(t), greaterThan(top0 + 40));
    await g.up();
    await step(t, 900);
    expect(title, findsOneWidget);
    expect(top(t), closeTo(top0, .5), reason: 'back where it was');

    // 15 points every 8 ms is about 1900 points a second
    g = await t.startGesture(Offset(120, top0 + 50), pointer: 7);
    var ms = 0;
    await g.moveBy(const Offset(0, 30), timeStamp: Duration(milliseconds: ms += 8));
    for (var i = 0; i < 4; i++) {
      await g.moveBy(const Offset(0, 15), timeStamp: Duration(milliseconds: ms += 8));
      await t.pump(const Duration(milliseconds: 8));
    }
    expect(top(t) - top0, lessThan(100), reason: 'a short way only');
    await g.up(timeStamp: Duration(milliseconds: ms + 8));
    await step(t, 900);
    expect(title, findsNothing);
  });

  testWidgets('a finger that comes back up brings the sheet back before anything in it scrolls', (t) async {
    await bodySheet(t);
    final top0 = top(t);
    final g = await t.startGesture(Offset(120, top0 + 300));
    await g.moveBy(const Offset(0, 30));
    await g.moveBy(const Offset(0, 100));
    await t.pump(const Duration(milliseconds: 16));
    final low = top(t);
    await g.moveBy(const Offset(0, -60));
    await t.pump(const Duration(milliseconds: 16));
    expect(low - top(t), closeTo(60, .6));
    expect(scrolled(t), 0);
    await g.moveBy(const Offset(0, -100));
    await t.pump(const Duration(milliseconds: 16));
    expect(top(t), closeTo(top0, .6), reason: 'the sheet is back in its place');
    expect(scrolled(t), greaterThan(30), reason: 'and the rest of the way scrolls what is in it');
    await g.up();
    await step(t, 600);
    expect(title, findsOneWidget);
    expect(top(t), closeTo(top0, .5));
  });

  testWidgets('a sheet scrolled down scrolls back to its top first, then goes down with the same finger', (t) async {
    await bodySheet(t);
    final top0 = top(t);
    await t.dragFrom(Offset(200, top0 + 400), const Offset(0, -220));
    await step(t, 600);
    final was = scrolled(t);
    expect(was, greaterThan(100));
    expect(top(t), closeTo(top0, .5));
    final g = await t.startGesture(Offset(200, top0 + 200));
    // the first move is the one that tells a drag down from a tap or a swipe sideways: where the finger rests on
    // something that takes a swipe of its own (the pages of the stages, since 0.314.0) it is spent on that, so the
    // rest is measured from here
    await g.moveBy(const Offset(0, 30));
    await t.pump(const Duration(milliseconds: 16));
    final left = scrolled(t);
    expect(left, greaterThan(100), reason: 'still scrolled: the sheet has not moved yet');
    expect(top(t), closeTo(top0, .5));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(0, 50));
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(scrolled(t), 0);
    expect(top(t) - top0, closeTo(500 - left, 20), reason: 'what was left of the drag after the scroll moved the sheet');
    await g.up();
    await step(t, 900);
    expect(title, findsNothing);
  });

  testWidgets('a short sheet with nothing to scroll goes down with the finger too, and does not go up', (t) async {
    await plainSheet(t, const SizedBox(height: 240, child: Center(child: Text('Short'))));
    final top0 = top(t);
    var g = await t.startGesture(Offset(200, top0 + 120));
    await g.moveBy(const Offset(0, -30));
    await g.moveBy(const Offset(0, -80));
    await t.pump(const Duration(milliseconds: 16));
    expect(top(t), closeTo(top0, .5), reason: 'up is not a way a sheet goes');
    await g.up();
    await step(t, 300);
    g = await t.startGesture(Offset(200, top0 + 120));
    await g.moveBy(const Offset(0, 30));
    await g.moveBy(const Offset(0, 160));
    await t.pump(const Duration(milliseconds: 16));
    expect(top(t) - top0, greaterThan(150));
    await g.up();
    await step(t, 900);
    expect(frame, findsNothing);
  });

  testWidgets('Reduce Motion: the sheet does not follow the finger; a clear swipe down closes it, a small one does not', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await bodySheet(t);
    final top0 = top(t);
    var g = await t.startGesture(Offset(120, top0 + 50));
    await g.moveBy(const Offset(0, 30));
    await g.moveBy(const Offset(0, 10));
    await t.pump(const Duration(milliseconds: 16));
    expect(top(t), closeTo(top0, .5), reason: 'nothing moves under the finger');
    await g.up();
    await step(t, 600);
    expect(title, findsOneWidget, reason: 'too small a swipe to mean it');

    g = await t.startGesture(Offset(120, top0 + 50));
    await g.moveBy(const Offset(0, 30));
    await g.moveBy(const Offset(0, 90));
    await t.pump(const Duration(milliseconds: 16));
    expect(top(t), closeTo(top0, .5));
    await g.up();
    await step(t, 900);
    expect(title, findsNothing);
    expect(frame, findsNothing);
  });

  testWidgets('a wheel in a sheet turns under the finger and the sheet stays where it is', (t) async {
    final wheel = FixedExtentScrollController(initialItem: 6);
    addTearDown(wheel.dispose);
    await plainSheet(
      t,
      SizedBox(
        height: 220,
        child: ListWheelScrollView(controller: wheel, itemExtent: 40, physics: const FixedExtentScrollPhysics(), children: [for (var i = 0; i < 12; i++) Center(child: Text('Row $i'))]),
      ),
    );
    final top0 = top(t);
    final g = await t.startGesture(t.getCenter(find.byType(ListWheelScrollView)));
    await g.moveBy(const Offset(0, 30));
    await g.moveBy(const Offset(0, 120));
    await t.pump(const Duration(milliseconds: 16));
    expect(top(t), closeTo(top0, .5));
    await g.up();
    await step(t, 900);
    expect(wheel.selectedItem, lessThan(6), reason: 'the wheel turned');
    expect(frame, findsOneWidget);
    expect(top(t), closeTo(top0, .5));
    // the scrim still closes it
    await t.tapAt(const Offset(200, 40));
    await step(t, 900);
    expect(frame, findsNothing);
  });
}
