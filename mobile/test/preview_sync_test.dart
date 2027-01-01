// The Ramadan preview is this phone only (Tengbo, 10 Dec 2026: "my ramadan mode is on on both devices … I close the
// preview of Ramadan, and the whole fasting … ended itself, without even notifying me"). Run with TZ=Europe/Oslo.
import 'dart:convert';

import 'package:fasting_app/core/ramadan.dart' show ramadanOn;
import 'package:fasting_app/cloud/merge.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/state/ram.dart';
import 'package:fasting_app/state/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

int d26(int m, int d, int h, [int min = 0]) => DateTime(2026, m, d, h, min).millisecondsSinceEpoch;

Future<Store> store(Map<String, dynamic> more) async {
  SharedPreferences.setMockInitialValues({
    'lightly:v1': jsonEncode({'v': 1, 'onboarded': true, 'ramOn': false, 'place': {'key': 'zone'}, ...more}),
  });
  deviceZoneName = 'Europe/Oslo';
  final s = Store();
  await s.load();
  return s;
}

Future<Store> restart() async {
  final s = Store();
  await s.load();
  return s;
}

void main() {
  // Ramadan mode is switched off for the launch (0.269.0); these tests keep it working for when it comes back
  setUpAll(() => ramadanOn = true);
  tearDownAll(() => ramadanOn = false);
  final start = d26(12, 9, 19, 51);

  test('a fast that came back from behind the preview stays back after a restart, and a second preview parks it again', () async {
    var s = await store({'cur': {'start': start, 'goalH': 17, 'planId': '16'}});
    final t = d26(12, 10, 12, 30);
    s.setRamPreview(13, t);
    s.ramTick(t);
    expect(s.ramParked?.start, start);
    s = await restart();
    s.setRamPreview(null, t + 60000);
    s.ramTick(t + 60000);
    expect((s.cur?.start, s.ramParked), (start, null));
    s = await restart();
    expect(s.ramParked, isNull, reason: 'the parked copy must not come back from what was saved before');
    s.ramTick(t + 120000);
    expect(s.cur?.start, start);
    // a second preview: the fast steps aside again, it is never saved as ended
    s.setRamPreview(13, t + 180000);
    s.ramTick(t + 180000);
    expect(s.fasts, isEmpty, reason: 'the running fast is not cut short');
    expect(s.ramParked?.start, start);
    s.setRamPreview(null, t + 240000);
    s.ramTick(t + 240000);
    expect((s.cur?.start, s.cur?.goalH, s.fasts.length), (start, 17.0, 0));
  });

  test('ending the preview puts Ramadan mode back the way it was', () async {
    final s = await store({'cur': {'start': start, 'goalH': 17, 'planId': '16'}});
    final t = d26(12, 10, 12, 30);
    s.setRamPreview(13, t);
    expect(s.ramOn, isTrue);
    s.setRamPreview(null, t + 60000);
    expect(s.ramOn, isFalse);
  });

  test('the backup never sees the preview: your real fast, Ramadan mode as you set it, no pretend days', () async {
    final s = await store({'cur': {'start': start, 'goalH': 17, 'planId': '16'}});
    final t = d26(12, 10, 12, 30);
    s.setRamPreview(13, t);
    s.ramTick(t);
    expect(s.cur?.planId, 'ramadan');
    final up = s.cloudJson();
    expect(up['ramOn'], isFalse);
    expect((up['cur'] as Map)['start'], start);
    expect(up.containsKey('ramParked'), isFalse);
    expect((up['fasts'] as List).where((f) => (f as Map)['plan'] == 'ramadan'), isEmpty);
  });

  test('a sync during the preview keeps the fast parked on this phone and running on the other', () async {
    final s = await store({'cur': {'start': start, 'goalH': 17, 'planId': '16'}});
    final t = d26(12, 10, 12, 30);
    s.setRamPreview(13, t);
    s.ramTick(t);
    // the other phone, still fasting, with an older change
    final other = {'v': 1, 'onboarded': true, 'ramOn': false, 'cur': {'start': start, 'goalH': 17, 'planId': '16'}, 'fasts': [], 'mod': 1};
    final m = merge(s.cloudJson(), other);
    s.applyCloud(m);
    s.ramTick(t + 1000);
    expect(s.cur?.planId, 'ramadan', reason: 'Today still shows the preview');
    expect(s.ramParked?.start, start);
    expect(s.ramOn, isTrue);
    expect(s.fasts, isEmpty);
    expect((s.cloudJson()['cur'] as Map)['start'], start, reason: 'what goes up is the real fast');
    // the other phone ends the fast while the preview runs: this phone follows once the preview ends
    final ended = {...s.cloudJson(), 'cur': null, 'fasts': [{'id': 'f1', 'start': start, 'end': t + 5000, 'goalH': 17, 'plan': '16'}], 'mod': s.mod + 10};
    s.applyCloud(merge(s.cloudJson(), ended));
    s.ramTick(t + 6000);
    expect(s.ramParked, isNull);
    s.setRamPreview(null, t + 7000);
    s.ramTick(t + 7000);
    expect(s.cur, isNull);
    expect(s.fasts.single.end, t + 5000);
  });

  test('totals and averages are about everyday fasts only; Ramadan and sunset fasts stay out (Tengbo, 10 Dec 2026)', () {
    final h = 3600000;
    final day = d26(12, 1, 20);
    final l = [
      Fast(id: 'a', start: day, end: day + 16 * h, goalH: 16, plan: '16'),
      Fast(id: 'b', start: day + 24 * h, end: day + 42 * h, goalH: 18, plan: '18'),
      Fast(id: 'r1', start: day + 33 * h, end: day + 42 * h, goalH: 9, plan: 'ramadan'),
      Fast(id: 'f2', start: day + 57 * h, end: day + 66 * h, goalH: 9, plan: 'sunna'),
    ];
    final t = totals(everyday(l));
    expect((t.n, t.hours, t.avg), (2, 34.0, 17.0));
    expect(monthRecap(everyday(l), 2026, 11)['avg'], 17.0);
    expect(everyday(l).map((f) => f.id), ['a', 'b']);
    // the calendar still knows the Ramadan day
    expect(dayStatus(dayKey(day + 66 * h), l, const []), 'done');
  });
}
