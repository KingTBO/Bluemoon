// The running fast outside the app (lib/native/live.dart): what the iPhone's Live Activity and Android's Live Update are
// told, and when. Only the start, the goal, the language and the sky's turns ever leave the app's own state.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/native/live.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const oslo = Place('here', lat: 59.91, lon: 10.75, zone: 'Europe/Oslo');
const tromso = Place('pick', lat: 69.65, lon: 18.96, zone: 'Europe/Oslo');

Future<Store> store({Map<String, dynamic>? cur, bool live = true, bool care = false}) async {
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      'lang': 'zh',
      'profile': {'fastedBefore': true, 'safety': care},
      'planId': '16',
      'place': {'key': 'here', 'lat': 59.91, 'lon': 10.75, 'zone': 'Europe/Oslo'},
      'cur': cur,
      'fasts': <dynamic>[],
      'prefs': {if (!live) 'live': false},
    }),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.utc(2026, 11, 29, 12).millisecondsSinceEpoch;

  test('nothing to show without a running fast, or with the Me switch off', () async {
    expect(LiveFast.payload(await store(), now), isNull);
    expect(LiveFast.payload(await store(cur: {'start': now - 3 * H, 'goalH': 16}, live: false), now), isNull);
  });

  test('a running fast: its start, its goal, the language and the sky, nothing else', () async {
    final s = await store(cur: {'start': now - 3 * H, 'goalH': 16.5});
    final p = LiveFast.payload(s, now)!;
    expect(p.keys.toSet(), {'start', 'goal', 'goalH', 'lang', 'sky', 'marks', 'flame'});
    expect(p['flame'], now - 3 * H + 12 * H, reason: 'the flame lights 12 hours in');
    expect(p['marks'], [4 / 16.5, 8 / 16.5, 12 / 16.5]);
    expect(p['start'], now - 3 * H);
    expect(p['goal'], now - 3 * H + (16.5 * H).round());
    expect(p['goalH'], 16.5);
    expect(p['lang'], 'zh');
  });

  test('the stage signs: only inside the plan; no flame on 12 hours or less; none in Care mode or for a Ramadan fast', () async {
    expect(LiveFast.marks(16), [.25, .5, .75]);
    expect(LiveFast.marks(12), [4 / 12, 8 / 12, -1]);
    expect(LiveFast.marks(6), [4 / 6, -1, -1]);
    expect(LiveFast.marks(36), [4 / 36, 8 / 36, 12 / 36]);
    final short = LiveFast.payload(await store(cur: {'start': now - 3 * H, 'goalH': 12}), now)!;
    expect(short.containsKey('flame'), isFalse);
    expect(short['marks'], [4 / 12, 8 / 12, -1]);
    final ram = LiveFast.payload(await store(cur: {'start': now - 3 * H, 'goalH': 16, 'planId': 'ramadan'}), now)!;
    expect(ram.keys.toSet(), {'start', 'goal', 'goalH', 'lang', 'ram', 'sky'}, reason: 'Ramadan\'s words outside the app (0.193.0)');
    expect(ram['ram'], isTrue);
    final care = LiveFast.payload(await store(cur: {'start': now - 3 * H, 'goalH': 16}, care: true), now)!;
    expect(care.keys.toSet(), {'start', 'goal', 'goalH', 'lang', 'sky'});
  });

  test('the sky: a sunrise then a sunset each day, a day back to three ahead, in order', () {
    final turns = LiveFast.skyTurns(oslo, now);
    expect(turns.length, 10);
    for (var i = 1; i < turns.length; i++) {
      expect(turns[i][0], greaterThan(turns[i - 1][0]));
      expect(turns[i][1], isNot(turns[i - 1][1]), reason: 'rise and set take turns');
    }
    expect(turns.first[0], lessThan(now - 12 * H));
    expect(turns.last[0], greaterThan(now + 2 * D));
    // late November in Oslo: up around 08:40, down around 15:20 (UTC+1)
    final today = turns.where((t) => t[0] > now - 12 * H && t[0] < now + 12 * H).toList();
    final rise = DateTime.fromMillisecondsSinceEpoch(today.firstWhere((t) => t[1] == 1)[0], isUtc: true);
    final set = DateTime.fromMillisecondsSinceEpoch(today.firstWhere((t) => t[1] == 0)[0], isUtc: true);
    expect(rise.hour, 7);
    expect(set.hour, 14);
    // at noon the last turn before now is the sunrise: the sun
    expect(turns.lastWhere((t) => t[0] <= now)[1], 1);
  });

  test('polar night in Tromsø: one marker a day back that says night', () {
    final turns = LiveFast.skyTurns(tromso, DateTime.utc(2026, 12, 20, 12).millisecondsSinceEpoch);
    expect(turns.first[1], 0);
    expect(turns.where((t) => t[1] == 1), isEmpty);
  });

  testWidgets('the phone is told when a fast starts, every change, and when it ends', (t) async {
    final calls = <MethodCall>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('app.fasting/live'), (c) async {
      calls.add(c);
      return null;
    });
    final s = await store();
    LiveFast.attach(s);
    await t.pump();
    expect(calls.map((c) => c.method), ['clear'], reason: 'the app opens with no fast: anything left over goes');

    calls.clear();
    final start = DateTime.now().millisecondsSinceEpoch - 2 * H;
    s.start(planById('16'), start);
    await t.pump();
    expect(calls.single.method, 'show');
    expect((calls.single.arguments as Map)['start'], start);
    expect((calls.single.arguments as Map)['fresh'], false);

    // a change that does not touch the fast sends nothing new
    calls.clear();
    s.set(() => s.haptics = !s.haptics);
    await t.pump();
    expect(calls, isEmpty);

    // ended and kept: the Lock Screen shows its total
    final f = s.end(DateTime.now().millisecondsSinceEpoch)!;
    await t.pump();
    expect(calls.last.method, 'end');
    expect((calls.last.arguments as Map)['start'], f.start);
    expect((calls.last.arguments as Map)['end'], f.end);

    // the Me switch off while fasting: it goes at once
    calls.clear();
    s.start(planById('16'), DateTime.now().millisecondsSinceEpoch - H);
    await t.pump();
    s.set(() => s.liveOn = false);
    await t.pump();
    expect(calls.map((c) => c.method), ['show', 'clear']);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('app.fasting/live'), null);
    await t.pumpWidget(const SizedBox());
  });
}
