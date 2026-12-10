import 'package:flutter/widgets.dart';

/// The colours of 轻伴's 「节后轻启季」 (Tengbo's picks, 2026-12-10): cream paper, seal red, the cut paper of a 窗花.
class SpringColors {
  final bool dark;
  const SpringColors(this.dark);

  /// Seal red (朱红): the 窗花, buttons, checks and switches.
  static const seal = Color(0xFFB7312C);

  // Dark mode (Tengbo, 2026-12-10, picked "乙 夜里的白窗花" from real-app pictures after finding a warm black page
  // with a bright red 窗花 "奇怪"): the page and its cards stay the everyday black and grey, the large 窗花 is the
  // colour of cream paper, like a white 窗花 on a window at night, and the line icons are cream. Red stays only on
  // small things: a switch that is on, the plum mark, the camera mark. Don't tint the dark page or light the red up.

  /// The page: cream paper; in dark mode the everyday black (DarkColors.bg).
  Color get paper => dark ? const Color(0xFF000000) : const Color(0xFFFBF6EC);
  Color get card => dark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);

  /// Line icons and small words: seal red on the paper, cream at night.
  Color get red => dark ? const Color(0xFFE6DCCB) : seal;

  /// The small cut-paper marks, and a switch that is on: seal red, day and night.
  Color get cut => seal;

  /// The large 窗花: seal red on the paper, cream paper at night.
  Color get window => dark ? const Color(0xFFD8CFBE) : seal;
  Color get hair => dark ? const Color(0x14FFFFFF) : seal.withValues(alpha: .17);
  Color get line => dark ? const Color(0x24FFFFFF) : seal.withValues(alpha: .2);
  Color get tile => dark ? const Color(0x14FFFFFF) : seal.withValues(alpha: .08);
  Color get label2 => dark ? const Color(0x99EBEBF5) : const Color(0xFF7D7361);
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
