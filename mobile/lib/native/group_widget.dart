import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/core.dart';
import '../core/edition.dart';
import '../core/now.dart';
import '../state/friends.dart';
import '../state/ram.dart';
import '../state/store.dart';
import '../ui/avatars.dart';

/// The group's Home Screen widget (0.263.0; Tengbo, 2026-12-14: "不打开App也看到朋友", then "先D1吧" and picked
/// "W2 头像" from pictures): the faces of one group in a row, lit for who is fasting, with the group's name and one line,
/// "3 fasting now". A widget of its own beside the fast's (home_widgets.dart), drawn by the same extension on iPhone
/// (GroupWidget in ios/LightlyLive/HomeWidgets.swift) and by GroupWidgets.kt on Android.
///
/// What it gets: the first group's name, and for each person their picture's name and one of four states (fasting,
/// goal reached, fasted today, not). Never a name, hours, times, days in a row, cheers or anything else of a friend's,
/// and nothing of the person's own fast; it stays on the phone. The phone cannot read the group without the app, so
/// the widget is as fresh as the app's last look: the app reads today's board when it opens or comes back (only while
/// a group widget is placed), and after three hours, or at midnight, the widget stops saying who is fasting and shows
/// the faces plainly until the app is opened again.
class GroupWidget {
  static const _ch = MethodChannel('app.fasting/widgets');
  static Store? _s;
  static String _sent = '-';
  static int _read = 0;

  /// How long a look at the group stays on the widget.
  static const fresh = 3 * H;

  /// Called once when the app opens.
  static void attach(Store s) {
    if (kIsWeb || !(Platform.isIOS || Platform.isAndroid)) return;
    _s = s;
    s.friends.addListener(sync);
    AppLifecycleListener(onResume: look);
    look();
  }

  static bool _zh(Store s) =>
      isChina || (s.lang == null ? WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'zh' : s.lang == 'zh');

  /// Today's rows of the widget's group as the app holds them now: the open group's, else its card's; null when
  /// neither has today.
  static List<FrRow>? rows(Friends f, String gid, String today) {
    final v = f.view;
    if (v != null && v.id == gid && v.wk.today == today && v.wk.b[6] != null) return v.wk.b[6];
    final w = f.wk[gid];
    return w != null && w.today == today ? w.b[6] : null;
  }

  /// A row's state for the widget: f = fasting, r = goal reached and still fasting, d = fasted today, n = not.
  static String state(Object? status) => switch (status) { 'fasting' => 'f', 'reached' => 'r', 'fasted' => 'd', _ => 'n' };

  /// What the widget draws from at [now]; null with no group to show (signed out, no group, Friends not offered).
  /// [plain]: the faces without who is fasting (Ramadan mode, whose days the widget does not draw).
  static Map<String, dynamic>? payload(Store s, int now) {
    final f = s.friends;
    if (!f.enabled || !f.signedIn || f.groups.isEmpty) return null;
    final g = f.groups.first, gid = g['group_id'] as String? ?? '', t = dayKey(now);
    final r = rows(f, gid, t);
    if (r == null) return null;
    final d = DateTime.fromMillisecondsSinceEpoch(now);
    final midnight = DateTime(d.year, d.month, d.day + 1).millisecondsSinceEpoch;
    final ram = s.ramMode(now);
    return {
      'v': 1,
      'lang': _zh(s) ? 'zh' : 'en',
      'name': g['name'] as String? ?? '',
      'until': ram ? now : (now + fresh < midnight ? now + fresh : midnight),
      'people': [
        for (final x in r.take(10))
          [findAvatar(x['avatar'] as String?) != null ? x['avatar'] : defaultIcon(x['user_id'] as String? ?? ''), ram ? 'n' : state(x['status'])],
      ],
    };
  }

  /// The app opened or came back: with a group widget placed, read today's board of its group (at most every two
  /// minutes), then hand it over.
  static Future<void> look() async {
    final s = _s;
    if (s == null) return;
    final f = s.friends;
    try {
      if (f.enabled && f.signedIn && f.groups.isNotEmpty && Now.ms() - _read > 2 * 60000 && await _ch.invokeMethod<bool>('groupOn') == true) {
        _read = Now.ms();
        await f.readFirst();
      }
    } on MissingPluginException {
      // a phone whose side is not built, and tests
    } catch (_) {
      // offline: the widget keeps what it has until it is stale
    }
    _sent = '-';
    sync();
  }

  /// Hands the widget the group when it changes ('' = nothing to show).
  static Future<void> sync() async {
    final s = _s;
    if (s == null) return;
    final now = Now.ms(), p = payload(s, now);
    // with no rows in hand but a group that exists, keep what the widget has
    if (p == null && s.friends.enabled && s.friends.signedIn && s.friends.groups.isNotEmpty) return;
    final key = p == null ? '' : jsonEncode({...p, 'until': null});
    if (key == _sent) return;
    _sent = key;
    try {
      await _ch.invokeMethod('group', p == null ? '' : jsonEncode(p));
    } on MissingPluginException {
      // tests
    } on PlatformException {
      // nothing to keep
    }
  }
}
