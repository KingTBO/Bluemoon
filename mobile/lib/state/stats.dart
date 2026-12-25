// 轻伴's anonymous usage numbers (China edition only). Tengbo, 2026-12-09: no outside analytics SDK in 轻伴 (no
// TelemetryDeck, no Umeng), but about a dozen anonymous events counted on our own server in Hangzhou, the one that already
// runs sign-in, so the data stays in mainland China (PIPL) and nothing new goes on the filing's SDK list. Tengbo:
// "Maybe we shall build it now for the Chinese one". Bluemoon sends nothing from here (TelemetryDeck comes separately).
//
// What goes out: the event's name, a plan id or a short word (goal / early, phone / onetap), the app's version, and a
// random id made on this phone (not the account, not the phone number, not the device). Never weight, food, hours of a
// fast, city, names or anything a friend wrote. Crash reports send the error and its stack, cut short.
//
// Nothing is sent before the person has agreed to the privacy policy: the card on 轻伴's first welcome (0.271.0,
// lib/screens/cn_consent.dart) or the tick on the phone sign-in. Events wait on the phone and go in small batches; if the server can't be reached they
// try again later, and at most 200 wait.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import '../cloud/cloud.dart';
import '../core/edition.dart';
import '../ui/version.dart';

/// The events the server accepts (supabase/china/install.sh, helper /events). Keep the two lists the same.
const statsEvents = {
  'app_open', 'setup_done', 'fast_start_first', 'fast_start_second', 'fast_end_first', 'fast_end', 'group_make',
  'group_join', 'invite_send', 'cheer_send', 'care_on', 'cheat_day', 'sign_in', 'live_on',
};

class Stats {
  Stats._();

  static SharedPreferences? _prefs;
  static final List<Map<String, dynamic>> _q = [];
  static Timer? _later;
  static bool _sending = false;
  static int _lastOpen = 0;
  static const _qk = 'st:q', _idk = 'st:id', _okk = 'st:ok', _dayk = 'st:day';

  /// Tests: turn it on without a build value, and see what would be sent.
  static bool? onForTests;
  static List<Map<String, dynamic>> get waiting => List.unmodifiable(_q);

  static bool get _edition => onForTests ?? (isChina && CloudCfg.ready);
  static bool get on => _edition && (_prefs?.getBool(_okk) ?? false);

  static Future<void> load(SharedPreferences prefs) async {
    _prefs = prefs;
    _q.clear();
    try {
      for (final e in jsonDecode(prefs.getString(_qk) ?? '[]') as List) {
        if (e is Map) _q.add(Map<String, dynamic>.from(e));
      }
    } catch (_) {}
  }

  /// The person ticked the agreement and signed in: from now on this phone may count.
  static void agreed() {
    if (!_edition || _prefs == null || on) return;
    _prefs!.setBool(_okk, true);
  }

  static String get _id {
    final p = _prefs!;
    var id = p.getString(_idk);
    if (id == null || id.length != 32) {
      final r = math.Random.secure();
      id = List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      p.setString(_idk, id);
    }
    return id;
  }

  /// Counts one event. [plan]: a plan id ('16', 'custom'); [d]: one short word. Both optional.
  static void log(String e, {String? plan, String? d}) {
    if (!on || !statsEvents.contains(e)) return;
    _q.add({'e': e, 'at': DateTime.now().millisecondsSinceEpoch, 'plan': ?plan, 'd': ?d});
    while (_q.length > 200) {
      _q.removeAt(0);
    }
    _keep();
    _later?.cancel();
    _later = Timer(const Duration(seconds: 5), flush);
  }

  /// Once a day at most ([key] per day), e.g. a Live Activity on.
  static void daily(String e, {String? d}) {
    if (!on) return;
    final day = DateTime.now().toIso8601String().substring(0, 10), k = '$e $day';
    if (_prefs!.getString('$_dayk:$e') == k) return;
    _prefs!.setString('$_dayk:$e', k);
    log(e, d: d);
  }

  /// The app opened or came back (at most one every 30 minutes).
  static void opened() {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastOpen < 30 * 60000) return;
    _lastOpen = now;
    log('app_open');
    flush();
  }

  static void _keep() => _prefs?.setString(_qk, jsonEncode(_q));

  /// Sends what waits, up to 50 at a time.
  static Future<void> flush() async {
    if (!on || _sending || _q.isEmpty) return;
    _sending = true;
    final batch = _q.take(50).toList();
    try {
      final c = Cloud.client();
      try {
        final r = await c
            .post(Uri.parse('${CloudCfg.url}/functions/v1/events'),
                headers: {'Content-Type': 'application/json', 'apikey': CloudCfg.key},
                body: jsonEncode({'install': _id, 'app': appVersion, 'events': batch}))
            .timeout(const Duration(seconds: 15));
        // 2xx: counted. 4xx: the server will never take these (an old event name), so they go too.
        if (r.statusCode < 500) {
          _q.removeRange(0, batch.length);
          _keep();
        }
      } finally {
        c.close();
      }
    } catch (_) {
      // offline: they wait for the next event or the next time the app opens
    } finally {
      _sending = false;
    }
    if (_q.isNotEmpty && batch.length == 50) unawaited(flush());
  }

  /// A crash or an uncaught error: the message and the top of the stack, sent at once (at most 5 a day per phone).
  static Future<void> crash(Object error, StackTrace? stack) async {
    if (!on) return;
    final day = DateTime.now().toIso8601String().substring(0, 10), k = 'st:crash:$day';
    final n = _prefs!.getInt(k) ?? 0;
    if (n >= 5) return;
    _prefs!.setInt(k, n + 1);
    String cut(String s, int max) => s.length > max ? s.substring(0, max) : s;
    try {
      final c = Cloud.client();
      try {
        await c
            .post(Uri.parse('${CloudCfg.url}/functions/v1/crash'),
                headers: {'Content-Type': 'application/json', 'apikey': CloudCfg.key},
                body: jsonEncode({'install': _id, 'app': appVersion, 'message': cut('$error', 1000), 'stack': cut('${stack ?? ''}', 6000)}))
            .timeout(const Duration(seconds: 15));
      } finally {
        c.close();
      }
    } catch (_) {}
  }

  /// Tests: forget everything.
  static void reset() {
    _q.clear();
    _later?.cancel();
    _later = null;
    _sending = false;
    _lastOpen = 0;
    _prefs = null;
  }
}
