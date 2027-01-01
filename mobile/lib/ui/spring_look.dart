import 'package:flutter/widgets.dart';

/// The colours of 轻伴's 「节后轻断季」 (Tengbo's picks, 2026-12-10): cream paper, seal red, the cut paper of a 窗花.
class SpringColors {
  final bool dark;

  /// True on the pages of setup, whose night has its own paper (below).
  final bool setup;
  const SpringColors(this.dark) : setup = false;
  const SpringColors.setup(this.dark) : setup = true;

  /// Seal red (朱红): the 窗花, buttons, checks and switches.
  static const seal = Color(0xFFB7312C);

  // Dark mode (Tengbo, 2026-12-10, picked "乙 夜里的白窗花" from real-app pictures after finding a warm black page
  // with a bright red 窗花 "奇怪"): the page and its cards stay the everyday black and grey, the large 窗花 is the
  // colour of cream paper, like a white 窗花 on a window at night, and the line icons are cream. Red stays only on
  // small things: a switch that is on, the plum mark, the camera mark. Don't tint the dark page or light the red up.
  //
  // Setup at night is the exception (Tengbo, 2026-12-21, 0.283.0: the black page was "过黑", the colours "太过单一",
  // and "light mode的时候 按键和副标题的颜色是保持一致的 … dark mode上也应该要求是这个样子"): it keeps the day's roles.
  // The paper is warm ink ("甲 暖墨"), one cream is the ink of titles, bold words and the button, and the seal's
  // jobs (the 窗花, 轻伴, the season's name, the checks, the ruler's mark) stay red, a warmer one ("甲 朱砂", after
  // a deeper red read as "血腥感"). 轻伴's Days has the same night since 0.324.0 (Tengbo, 2026-12-27, asked whether the
  // season's Days is warm ink or black at night: "暖墨色"; `DaysSeason` in lib/screens/days_cn.dart). Today, Friends and
  // Me keep the rule above until Tengbo asks.
  static const nightPaper = Color(0xFF262019);
  static const nightInk = Color(0xFFF3EBDD);
  static const nightSeal = Color(0xFFE05A3A);

  /// Today's small marks on the ink night (0.302.0): the date seal, the 「福」 seal and the season row's title. A step
  /// lighter than [nightSeal], because their strokes are thin.
  static const nightMark = Color(0xFFE86A4A);

  /// Small red words on the ink night of 轻伴's Days (0.324.0): the season's name, a festival under a date. Lighter
  /// again, so that they read on the night's card (4.5 to 1), where [nightSeal] does not.
  static const nightWord = Color(0xFFF0745A);

  /// The card's 回纹 hairline on Today (0.302.0): old gold on the paper, pale gold on the ink night.
  static const keyDay = Color(0xD0B8892E), keyNight = Color(0xC8E6C27A);
  bool get _night => dark && setup;

  /// The page: cream paper; in dark mode the everyday black (DarkColors.bg).
  Color get paper => _night ? nightPaper : dark ? const Color(0xFF000000) : const Color(0xFFFBF6EC);
  Color get card => _night ? const Color(0xFF302A22) : dark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);

  /// Line icons and small words: seal red on the paper, cream at night.
  Color get red => _night ? nightSeal : dark ? const Color(0xFFE6DCCB) : seal;

  /// The small cut-paper marks, and a switch that is on: seal red, day and night.
  Color get cut => _night ? nightSeal : seal;

  /// The large 窗花: seal red on the paper, cream paper at night.
  Color get window => _night ? nightSeal : dark ? const Color(0xFFD8CFBE) : seal;
  Color get hair => _night ? const Color(0x14F3EBDD) : dark ? const Color(0x14FFFFFF) : seal.withValues(alpha: .17);
  Color get line => _night ? const Color(0x2EF3EBDD) : dark ? const Color(0x24FFFFFF) : seal.withValues(alpha: .2);
  Color get tile => _night ? const Color(0x14F3EBDD) : dark ? const Color(0x14FFFFFF) : seal.withValues(alpha: .08);
  Color get label2 => _night ? const Color(0xFFA69C8C) : dark ? const Color(0x99EBEBF5) : const Color(0xFF7D7361);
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
