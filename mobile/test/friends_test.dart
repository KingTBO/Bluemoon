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
    // 0.132.0: the crown is worn only while the fast still runs past the goal; ending the fast takes it off
    expect(frCrown(r('reached', still: true)), isTrue);
    expect(frCrown(r('reached', still: false, goal: true)), isFalse, reason: 'they ended the fast');
    expect(frCrown(r('reached')), isTrue, reason: 'an older database does not say, so a reached goal keeps it');
    expect(frCrown(r('fasting', still: true, goal: true)), isFalse, reason: 'the next fast has not reached its goal yet');
    expect(frCrown(r('fasting', goal: false)), isFalse);
    expect(frCrown(r('fasted', goal: false)), isFalse);
    expect(frCrown(null), isFalse);
    expect(frSaid(r('reached', still: true, h: 18), false), 'Reached goal, Still fasting · 18h');
    expect(frSaid(r('reached', still: false), true), '已完成 · 16小时');
    expect(frSaid(r('reached'), false), 'Reached goal · 16h');
    expect(frSaid(r('fasting', goal: true), false), 'Fasting · 16h');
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

  // 0.132.0: days in a row for each friend
  test('days in a row: shown from two, said in words, and sent only when the phone has a count', () {
    expect(frStreak({'streak': 12}), 12);
    expect(frStreak({'streak': 2}), 2);
    expect(frStreak({'streak': 1}), 0, reason: 'one day is not a streak');
    expect(frStreak({'streak': 0}), 0);
    expect(frStreak({}), 0, reason: 'an older database sends none');
    expect(frStreak(null), 0);
    expect(frStreakText(12, false), '12 days in a row');
    expect(frStreakText(12, true), '连续 12 天');
    expect(frSaid({'status': 'reached', 'goal_hours': 18, 'still_fasting': true, 'streak': 12}, false), 'Reached goal, Still fasting · 18h, 12 days in a row');
    expect(frSaid({'status': 'fasting', 'goal_hours': 16, 'streak': 3}, true), '断食中 · 16小时，连续 3 天');
    expect(frSaid({'status': 'none', 'streak': 1}, false), 'Not fasting');
    Map<String, dynamic> pay(int? n) => frPayload(fasts: const [], flexUsed: const [], off: const [], now: DateTime(2026, 12, 2, 12).millisecondsSinceEpoch, streak: n);
    expect(pay(null).containsKey('p_streak'), isFalse, reason: 'the web app’s payload, unchanged');
    expect(pay(5)['p_streak'], 5);
    expect(pay(0)['p_streak'], 0, reason: 'Care mode and Ramadan mode say 0, which clears an older count');
    expect(pay(123456)['p_streak'], 9999);
  });

  // 0.132.0: hold the sky for the sign's story, slide to turn the year
  test('the year is a round of twelve, and every sign has a short name and a story of sky facts', () {
    final sag = signs.firstWhere((x) => x.k == 'sagittarius');
    expect(signAfter(sag, 1).k, 'capricorn');
    expect(signAfter(sag, -1).k, 'scorpio');
    expect(signAfter(sag, 12).k, 'sagittarius');
    expect(signAfter(sag, -25).k, 'scorpio');
    expect([for (var i = 0; i < 12; i++) signShort(signAfter(sag, i), false)].join(' '), 'Sag Cap Aqu Pis Ari Tau Gem Can Leo Vir Lib Sco');
    expect({for (final x in signs) signShort(x, true)}.length, 12, reason: 'the two-character names tell the signs apart');
    final st = signStory(sag, false, now: true);
    expect(st.title, 'Sagittarius, the Archer');
    expect(st.when, 'Nov 22 – Dec 21 · Now');
    expect(st.text, 'Brightest star: Kaus Australis. Best seen on August evenings. The centre of our galaxy lies behind this part of the sky.');
    expect(signStory(sag, true).when, '11月22日 – 12月21日');
    expect(signStory(sag, true, now: true).text, '最亮的星：箕宿三。8 月的傍晚最容易看到。银河系的中心就在这片天空的后面。');
    for (final x in signs) {
      for (final zh in [false, true]) {
        final y = signStory(x, zh);
        expect(y.title, isNotEmpty);
        expect(y.text.length, lessThanOrEqualTo(zh ? 60 : 150), reason: '${x.k}: three lines on the card at most');
        // sky facts only: nothing a horoscope would say
        expect(RegExp(r'luck|love|destiny|personality|you |运势|性格|爱情|幸运').hasMatch(y.text), isFalse, reason: x.k);
      }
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
