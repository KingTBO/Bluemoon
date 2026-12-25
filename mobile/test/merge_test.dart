import 'dart:convert';
import 'dart:io';

import 'package:fasting_app/cloud/merge.dart';
import 'package:flutter_test/flutter_test.dart';

/// Map key order does not matter (JSON objects); list order does.
bool same(dynamic a, dynamic b) {
  if (a is Map && b is Map) return a.length == b.length && a.keys.every((k) => b.containsKey(k) && same(a[k], b[k]));
  if (a is List && b is List) return a.length == b.length && [for (var i = 0; i < a.length; i++) i].every((i) => same(a[i], b[i]));
  if (a is num && b is num) return a == b;
  return a == b;
}

void main() {
  // Cases written by tool/merge_cases.js with the web app's own merge() from js/cloud.js.
  final cases = jsonDecode(File('test/fixtures/merge_cases.json').readAsStringSync()) as List;

  test('the phone merges a backup exactly like the web app (${cases.length} cases)', () {
    for (var i = 0; i < cases.length; i++) {
      final c = cases[i] as Map<String, dynamic>;
      final got = jsonDecode(jsonEncode(merge((c['a'] as Map).cast(), (c['b'] as Map).cast())));
      expect(same(got, c['out']), isTrue, reason: 'case $i\n got ${jsonEncode(got)}\nwant ${jsonEncode(c['out'])}');
    }
  });

  test('a deleted fast stays deleted, and the newer copy wins the settings', () {
    final a = {'mod': 2, 'theme': 'dark', 'fasts': [{'id': 'x', 'start': 1, 'end': 9, 'goalH': 16}], 'del': ['y']};
    final b = {'mod': 1, 'theme': 'light', 'fasts': [{'id': 'y', 'start': 0, 'end': 5, 'goalH': 16}, {'id': 'z', 'start': 3, 'end': 8, 'goalH': 13}]};
    final m = merge(a, b);
    expect(m['theme'], 'dark');
    expect([for (final f in m['fasts'] as List) f['id']], ['x', 'z']);
    expect(m['mod'], 2);
  });

  test('a cheat day taken back stays taken back, and one set again after that stays (Tengbo, 2026-12-18)', () {
    // the phone took Friday back at 300; the backup, made before, still lists it (older apps keep no times)
    final phone = {'mod': 5, 'flex': {'bank': 1, 'used': <String>[], 'on': {'2026-12-18': 100}, 'back': {'2026-12-18': 300}}};
    final cloud = {'mod': 2, 'flex': {'bank': 0, 'used': ['2026-12-11', '2026-12-18']}};
    final m = merge(phone, cloud);
    expect((m['flex'] as Map)['used'], ['2026-12-11'], reason: 'Friday stays taken back; other days are still joined');
    expect(merge(cloud, phone)['flex']['used'], ['2026-12-11'], reason: 'whichever copy is newer');
    // set again later (on 400 > back 300): it stays
    final again = {'mod': 6, 'flex': {'bank': 0, 'used': ['2026-12-18'], 'on': {'2026-12-18': 400}, 'back': {'2026-12-18': 300}}};
    expect(merge(again, phone)['flex']['used'], ['2026-12-18']);
  });

  test('a precise location never goes into the backup', () {
    final s = scrub({'place': {'key': 'here', 'lat': 59.91, 'lon': 10.75}});
    expect(s['place'], {'key': 'here', 'lat': null, 'lon': null});
    expect(scrub({'place': {'key': 'oslo'}})['place'], {'key': 'oslo'});
  });
}
