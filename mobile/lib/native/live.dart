import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/core.dart';
import '../state/ram.dart';
import '../state/store.dart';
import 'haptics.dart';
import 'sounds.dart';
import '../core/now.dart';

/// The running fast outside the app: a Live Activity on iPhone (the Dynamic Island and the Lock Screen,
/// ios/LightlyLive) and a Live Update on Android (an ongoing notification with a status bar chip, LiveFast.kt).
/// Design: https://claude.ai/artifact/F2dir1xPKLEKE5sPhT5iYe (Tengbo picked 1B, 2A, 3A on 29 Nov 2026).
/// Since 2 Dec 2026 it is drawn as a journey (Tengbo's pick "A · Route"): a line from the start to the goal, quiet while the
/// goal is more than 4 hours away ("Ends at 11:00"), counting down in the last 4 hours. The phone decides that by itself
/// from the start and the goal, so nothing more is sent.
///
/// A running fast is shown, and since 0.212.0 the eating window after it (Tengbo, 2026-12-11: testers "forgot to go back
/// to the app and to start fasting"; picked "A · Moon rests"): the moon as full as the last fast made it and "Next fast
/// 20:00" as a clock time, never a countdown, with a quiet Start; at the planned time the phone turns it into "Time to
/// fast" with a yellow Start by itself. Start opens the app with the fast running (or, more than 15 minutes late, Today's
/// "Start from 20:00" choice). Never on a rest day, a cheat day, in Ramadan mode or after a Ramadan or sunset fast. The phone counts the time itself; the disc (a wedge
/// like Today's flat disc) and moon or sun move when the app or the phone's background refresh updates them. Nothing leaves
/// the phone: no plan name, weight, streak or friends, only the start, the goal, the language, the next sunrises and sunsets,
/// where the stage signs of "Your body now" sit on the line, and when the flame lights (12 hours in). The signs went in
/// 0.247.0 for a point on the line and came back in 0.250.0 (Tengbo, 2026-12-13: the point could not be understood).
/// End fast opens Today (`<app id>://today`), where ending stays a hold. The stage line on a widget or the Live Activity
/// opens "Your body now" (`<app id>://body`, 0.247.0, Tengbo picked "A · 点阶段那一行"): with a fast running and outside
/// Care mode the sheet opens over Today; otherwise just Today ("如果没断食 就直接打开今天的页面就行").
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
      } else if (u.host == 'start') {
        s.goTab?.call(0); // Start in the eating window's Live Activity or notification
        startFromLink(s, Now.ms());
      } else if (u.host == 'friends') {
        s.goTab?.call(2); // the group's Home Screen widget (group_widget.dart)
      } else if (u.host == 'body') {
        openBody(s);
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

  /// How late a tap on Start outside the app may be and still start the fast at once. Later than this, Today offers
  /// "Start from 20:00" or "Start now instead" (Store.missedStart), so a late tap never loses the hours already fasted.
  static const lateTap = 15 * 60 * 1000;

  /// Start, tapped on the Lock Screen, the Dynamic Island or the notification: starts the fast now, as Today's Start
  /// would, unless something needs Today first (a break, a long fast's check, a plan not open yet, Ramadan mode, or a
  /// tap more than 15 minutes after the planned time). Returns whether it started. [quiet]: no buzz or sound (轻伴's
  /// widget, whose tap is felt on the Home Screen, not in the app).
  static bool startFromLink(Store s, int now, {bool quiet = false}) {
    if (s.cur != null || s.offNow(now) != null || s.cheatNow(now) || s.ramMode(now)) return false;
    final p = s.plan;
    if (p.longGoal || !s.planOk(s.planId)) return false;
    final m = s.missedStart(now);
    if (m != null && now - m > lateTap) return false;
    s.hintDo('start');
    s.start(p, now);
    if (quiet) return true;
    Haptics.play('medium');
    Sounds.play('start');
    return true;
  }

  /// The eating window outside the app: from the end of the last fast until the fast it leads to would have reached its
  /// goal (with "Time to fast" from the planned start on). Null when there is nothing to show.
  static Map<String, dynamic>? window(Store s, int now) {
    final le = s.lastFast, a = s.nextPlanned();
    if (le == null || a == null || !s.liveOn) return null;
    if (le.plan == 'ramadan' || le.plan == 'sunna' || s.ramMode(now) || s.offNow(now) != null) return null;
    final p = s.plan, until = a + ((p.longGoal ? 16 : p.fast) * H).round();
    if (now < le.end! || now >= until) return null;
    // a cheat day today, or one that skips the fast this window leads to (Store.cheatSpan's rule)
    if (s.cheatToday(now) || s.flex.used.contains(dayKey(a + (p.fast * H).round()))) return null;
    final h = hours(le);
    return {
      'win': true,
      'start': le.end,
      'goal': a,
      'goalH': s.eatFor(le),
      'lastH': (h * 10).round() / 10,
      'lastP': discFill(h, le.goalH),
      'until': until,
      'lang': _zh(s) ? 'zh' : 'en',
      'sky': skyTurns(s.place, now),
    };
  }

  /// The stage line on a widget or the Live Activity was tapped: Today, and over it "Your body now" while a fast runs
  /// (never in Care mode, which has no such sheet). With no fast running only Today opens (Tengbo, 2026-12-13).
  static void openBody(Store s) {
    s.goTab?.call(0);
    if (s.cur == null || s.care) return;
    s.showBody?.call();
  }

  /// What the phone should show for this state: null = nothing.
  static Map<String, dynamic>? payload(Store s, int now) {
    final c = s.cur;
    if (c == null) return window(s, now);
    if (!s.liveOn) return null;
    final zh = _zh(s);
    // "Your body now" outside the app (Tengbo, 2026-12-03): when the flame lights, so the title can say "Fat burning
    // from 09:14" before and "Fat burning speeds up" after. As in the app: none in Care mode or for a Ramadan fast, and
    // no flame on a plan of 12 hours or less, nor for a sunset fast after Ramadan (0.196.0): dawn to sunset, like a
    // Ramadan day. The signs under the line ('marks') went in 0.247.0 and came back in 0.250.0 (Tengbo, 2026-12-13: the
    // point that stood in for them "实在让人不明白 而且很不好看 ... 还是把之前的图标加上来吧").
    final signs = bodyOutside(s, c.planId);
    return {
      'start': c.start,
      'goal': c.start + (c.goalH * H).round(),
      'goalH': c.goalH,
      'lang': zh ? 'zh' : 'en',
      // a Ramadan fast speaks Ramadan's words outside the app too (0.196.0): Fajr to Iftar, never "End fast"
      if (c.planId == 'ramadan') 'ram': true,
      'sky': skyTurns(s.place, now),
      if (signs) 'marks': marks(c.goalH),
      if (signs && c.goalH > flameFromH) 'flame': c.start + (flameFromH * H).round(),
    };
  }

  /// Where on the line (0 to 1) the three signs sit: the calm waves at 4 hours, the sugar ring at 8, the flame at 12.
  /// -1 for a stage this plan never reaches (nothing beyond the plan is shown).
  static List<double> marks(double goalH) => [for (var i = 1; i <= 3; i++) body[i].from < goalH ? body[i].from / goalH : -1.0];

  /// Whether "Your body now" shows outside the app for this fast: not in Care mode (no stages there), not for a Ramadan
  /// or sunset fast (they have no stages in the app either).
  static bool bodyOutside(Store s, String planId) => !s.care && planId != 'ramadan' && planId != 'sunna';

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
    final now = Now.ms();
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
      final key = '${p['start']} ${p['goal']} ${p['lang']} ${p['ram']} ${p['flame']} ${p['marks']} ${p['win']} ${p['lastP']} ${p['until']} ${s.place.toJson()}';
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
