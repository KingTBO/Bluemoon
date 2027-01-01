// Swiping left and right between Today, Days, Friends and Me (Tengbo, 2026-12-02: a friend found the app looked like a
// fixed page with nothing to touch). The pages lie side by side and follow the finger; this checks every frame of it.
import 'dart:convert';

import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/screens/days.dart';
import 'package:fasting_app/screens/friends.dart';
import 'package:fasting_app/screens/me.dart';
import 'package:fasting_app/screens/today.dart';
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'days_test.dart' show openDays;
import 'friends_ui_test.dart' show FakeFriends, openFriends, settle;
import 'me_test.dart' show openMe, k;
import 'setup_test.dart' show step;

const wide = 412.0;

/// Where a page's left edge is drawn (0 when it fills the screen), or null while it is off screen.
double? left(WidgetTester t, Type page) {
  final f = find.byType(page);
  return f.evaluate().isEmpty ? null : t.getRect(f).left;
}

/// A finger down at [from], moved sideways in [steps] moves of [dx] each with a frame after every move. Returns the
/// gesture still down, and what [watch] read after each move.
Future<(TestGesture, List<double?>)> drag(WidgetTester t, Offset from, double dx, int steps, double? Function() watch) async {
  final g = await t.startGesture(from);
  final seen = <double?>[];
  for (var i = 0; i < steps; i++) {
    await g.moveBy(Offset(dx, 0), timeStamp: Duration(milliseconds: 16 * (i + 1)));
    await t.pump(const Duration(milliseconds: 16));
    seen.add(watch());
  }
  return (g, seen);
}

Future<void> toToday(WidgetTester t) async {
  await t.tap(k('tab0'));
  await step(t, 600);
}

