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

Future<Store> store({Map<String, dynamic>? cur, bool live = true, bool care = false, List<dynamic> fasts = const [], Map<String, dynamic> more = const {}}) async {
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      'lang': 'zh',
      'profile': {'fastedBefore': true, 'safety': care},
      'planId': '16',
      'place': {'key': 'here', 'lat': 59.91, 'lon': 10.75, 'zone': 'Europe/Oslo'},
      'cur': cur,
      'fasts': fasts,
      'prefs': {if (!live) 'live': false},
      ...more,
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
    expect(p.keys.toSet(), {'start', 'goal', 'goalH', 'lang', 'sky', 'marks', 'flame'}, reason: 'the stage signs are back since 0.250.0');
    expect(p['flame'], now - 3 * H + 12 * H, reason: 'the flame lights 12 hours in');
    expect(p['marks'], [4 / 16.5, 8 / 16.5, 12 / 16.5]);
    expect(p['start'], now - 3 * H);
    expect(p['goal'], now - 3 * H + (16.5 * H).round());
    expect(p['goalH'], 16.5);
    expect(p['lang'], 'zh');
  });

  testWidgets('the stage line tapped outside the app (0.247.0): Today, and "Your body now" over it only while a fast runs', (t) async {
    final tabs = <int>[];
    var body = 0;
    final s = await store(cur: {'start': now - 3 * H, 'goalH': 16});
    s.goTab = tabs.add;
    s.showBody = () => body++;
    LiveFast.openBody(s);
    await t.pump();
    expect(tabs, [0]);
    expect(body, 1);
    final idle = await store();
    idle.goTab = tabs.add;
    idle.showBody = () => body++;
    LiveFast.openBody(idle);
    await t.pump();
    expect(tabs, [0, 0], reason: 'with no fast running only Today opens (Tengbo, 2026-12-13)');
    expect(body, 1);
    final care = await store(cur: {'start': now - 3 * H, 'goalH': 16}, care: true);
    care.goTab = tabs.add;
    care.showBody = () => body++;
    LiveFast.openBody(care);
    await t.pump();
    expect(body, 1, reason: 'Care mode has no such sheet');
  });

  test('the stage signs and the flame: only inside the plan; no flame on 12 hours or less; none in Care mode or for a Ramadan fast', () async {
    expect(LiveFast.marks(16), [.25, .5, .75]);
    expect(LiveFast.marks(12), [4 / 12, 8 / 12, -1]);
    expect(LiveFast.marks(6), [4 / 6, -1, -1]);
    expect(LiveFast.marks(36), [4 / 36, 8 / 36, 12 / 36]);
    final short = LiveFast.payload(await store(cur: {'start': now - 3 * H, 'goalH': 12}), now)!;
    expect(short.containsKey('flame'), isFalse);
    expect(short['marks'], [4 / 12, 8 / 12, -1]);
    final ram = LiveFast.payload(await store(cur: {'start': now - 3 * H, 'goalH': 16, 'planId': 'ramadan'}), now)!;
    expect(ram.keys.toSet(), {'start', 'goal', 'goalH', 'lang', 'ram', 'sky'}, reason: 'Ramadan\'s words outside the app (0.196.0)');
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

    // ended and kept: the eating window follows on the Lock Screen (0.212.0)
    final f = s.end(DateTime.now().millisecondsSinceEpoch)!;
    await t.pump();
    expect(calls.last.method, 'show');
    expect((calls.last.arguments as Map)['win'], true);
    expect((calls.last.arguments as Map)['start'], f.end);
    expect((calls.last.arguments as Map)['goal'], f.end! + 8 * H, reason: 'the window follows the goal, as on Today: 8 hours to eat');

    // the Me switch off while fasting: it goes at once
    calls.clear();
    s.start(planById('16'), DateTime.now().millisecondsSinceEpoch - H);
    await t.pump();
    s.set(() => s.liveOn = false);
    await t.pump();
    expect(calls.map((c) => c.method), ['show', 'clear']);

    // a Ramadan fast still ends on its total: no eating window outside the app after it
    calls.clear();
    s.set(() => s.liveOn = true);
    await t.pump();
    s.set(() => s.cur = CurFast(start: DateTime.now().millisecondsSinceEpoch - 3 * H, goalH: 14, planId: 'ramadan'));
    await t.pump();
    s.end(DateTime.now().millisecondsSinceEpoch);
    await t.pump();
    expect(calls.last.method, 'end');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('app.fasting/live'), null);
    await t.pumpWidget(const SizedBox());
  });

  group('the eating window (0.212.0)', () {
    // a 16 hour fast that ended at 08:00 Oslo time: 8 hours to eat, the next fast planned for 16:00
    final end = DateTime.utc(2026, 12, 11, 7).millisecondsSinceEpoch, planned = end + 8 * H;
    List<dynamic> last({double h = 16, String plan = '16'}) => [
      {'id': 'a', 'start': end - (h * H).round(), 'end': end, 'goalH': 16, 'plan': plan},
    ];

    test('the next fast as a clock time, the moon as full as the last fast made it, and nothing about the person', () async {
      final s = await store(fasts: last());
      final p = LiveFast.payload(s, end + 3 * H)!;
      expect(p.keys.toSet(), {'win', 'start', 'goal', 'goalH', 'lastH', 'lastP', 'until', 'lang', 'sky'});
      expect(p['win'], true);
      expect(p['start'], end);
      expect(p['goal'], planned);
      expect(p['goalH'], 8);
      expect(p['lastH'], 16);
      expect(p['lastP'], 1.0);
      expect(p['until'], planned + 16 * H, reason: '"Time to fast" until the fast it leads to would have reached its goal');
    });

    test('after an early end the moon keeps the part it reached', () async {
      final s = await store(fasts: last(h: 10));
      final p = LiveFast.payload(s, end + H)!;
      expect(p['lastP'], 10 / 16);
      expect(p['lastH'], 10);
      expect(p['goal'], end + 8 * H, reason: 'the window follows the goal, as on Today');
    });

    test('it stays through "Time to fast", then goes once that fast would have been over', () async {
      final s = await store(fasts: last());
      expect(LiveFast.payload(s, planned + 2 * H), isNotNull);
      expect(LiveFast.payload(s, planned + 16 * H), isNull);
    });

    test('nothing with the Me switch off, on a break or a cheat day, or after a Ramadan or sunset fast', () async {
      expect(LiveFast.payload(await store(fasts: last(), live: false), end + H), isNull);
      expect(LiveFast.payload(await store(fasts: last(plan: 'ramadan')), end + H), isNull);
      expect(LiveFast.payload(await store(fasts: last(plan: 'sunna')), end + H), isNull);
      final cheat = await store(fasts: last(), more: {
        'flex': {'bank': 0, 'used': [dayKey(end + H)]},
      });
      expect(LiveFast.payload(cheat, end + H), isNull, reason: 'a cheat day today');
      final ahead = await store(fasts: last(), more: {
        'flex': {'bank': 0, 'used': [dayKey(planned + 16 * H)]},
      });
      expect(LiveFast.payload(ahead, end + H), isNull, reason: 'a cheat day that skips the next fast');
      final away = await store(fasts: last(), more: {
        'off': [
          {'id': 'o', 'kind': 'travel', 'start': end, 'days': 3},
        ],
      });
      expect(LiveFast.payload(away, end + H), isNull);
    });

    test('Start outside the app: starts at once, but leaves a late tap and a long fast to Today', () async {
      final s = await store(fasts: last());
      expect(LiveFast.startFromLink(s, planned + 10 * 60 * 1000), isTrue);
      expect(s.cur!.start, planned + 10 * 60 * 1000);

      final late = await store(fasts: last());
      expect(LiveFast.startFromLink(late, planned + 40 * 60 * 1000), isFalse, reason: 'Today offers Start from the planned time');
      expect(late.cur, isNull);

      final early = await store(fasts: last());
      expect(LiveFast.startFromLink(early, end + 2 * H), isTrue, reason: 'starting before the planned time is fine');

      final long = await store(fasts: last(), more: {'planId': '24'});
      expect(LiveFast.startFromLink(long, planned), isFalse, reason: 'a 24 hour fast keeps its warning on Today');
      expect(long.cur, isNull);

      final running = await store(cur: {'start': end, 'goalH': 16}, fasts: last());
      expect(LiveFast.startFromLink(running, planned), isFalse);
      expect(running.cur!.start, end);
    });
  });
}
