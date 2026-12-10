// The app's sounds, the set "Light" (lib/native/sounds.dart, docs/sounds.md; Tengbo picked it, 2026-12-07).
// A sound lands with its moment (Start, the end, a cheer, the wheels), never past the goal or for the flame,
// is silent from 22:00 to 07:00, and Me's Sounds switch turns them off and is kept with the settings.
// The phone-made notifications carry the same set: Goal reached, Time to start and the check-in each their own sound,
// none in quiet hours.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/main.dart';
import 'package:fasting_app/native/notify.dart';
import 'package:fasting_app/native/sounds.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'me_test.dart' show openMe, tapK;

Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<Store> openToday(WidgetTester t) async {
  SharedPreferences.setMockInitialValues({'lightly:v1': jsonEncode({'v': 1, 'onboarded': true})});
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  await t.binding.setSurfaceSize(const Size(412, 915));
  await t.pumpWidget(App(store: s));
  await settle(t, 300);
  return s;
}

void main() {
  setUp(() {
    Sounds.played.clear();
    Sounds.enabled = true;
    Sounds.quietNight = true;
    Sounds.clock = () => DateTime(2026, 12, 7, 12);
  });
  tearDown(() => Sounds.clock = DateTime.now);

  test('quiet hours are 22:00 to 07:00', () {
    expect(Sounds.quietAt(DateTime(2026, 12, 7, 21, 59)), isFalse);
    expect(Sounds.quietAt(DateTime(2026, 12, 7, 22)), isTrue);
    expect(Sounds.quietAt(DateTime(2026, 12, 7, 3)), isTrue);
    expect(Sounds.quietAt(DateTime(2026, 12, 7, 6, 59)), isTrue);
    expect(Sounds.quietAt(DateTime(2026, 12, 7, 7)), isFalse);
  });

  test('nothing plays in quiet hours or with the switch off; the wheel tick is held to one per 45 ms', () async {
    await Sounds.play('start');
    expect(Sounds.played, ['start']);
    Sounds.clock = () => DateTime(2026, 12, 7, 23);
    await Sounds.play('start');
    expect(Sounds.played, ['start'], reason: 'quiet hours');
    Sounds.clock = () => DateTime(2026, 12, 7, 12);
    Sounds.enabled = false;
    await Sounds.play('goal');
    expect(Sounds.played, ['start'], reason: 'switched off in Me');
    Sounds.enabled = true;
    Sounds.played.clear();
    await Sounds.play('tick');
    await Sounds.play('tick');
    expect(Sounds.played, ['tick'], reason: 'a fast spin of a wheel does not machine-gun');
  });

  test('every sound has its file, and the notification sounds are the same set', () {
    expect(Sounds.names.toSet(), {'start', 'goal', 'end_early', 'cheer_send', 'cheer_get', 'tick'});
    expect(Sounds.notify.values.every((f) => f.startsWith('bm_') && f.endsWith('.wav')), isTrue);
    for (final n in Sounds.names) {
      expect(File('assets/sounds/$n.wav').existsSync(), isTrue, reason: n);
    }
    for (final e in Sounds.notify.entries) {
      expect(File('assets/sounds/${e.key}.wav').existsSync(), isTrue, reason: 'iPhone copies ${e.value} from it');
      final raw = e.value.replaceAll('.wav', '');
      expect(File('android/app/src/main/res/raw/$raw.wav').existsSync() || File('android/app/src/main/res/raw/$raw.ogg').existsSync(), isTrue,
          reason: 'Android plays res/raw/$raw');
    }
  });

  test('Tengbo\'s picks (0.171.0, 0.175.0) are lossless 24-bit, 48 kHz stereo WAV', () {
    for (final f in ['assets/sounds/start.wav', 'assets/sounds/goal.wav', 'assets/sounds/checkin.wav', 'assets/sounds/time_to_start.wav',
        'assets/sounds/cheer_get.wav', 'assets/sounds/end_early.wav', 'android/app/src/main/res/raw/bm_goal2.wav', 'android/app/src/main/res/raw/bm_checkin2.wav',
        'android/app/src/main/res/raw/bm_start2.wav', 'android/app/src/main/res/raw/bm_cheer2.wav']) {
      final b = File(f).readAsBytesSync();
      final h = ByteData.sublistView(b, 0, 44);
      expect(String.fromCharCodes(b.sublist(8, 12)), 'WAVE', reason: f);
      expect(h.getUint16(20, Endian.little), 1, reason: '$f is plain PCM');
      expect(h.getUint16(22, Endian.little), 2, reason: '$f is stereo');
      expect(h.getUint32(24, Endian.little), 48000, reason: f);
      expect(h.getUint16(34, Endian.little), 24, reason: f);
    }
  });

  test('a notification sound is the very file the app plays, so both have the same, balanced level (0.175.2)', () {
    // levels come from tool/sounds/balance.py; a re-level must reach res/raw too, and iPhone copies from assets/sounds
    for (final e in Sounds.notify.entries) {
      final app = File('assets/sounds/${e.key}.wav').readAsBytesSync();
      final raw = File('android/app/src/main/res/raw/${e.value}').readAsBytesSync();
      expect(raw, app, reason: '${e.value} matches ${e.key}.wav');
    }
  });

  test('the cheer push names the cheer sound and the channel the app makes for it', () {
    // a changed cheer sound needs a new file name and channel id on both sides (docs/sounds.md)
    final push = File('../supabase/functions/cheer-push/index.ts').readAsStringSync();
    final main = File('android/app/src/main/kotlin/app/fasting/fasting_app/MainActivity.kt').readAsStringSync();
    expect(Sounds.notify['cheer_get'], 'bm_cheer2.wav');
    expect(push, contains("sound: '${Sounds.notify['cheer_get']}'"));
    expect(push, contains("channel_id: 'cheers2'"));
    expect(main, contains('listOf("cheers2")'));
    expect(main, contains('R.raw.bm_cheer2'));
  });

  test('a notification carries its own sound, none in quiet hours', () {
    final w = (title: 'T', body: 'B');
    expect(Planned(Notify.idGoal, 0, w).sound, 'bm_goal2.wav');
    expect(Planned(Notify.idGoal, 0, w, quiet: true).sound, isNull);
    expect(Planned(Notify.idStart, 0, w).sound, 'bm_start2.wav');
    expect(Planned(Notify.idStart + 6, 0, w).sound, 'bm_start2.wav');
    expect(Planned(Notify.idCheck, 0, w).sound, 'bm_checkin2.wav');
    expect(Planned(Notify.idBreak, 0, w).sound, 'bm_checkin2.wav');
  });

  testWidgets('Start has its sound, the hold is silent, a finished fast ends on the goal sound', (t) async {
    final s = await openToday(t);
    await t.tap(find.text('Start fast'));
    await settle(t, 300);
    expect(Sounds.played, ['start']);
    s.cur!.start -= 17 * H;
    s.save();
    await settle(t, 1100);
    Sounds.played.clear();
    // let go early: no sound at all, and nothing ends
    var g = await t.startGesture(t.getCenter(find.text('Hold to end fast')));
    await settle(t, 300);
    await g.up();
    await settle(t, 300);
    expect(Sounds.played, isEmpty, reason: 'the hold makes no sound (Tengbo, 2026-12-07)');
    expect(s.cur, isNotNull);
    g = await t.startGesture(t.getCenter(find.text('Hold to end fast')));
    await settle(t, 1600);
    await g.up();
    await settle(t, 1500);
    expect(s.cur, isNull);
    expect(Sounds.played, ['goal'], reason: 'a finished fast ends on the goal sound, and only that');
    await settle(t, 4000);
  });

  testWidgets('a fast ended long past its plan ends on the same goal sound, nothing bigger', (t) async {
    // Tengbo, 2026-12-07, picked "和目标音一样": going past the plan earns no sound of its own (no reward for longer fasts)
    final s = await openToday(t);
    await t.tap(find.text('Start fast'));
    await settle(t, 300);
    s.cur!.start -= 23 * H;
    s.save();
    await settle(t, 1100);
    Sounds.played.clear();
    final g = await t.startGesture(t.getCenter(find.text('Hold to end fast')));
    await settle(t, 1600);
    await g.up();
    await settle(t, 1500);
    expect(s.cur, isNull);
    expect(Sounds.played, ['goal']);
    await settle(t, 4000);
  });

  testWidgets('a fast ended before its goal ends on the gentle sound, never the goal\'s', (t) async {
    final s = await openToday(t);
    await t.tap(find.text('Start fast'));
    await settle(t, 300);
    s.cur!.start -= 3 * H;
    s.save();
    await settle(t, 1100);
    Sounds.played.clear();
    final g = await t.startGesture(t.getCenter(find.text('Hold to end fast')));
    await settle(t, 1600);
    await g.up();
    await settle(t, 1500);
    expect(s.cur, isNull);
    expect(Sounds.played, ['end_early']);
    await settle(t, 4000);
  });

  testWidgets('Me has a Sounds switch, kept with the settings', (t) async {
    final s = await openMe(t);
    expect(find.text('Sounds'), findsOneWidget);
    expect(s.sounds, isTrue);
    await tapK(t, 'sw-sounds', 400);
    expect(s.sounds, isFalse);
    expect(Sounds.enabled, isFalse);
    final s2 = Store();
    await s2.load();
    expect(s2.sounds, isFalse, reason: 'kept after a restart');
    expect(Sounds.enabled, isFalse);
    await tapK(t, 'sw-sounds', 400);
    expect(s.sounds, isTrue);
    expect(Sounds.played, contains('start'), reason: 'turning it on plays a sample');
  });

  // Tengbo, 2026-12-10, at 00:15 with sounds on and no sound: "why", then "add the 22:00 - 07:00 quiet hour a choice".
  // Me has "Quiet at night · 22:00 to 07:00" under Sounds, on by default; off, the sounds play at night too
  test('with Quiet at night off, a sound plays at 23:00', () async {
    Sounds.clock = () => DateTime(2026, 12, 7, 23);
    await Sounds.play('start');
    expect(Sounds.played, isEmpty, reason: 'on by default');
    Sounds.quietNight = false;
    await Sounds.play('start');
    expect(Sounds.played, ['start']);
    Sounds.enabled = false;
    await Sounds.play('goal');
    expect(Sounds.played, ['start'], reason: 'the Sounds switch still wins');
  });

  testWidgets('Me: Quiet at night under Sounds, kept with the settings, gone with the sounds off', (t) async {
    final s = await openMe(t);
    await t.ensureVisible(find.byKey(const ValueKey('sw-quiet')));
    await t.pump();
    expect(find.text('Quiet at night'), findsOneWidget);
    expect(find.text('22:00 to 07:00'), findsOneWidget);
    expect(s.quietNight, isTrue);
    expect(t.getRect(find.byKey(const ValueKey('sw-quiet'))).top, greaterThan(t.getRect(find.byKey(const ValueKey('sw-sounds'))).top), reason: 'under Sounds');
    await tapK(t, 'sw-quiet', 400);
    expect(s.quietNight, isFalse);
    expect(Sounds.quietNight, isFalse);
    final s2 = Store();
    await s2.load();
    expect(s2.quietNight, isFalse, reason: 'kept after a restart');
    await tapK(t, 'sw-sounds', 400);
    expect(find.byKey(const ValueKey('sw-quiet')), findsNothing, reason: 'nothing to keep quiet with the sounds off');
    Sounds.quietNight = true;
  });

  for (final lang in ['en', 'zh']) {
    testWidgets('Quiet at night fits a 360 pt phone ($lang)', (t) async {
      await openMe(t, lang: lang, size: const Size(360, 780));
      await t.ensureVisible(find.byKey(const ValueKey('sw-quiet')));
      await t.pump();
      final title = find.text(lang == 'zh' ? '夜间静音' : 'Quiet at night'), sub = find.text(lang == 'zh' ? '22:00 至 07:00' : '22:00 to 07:00');
      expect(title, findsOneWidget);
      expect(sub, findsOneWidget);
      final sw = t.getRect(find.byKey(const ValueKey('sw-quiet')));
      for (final f in [title, sub]) {
        expect(t.getRect(f).right, lessThanOrEqualTo(sw.left), reason: 'clear of the switch');
        // (one line is checked on a real build: the test font draws every letter as a 17 pt square)
      }
      expect(t.takeException(), isNull);
    });
  }
}
