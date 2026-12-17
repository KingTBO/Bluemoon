// Phone-made notifications (lib/native/notify.dart, docs/push.md): Goal reached, Long fast check-in, Time to start.
// What should be waiting on the phone is worked out by Notify.want (pure), and attach/plan hand it to a pretend phone.
// Rules from Tengbo (2026-12-04): goal on time, check-in 4 hours past the goal (at 24 hours for someone who hasn't
// unlocked longer fasts), quiet 22:00 to 07:00, no check-in in Care mode, Time to start off by default and never during
// a fast or in Ramadan mode, and Tengbo's own words from notification_copy win over the built-in ones.
// Breaks (0.163.0, issue #366): a take-care note when someone marks themselves unwell and leaves the app (07:00 if that is
// in quiet hours), once per break, and a note at 08:00 the morning after a break ends; neither in Care mode.
import 'dart:convert';

import 'package:fasting_app/core/ramadan.dart' show ramadanOn;
import 'package:fasting_app/core/now.dart';
import 'package:fasting_app/core/core.dart' show deviceZoneName, dayKey;
import 'package:fasting_app/native/notify.dart';
import 'package:fasting_app/native/push.dart';
import 'package:fasting_app/screens/notify_sheet.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'me_test.dart' show seeded, step, k;

class FakeNotify implements NotifyPort {
  final String answer;
  bool exact;
  int asks = 0, exactAsks = 0;
  final waiting = <int, Planned>{};
  final log = <String>[];
  FakeNotify({this.answer = 'granted', this.exact = false});
  @override
  Future<void> init({required VoidCallback onTap}) async {}
  @override
  Future<String> ask() async {
    asks++;
    return answer;
  }

  @override
  Future<bool> canExact() async => exact;
  @override
  Future<void> askExact() async => exactAsks++;
  @override
  Future<void> cancel(List<int> ids) async {
    log.add('cancel');
    ids.forEach(waiting.remove);
  }

  @override
  Future<void> schedule(Planned n, {required bool zh, required bool exact}) async {
    log.add('${n.id}${exact ? '!' : ''}');
    waiting[n.id] = n;
  }
}

int at(int d, int h, [int m = 0]) => DateTime(2026, 12, 5 + d, h, m).millisecondsSinceEpoch;

Future<Store> store({Map<String, dynamic> extra = const {}, Map<String, Object> more = const {}}) async {
  SharedPreferences.setMockInitialValues({'lightly:v1': seeded(extra: extra), ...more});
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  return s;
}

Map<String, dynamic> fast(int start, num goalH) => {'cur': {'start': start, 'goalH': goalH, 'planId': '16'}, 'planId': '16'};

