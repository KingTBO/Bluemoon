import 'package:flutter/widgets.dart';

/// Swiping left and right between the tabs (Tengbo, 2026-12-02), offered to the screens underneath.
///
/// The app's frame (lib/screens/home.dart) takes every sideways drag that nothing on a page wants. A page with its own
/// sideways swipe (the months on Days, a group's seven days on Friends) wins the drag first, so when a finger pulls past its
/// last page it hands the whole drag on with these three: the tabs then follow the same finger without a break.
class TabSwipe extends InheritedWidget {
  /// A finger went down on its way sideways: the tabs stop where they are and wait for it.
  final VoidCallback start;

  /// The finger moved [dx] points (right is positive); the pages follow it one to one.
  final ValueChanged<double> move;

  /// The finger lifted at [vx] points a second; the tabs settle on the page the swipe was heading for.
  final ValueChanged<double> end;

  const TabSwipe({super.key, required this.start, required this.move, required this.end, required super.child});

  static TabSwipe? of(BuildContext context) => context.getInheritedWidgetOfExactType<TabSwipe>();

  @override
  bool updateShouldNotify(TabSwipe old) => false;
}
