import 'package:flutter/widgets.dart';

/// The colours of 轻伴's 「节后轻启季」 (Tengbo's picks, 2026-12-10): cream paper, seal red, the cut paper of a 窗花.
class SpringColors {
  final bool dark;
  const SpringColors(this.dark);

  /// Seal red (朱红): the 窗花, buttons, checks and switches.
  static const seal = Color(0xFFB7312C);

  /// The page: cream paper; at night the same paper in lamp light.
  Color get paper => dark ? const Color(0xFF1B1512) : const Color(0xFFFBF6EC);
  Color get card => dark ? const Color(0xFF28201C) : const Color(0xFFFFFFFF);

  /// Red for line icons and small words: lighter on the dark paper so it still reads.
  Color get red => dark ? const Color(0xFFFF7A6E) : seal;

  /// The 窗花 itself, and a switch that is on.
  Color get cut => dark ? const Color(0xFFC53D36) : seal;
  Color get hair => red.withValues(alpha: dark ? .22 : .17);
  Color get line => red.withValues(alpha: dark ? .24 : .2);
  Color get tile => red.withValues(alpha: dark ? .16 : .08);
  Color get label2 => dark ? const Color(0xFFB3A696) : const Color(0xFF7D7361);
}

/// A screen that wears the season's look puts this above its rows; parts that have a festive form ask for it with
/// [SpringLook.of] and stay as they are when it is null.
class SpringLook extends InheritedWidget {
  final SpringColors colors;
  const SpringLook({super.key, required this.colors, required super.child});

  static SpringColors? of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<SpringLook>()?.colors;

  @override
  bool updateShouldNotify(SpringLook o) => o.colors.dark != colors.dark;
}
