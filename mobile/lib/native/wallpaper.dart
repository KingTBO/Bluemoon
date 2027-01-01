import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/core.dart';
import '../core/edition.dart';
import '../state/ram.dart';
import '../state/store.dart';
import 'live.dart';
import '../core/now.dart';

/// The Moon wallpaper on Android (Tengbo picked "C · Android live wallpaper" from pictures, 2026-12-11, after asking for
/// the Moon as the phone's screensaver, then asked for it to be the close-up itself, moving, set from the close-up): the
/// real Moon, or the Sun by day, behind the lock screen and the home screen, lit as far as the fast has come. The person
/// sets it from the close-up's top right button or from Me; the drawing is MoonWallpaper.kt, which runs without the app
/// and works out the light from the clock.
///
/// The app only hands it what Today knows: a running fast's start and goal, how full the last fast left the moon and
/// until when (the eating window: the moon rests, as on Today), the next sunrises and sunsets, and the few words the
/// waiting Moon says before a fast starts. It stays on the phone. Nothing about weight, plans, streaks or friends.
///
/// Before a fast starts the Moon waits dark, and when the screen wakes it says whose Moon it is and how things stand:
/// "Bluemoon · Ready for your first fast" (Tengbo, 2026-12-11: "they get to know that ... this is from blue moon and
/// you haven't started fasting yet, get ready for your next fasting or your first fasting"; picked "B · The words come
/// and go"). The words rise, stay five seconds and fade; a tap on the Moon at home brings them back. They are Today's
/// own ("First fast", "Ready"): a state, never a call to start. While a fast runs the lock screen has one quiet line under
/// the clock, "4 h 12 m left" over "Ends at 02:00", counting by the minute (0.217.0; Tengbo, 2026-12-11: "there's no timers
/// or anything that I can check ... shouldn't we build a timer ... as a live update, part of this live wallpaper on the
/// lock screen?", picked "A · Time left, one quiet line" over a big number and the goal time alone); the Kotlin words it
/// from the start, the goal and the language. In the eating window the wallpaper has no words.
class Wallpaper extends ChangeNotifier {
  Wallpaper._();
  static final i = Wallpaper._();
  static const _ch = MethodChannel('app.fasting/wallpaper');

  /// The phone can show it: Android only, and the app has asked.
  bool ready = false;

  /// It is the phone's wallpaper now.
  bool on = false;

  /// A Samsung phone: its lock screen puts notification cards over the middle of the Moon, where its words are, so Me
  /// tells people about Samsung's "Icons only" (Tengbo picked "1 + 3 · Tip, card on Android 16+", 2026-12-14, after
  /// Varun's photo of a Google card over "Ready for your next fast").
  bool samsung = false;

  /// Me's line under Moon wallpaper, on a Samsung phone with the Moon set: Samsung's own setting that clears the Moon.
  static String? samsungTip({required bool zh, required bool samsung, required bool on}) => samsung && on
      ? (zh ? '提示：锁定屏幕 › 通知 › 仅图标，月亮就不会被通知挡住。' : 'Tip: Lock screen › Notifications › Icons only keeps notifications off the Moon.')
      : null;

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

  /// The waiting Moon's words: the app's name, the line on the lock screen, and the short one inside the small Moon
  /// at home (Today's own words at rest).
  static List<String> words({required bool zh, required bool first}) => zh
      ? ['轻伴', first ? '准备开始首次断食' : '准备开始下一次断食', first ? '首次断食' : '准备好了']
      : ['Bluemoon', first ? 'Ready for your first fast' : 'Ready for your next fast', first ? 'First fast' : 'Ready'];

  /// The line that tells people a double tap on the Moon at home opens the app (Tengbo asked "how do we let people
  /// know this", 2026-12-12, and picked "B · The Moon tells you"): the wallpaper shows it under its words the first
  /// three times the home screen shows, then never again on that phone (MoonWallpaper.kt, `tapHint`).
  static String tapWords({required bool zh}) => zh ? '双击月亮，打开轻伴' : 'Double-tap the Moon to open';

  /// What the wallpaper draws from, for this state at [now].
  static Map<String, dynamic> payload(Store s, int now) {
    final c = s.cur, le = s.lastFast;
    // Ramadan's fasts begin by themselves at dawn, and its nights show the real moon on Today: no waiting Moon there
    final wait = !s.ramMode(now);
    // on time off and on a cheat day the Moon still waits, but says nothing: nobody is getting ready for a fast
    final quiet = s.offNow(now) != null || s.cheatToday(now);
    final zh = isChina || (s.lang == null ? WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'zh' : s.lang == 'zh');
    return {
      // with no fast and no eating window the Moon waits dark, and the light comes when the fast starts
      if (wait) 'wait': 1,
      if (wait && !quiet) 'say': words(zh: zh, first: s.fasts.isEmpty),
      if (c != null) 'start': c.start,
      if (c != null) 'goal': c.start + (c.goalH * H).round(),
      // the running fast's words on the lock screen: "4 h 12 m left · Ends at 02:00" (Tengbo picked "A · Time left, one
      // quiet line", 2026-12-11); in Ramadan the goal is iftar
      if (c != null) 'lang': zh ? 'zh' : 'en',
      if (c != null && c.planId == 'ramadan') 'ram': 1,
      // the eating window: the moon rests as full as the last fast made it (lib/screens/today.dart)
      if (c == null && le != null && le.ended) 'rest': discFill(hours(le), le.goalH),
      if (c == null && le != null && le.ended) 'restUntil': le.end! + (s.eatFor(le) * H).round(),
      'sky': LiveFast.skyTurns(s.place, now),
      'tap': tapWords(zh: zh),
    };
  }

  /// Hands the wallpaper the state when it changes, and once a day for the sunrises and sunsets.
  Future<void> sync() async {
    final s = _s;
    if (s == null) return;
    // an erased phone starts over, the hint with it
    hintFrom(s.prefs);
    final now = Now.ms();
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
      final sam = await _ch.invokeMethod<bool>('samsung') ?? false;
      if (v != on || sam != samsung) {
        on = v;
        samsung = sam;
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
