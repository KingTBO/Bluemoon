import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The app's sounds, the set "Light" (Tengbo picked it, 2026-12-07; listening page
/// https://claude.ai/artifact/AajobSzr383csfh2rCRHRK, docs/sounds.md). One material (soft-struck glass with a slow
/// shimmer and a breath of air), one three-note motif (D, A, E: root, fifth, ninth) and three registers by whose moment
/// it is: low for your own fast, the middle only for Goal reached, high for friends (a cheer is a star). Made from scratch,
/// no samples, no AI, no song.
///
/// Rules: a sound always lands with its haptic and never stands alone as a nudge; nothing plays past the goal, for the
/// flame, or for anything a person did not do or receive; quiet hours 22:00 to 07:00 are silent; the iPhone's ring/silent
/// switch and Android's silent and vibrate modes silence them (the phone side checks); Me's Sounds switch turns them off.
/// The notification versions (Goal reached, the check-in, Time to start, Cheers) are the same files, played by the system.
class Sounds {
  static const _ch = MethodChannel('app.fasting/sounds');

  /// Every in-app sound, by name: `assets/sounds/<name>.wav`.
  static const names = ['start', 'goal', 'end_early', 'cheer_send', 'cheer_get', 'tick'];

  /// Notification sounds the system plays: copied on iPhone to Library/Sounds as `<file>` (the names
  /// flutter_local_notifications and the cheer push ask for); on Android they are `res/raw/<file without .wav>`.
  // The goal, check-in and Time to start sounds changed in 0.171.0 (Tengbo's picks), so their files have new names: Android
  // keeps a channel's sound for good and iPhone finds a notification's sound by its file name.
  static const notify = {'goal': 'bm_goal2.wav', 'checkin': 'bm_checkin2.wav', 'time_to_start': 'bm_start2.wav', 'cheer_get': 'bm_cheer2.wav'};

  /// The Sounds switch in Me. Nothing else may turn the sounds off, apart from the phone's own silent mode and quiet hours.
  static bool enabled = true;

  /// Me's "Quiet at night" switch (0.189.3, Tengbo 2026-12-10: "add the 22:00 - 07:00 quiet hour a choice"): on by
  /// default; off, the sounds play at any hour (the phone's silent mode still wins).
  static bool quietNight = true;

  /// The clock, so tests can set the hour.
  static DateTime Function() clock = DateTime.now;

  /// What reached the phone side, for tests.
  @visibleForTesting
  static final played = <String>[];

  static bool _ready = false;
  static int _lastTick = 0;

  /// 22:00 to 07:00, the same quiet hours as the notifications.
  static bool quietAt(DateTime t) => t.hour >= 22 || t.hour < 7;

  /// Whether a sound may play now (the phone side still checks the silent switch).
  static bool get allowed => enabled && !(quietNight && quietAt(clock()));

  /// Loads the sounds on the phone and puts the notification versions where the system looks for them. Called once at launch.
  static Future<void> init() async {
    if (_ready) return;
    _ready = true;
    await _call('load', {
      'files': {for (final n in names) n: 'assets/sounds/$n.wav'},
      'notify': {for (final e in notify.entries) e.value: 'assets/sounds/${e.key}.wav'},
    });
  }

  /// Plays one sound. A wheel's tick plays at most every 45 ms, so a fast flick stays a soft patter.
  static Future<void> play(String name) async {
    if (!allowed) return;
    if (name == 'tick') {
      final t = clock().millisecondsSinceEpoch;
      if (t - _lastTick < 45) return;
      _lastTick = t;
    }
    played.add(name);
    await _call('play', {'name': name});
  }

  /// Stops a sound with a short fade.
  static Future<void> stop(String name) async {
    played.add('stop:$name');
    await _call('stop', {'name': name, 'fadeMs': 140});
  }

  static Future<void> _call(String method, Map<String, Object> args) async {
    if (kIsWeb) return;
    try {
      await _ch.invokeMethod(method, args);
    } on MissingPluginException {
      // tests
    } on PlatformException {
      // a phone that cannot play it: stay quiet
    }
  }
}
