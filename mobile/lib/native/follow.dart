import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/core.dart';
import '../core/edition.dart';
import '../core/now.dart';
import '../state/store.dart';

/// Bluemoon follows 轻伴's fast on the same iPhone (Tengbo, 2026-12-28, who tests both: "whenever I started my fasting on
/// 轻伴 can I my bluemoon also follow on that?"). A tester's switch on the test page (Me, a tap on the version line): off
/// for everyone, and the row shows only on an iPhone that has 轻伴's fast too.
///
/// 轻伴 already keeps its fast for its widgets in the keychain group both apps are signed with (home_widgets.dart).
/// Bluemoon reads that one item, on the phone and only while the switch is on or the test page is open; nothing goes
/// through a server, nothing is written back, and 轻伴 never reads Bluemoon's. It looks when it opens, because iOS does
/// not let one app wake another.
class FollowCn {
  static const _ch = MethodChannel('app.fasting/widgets');
  static const onKey = 'bluemoon:followCn', atKey = 'bluemoon:followCnAt', sigKey = 'bluemoon:followCnSig', sinceKey = 'bluemoon:followCnSince';
  static const keys = [onKey, atKey, sigKey, sinceKey];

  /// 轻伴's fast is on this phone, so the test page offers the switch.
  static final there = ValueNotifier(false);

  static bool on(Store s) => !isChina && (s.prefs?.getBool(onKey) ?? false);

  static Future<void> attach(Store s) async {
    if (kIsWeb || isChina || defaultTargetPlatform != TargetPlatform.iOS) return;
    AppLifecycleListener(onResume: () => look(s));
    await look(s);
  }

  static Future<void> set(Store s, bool v) async {
    if (!v) {
      for (final k in keys) {
        await s.prefs?.remove(k);
      }
    } else {
      await s.prefs?.setInt(sinceKey, Now.ms());
      await s.prefs?.setBool(onKey, true);
      await look(s);
    }
    s.refresh();
  }

  /// Reads 轻伴's snapshot and does what changed there. [peek]: only whether it is there (the test page).
  static Future<void> look(Store s, {bool peek = false}) async {
    if (isChina || (!peek && !on(s))) return;
    try {
      final raw = await _ch.invokeMethod<String>('other');
      final o = raw == null ? null : jsonDecode(raw);
      there.value = o is Map;
      if (o is Map && on(s)) follow(s, o, Now.ms());
    } on MissingPluginException {
      // Android, and tests
    } on PlatformException {
      // nothing to read
    } on FormatException {
      // not ours
    }
  }

  /// Brings this app's fast in line with 轻伴's snapshot [o]. Each state of 轻伴's is taken once, so what the person then
  /// does in Bluemoon itself (ends it, moves its start) stays. Bluemoon's own rules stay too: no start on a cheat day or
  /// time off, and a plan that is not open here keeps Bluemoon's own. Returns whether the state was taken.
  @visibleForTesting
  static bool follow(Store s, Map o, int now) {
    final p = s.prefs;
    if (p == null) return false;
    int? ms(Object? v) => v is num ? v.toInt() : null;
    final start = ms(o['start']), goal = ms(o['goal']);
    final l = o['last'] is List && (o['last'] as List).length == 3 ? [for (final x in o['last'] as List) ms(x)] : null;
    final last = l == null || l.contains(null) || l[1]! <= l[0]! || l[1]! > now ? null : (start: l[0]!, end: l[1]!, goalH: l[2]! / H);
    final sig = '$start|$goal|${last?.start}|${last?.end}';
    if (p.getString(sigKey) == sig) return true;
    var at = p.getInt(atKey);
    // the running fast is the one that follows 轻伴's, unless the followed one was ended here
    bool ours() => s.cur != null && (at != null && !s.fasts.any((f) => f.ended && f.end! > at!) || s.cur!.start == last?.start);

    // a fast that ended there
    if (last != null && ours() && last.end > s.cur!.start && (at == null || last.end > at)) {
      if (at != null && s.cur!.start == at && last.start != at) s.editStart(last.start, now);
      s.end(last.end);
      at = null;
    } else if (start == null && ours()) {
      final m = ms(o['lastMin']);
      // a tap on 轻伴's widget changed the snapshot and 轻伴 has not finished it: wait for the real one
      if (last == null || (m != null && (m - (last.end - last.start) / 60000).abs() > 1)) return false;
      s.end(s.cur!.start); // under 10 minutes: 轻伴 did not keep it either
      at = null;
    } else if (last != null && s.cur == null && last.end > (p.getInt(sinceKey) ?? now) && !s.fasts.any((f) => f.ended && last.start < f.end! && last.end > f.start)) {
      // begun and ended there while Bluemoon stayed closed
      s.fasts = [...s.fasts, Fast(id: 'f${last.end}', start: last.start, end: last.end, goalH: last.goalH, plan: _planId(last.goalH.round()) ?? 'custom')];
      s.save();
      s.checkUnlocks(now);
    }

    // the fast that runs there
    if (start != null && goal != null && start <= now && now - start <= 72 * H && goal > start) {
      if (s.cur == null) {
        if (!s.fasts.any((f) => f.ended && f.end! > start)) {
          if (s.offNow(now) != null || s.cheatNow(now)) return false; // taken once the cheat day or the time off is over
          s.start(s.plan, start);
          at = start;
        }
      } else if (s.cur!.start != start && at != start) {
        if (s.editStart(start, now) == null) at = start;
      } else {
        at = start;
      }
      if (at == start && s.cur != null) {
        final h = ((goal - start) / H).round();
        if (s.cur!.goalH != h) _plan(s, h, now);
        s.cur!.reached = (now - s.cur!.start) / H >= s.cur!.goalH;
        s.save();
      }
    }
    at == null ? p.remove(atKey) : p.setInt(atKey, at);
    p.setString(sigKey, sig);
    return true;
  }

  static String? _planId(int h) {
    for (final x in plans) {
      if (!x.custom && x.fast == h) return x.id;
    }
    return null;
  }

  static void _plan(Store s, int h, int now) {
    final id = _planId(h);
    if (id != null) {
      if (s.planOk(id)) s.choosePlan(id, now);
    } else if (h >= customMin && h <= s.cMax(now)) {
      s.setCustom(h, now);
    }
  }
}
