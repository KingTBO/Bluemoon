import 'package:flutter/cupertino.dart';

import '../brand/brand.g.dart';

/// The colours of the current appearance (light or dark), from the design tokens (design/tokens.json).
class Palette {
  final bool dark;
  const Palette(this.dark);
  static Palette of(BuildContext c) => Palette(MediaQuery.platformBrightnessOf(c) == Brightness.dark);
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
