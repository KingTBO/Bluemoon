import 'package:flutter/cupertino.dart';

import '../brand/brand.g.dart';

/// The app's typeface (Tengbo, 5 Dec 2026): Instrument Sans (SIL Open Font License, assets/fonts/), bundled in four
/// weights, Regular 400 to Bold 700. It has no lighter weight, so w300 draws as Regular. It has no Chinese either: 中文
/// falls back to the phone's own font (PingFang on iPhone, Noto Sans CJK on Android), as do symbols it lacks (✓).
/// The app-wide default comes from the Cupertino theme in main.dart; every DefaultTextStyle that replaces it and every
/// TextPainter (which reads no default) names it again.
const kFont = 'Instrument Sans';

/// Gives what is under it colours of its own in place of the phone's light or dark ones, so that the shared parts of
/// a sheet (its head, its groups, its buttons) can be worn in another look: 轻伴's sheets on the season's paper
/// (0.306.0). Nothing in Bluemoon places one.
class PaletteScope extends InheritedWidget {
  final Palette palette;
  const PaletteScope({super.key, required this.palette, required super.child});
  @override
  bool updateShouldNotify(PaletteScope old) => old.palette != palette;
}

/// The colours of the current appearance (light or dark), from the design tokens (design/tokens.json), or the ones a
/// [PaletteScope] above gives.
class Palette {
  final bool dark;
  const Palette(this.dark);
  static Palette of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<PaletteScope>()?.palette ?? Palette(MediaQuery.platformBrightnessOf(c) == Brightness.dark);
  Color get bg => dark ? DarkColors.bg : LightColors.bg;
  Color get card => dark ? DarkColors.card : LightColors.card;
  Color get label => dark ? DarkColors.label : LightColors.label;
  Color get label2 => dark ? DarkColors.label2 : LightColors.label2;
  Color get label3 => dark ? DarkColors.label3 : LightColors.label3;
  Color get fill => dark ? DarkColors.fill : LightColors.fill;
  Color get fill2 => dark ? DarkColors.fill2 : LightColors.fill2;
  Color get moonEdge => dark ? DarkColors.moonEdge : LightColors.moonEdge;
  Color get red => dark ? DarkColors.red : LightColors.red;
  Color get orange => dark ? DarkColors.orange : LightColors.orange;
  /// links and checkmarks: dark gold on light, the tint on dark (the web app's --link)
  Color get link => dark ? DarkColors.tint : const Color(0xFF7A5C00);
  Color get tint => dark ? DarkColors.tint : LightColors.tint;
  Color get onTint => dark ? DarkColors.onTint : LightColors.onTint;
  Color get moon => dark ? DarkColors.moon : LightColors.moon;
  Color get separator => dark ? DarkColors.separator : LightColors.separator;
}
