// Bluemoon follows 轻伴's fast on one iPhone (lib/native/follow.dart; Tengbo, 2026-12-28, for testing both apps): a switch
// on the test page, off for everyone and shown only where 轻伴's fast is on the phone too.
import 'dart:convert';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/native/follow.dart';
import 'package:fasting_app/native/home_widgets.dart';
import 'package:fasting_app/screens/phone_check.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/clock.dart';

final noon = DateTime(2026, 12, 28, 12);
final now = noon.millisecondsSinceEpoch;

Future<Store> store({Map<String, dynamic>? cur, List<Map<String, dynamic>> fasts = const [], bool on = true, bool care = false}) async {
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({
      'v': 1,
      'onboarded': true,
      'lang': 'en',
      'profile': {'fastedBefore': true, 'safety': care},
      'planId': care ? '13' : '16',
      'cur': cur,
      'fasts': fasts,
      'prefs': <String, dynamic>{},
    }),
    if (on) FollowCn.onKey: true,
    if (on) FollowCn.sinceKey: now - 40 * H,
  });
  final s = Store();
  await s.load();
  return s;
}

/// What 轻伴 keeps on the phone, made by 轻伴's own code, so the two can never drift apart.
Future<Map> cn({int? start, double goalH = 16, List<Fast> fasts = const []}) async {
  editionOverride = Edition.china;
  final s = await store(on: false);
  s.fasts = fasts;
  if (start != null) s.cur = CurFast(start: start, goalH: goalH, planId: 'custom');
  final o = jsonDecode(jsonEncode(HomeWidgets.payload(s, now))) as Map;
  editionOverride = null;
  return o;
}

