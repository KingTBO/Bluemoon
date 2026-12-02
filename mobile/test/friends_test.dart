// Friends rules (lib/core/friends.dart), star signs (lib/core/zodiac.dart) and QR codes (lib/core/qr.dart) against the web
// app's own answers, written by tool/friends_cases.js into test/fixtures/friends_cases.json.
import 'dart:convert';
import 'dart:io';

import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/friends.dart';
import 'package:fasting_app/core/qr.dart';
import 'package:fasting_app/core/zodiac.dart';
import 'package:flutter_test/flutter_test.dart';

import 'merge_test.dart' as m;

void main() {
  final fx = jsonDecode(File('test/fixtures/friends_cases.json').readAsStringSync()) as Map<String, dynamic>;

  test('row words and discs', () {
    for (final c in fx['text'] as List) {
      final zh = c['lang'] == 'zh', row = c['row'] as Map;
      expect(frRowText(row, zh), c['rowText'], reason: '$row');
      final d = frDisc(row);
      expect(m.same({'kind': d.kind, 'fill': d.fill}, c['disc']), isTrue, reason: '$row $d ${c['disc']}');
    }
  });

  // 0.131.0: the board says whether a fast past its goal still runs, and whether the goal was reached that day
  test('past the goal: still fasting, finished, the crown, and who is fasting now', () {
    Map r(String s, {bool? still, bool? goal, num h = 16}) => {'status': s, 'goal_hours': h, 'still_fasting': ?still, 'goal_reached': ?goal};
    expect(frRowText(r('reached', still: true, h: 18), false), 'Still fasting · 18h');
    expect(frRowText(r('reached', still: true, h: 18), true), '仍在断食 · 18小时');
    expect(frRowText(r('reached', still: false), false), 'Finished · 16h');
    expect(frRowText(r('reached', still: false), true), '已完成 · 16小时');
    expect(frRowText(r('reached'), false), 'Reached goal · 16h', reason: 'an older database does not say, so the old words stay');
    expect(frRowText(r('fasting', still: true), false), 'Fasting · 16h');
    expect(frRowText(r('fasted', still: false), false), 'Fasted · 16h');
    expect(frCrown(r('reached')), isTrue);
    expect(frCrown(r('fasting', goal: true)), isTrue, reason: 'the next fast began, the reached goal still counts for the day');
    expect(frCrown(r('fasting', goal: false)), isFalse);
    expect(frCrown(r('fasted', goal: false)), isFalse);
    expect(frCrown(null), isFalse);
    expect(frSaid(r('reached', still: true, h: 18), false), 'Reached goal, Still fasting · 18h');
    expect(frSaid(r('reached', still: false), true), '达成目标，已完成 · 16小时');
    expect(frSaid(r('reached'), false), 'Reached goal · 16h');
    expect(frSaid(r('fasting', goal: true), false), 'Reached goal, Fasting · 16h');
    expect(frSaid(r('fasting'), false), 'Fasting · 16h');
    expect(frFastingNow([r('fasting'), r('reached', still: true), r('reached', still: false), r('reached'), r('fasted'), r('resting')]), 3);
  });

  test('the summary line counts, never ranks', () {
    final rows = [for (final c in (fx['text'] as List).take(8)) c['row'] as Map];
    for (final c in fx['summaries'] as List) {
      expect(frSummary(rows.take(c['n'] as int).toList(), c['label'] as String, c['lang'] == 'zh'), c['out']);
    }
  });

  test('invite codes and links', () {
    for (final c in fx['codes'] as List) {
      final s = c['s'] as String, i = s.indexOf('?');
      expect(normalizeCode(s), c['norm'], reason: s);
      expect(validCode(s), c['valid'], reason: s);
      expect(formatCode(s), c['fmt'], reason: s);
      expect(codeFromSearch(s.substring(i < 0 ? 0 : i)), c['search'], reason: s);
      expect(joinLink('https://lightly.app/x?y=1#z', s), c['link'], reason: s);
    }
    expect(codeFromText(' https://x.dev/?join=k7qm-4xd9 '), 'K7QM4XD9');
    expect(codeFromText('k7qm 4xd9'), 'K7QM4XD9');
    expect(codeFromText('hello'), '');
  });

  test('names', () {
    for (final c in fx['names'] as List) {
      final s = c['s'] as String;
      expect(cleanName(s), c['clean'], reason: s);
      expect(validName(s), c['valid'], reason: s);
      expect(cleanName(s, frGroupNameMax), c['clean32'], reason: s);
      expect(validName(s, frGroupNameMax), c['valid32'], reason: s);
    }
  });

  test('what the phone publishes is exactly what the web app publishes (${(fx['states'] as List).length} states)', () {
    for (final c in fx['states'] as List) {
      final S = c['S'] as Map, cur = S['cur'] as Map?;
      final p = frPayload(
        fasts: [for (final f in S['fasts'] as List) Fast.fromJson((f as Map).cast())],
        curStart: (cur?['start'] as num?)?.toInt(),
        curGoal: (cur?['goalH'] as num?)?.toDouble(),
        curPlan: cur?['planId'] as String?,
        flexUsed: ((S['flex'] as Map)['used'] as List).cast<String>(),
        off: [for (final o in S['off'] as List) TimeOff.fromJson((o as Map).cast())],
        now: fx['now'] as int,
      );
      expect(m.same(jsonDecode(jsonEncode(p)), c['out']), isTrue, reason: '\n got ${jsonEncode(p)}\nwant ${jsonEncode(c['out'])}');
    }
  });

  test('the month’s star sign by the local date (${(fx['zodiac'] as List).length} days)', () {
    for (final c in fx['zodiac'] as List) {
      final s = signAt(c['d'] as String);
      expect(s.k, c['k'], reason: c['d'] as String);
      expect(signCaption(s, false), c['en']);
      expect(signCaption(s, true), c['zh']);
      expect(signName(s, true), c['name']);
    }
    for (final c in fx['layouts'] as List) {
      final s = signs.firstWhere((x) => x.k == c['k']);
      for (final (up, want) in [(0, c['l']), (40, c['up'])]) {
        final l = signLayout(s, up);
        expect(m.same(l.slots, want['slots']), isTrue, reason: '${s.k} $up');
        expect(l.art, 'assets/sky/${s.k}.webp');
        expect(l.fig, want['fig']);
      }
    }
  });

  test('QR codes are the very same squares as the web app’s (${(fx['qr'] as List).length} texts)', () {
    for (final c in fx['qr'] as List) {
      final got = [for (final r in qrMatrix(c['t'] as String)) r.map((b) => b ? '1' : '0').join()];
      expect(got, c['m'], reason: c['t'] as String);
    }
    expect(() => qrMatrix('x' * 214), throwsArgumentError);
  });
}
