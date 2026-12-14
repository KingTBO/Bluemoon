// The group's Home Screen widget (0.263.0; Tengbo, 2026-12-14: "不打开App也看到朋友", then "先D1吧" and picked "W2 头像"):
// what the app hands it (lib/native/group_widget.dart). The first group's name and, per person, a picture and one of
// four states. Never a name, hours, times, days in a row or anything of the person's own fast.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/native/group_widget.dart';
import 'package:fasting_app/state/friends.dart';
import 'package:fasting_app/ui/avatars.dart';
import 'package:flutter_test/flutter_test.dart';

import 'friends_ui_test.dart' show FakeFriends, openFriends, settle;

final _tip = {'lightly:friends': jsonEncode({'tip': 1})};

void main() {
  test('a row\'s state: fasting, goal reached, fasted today, or not', () {
    expect(GroupWidget.state('fasting'), 'f');
    expect(GroupWidget.state('reached'), 'r');
    expect(GroupWidget.state('fasted'), 'd');
    for (final s in ['resting', 'none', null, 'anything']) {
      expect(GroupWidget.state(s), 'n');
    }
  });

  testWidgets('the open group: its name, a picture and a state per person, and nothing else', (t) async {
    final s = await openFriends(t, fake: FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)], cheers: []), prefs: _tip);
    final now = Friends.clock();
    final p = GroupWidget.payload(s, now)!;
    expect(p.keys.toSet(), {'v', 'lang', 'name', 'until', 'people'});
    expect(p['name'], 'Morning crew');
    expect(p['lang'], 'en');
    final rows = s.friends.view!.wk.b[6]!, people = p['people'] as List;
    expect(people.length, rows.length);
    for (var i = 0; i < rows.length; i++) {
      final e = people[i] as List;
      expect(e.length, 2);
      expect(findAvatar(e[0] as String), isNotNull, reason: 'a picture the widget has');
      expect(e[1], GroupWidget.state(rows[i]['status']));
    }
    // no name, hours, progress, streak or id of anyone reaches the widget
    final text = jsonEncode(p);
    for (final x in rows) {
      for (final key in ['display_name', 'user_id']) {
        final v = '${x[key] ?? ''}';
        if (v.length > 2) expect(text, isNot(contains(v)), reason: key);
      }
    }
    for (final w in ['progress', 'goal', 'streak', 'hours', 'start']) {
      expect(text, isNot(contains(w)));
    }
    // fresh for three hours, and never past midnight
    final d = DateTime.fromMillisecondsSinceEpoch(now), midnight = DateTime(d.year, d.month, d.day + 1).millisecondsSinceEpoch;
    expect(p['until'], lessThanOrEqualTo(now + GroupWidget.fresh));
    expect(p['until'], lessThanOrEqualTo(midnight));
    expect(p['until'], greaterThan(now));
    await settle(t);
  });

  testWidgets('signed out, or with no group: nothing to show', (t) async {
    final out = await openFriends(t, signed: false);
    expect(GroupWidget.payload(out, Friends.clock()), null);
    await settle(t);
    final none = await openFriends(t, fake: FakeFriends(groups: []), prefs: _tip);
    expect(GroupWidget.payload(none, Friends.clock()), null);
    await settle(t);
  });

  testWidgets('yesterday\'s board is never handed over as today\'s', (t) async {
    final s = await openFriends(t, fake: FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)], cheers: []), prefs: _tip);
    expect(GroupWidget.payload(s, Friends.clock() + D), null);
    await settle(t);
  });
}
