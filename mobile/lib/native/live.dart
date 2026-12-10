import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/core.dart';
import '../state/store.dart';

/// The running fast outside the app: a Live Activity on iPhone (the Dynamic Island and the Lock Screen,
/// ios/LightlyLive) and a Live Update on Android (an ongoing notification with a status bar chip, LiveFast.kt).
/// Design: https://claude.ai/artifact/F2dir1xPKLEKE5sPhT5iYe (Tengbo picked 1B, 2A, 3A on 29 Nov 2026).
/// Since 2 Dec 2026 it is drawn as a journey (Tengbo's pick "A · Route"): a line from the start to the goal, quiet while the
/// goal is more than 4 hours away ("Goal at 11:00"), counting down in the last 4 hours. The phone decides that by itself
/// from the start and the goal, so nothing more is sent.
///
/// Only a running fast is shown, never the eating window or a rest day. The phone counts the time itself; the disc (a wedge
/// like Today's flat disc) and moon or sun move when the app or the phone's background refresh updates them. Nothing leaves
/// the phone: no plan name, weight, streak or friends, only the start, the goal, the language, the next sunrises and sunsets,
/// and where the stage signs of "Your body now" sit on the line.
/// End fast opens Today (`<app id>://today`), where ending stays a hold.
class LiveFast {
  static const _ch = MethodChannel('app.fasting/live');
  static Store? _s;
  static String _sent = '';
  static int? _shown; // the start of the fast the phone is showing
  static Timer? _tick;

  /// Called once when the app opens.
  static void attach(Store s) {
    _s = s;
    s.addListener(sync);
    final before = s.cloud.onLink;
    s.cloud.onLink = (u) {
      if (u.host == 'today') {
        s.goTab?.call(0); // End fast in the Live Activity or the notification: Today, ready to hold
      } else {
        before?.call(u);
      }
    };
    AppLifecycleListener(
      onResume: () => sync(fresh: true),
      onPause: () => _tick?.cancel(),
    );
    sync(fresh: true);
  }

  /// What the phone should show for this state: null = nothing.
  static Map<String, dynamic>? payload(Store s, int now) {
    final c = s.cur;
    if (c == null || !s.liveOn) return null;
    final zh = _zh(s);
    // "Your body now" outside the app (Tengbo, 2026-12-03): where the stage signs sit on the line, and when the flame
    // lights. As in the app: none in Care mode or for a Ramadan fast, and no flame on a plan of 12 hours or less.
    // nor for a sunset fast after Ramadan (0.191.0): dawn to sunset, like a Ramadan day
    final signs = !s.care && c.planId != 'ramadan' && c.planId != 'sunna';
    return {
      'start': c.start,
      'goal': c.start + (c.goalH * H).round(),
      'goalH': c.goalH,
      'lang': zh ? 'zh' : 'en',
      // a Ramadan fast speaks Ramadan's words outside the app too (0.191.0): Fajr to Iftar, never "End fast"
      if (c.planId == 'ramadan') 'ram': true,
      'sky': skyTurns(s.place, now),
      if (signs) 'marks': marks(c.goalH),
      if (signs && c.goalH > flameFromH) 'flame': c.start + (flameFromH * H).round(),
    };
  }

  /// Where on the line (0 to 1) the three signs sit: the calm waves at 4 hours, the sugar ring at 8, the flame at 12.
  /// -1 for a stage this plan never reaches (nothing beyond the plan is shown).
  static List<double> marks(double goalH) => [for (var i = 1; i <= 3; i++) body[i].from < goalH ? body[i].from / goalH : -1.0];

  static bool _zh(Store s) => s.lang == null ? WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'zh' : s.lang == 'zh';

  /// The sunrises and sunsets from a day ago to three days ahead, oldest first: [time ms, 1 = sunrise / 0 = sunset].
  /// The phone picks moon or sun from the last turn before now, so it stays right while the app sleeps.
  /// Polar day or night has no turns; the first entry then says which it is, a day before now.
  static List<List<int>> skyTurns(Place place, int now) {
    final out = <List<int>>[];
    for (var d = -1; d <= 3; d++) {
      final at = now + d * D;
      final pi = placeInfo(place, at), sun = sunTimes(pi, at);
      final midnight = (((at / H + pi.off) / 24).floor() * 24 - pi.off) * H;
      if (sun.polar != null) {
        if (d == -1) out.add([(midnight).round(), sun.polar == 'day' ? 1 : 0]);
        continue;
      }
      out.add([(midnight + sun.rise * H).round(), 1]);
      out.add([(midnight + sun.set * H).round(), 0]);
    }
    out.sort((a, b) => a[0].compareTo(b[0]));
    return out;
  }

  /// Tells the phone what to show. [fresh]: the app just opened, so the phone also starts a new Live Activity when iPhone's
  /// 8 hour limit took the last one away, and catches up on the goal moment.
  static Future<void> sync({bool fresh = false}) async {
    final s = _s;
    if (s == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final p = payload(s, now);
    try {
      if (p == null) {
        final was = _shown;
        _shown = null;
        _tick?.cancel();
        if (was == null && !fresh) return;
        // the fast just ended and was kept: the Lock Screen shows its total for 15 minutes; otherwise it goes at once
        final f = was == null ? null : s.fasts.where((f) => f.start == was && f.end != null).firstOrNull;
        final key = f == null ? 'clear' : 'end${f.start}';
        if (key == _sent && !fresh) return;
        _sent = key;
        await _ch.invokeMethod(f == null ? 'clear' : 'end', f == null ? null : {'start': f.start, 'end': f.end, 'goalH': f.goalH, 'lang': _zh(s) ? 'zh' : 'en'});
        return;
      }
      _shown = p['start'] as int;
      final key = '${p['start']} ${p['goal']} ${p['lang']} ${p['ram']} ${p['flame']} ${p['marks']} ${s.place.toJson()}';
      _keepTicking();
      if (key == _sent && !fresh) return;
      _sent = key;
      await _ch.invokeMethod('show', {...p, 'fresh': fresh});
    } on MissingPluginException {
      // tests and the web build
    } on PlatformException {
      // an older phone without Live Activities or Live Updates
    }
  }

  /// While the app is open, the disc moves every minute and the goal moment comes on time.
  static void _keepTicking() {
    if (_tick?.isActive == true) return;
    _tick = Timer.periodic(const Duration(minutes: 1), (_) async {
      if (_s?.cur == null) {
        _tick?.cancel();
        return;
      }
      try {
        await _ch.invokeMethod('tick');
      } on MissingPluginException {
        // tests
      } on PlatformException {
        // nothing to update
      }
    });
  }
}
