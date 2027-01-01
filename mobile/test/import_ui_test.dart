// Import from another app and Export my fasts, built like the web app: Me's rows and sheets (a Zero zip with its password,
// the preview, the result), Days' empty-state button and its "Used another app?" line, and the alignment audit
// (Tengbo, 2026-11-27: "always do the audit") on three phone sizes in English and 中文.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fasting_app/core/import.dart' as imp;
import 'package:fasting_app/screens/import_sheets.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:fasting_app/ui/sheet.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

import 'me_test.dart' show openMe, step, tapK, k, near, sizes;
import 'setup_test.dart' show csv3;

PickedFile csvFile([String text = '']) => (name: 'fasts.csv', bytes: Uint8List.fromList(utf8.encode(text.isEmpty ? csv3 : text)));

void main() {
  setUp(() => Orb.flat = false);

  testWidgets('Me: import a CSV, see the preview, add it, and the result', (t) async {
    final s = await openMe(t);
    Importer.pick = () async => csvFile();
    final before = s.fasts.length;
    await tapK(t, 'me-import');
    expect(find.text('Import from another app'), findsWidgets);
    await tapK(t, 'impChoose', 1200);
    expect(find.text('Ready to import'), findsOneWidget);
    expect(find.text('Add 3 fasts'), findsOneWidget);
    expect(s.fasts.length, before, reason: 'nothing is added before Add');
    await tapK(t, 'impDo', 3500);
    expect(s.fasts.length, before + 3);
    expect(s.impTip, 'off');
    expect(find.text('Import complete'), findsOneWidget);
    await tapK(t, 'impDone', 800);
    expect(find.text('Import complete'), findsNothing);
    // the same file again: nothing new, so nothing to add
    await tapK(t, 'me-import');
    await tapK(t, 'impChoose', 1200);
    expect(find.text('There is nothing new in this file.'), findsOneWidget);
    expect(find.text('3 already in Bluemoon'), findsOneWidget);
  });

  testWidgets('See in Days goes to Days', (t) async {
    await openMe(t);
    Importer.pick = () async => csvFile();
    await tapK(t, 'me-import');
    await tapK(t, 'impChoose', 1200);
    await tapK(t, 'impDo', 3500);
    await tapK(t, 'impSeeDays', 1200);
    expect(find.byKey(const ValueKey('daysScroll')).hitTestable(), findsOneWidget);
  });

  testWidgets('a Zero zip asks for its password, says when it is wrong, then opens', (t) async {
    final s = await openMe(t);
    Importer.pick = () async => (name: 'zero.zip', bytes: File('../tests/fixtures/zero-aes256.zip').readAsBytesSync());
    await tapK(t, 'me-import');
    await tapK(t, 'impChoose', 1200);
    expect(k('zipPw'), findsOneWidget);
    await t.enterText(k('zipPw'), 'wrong');
    await tapK(t, 'zipGo', 1200);
    expect(k('impErr'), findsOneWidget);
    await t.enterText(k('zipPw'), 'lightly-test');
    await tapK(t, 'zipGo', 1500);
    expect(find.text('Ready to import'), findsOneWidget);
    expect(find.textContaining('From Zero'), findsOneWidget);
    final n = imp.plan(imp.fromZip(File('../tests/fixtures/zero-aes256.zip').readAsBytesSync(), 'lightly-test'), s.fasts, null, s.del, DateTime.now().millisecondsSinceEpoch).add.length;
    await tapK(t, 'impDo', 3500);
    expect(find.text('Import complete'), findsOneWidget);
    expect(find.text('$n'), findsWidgets);
  });

  testWidgets('a file that is not fasts says so on the import sheet', (t) async {
    await openMe(t);
    Importer.pick = () async => csvFile('not a csv');
    await tapK(t, 'me-import');
    await tapK(t, 'impChoose', 1200);
    expect(k('impErr'), findsOneWidget);
    expect(k('impChoose'), findsOneWidget);
  });

  testWidgets('Export my fasts saves the spreadsheet and the backup, made on the phone', (t) async {
    final s = await openMe(t);
    final saved = <String, String>{};
    Importer.save = (name, bytes, mime) async {
      saved[mime] = String.fromCharCodes(bytes);
      return true;
    };
    await tapK(t, 'me-export');
    expect(find.text('Export my fasts'), findsWidgets);
    await tapK(t, 'expCsv', 800);
    expect(saved['text/csv'], String.fromCharCodes(utf8.encode(imp.toCsv(s.fasts))), reason: 'the same lines, with the mark that tells Excel it is UTF-8');
    expect(find.text('Spreadsheet (CSV)'), findsNothing, reason: 'the sheet closes once saved');
    await tapK(t, 'me-export');
    await tapK(t, 'expJson', 800);
    final j = jsonDecode(utf8.decode(saved['application/json']!.codeUnits)) as Map;
    expect((j['fasts'] as List).length, s.fasts.length);
    // Erase everything offers it first
    await tapK(t, 'me-erase');
    await tapK(t, 'eraseExport', 1000);
    expect(find.text('Spreadsheet (CSV)'), findsOneWidget);
  });

  testWidgets('Days: the "Used another app?" line opens the import, and its x closes it for good', (t) async {
    final s = await openMe(t);
    await t.tap(find.byKey(const ValueKey('tab1')));
    await step(t, 800);
    expect(k('impTip'), findsOneWidget);
    expect(s.impTip, isA<int>());
    await t.ensureVisible(k('impTipGo'));
    await t.pump();
    await tapK(t, 'impTipGo');
    expect(k('impChoose'), findsOneWidget);
    Navigator.of(t.element(k('impChoose'))).pop();
    await step(t, 800);
    await tapK(t, 'impTipX', 800);
    expect(s.impTip, 'off');
    expect(k('impTip'), findsNothing);
  });

  testWidgets('Days with nothing logged: Bring your past fasts', (t) async {
    final s = await openMe(t, extra: {'fasts': <Object>[]});
    await t.tap(find.byKey(const ValueKey('tab1')));
    await step(t, 800);
    expect(k('impTip'), findsNothing);
    Importer.pick = () async => csvFile();
    await tapK(t, 'firstRow_import');
    await tapK(t, 'impChoose', 1200);
    await tapK(t, 'impDo', 3500);
    await tapK(t, 'impDone', 800);
    expect(s.fasts.length, 3);
    expect(k('firstRow_import'), findsNothing);
    expect(k('firstLook'), findsNothing, reason: 'the page has fasts now');
  });

  for (final lang in ['en', 'zh']) {
    for (final sz in sizes) {
      testWidgets('the import and export sheets are aligned: $lang ${sz.width.toInt()}x${sz.height.toInt()}', (t) async {
        await openMe(t, lang: lang, size: sz);
        Importer.pick = () async => csvFile();
        Future<void> edges(String what) async {
          for (final key in ['impChoose', 'impDo', 'impDone', 'impSeeDays', 'expCsv', 'expJson']) {
            var f = k(key);
            if (f.evaluate().isEmpty) continue;
            // a button's own padding holds its 16 pt margin: measure what is drawn
            final pr = find.descendant(of: f, matching: find.byType(Pressable));
            if (key.startsWith('imp') && pr.evaluate().isNotEmpty) f = pr.first;
            // a tall sheet scrolls (as on the web): every button can be brought fully on screen
            await t.ensureVisible(f);
            await step(t, 300);
            final r = t.getRect(f);
            near(r.left, 16, '$what $key left');
            near(r.right, sz.width - 16, '$what $key right');
            expect(r.bottom, lessThanOrEqualTo(sz.height), reason: '$what $key on screen');
          }
          expect(t.takeException(), isNull, reason: '$what overflow');
        }

        await tapK(t, 'me-import');
        await edges('import');
        await tapK(t, 'impChoose', 1200);
        await edges('preview');
        await tapK(t, 'impDo', 3500);
        await edges('result');
        await tapK(t, 'impDone', 800);
        await tapK(t, 'me-export');
        await edges('export');
      });
    }
  }
}
