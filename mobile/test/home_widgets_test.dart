// The Home Screen and Lock Screen widgets (lib/native/home_widgets.dart, ios/LightlyLive/HomeWidgets.swift; 轻伴 first,
// Tengbo 2026-12-11: "甲 夜空" with "乙"'s 节气 and its seal, changing every 15 days, and "可以先做一下看看"): what the
// app hands the widget extension. Only the fast's start and goal, how full the last fast left the moon and until when,
// the next planned start, the plan as Today writes it, the sunrises and sunsets, and in 轻伴 the 节气 and the season's days.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/native/home_widgets.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final now = DateTime.utc(2026, 12, 11, 12).millisecondsSinceEpoch;

Future<Store> store({Map<String, dynamic>? cur, List<Map<String, dynamic>> fasts = const [], Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      'lang': 'zh',
      'profile': {'fastedBefore': true, 'safety': false},
      'planId': '16',
      'place': {'key': 'here', 'lat': 31.23, 'lon': 121.47, 'zone': 'Asia/Shanghai'},
      'cur': cur,
      'fasts': fasts,
      'prefs': <String, dynamic>{},
    }),
    ...prefs,
  });
  deviceZoneName = 'Asia/Shanghai';
  final s = Store();
  await s.load();
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => editionOverride = null);

  test('a running fast: its start and goal, the sky, and nothing about the person', () async {
    editionOverride = Edition.china;
    final s = await store(cur: {'start': now - 3 * H, 'goalH': 16, 'planId': '16'});
    final p = HomeWidgets.payload(s, now);
    expect(p['ed'], 'cn');
    expect(p['start'], now - 3 * H);
    expect(p['goal'], now - 3 * H + 16 * H);
    expect(p['plan'], '16+8', reason: '轻伴 writes plans 16+8');
    expect((p['sky'] as List).isNotEmpty, isTrue, reason: 'the sunrises and sunsets pick moon or sun while the app sleeps');
    expect(p.containsKey('rest'), isFalse, reason: 'no eating window while a fast runs');
    final text = jsonEncode(p);
    for (final word in ['weight', 'kg', 'streak', 'lat', 'lon', 'email', 'phone', 'Shanghai']) {
      expect(text.contains(word), isFalse, reason: 'never $word on the widget');
    }
  });

  test('the eating window: the moon rests as full as the last fast made it, and the next fast is a time', () async {
    editionOverride = Edition.china;
    final s = await store(fasts: [
      {'start': now - 18 * H, 'end': now - 2 * H, 'goalH': 16, 'planId': '16'},
    ]);
    final p = HomeWidgets.payload(s, now);
    expect(p.containsKey('start'), isFalse);
    expect(p['rest'], 1.0);
    expect(p['restUntil'], now - 2 * H + 8 * H);
    expect(p['lastMin'], 16 * 60);
    expect(p.containsKey('first'), isFalse);
  });

  test('before the first fast: marked as the first, the plan ready', () async {
    final s = await store();
    final p = HomeWidgets.payload(s, now);
    expect(p['first'], 1);
    expect(p['ed'], 'global');
    expect(p.containsKey('terms'), isFalse, reason: 'the 节气 are 轻伴\'s');
    expect(p.containsKey('spring'), isFalse);
  });

  test('轻伴: the 节气 in force and the next two, each from its first day, so the name changes while the app sleeps', () async {
    editionOverride = Edition.china;
    final s = await store();
    final t = HomeWidgets.payload(s, now)['terms'] as List;
    expect(t.length, 3);
    expect(t.map((e) => e[1]), ['大雪', '冬至', '小寒'], reason: '11 December 2026 is in 大雪 (7 to 21 December)');
    final first = DateTime.fromMillisecondsSinceEpoch(t[1][0] as int);
    expect([first.month, first.day, first.hour, first.minute], [12, 22, 0, 0], reason: '冬至 starts at midnight on its day');
    expect((t[0][0] as int) < now && now < (t[1][0] as int), isTrue);
  });

  test('节后轻断季: the season\'s days, the days with a fast, 元宵 night; Care mode hides the 21 days', () async {
    editionOverride = Edition.china;
    final first = addDays(dayKey(now), -6); // today is day 7
    final s = await store(
      fasts: [
        {'start': keyToMs(first) + 2 * H, 'end': keyToMs(first) + 18 * H, 'goalH': 16, 'planId': '16'},
        {'start': keyToMs(addDays(first, 3)) + 2 * H, 'end': keyToMs(addDays(first, 3)) + 18 * H, 'goalH': 16, 'planId': '16'},
      ],
      prefs: {Store.springPreviewKey: first},
    );
    final sp = HomeWidgets.payload(s, now)['spring'] as Map<String, dynamic>;
    expect(sp['days'], 21);
    expect(sp['lit'], [1, 4]);
    expect(sp['from'], keyToMs(first), reason: 'from the first day\'s start (the phone\'s midnight)');
    expect(sp['to'], keyToMs(addDays(first, 21)));
    expect((sp['lantern'] as List)[0], keyToMs(addDays(first, 6)) + 12 * H, reason: 'the test season\'s 元宵 is its day 7, noon to noon');
    expect(sp.containsKey('care'), isFalse);
  });

  test('节后轻断季 is off with 节日外观 off, and never in Bluemoon', () async {
    editionOverride = Edition.china;
    final first = addDays(dayKey(now), -6);
    var s = await store(prefs: {Store.springPreviewKey: first, Store.festiveOffKey: true});
    expect(HomeWidgets.payload(s, now).containsKey('spring'), isFalse);
    editionOverride = null;
    s = await store(prefs: {Store.springPreviewKey: first});
    expect(HomeWidgets.payload(s, now).containsKey('spring'), isFalse);
  });

  test('a cheat day or time off: quiet, so the widget offers no Start', () async {
    editionOverride = Edition.china;
    final s = await store();
    s.flex = Flex(bank: 0, used: [dayKey(now)]);
    expect(HomeWidgets.payload(s, now)['quiet'], 1);
  });
}