Fast f(int a, int b, [double g = 16]) => Fast(id: 'f$b', start: a, end: b, goalH: g, plan: '16');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => pinNow(noon));
  tearDown(() {
    editionOverride = null;
    FollowCn.there.value = false;
  });

  test('a fast started in 轻伴 starts here too, from the same minute and with its goal', () async {
    final o = await cn(start: now - 3 * H, goalH: 18);
    final s = await store();
    expect(FollowCn.follow(s, o, now), isTrue);
    expect(s.cur!.start, now - 3 * H);
    expect(s.cur!.goalH, 18);
    expect(s.planId, '18');
    expect(s.cur!.reached, isFalse);
  });

  test('its start and its goal follow when they change there', () async {
    final a = await cn(start: now - 3 * H), b = await cn(start: now - 5 * H, goalH: 14);
    final s = await store();
    FollowCn.follow(s, a, now);
    FollowCn.follow(s, b, now);
    expect(s.cur!.start, now - 5 * H);
    expect(s.cur!.goalH, 14);
    expect(s.planId, 'custom');
  });

  test('it ends at the minute it ended there, and the next one starts', () async {
    final a = await cn(start: now - 20 * H);
    final ended = await cn(fasts: [f(now - 20 * H, now - 3 * H)]);
    final next = await cn(start: now - H, fasts: [f(now - 20 * H, now - 3 * H)]);
    var s = await store();
    FollowCn.follow(s, a, now - 10 * H);
    FollowCn.follow(s, ended, now);
    expect(s.cur, isNull);
    expect((s.fasts.single.start, s.fasts.single.end), (now - 20 * H, now - 3 * H));

    // Bluemoon stayed closed while 轻伴 ended one and began another
    s = await store();
    FollowCn.follow(s, a, now - 10 * H);
    FollowCn.follow(s, next, now);
    expect(s.fasts.single.end, now - 3 * H);
    expect(s.cur!.start, now - H);
  });

  test('its start moved there just before it ended: the kept fast has the moved start', () async {
    final a = await cn(start: now - 18 * H), b = await cn(fasts: [f(now - 20 * H, now - H)]);
    final s = await store();
    FollowCn.follow(s, a, now - 10 * H);
    FollowCn.follow(s, b, now);
    expect((s.fasts.single.start, s.fasts.single.end), (now - 20 * H, now - H));
  });

  test('a fast begun and ended while Bluemoon stayed closed is added once; one from before the switch is not', () async {
    final o = await cn(fasts: [f(now - 20 * H, now - 3 * H)]);
    final s = await store();
    FollowCn.follow(s, o, now);
    FollowCn.follow(s, o, now);
    expect(s.fasts, hasLength(1));
    final old = await store();
    await old.prefs!.setInt(FollowCn.sinceKey, now - H);
    FollowCn.follow(old, o, now);
    expect(old.fasts, isEmpty);
  });

  test('under 10 minutes 轻伴 keeps nothing, so neither does this one', () async {
    final before = [f(now - 40 * H, now - 24 * H)];
    final a = await cn(start: now - 5 * 60000, fasts: before), b = await cn(fasts: before);
    final s = await store();
    FollowCn.follow(s, a, now);
    final had = s.fasts.length;
    expect(s.cur, isNotNull);
    FollowCn.follow(s, b, now);
    expect(s.cur, isNull);
    expect(s.fasts, hasLength(had));
  });

  test("a tap on 轻伴's widget that 轻伴 has not finished yet, or 轻伴 emptied, never throws a fast away", () async {
    final before = [f(now - 60 * H, now - 44 * H)];
    final a = await cn(start: now - 20 * H, fasts: before);
    // WidgetSnapshot.patch(end): no start, the new length, the last fast still the one before
    final tapped = await cn(fasts: before)..['lastMin'] = 20 * 60;
    final s = await store();
    FollowCn.follow(s, a, now - H);
    expect(FollowCn.follow(s, tapped, now), isFalse);
    expect(s.cur!.start, now - 20 * H);
    expect(FollowCn.follow(s, await cn(), now), isFalse);
    expect(s.cur, isNotNull);
    FollowCn.follow(s, await cn(fasts: [...before, f(now - 20 * H, now)]), now);
    expect(s.fasts.last.end, now);
  });

  test('what is done in Bluemoon itself stays', () async {
    final o = await cn(start: now - 6 * H);
    final s = await store();
    FollowCn.follow(s, o, now);
    s.editStart(now - 7 * H, now);
    FollowCn.follow(s, o, now);
    expect(s.cur!.start, now - 7 * H);
    s.end(now - H);
    FollowCn.follow(s, o, now);
    FollowCn.follow(s, await cn(start: now - 6 * H, goalH: 18), now);
    expect(s.cur, isNull, reason: 'ended here: it does not start again');
    expect(s.fasts, hasLength(1));
  });

  test("Bluemoon's own rules stay: a cheat day waits, Care mode keeps its plan", () async {
    final o = await cn(start: now - 2 * H, goalH: 20);
    final s = await store();
    s.useCheat(dayKey(now));
    expect(FollowCn.follow(s, o, now), isFalse);
    expect(s.cur, isNull);
    s.undoCheat(dayKey(now));
    expect(FollowCn.follow(s, o, now), isTrue);
    expect(s.cur, isNotNull);
    final c = await store(care: true);
    FollowCn.follow(c, o, now);
    expect(c.cur!.goalH, 13);
  });

  group('the switch', () {
    const ch = MethodChannel('app.fasting/widgets');
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() => m.setMockMethodCallHandler(ch, null));

    testWidgets('no row without 轻伴 on the phone, and never one in 轻伴', (t) async {
      m.setMockMethodCallHandler(ch, (c) async => null);
      final s = (await t.runAsync(() => store(on: false)))!;
      await t.pumpWidget(CupertinoApp(home: PhoneCheck(store: s)));
      await t.pump();
      await t.scrollUntilVisible(find.byKey(const ValueKey('redoSetup')), 200);
      await t.drag(find.byType(ListView), const Offset(0, -600));
      await t.pump();
      expect(find.byKey(const ValueKey('followCn')), findsNothing);
    });

    testWidgets('with it, off until it is turned on; then the fast is here at once', (t) async {
      final o = (await t.runAsync(() => cn(start: now - 3 * H)))!;
      m.setMockMethodCallHandler(ch, (c) async => c.method == 'other' ? jsonEncode(o) : null);
      final s = (await t.runAsync(() => store(on: false)))!;
      await t.pumpWidget(CupertinoApp(home: PhoneCheck(store: s)));
      await t.pump();
      expect(s.cur, isNull, reason: 'looking whether the row belongs there changes nothing');
      await t.scrollUntilVisible(find.byKey(const ValueKey('followCn')), 200);
      await t.pump();
      expect(t.takeException(), isNull);
      await t.tap(find.descendant(of: find.byKey(const ValueKey('followCn')), matching: find.byType(CupertinoSwitch)));
      await t.pumpAndSettle();
      expect(FollowCn.on(s), isTrue);
      expect(s.cur!.start, now - 3 * H);
      await FollowCn.set(s, false);
      expect(FollowCn.on(s), isFalse);
      expect(s.cur, isNotNull, reason: 'turning it off leaves the fast alone');
    });
  });
}