void main() {
  setUp(() => Orb.flat = false);
  tearDown(() => Cloud.client = http.Client.new);

  testWidgets('the pages follow the finger on every frame, side by side, and the next tab lands on a spring', (t) async {
    await openMe(t);
    await toToday(t);
    expect(left(t, TodayScreen), 0);
    expect(left(t, DaysScreen), isNull, reason: 'Days is not drawn until a finger brings it in');

    // 26 moves of 10 points to the left: once the swipe is known (18 points), every frame moves both pages 10 points
    final (g, seen) = await drag(t, const Offset(300, 420), -10, 26, () => left(t, TodayScreen));
    final moving = seen.skipWhile((x) => x == 0).toList();
    expect(moving.length, greaterThanOrEqualTo(22), reason: 'the page starts moving within the first frames');
    for (var i = 1; i < moving.length; i++) {
      expect(moving[i - 1]! - moving[i]!, closeTo(10, .01), reason: 'frame $i: Today moved exactly as far as the finger');
    }
    expect(left(t, DaysScreen)! - left(t, TodayScreen)!, closeTo(wide, .01), reason: 'Days comes in right beside Today, no gap, no overlap');
    expect(t.widget<Semantics>(find.ancestor(of: k('tab1'), matching: find.byType(Semantics)).first).properties.selected, isTrue,
        reason: 'past half way the bar already shows Days as chosen');

    // let go: no jump on the frame after the finger lifts, then it glides on, every frame, and stops exactly in place
    final before = left(t, DaysScreen)!;
    await g.up();
    await t.pump();
    expect((left(t, DaysScreen)! - before).abs(), lessThan(1), reason: 'letting go does not move the page by itself');
    var last = before, frames = 0;
    for (var i = 0; i < 80 && left(t, TodayScreen) != null; i++) {
      await t.pump(const Duration(milliseconds: 16));
      final now = left(t, DaysScreen)!;
      expect(now, lessThanOrEqualTo(last + .01), reason: 'frame $i: Days only moves toward its place');
      if (now > 1) expect(last - now, greaterThan(0), reason: 'frame $i: and it moves on every frame');
      last = now;
      frames++;
    }
    await step(t, 600);
    expect(frames, greaterThan(6), reason: 'the landing is a glide, not a cut');
    expect(left(t, DaysScreen), 0);
    expect(left(t, TodayScreen), isNull, reason: 'Today is put away again once it is off screen');
    await settle(t);
  });

  testWidgets('a short slow drag springs back; a quick flick goes over; a finger can catch a moving page', (t) async {
    await openMe(t);
    await toToday(t);
    final (g, _) = await drag(t, const Offset(300, 420), -6, 14, () => null);
    expect(left(t, TodayScreen)!, lessThan(-40));
    await t.pump(const Duration(milliseconds: 400)); // the finger rests, so it lifts with no speed
    await g.up();
    await step(t, 900);
    expect(left(t, TodayScreen), 0, reason: 'less than half way and no speed: back to Today');
    expect(left(t, DaysScreen), isNull);

    await t.flingFrom(const Offset(300, 420), const Offset(-70, 0), 1400);
    await t.pump(const Duration(milliseconds: 16));
    await t.pump(const Duration(milliseconds: 60));
    final mid = left(t, DaysScreen)!;
    expect(mid, inExclusiveRange(1, wide - 70), reason: 'a flick carries on to Days by its own speed');
    // caught in flight: the page stops under the finger and follows it back
    final (g2, seen) = await drag(t, const Offset(120, 420), 10, 8, () => left(t, DaysScreen));
    expect(seen.last!, greaterThan(mid), reason: 'the caught page follows the finger the other way');
    await g2.up();
    await step(t, 900);
    expect(left(t, DaysScreen) == 0 || left(t, TodayScreen) == 0, isTrue, reason: 'and it always comes to rest on a whole page');
    await settle(t);
  });

  testWidgets('past the first and the last tab the page gives a little and comes back', (t) async {
    await openMe(t);
    await toToday(t);
    final (g, seen) = await drag(t, const Offset(100, 420), 12, 20, () => left(t, TodayScreen));
    final far = seen.last!;
    expect(far, inExclusiveRange(20, 110), reason: 'a 240-point pull moves Today well under half of that');
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i]!, greaterThanOrEqualTo(seen[i - 1]!), reason: 'it gives more the further the finger goes');
    }
    await g.up();
    await step(t, 900);
    expect(left(t, TodayScreen), 0);

    await t.tap(k('tab3'));
    await step(t, 600);
    final (g2, seen2) = await drag(t, const Offset(300, 420), -12, 20, () => left(t, MeScreen));
    expect(seen2.last!, inExclusiveRange(-110, -20));
    await g2.up();
    await step(t, 900);
    expect(left(t, MeScreen), 0);
    expect(k('meScroll'), findsOneWidget);
    await settle(t);
  });

  testWidgets('scrolling a page up and down still works and never moves the tabs', (t) async {
    await openMe(t);
    final g = await t.startGesture(const Offset(200, 600));
    for (var i = 0; i < 20; i++) {
      await g.moveBy(const Offset(1, -12));
      await t.pump(const Duration(milliseconds: 16));
      expect(left(t, MeScreen), 0, reason: 'frame $i: a drag that goes up stays a scroll');
    }
    await g.up();
    await step(t, 900);
    expect(t.state<ScrollableState>(find.descendant(of: k('meScroll'), matching: find.byType(Scrollable)).first).position.pixels, greaterThan(100));
    await settle(t);
  });

  testWidgets('tapping a tab while a swipe is still landing shows that tab at once', (t) async {
    await openMe(t);
    await toToday(t);
    await t.flingFrom(const Offset(300, 420), const Offset(-90, 0), 1600);
    await t.pump(const Duration(milliseconds: 32));
    expect(left(t, DaysScreen), isNot(0));
    await t.tap(k('tab3'));
    await t.pump();
    expect(left(t, MeScreen), 0);
    expect(left(t, DaysScreen), isNull);
    expect(left(t, TodayScreen), isNull);
    await settle(t);
  });

  testWidgets('Friends: a swipe moves between the seven days first, and past today it turns the tab', (t) async {
    final s = await openFriends(t, fake: FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)]), prefs: {'lightly:friends': jsonEncode({'tip': 1})});
    expect(s.friends.view!.wk.day, 6, reason: 'a group opens on today');
    final sky = t.getCenter(k('frSky'));

    // to the left there is no later day: Me comes in beside Friends, under the same finger
    final (g, seen) = await drag(t, sky, -10, 24, () => left(t, MeScreen));
    expect(seen.last, isNotNull, reason: 'Me is on its way in');
    expect(seen.last! - left(t, FriendsScreen)!, closeTo(wide, .01));
    expect(s.friends.view!.wk.day, 6, reason: 'the day did not change');
    await g.up();
    await step(t, 900);
    expect(left(t, MeScreen), 0);

    // back on Friends, to the right there is yesterday: the day changes and the tab stays
    await t.tap(k('tab2'));
    await step(t, 900);
    final (g2, seen2) = await drag(t, sky, 10, 24, () => left(t, FriendsScreen));
    expect(seen2.every((x) => x == 0), isTrue, reason: 'Friends itself stays put while its day slides');
    await g2.up();
    await step(t, 1200);
    expect(s.friends.view!.wk.day, 5);
    expect(left(t, FriendsScreen), 0);
    expect(left(t, DaysScreen), isNull);

    // from the screen's edge a swipe always turns the tab, whatever the day
    final (g3, _) = await drag(t, Offset(6, sky.dy), 10, 30, () => null);
    expect(left(t, DaysScreen), isNotNull, reason: 'an edge swipe brings Days in');
    await g3.up();
    await step(t, 900);
    expect(left(t, DaysScreen), 0);
    await settle(t);
  });

  testWidgets('Friends with two groups: inside a group a swipe right goes back to the cards first, then turns the tab', (t) async {
    // Tengbo, 2026-12-04: with more than one group, a swipe right in a group goes back to the group list; only from
    // there does the next swipe change tabs
    final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6), FakeFriends.g('g2', 'Family', 3, 'member')]);
    final s = await openFriends(t, fake: fake, prefs: {'lightly:friends': jsonEncode({'tip': 1})});
    await t.tap(k('frCard-g1'));
    await step(t, 1500);
    expect(s.friends.view?.id, 'g1');
    final group = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_GroupPage');
    double gx() => t.getRect(group).left;
    final y = t.getCenter(k('frSky')).dy;

    // from the left edge: the group follows the finger to the right, the cards come in beneath, the tab stays
    final (g, seen) = await drag(t, Offset(6, y), 10, 20, gx);
    final moving = seen.skipWhile((x) => x == 0).toList();
    expect(moving.length, greaterThanOrEqualTo(16), reason: 'the group moves with the finger on almost every frame');
    for (var i = 1; i < moving.length; i++) {
      expect(moving[i]! - moving[i - 1]!, closeTo(10, .01), reason: 'one to one with the finger, frame $i');
    }
    expect(k('frCard-g2'), findsOneWidget, reason: 'the cards show beneath the group');
    expect(left(t, FriendsScreen), 0);
    expect(left(t, DaysScreen), isNull, reason: 'no tab comes in');
    await g.up();
    await step(t, 900);
    expect(s.friends.view, isNull, reason: 'back on the cards');
    expect(group, findsNothing);
    expect(left(t, FriendsScreen), 0);
    expect(left(t, DaysScreen), isNull);

    // now the same swipe turns the tab
    final (g2, _) = await drag(t, Offset(6, y), 10, 30, () => null);
    expect(left(t, DaysScreen), isNotNull, reason: 'from the cards the swipe brings Days in');
    await g2.up();
    await step(t, 900);
    expect(left(t, DaysScreen), 0);
    await settle(t);
  });

  testWidgets('Friends with two groups: a short pull springs the group back; past the first day goes back; left stays', (t) async {
    final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6), FakeFriends.g('g2', 'Family', 3, 'member')]);
    final s = await openFriends(t, fake: fake, prefs: {'lightly:friends': jsonEncode({'tip': 1})});
    await t.tap(k('frCard-g1'));
    await step(t, 1500);
    final group = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_GroupPage');
    final sky = t.getCenter(k('frSky'));

    // a short slow pull from the edge: the group comes back
    final (g, _) = await drag(t, Offset(6, sky.dy), 4, 20, () => null);
    await t.pump(const Duration(milliseconds: 300));
    await g.up();
    await step(t, 900);
    expect(s.friends.view?.id, 'g1');
    expect(t.getRect(group).left, 0);
    expect(left(t, DaysScreen), isNull);

    // to the left on today the group just gives a little: Me does not come in
    final (g2, seen2) = await drag(t, sky, -10, 24, () => left(t, MeScreen));
    expect(seen2.every((x) => x == null), isTrue, reason: 'Me never shows from inside a group');
    await g2.up();
    await step(t, 900);
    expect(s.friends.view?.id, 'g1');
    expect(s.friends.view!.wk.day, 6);
    expect(left(t, FriendsScreen), 0);

    // mid-screen to the right is still the day before
    final (g3, _) = await drag(t, sky, 10, 24, () => null);
    await g3.up();
    await step(t, 1200);
    expect(s.friends.view!.wk.day, 5);

    // on the first day a swipe right has no earlier day: it goes back to the cards
    await t.tap(k('frDay0'));
    await step(t, 900);
    final (g4, _) = await drag(t, sky, 10, 30, () => null);
    await g4.up();
    await step(t, 900);
    expect(s.friends.view, isNull);
    expect(left(t, DaysScreen), isNull);
    expect(left(t, FriendsScreen), 0);
    await settle(t);
  });

  testWidgets('Friends with two groups and Reduce Motion: nothing slides, a clear swipe right goes back to the cards', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final fake = FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6), FakeFriends.g('g2', 'Family', 3, 'member')]);
    final s = await openFriends(t, fake: fake, prefs: {'lightly:friends': jsonEncode({'tip': 1})});
    await t.tap(k('frCard-g1'));
    await step(t, 1500);
    final group = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_GroupPage');
    final (g, seen) = await drag(t, Offset(6, t.getCenter(k('frSky')).dy), 10, 20, () => t.getRect(group).left);
    expect(seen.every((x) => x == 0), isTrue, reason: 'the group stays still under the finger');
    await g.up();
    await t.pump();
    expect(s.friends.view, isNull);
    expect(left(t, DaysScreen), isNull);
    await settle(t);
  });

  testWidgets('Days: the calendar turns its months first; on this month a swipe left goes on to the next tab', (t) async {
    await openDays(t);
    final grid = t.getCenter(k('calGrid'));
    final st = t.state<DaysState>(find.byType(DaysScreen));
    final m0 = st.calY * 12 + st.calM;

    final (g, seen) = await drag(t, grid, -10, 24, () => left(t, DaysScreen));
    expect(seen.last!, lessThan(-150), reason: 'no later month: the whole page goes with the finger');
    expect(st.calY * 12 + st.calM, m0);
    await g.up();
    await step(t, 900);
    expect(left(t, DaysScreen), isNull);
    expect(left(t, MeScreen) == 0 || left(t, FriendsScreen) == 0, isTrue, reason: 'the next tab is there');

    await t.tap(k('tab1'));
    await step(t, 900);
    final (g2, seen2) = await drag(t, grid, 10, 24, () => left(t, DaysScreen));
    expect(seen2.every((x) => x == 0), isTrue, reason: 'to the right there is an earlier month, so the page stays');
    await g2.up();
    await step(t, 1200);
    expect(st.calY * 12 + st.calM, m0 - 1);
    expect(left(t, DaysScreen), 0);
    await settle(t);
  });

  testWidgets('without the Friends tab, Days and Me are neighbours', (t) async {
    await openMe(t, extra: {
      'profile': {'fastedBefore': true, 'safety': true, 'care': ['ed']},
    });
    expect(k('tab2'), findsNothing);
    final (g, seen) = await drag(t, const Offset(100, 420), 10, 30, () => left(t, DaysScreen));
    expect(seen.last! - left(t, MeScreen)!, closeTo(-wide, .01), reason: 'Days sits right before Me');
    await g.up();
    await step(t, 900);
    expect(left(t, DaysScreen), 0);
    expect(find.byType(FriendsScreen), findsNothing, reason: 'Friends never shows');
    await settle(t);
  });

  testWidgets('with Reduce Motion nothing slides: a clear swipe changes the tab at once', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await openMe(t);
    await toToday(t);
    final (g, seen) = await drag(t, const Offset(300, 420), -10, 20, () => left(t, TodayScreen));
    expect(seen.every((x) => x == 0), isTrue, reason: 'the page stays still under the finger');
    await g.up();
    await t.pump();
    expect(left(t, DaysScreen), 0);
    expect(left(t, TodayScreen), isNull);
    // a small move does nothing
    final (g2, _) = await drag(t, const Offset(300, 420), -4, 8, () => null);
    await t.pump(const Duration(milliseconds: 300));
    await g2.up();
    await t.pump();
    expect(left(t, DaysScreen), 0);
    await settle(t);
  });

  for (final (plat, sky) in [(TargetPlatform.iOS, true), (TargetPlatform.iOS, false), (TargetPlatform.android, true), (TargetPlatform.android, false)]) {
    testWidgets('the tab bar takes the page’s colours as it slides in on ${plat.name}${sky ? ', on one sky' : ', on a plain Days'}, and ends on the same ones as a tap', (t) async {
      debugDefaultTargetPlatformOverride = plat;
      newDaysAll = sky; // since 0.340.0 Days stands on Today's sky; the plain page is the one before
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        newDaysAll = true;
      });
      await openMe(t);
      Color ink() => t.widget<Text>(k('tabLabel1')).style!.color!;
      final onMe = ink();
      await toToday(t);
      final onToday = ink();
      final (g, _) = await drag(t, const Offset(300, 420), -10, 16, () => null);
      final mid = ink();
      if (sky) {
        expect(mid, onToday, reason: 'Today and Days stand on one sky, so the bar does not change between them');
      } else if (onMe != onToday) {
        expect(mid, isNot(onToday), reason: 'part of the way, the bar is between the two sets of colours');
        expect(mid, isNot(onMe));
      }
      for (var i = 0; i < 20; i++) {
        await g.moveBy(const Offset(-10, 0));
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await step(t, 900);
      expect(t.getRect(find.byType(DaysScreen)).left, 0);
      await t.tap(k('tab3'));
      await step(t, 600);
      expect(ink(), onMe, reason: 'the same colours as before on Me');
      await settle(t);
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
