import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Android's own look where it differs from the iPhone's (the team's call, 2026-11-29): the tab bar is fixed to the foot of
/// the screen, full width and solid, and nothing is drawn as frosted glass, which is Apple's material, not Android's.
bool get androidLook => defaultTargetPlatform == TargetPlatform.android;

/// The fixed Android tab bar's height above the system's gesture strip.
const double fixedTabBarH = 64;

/// How far up from the foot of the screen the tab bar reaches: Android's fixed bar, or the iPhone's floating one 12 above
/// the bottom. Screens keep what matters (Today's button, an opened wheel, a tapped day) above this line.
double tabBarRoom(MediaQueryData mq) => (androidLook ? fixedTabBarH : 12 + 64) + mq.padding.bottom;
