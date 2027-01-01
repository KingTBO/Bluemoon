// Importing from other apps (lib/core/import.dart) against the web app's own answers, and Zero-style zips with a password.
import 'dart:convert';
import 'dart:io';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/import.dart' as imp;
import 'package:flutter_test/flutter_test.dart';

import 'merge_test.dart' as m;

void main() {
  final fx = jsonDecode(File('test/fixtures/import_cases.json').readAsStringSync()) as Map<String, dynamic>;
  final have = [for (final f in fx['have'] as List) Fast.fromJson((f as Map).cast())];
  final gone = (fx['gone'] as List).cast<String>();

  test('the phone reads every file exactly like the web app (${(fx['cases'] as List).length} files)', () {
    for (final c in fx['cases'] as List) {
      final r = imp.parse(c['text'] as String);
      if (r.error != null) {
        expect({'error': r.error}, c['res'], reason: c['text'] as String);
        continue;
      }
      expect({'source': r.source, 'open': r.open, 'n': r.items.length}, c['res'], reason: c['text'] as String);
      final p = imp.plan(r, have, null, gone, fx['now'] as int).toJson();
      expect(m.same(jsonDecode(jsonEncode(p)), c['plan']), isTrue, reason: '${c['text']}\n got ${jsonEncode(p)}\nwant ${jsonEncode(c['plan'])}');
    }
  });

  for (final kind in ['zipcrypto', 'aes128', 'aes256']) {
    test('a Zero zip with a password ($kind)', () {
      final b = File('../tests/fixtures/zero-$kind.zip').readAsBytesSync();
      expect(imp.fromZip(b).error, 'encrypted');
      expect(imp.fromZip(b, 'wrong').error, 'password');
      final r = imp.fromZip(b, 'lightly-test');
      expect(r.error, isNull);
      expect(r.source, 'Zero');
      expect(r.items, isNotEmpty);
    });
  }

  test('Export my fasts writes the same spreadsheet as the web app', () {
    final exp = [for (final f in fx['exp'] as List) Fast.fromJson((f as Map).cast())];
    expect(imp.toCsv(exp), fx['csv']);
  });

  test('a running fast blocks the same hours', () {
    final r = imp.parse('start,end\n2026-11-27 08:00,2026-11-27 11:00\n');
    final p = imp.plan(r, const [], DateTime(2026, 11, 27, 7).millisecondsSinceEpoch, const [], DateTime(2026, 11, 28).millisecondsSinceEpoch);
    expect(p.add, isEmpty);
    expect(p.overlap, 1);
  });
}
