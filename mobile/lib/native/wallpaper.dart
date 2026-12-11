import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/core.dart';
import '../state/store.dart';
import 'live.dart';

/// The Moon wallpaper on Android (Tengbo picked "C · Android live wallpaper" from pictures, 2026-12-11, after asking for
/// the Moon as the phone's screensaver, then asked for it to be the close-up itself, moving, set from the close-up): the
/// real Moon, or the Sun by day, behind the lock screen and the home screen, lit as far as the fast has come. The person
/// sets it from the close-up's top right button or from Me; the drawing is MoonWallpaper.kt, which runs without the app
/// and works out the light from the clock.
///
/// The app only hands it what Today knows: a running fast's start and goal, how full the last fast left the moon and
/// until when (the eating window: the moon rests, as on Today), and the next sunrises and sunsets. It stays on the
/// phone. Nothing about weight, plans, streaks or friends, and no words: the wallpaper shows none.
class Wallpaper extends ChangeNotifier {
  Wallpaper._();
  static final i = Wallpaper._();
  static const _ch = MethodChannel('app.fasting/wallpaper');

  /// The phone can show it: Android only, and the app has asked.
  bool ready = false;

  /// It is the phone's wallpaper now.
  bool on = false;

  /// The close-up still owes its hint for the button (Tengbo, 2026-12-11: "when user pull down the moon, we should give
  /// like a small like the hint ... here you can set your progress with a fasting moon as wallpaper"; picked "A · A tip
  /// under the button" with C's ring, without C's word). Shown in the close-up only, until its cross or the tip or the
  /// button is tapped, or the Moon is the wallpaper; then never again on this phone.
  bool hint = false;

  /// The hint shows now: a phone that can have the wallpaper, has not got it, and has not been told.
  bool get hintOn => ready && hint && !on;
  SharedPreferences? _prefs;

  Store? _s;
  String _sent = '';

  /// Reads whether this phone has had the hint.
  void hintFrom(SharedPreferences? p) {
    _prefs = p;
    final v = p?.getBool(Store.wallHintKey) != true;
    if (v == hint) return;
    hint = v;
    notifyListeners();
  }

  /// The hint has done its work: closed, used, or the wallpaper is set.
  void hintDone() {
    if (!hint) return;
    hint = false;
    _prefs?.setBool(Store.wallHintKey, true);
    notifyListeners();
  }

  /// Called once when the app opens.
  void attach(Store s) {
    if (kIsWeb || !Platform.isAndroid) return;
    _s = s;
    ready = true;
    hintFrom(s.prefs);
    s.addListener(sync);
    AppLifecycleListener(onResume: () {
      _sent = '';
      sync();
      check();
    });
    sync();
    check();
  }

  /// What the wallpaper draws from, for this state at [now].
  static Map<String, dynamic> payload(Store s, int now) {
    final c = s.cur, le = s.lastFast;
    return {
      if (c != null) 'start': c.start,
      if (c != null) 'goal': c.start + (c.goalH * H).round(),
      // the eating window: the moon rests as full as the last fast made it (lib/screens/today.dart)
      if (c == null && le != null && le.ended) 'rest': discFill(hours(le), le.goalH),
      if (c == null && le != null && le.ended) 'restUntil': le.end! + (Store.eatH(le) * H).round(),
      'sky': LiveFast.skyTurns(s.place, now),
    };
  }

  /// Hands the wallpaper the state when it changes, and once a day for the sunrises and sunsets.
  Future<void> sync() async {
    final s = _s;
    if (s == null) return;
    // an erased phone starts over, the hint with it
    hintFrom(s.prefs);
    final now = DateTime.now().millisecondsSinceEpoch;
    final p = payload(s, now);
    final key = jsonEncode({...p, 'sky': null, 'day': now ~/ D});
    if (key == _sent) return;
    _sent = key;
    try {
      await _ch.invokeMethod('state', jsonEncode(p));
    } on MissingPluginException {
      // tests
    } on PlatformException {
      // nothing to keep
    }
  }

  /// Whether the Moon is the phone's wallpaper now.
  Future<void> check() async {
    try {
      final v = await _ch.invokeMethod<bool>('active') ?? false;
      if (v != on) {
        on = v;
        notifyListeners();
      }
      // the Moon is the wallpaper: nothing left to hint at, also if it is taken off again later
      if (v) hintDone();
    } on MissingPluginException {
      // tests
    } on PlatformException {
      // an older phone
    }
  }

  /// Opens Android's own preview of the wallpaper, with its Set wallpaper button.
  Future<void> open() async {
    await sync();
    try {
      await _ch.invokeMethod('open');
    } on MissingPluginException {
      // tests
    } on PlatformException {
      // a phone without live wallpapers
    }
  }
}