void main() {
  // Ramadan mode is switched off for the launch (0.269.0); these tests keep it working for when it comes back
  setUpAll(() => ramadanOn = true);
  tearDownAll(() => ramadanOn = false);
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    Notify.i.reset();
    Push.i.reset();
  });

  test('a 16 hour fast started at 08:00: Goal reached at 00:00 arrives quietly, the check-in waits for 07:00', () async {
    final s = await store(extra: fast(at(0, 8), 16));
    final w = Notify.want(s, Notify.i, at(0, 9), false);
    expect(w.map((x) => x.id), [Notify.idGoal, Notify.idCheck]);
    expect(w[0].at, at(1, 0));
    expect(w[0].title, 'Congratulations! You just managed to fast 16 hours 🎉');
    expect(w[0].body, 'Time to enjoy your meal!');
    expect(w[0].quiet, isTrue, reason: 'midnight is inside 22:00 to 07:00');
    expect(w[1].at, at(1, 7), reason: '04:00 is quiet, so the check-in waits for the morning');
    expect(w[1].title, 'Hey, still fasting? 👋');
  });

  test('started at 18:00: goal at 10:00 with sound, the check-in 4 hours later at 14:00', () async {
    final s = await store(extra: fast(at(0, 18), 16));
    final w = Notify.want(s, Notify.i, at(0, 19), true);
    expect(w[0].at, at(1, 10));
    expect(w[0].quiet, isFalse);
    expect(w[0].title, '恭喜！你刚刚完成了 16 小时断食 🎉');
    expect(w[1].at, at(1, 14));
    expect(w[1].title, '嘿，还在断食吗？👋');
  });

  test('a 22 hour goal without 24 hours unlocked: the check-in comes at 24 hours, not 26', () async {
    final s = await store(extra: fast(at(0, 12), 22));
    expect(Notify.want(s, Notify.i, at(0, 13), false)[1].at, at(1, 12));
    s.unlocked[24] = at(-10, 0);
    expect(Notify.want(s, Notify.i, at(0, 13), false)[1].at, at(1, 14), reason: 'unlocked: 4 hours past the goal');
  });

  test('Care mode: Goal reached only, no check-in for now (Tengbo, 2026-12-05)', () async {
    final s = await store(extra: {...fast(at(0, 12), 16), 'profile': {'fastedBefore': true, 'safety': true}});
    expect(Notify.want(s, Notify.i, at(0, 13), false).map((x) => x.id), [Notify.idGoal]);
  });

  test('a goal already passed is not planned again; switches off mean nothing waits', () async {
    final s = await store(extra: fast(at(0, 8), 16));
    expect(Notify.want(s, Notify.i, at(1, 1), false).map((x) => x.id), [Notify.idCheck]);
    Notify.i.on = {'goal': false, 'check': false, 'start': false};
    expect(Notify.want(s, Notify.i, at(0, 9), false), isEmpty);
  });

  test('a cheat day: no Time to start until it ends; taking it back plans them again (Tengbo, 2026-12-17)', () async {
    Notify.i.on = {...Notify.defaults, 'start': true};
    final s = await store(extra: {'prefs': {'usualStart': '20:00'}, 'flex': {'bank': 0, 'used': [dayKey(at(1, 12))]}});
    final w = Notify.want(s, Notify.i, at(0, 9), false).where((x) => x.id >= Notify.idStart && x.id < Notify.idStart + 7);
    expect(w.first.at, at(2, 20), reason: "tonight's fast would end on the cheat day, and the cheat day itself is quiet");
    final back = await store(extra: {'prefs': {'usualStart': '20:00'}});
    expect(Notify.want(back, Notify.i, at(0, 9), false).first.at, at(0, 20));
  });

  test('Time to start: off by default; on, the next 7 days at the usual time, not while a fast runs, not in Ramadan mode', () async {
    final s = await store(extra: {'prefs': {'usualStart': '20:00'}});
    expect(Notify.want(s, Notify.i, at(0, 9), false), isEmpty, reason: 'off until switched on');
    Notify.i.on = {...Notify.defaults, 'start': true};
    final w = Notify.want(s, Notify.i, at(0, 9), false);
    expect(w.map((x) => x.at), [for (var d = 0; d < 7; d++) at(d, 20)]);
    expect(w.map((x) => x.id), [for (var i = 0; i < 7; i++) Notify.idStart + i]);
    expect(w[0].title, 'Ready for your 18:6? 🌙');
    expect(Notify.want(s, Notify.i, at(0, 21), false).first.at, at(1, 20), reason: "today's time has passed");

    final f = await store(extra: {'prefs': {'usualStart': '20:00'}, ...fast(at(0, 19), 16)});
    final starts = Notify.want(f, Notify.i, at(0, 19, 30), false).where((x) => x.id >= Notify.idStart).map((x) => x.at);
    expect(starts.first, at(1, 20), reason: 'the fast (with its check-in) runs until 15:00 tomorrow, so tonight is skipped');
    // Ramadan mode (0.186.0): chosen, and in season (here the test page's preview: 5 December is day 11)
    final r = await store(extra: {'prefs': {'usualStart': '20:00'}, 'ramOn': true}, more: {'bluemoon:ramPreview': '2026-11-25'});
    expect(Notify.want(r, Notify.i, at(0, 9), false), isEmpty, reason: 'Ramadan mode has its own times');
  });

  test('a Ramadan day: its note is iftar, it rings at any hour, and there is no check-in', () async {
    final s = await store(extra: {'ramOn': true, 'cur': {'start': at(0, 6), 'goalH': 9.5, 'planId': 'ramadan'}}, more: {'bluemoon:ramPreview': '2026-11-25'});
    final w = Notify.want(s, Notify.i, at(0, 9), false);
    expect(w.map((x) => x.id), [Notify.idGoal]);
    expect(w.single.title, 'Iftar time');
    expect(w.single.quiet, isFalse);
    expect(Notify.want(s, Notify.i, at(0, 9), true).single.title, '开斋时间到了');
  });

  test("Tengbo's words from the table win; an empty title falls back to the built-in words", () async {
    final s = await store(extra: fast(at(0, 18), 16));
    Notify.i.copy = {
      'goal:en': {'title': 'You did it: {hours} h', 'body': 'Nice one.'},
      'check:en': {'title': '  ', 'body': 'ignored'},
    };
    final w = Notify.want(s, Notify.i, at(0, 19), false);
    expect(w[0].title, 'You did it: 16 h');
    expect(w[0].body, 'Nice one.');
    expect(w[1].title, 'Hey, still fasting? 👋');
  });

  test('the first fast asks once; on Android also for exact alarms once; plan schedules Goal reached exact', () async {
    final s = await store();
    final p = FakeNotify();
    Notify.port = () => p;
    Notify.enabled = () => true;
    Notify.os = () => 'android';
    Notify.clock = Now.ms;
    await Notify.i.attach(s);
    expect(p.asks, 0, reason: 'nothing is asked when the app opens');
    s.start(s.plan, DateTime.now().millisecondsSinceEpoch);
    await pumpEventQueue();
    expect(p.asks, 1);
    expect(p.exactAsks, 1);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    await pumpEventQueue();
    expect(p.waiting.keys, containsAll([Notify.idGoal, Notify.idCheck]));
    expect(p.log, contains('${Notify.idGoal}!'), reason: 'Goal reached must be on time');
    s.end(DateTime.now().millisecondsSinceEpoch);
    s.start(s.plan, DateTime.now().millisecondsSinceEpoch);
    await pumpEventQueue();
    expect(p.asks, 1, reason: 'asked once only');
    expect(p.exactAsks, 1);
    expect(jsonDecode(s.prefs!.getString('bluemoon:notify')!)['asked'], isTrue);

    await Notify.i.setOn('goal', false);
    expect(p.waiting.keys, isNot(contains(Notify.idGoal)));
    expect(jsonDecode(s.prefs!.getString('bluemoon:notify')!)['on']['goal'], isFalse);
  });

  testWidgets('Me, Notifications: four switches for your fast; Time to start waits for a usual start time', (t) async {
    final s = await store();
    Notify.port = () => FakeNotify();
    Notify.enabled = () => true;
    Notify.os = () => 'ios';
    await t.runAsync(() => Notify.i.attach(s));
    await t.binding.setSurfaceSize(const Size(412, 915));
    await t.pumpWidget(CupertinoApp(home: Builder(builder: (c) => CupertinoButton(key: const ValueKey('open'), onPressed: () => notifySheet(c, s), child: const Text('open')))));
    await t.tap(k('open'));
    await step(t, 800);
    bool val(String key) => t.widget<CupertinoSwitch>(find.descendant(of: k(key), matching: find.byType(CupertinoSwitch))).value;
    expect(find.text('Notifications'), findsOneWidget);
    expect(val('nt-goal'), isTrue);
    expect(val('nt-check'), isTrue);
    expect(val('nt-start'), isFalse);
    expect(val('nt-breaks'), isTrue, reason: 'Breaks starts on');
    expect(find.text('Breaks'), findsOneWidget);
    expect(find.text("When you're unwell, and when a break ends"), findsOneWidget);
    expect(find.text('Set your usual start time in Me first'), findsOneWidget);
    expect(k('nt-cheer'), findsNothing, reason: 'signed out: no Friends part');
    expect(notifyValue(s, false), 'On');

    await t.tap(find.descendant(of: k('nt-check'), matching: find.byType(CupertinoSwitch)));
    await step(t, 400);
    expect(val('nt-check'), isFalse);
    expect(Notify.i.isOn('check'), isFalse);

    s.usualStart = '20:00';
    s.save();
    await step(t, 400);
    expect(find.text('Every day at 20:00'), findsOneWidget);
    await t.tap(find.descendant(of: k('nt-start'), matching: find.byType(CupertinoSwitch)));
    await step(t, 400);
    expect(val('nt-start'), isTrue);
    await t.pumpWidget(const SizedBox());
    await step(t, 600);
  });
  Map<String, dynamic> off(String kind, int start, int days, {int? endedAt}) => {
        'off': [
          {'id': 'o$start', 'kind': kind, 'start': start, 'days': days, 'endedAt': ?endedAt},
        ],
      };

  group('Breaks: the morning after a break ends', () {
    test('a 3 day travel break that starts on the 5th ends at midnight on the 8th: the note is at 08:00 on the 8th', () async {
      final s = await store(extra: off('travel', at(0, 10), 3));
      final w = Notify.want(s, Notify.i, at(0, 12), false);
      expect(w.map((x) => x.id), [Notify.idBreak]);
      expect(w[0].at, at(3, 8));
      expect(w[0].quiet, isFalse);
      expect(w[0].title, 'Your break is over ✨');
      expect(w[0].body, 'Pick up where you left off whenever you like. No rush.');
    });

    test('an unwell break has its own words, in English and 中文', () async {
      final s = await store(extra: off('unwell', at(0, 10), 14));
      final en = Notify.want(s, Notify.i, at(0, 12), false).single;
      expect(en.at, at(14, 8));
      expect(en.title, 'Hoping you feel better 🌿');
      expect(en.body, "Your rest has ended. Start a fast only when you feel ready. There's no rush.");
      final zh = Notify.want(s, Notify.i, at(0, 12), true).single;
      expect(zh.title, '希望你好多了 🌿');
      expect(Notify.want(await store(extra: off('travel', at(0, 10), 2)), Notify.i, at(0, 12), true).single.title, '休息结束了 ✨');
    });

    test('none in Care mode, none with Breaks off, none for a break that was ended early or is over', () async {
      final care = await store(extra: {...off('unwell', at(0, 10), 14), 'profile': {'fastedBefore': true, 'safety': true}});
      expect(Notify.want(care, Notify.i, at(0, 12), false), isEmpty);
      final s = await store(extra: off('unwell', at(0, 10), 14));
      Notify.i.on = {...Notify.defaults, 'breaks': false};
      expect(Notify.want(s, Notify.i, at(0, 12), false), isEmpty);
      Notify.i.on = {...Notify.defaults};
      final ended = await store(extra: off('unwell', at(0, 10), 14, endedAt: at(2, 9)));
      expect(Notify.want(ended, Notify.i, at(2, 10), false), isEmpty, reason: 'ended early: the break is no longer running');
      expect(Notify.want(s, Notify.i, at(15, 9), false), isEmpty, reason: 'the morning has passed');
    });

    test('not while a fast is running through that morning', () async {
      final s = await store(extra: {...off('travel', at(0, 10), 1), ...fast(at(0, 20), 16)});
      expect(Notify.want(s, Notify.i, at(0, 21), false).map((x) => x.id), [Notify.idGoal, Notify.idCheck], reason: 'the fast runs until 16:00 on the 6th');
    });

    test("Tengbo's words from the table win for the break notes too", () async {
      final s = await store(extra: off('travel', at(0, 10), 2));
      Notify.i.copy = {
        'break_over_travel:en': {'title': 'Welcome back', 'body': 'Whenever you like.'},
      };
      final w = Notify.want(s, Notify.i, at(0, 12), false).single;
      expect(w.title, 'Welcome back');
      expect(w.body, 'Whenever you like.');
    });
  });

  group('Breaks: the take-care note', () {
    late FakeNotify p;
    late Store s;
    tearDown(() => Notify.clock = Now.ms);
    Future<void> open({Map<String, dynamic> extra = const {}, int now = 0}) async {
      s = await store(extra: extra);
      p = FakeNotify();
      Notify.port = () => p;
      Notify.enabled = () => true;
      Notify.os = () => 'ios';
      Notify.clock = () => now;
      await Notify.i.attach(s);
    }

    Future<void> settle() async {
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 350));
      await pumpEventQueue();
    }

    test('marked unwell, then leaving the app: the note comes a few seconds later, once', () async {
      final noon = at(0, 12);
      await open(now: noon);
      s.startOff('unwell', 14, noon);
      await settle();
      expect(p.waiting.containsKey(Notify.idCare), isFalse, reason: 'nothing while the app is open');
      await Notify.i.leftApp();
      final n = p.waiting[Notify.idCare]!;
      expect(n.at, noon + 3000);
      expect(n.quiet, isFalse);
      expect(n.title, 'Take care of yourself 🍵');
      expect(n.body, 'Nothing to do but rest. Your streak is safe.');
      p.waiting.clear();
      await Notify.i.leftApp();
      expect(p.waiting.containsKey(Notify.idCare), isFalse, reason: 'once per break');
    });

    test('in quiet hours the note waits for 07:00', () async {
      final night = at(0, 23);
      await open(now: night);
      s.startOff('unwell', 14, night);
      await settle();
      await Notify.i.leftApp();
      expect(p.waiting[Notify.idCare]!.at, at(1, 7));
    });

    test('a travel break gets no take-care note; neither does Care mode; neither does Breaks off', () async {
      final noon = at(0, 12);
      await open(now: noon);
      s.startOff('travel', 3, noon);
      await settle();
      await Notify.i.leftApp();
      expect(p.waiting.containsKey(Notify.idCare), isFalse);

      Notify.i.reset();
      await open(extra: {'profile': {'fastedBefore': true, 'safety': true}}, now: noon);
      s.startOff('unwell', 14, noon);
      await settle();
      await Notify.i.leftApp();
      expect(p.waiting.containsKey(Notify.idCare), isFalse, reason: 'Care mode');

      Notify.i.reset();
      await open(now: noon);
      Notify.i.on = {...Notify.defaults, 'breaks': false};
      s.startOff('unwell', 14, noon);
      await settle();
      await Notify.i.leftApp();
      expect(p.waiting.containsKey(Notify.idCare), isFalse, reason: 'Breaks off');
    });

    test('the break ended before leaving the app: no note', () async {
      final noon = at(0, 12);
      await open(now: noon);
      s.startOff('unwell', 14, noon);
      await settle();
      s.endOff(noon);
      await settle();
      await Notify.i.leftApp();
      expect(p.waiting.containsKey(Notify.idCare), isFalse);
    });

    test('a note waiting for 07:00 is taken back when the break ends before then', () async {
      var now = at(0, 23);
      await open(now: now);
      Notify.clock = () => now;
      s.startOff('unwell', 14, now);
      await settle();
      await Notify.i.leftApp();
      expect(p.waiting.containsKey(Notify.idCare), isTrue);
      now = at(0, 23, 30);
      s.endOff(now);
      await settle();
      expect(p.waiting.containsKey(Notify.idCare), isFalse);
    });

    test('a break that was already running when this came in gets no late note', () async {
      final noon = at(0, 12);
      await open(extra: off('unwell', at(0, 9), 14), now: noon);
      await settle();
      await Notify.i.leftApp();
      expect(p.waiting.containsKey(Notify.idCare), isFalse);
      expect(p.waiting.containsKey(Notify.idBreak), isTrue, reason: 'its morning note is still planned');
    });
  });
}
