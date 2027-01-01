// 轻伴's Friends sky under the 24 solar terms (lib/core/solar_terms.dart, lib/screens/friends_sky_cn.dart; look A+C, Tengbo,
// 6 Dec 2026): the terms' moments by Beijing time, the day's term and pentad, the 24 mansions and their ten places, the
// bundled fonts holding every character, the paper sky on a group and the sheet of all 24; Bluemoon keeps its star signs.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/core/solar_terms.dart';
import 'package:fasting_app/screens/friends_hero.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'friends_ui_test.dart' show openFriends, FakeFriends, settle;
import 'me_test.dart' show step, k;
import 'support/clock.dart';

/// The characters a TrueType font has (its cmap, formats 4 and 12).
Set<int> cmap(String path) {
  final b = ByteData.sublistView(File(path).readAsBytesSync()), n = b.getUint16(4);
  var at = -1;
  for (var i = 0; i < n; i++) {
    final r = 12 + 16 * i;
    if (String.fromCharCodes([for (var j = 0; j < 4; j++) b.getUint8(r + j)]) == 'cmap') at = b.getUint32(r + 8);
  }
  final out = <int>{};
  for (var i = 0; i < b.getUint16(at + 2); i++) {
    final sub = at + b.getUint32(at + 4 + 8 * i + 4), fmt = b.getUint16(sub);
    if (fmt == 4) {
      final segs = b.getUint16(sub + 6) ~/ 2;
      for (var s = 0; s < segs; s++) {
        final end = b.getUint16(sub + 14 + 2 * s), start = b.getUint16(sub + 16 + 2 * segs + 2 * s);
        for (var c = start; c <= end && c != 0xFFFF; c++) {
          out.add(c);
        }
      }
    } else if (fmt == 12) {
      for (var g = 0; g < b.getUint32(sub + 12); g++) {
        final r = sub + 16 + 12 * g;
        for (var c = b.getUint32(r); c <= b.getUint32(r + 4); c++) {
          out.add(c);
        }
      }
    }
  }
  return out;
}

void main() {
  tearDown(() {
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
  });

  group('the terms by the sun', () {
    test('moments within a quarter of an hour of the published ones', () {
      // published moments (UTC): 2026 冬至 Dec 21 20:50, 2027 春分 Mar 20 20:24, 2027 夏至 Jun 21 14:11, 2026 秋分 Sep 23 00:05
      for (final (i, near, want) in [
        (21, DateTime.utc(2026, 12, 20), DateTime.utc(2026, 12, 21, 20, 50)),
        (3, DateTime.utc(2027, 3, 18), DateTime.utc(2027, 3, 20, 20, 24)),
        (9, DateTime.utc(2027, 6, 20), DateTime.utc(2027, 6, 21, 14, 11)),
        (15, DateTime.utc(2026, 9, 20), DateTime.utc(2026, 9, 23, 0, 5)),
      ]) {
        expect(termMoment(i, near).difference(want).inMinutes.abs(), lessThan(15), reason: solarTerms[i].zh);
      }
    });

    test('a day is the term in force at its end in Beijing, with its pentad and dates', () {
      final a = termOfDay('2026-12-06');
      expect((a.term.zh, houNames[a.hou], a.term.hou[a.hou]), ('小雪', '三候', '闭塞而成冬'));
      final b = termOfDay('2026-12-07'); // 大雪 begins at 10:49 Beijing time
      expect((b.term.zh, b.hou, termDates(b)), ('大雪', 0, '十二月七日 至 廿一日'));
      expect(termOfDay('2026-12-12').hou, 1);
      expect(termOfDay('2026-12-21').hou, 2);
      final c = termOfDay('2026-12-22');
      expect((c.term.zh, termDates(c)), ('冬至', '十二月廿二日 至 一月四日'));
      expect(termDates(termOfDay('2027-06-25')), '六月廿一日 至 七月六日');
      expect(termOfDay('2027-02-04').term.zh, '立春');
      expect(termAfter(c.term, 2).zh, '大寒');
      expect(termAfter(solarTerms[0], -1).zh, '大寒');
    });

    test('every day of three years has a term, and they follow each other without a gap', () {
      var prev = termOfDay('2026-01-01');
      for (var d = 1; d < 3 * 366; d++) {
        final day = DateTime.utc(2026, 1, 1).add(Duration(days: d)), s = day.toIso8601String().substring(0, 10), t = termOfDay(s);
        if (t.term.k != prev.term.k) {
          expect(t.i, (prev.i + 1) % 24, reason: s);
          expect(t.from, day, reason: '$s starts ${t.term.zh}');
          expect(prev.to, day.subtract(const Duration(days: 1)), reason: '$s ends ${prev.term.zh}');
        }
        prev = t;
      }
    });

    test('Chinese numerals for the dates', () {
      expect([for (final d in [1, 7, 10, 11, 18, 20, 21, 29, 30, 31]) cnDayNum(d)], ['一', '七', '十', '十一', '十八', '二十', '廿一', '廿九', '三十', '三十一']);
      expect(cnMonth(12), '十二月');
    });
  });

  group('24 terms, 24 mansions, ten places each', () {
    test('each term its own mansion, three pentads with short glosses', () {
      expect(solarTerms.length, 24);
      expect(solarTerms.map((t) => t.xiu).toSet().length, 24, reason: 'no two terms share a mansion');
      expect(solarTerms.map((t) => t.zh).join(), '立春雨水惊蛰春分清明谷雨立夏小满芒种夏至小暑大暑立秋处暑白露秋分寒露霜降立冬小雪大雪冬至小寒大寒');
      for (final t in solarTerms) {
        expect(t.hou.length, 3, reason: t.zh);
        expect(t.gloss.length, 3, reason: t.zh);
        for (final g in t.gloss) {
          expect(g.runes.length, lessThanOrEqualTo(12), reason: '$g fits the column');
          expect(g.contains('，'), isFalse, reason: 'vertical lines take a space, not a comma');
        }
      }
      // the ancient beliefs say so
      for (final (t, h) in [('惊蛰', 2), ('清明', 1), ('大暑', 0), ('寒露', 1), ('立冬', 2)]) {
        expect(solarTerms.firstWhere((x) => x.zh == t).gloss[h], startsWith('古人以为'));
      }
    });

    test('ten places that leave room for the names and the term on the right', () {
      for (final t in solarTerms) {
        expect(t.slots.length, 10, reason: t.zh);
        for (final p in t.slots) {
          expect(p[0], inInclusiveRange(52, 230), reason: '${t.zh} $p: the name stays clear of the edge and the right column');
          expect(p[1], inInclusiveRange(50, p[0] >= 150 ? 318 : 298), reason: '${t.zh} $p: clear of the chip at the bottom');
        }
        for (var a = 0; a < 10; a++) {
          for (var b = a + 1; b < 10; b++) {
            final dx = (t.slots[a][0] - t.slots[b][0]).abs(), dy = (t.slots[a][1] - t.slots[b][1]).abs();
            final clash = math.sqrt(dx * dx + dy * dy) < 62 || (dx < 58 && dy < 66) || (dy < 24 && dx < 82);
            expect(clash, isFalse, reason: '${t.zh}: places $a and $b and their names overlap');
          }
        }
        for (final e in t.edges) {
          expect(e[0], lessThan(e[1]));
          expect(e[1], lessThan(10));
        }
        expect(t.edges.where((e) => e[1] < 6), isNotEmpty, reason: '${t.zh}: six friends draw part of the mansion');
      }
    });

    test('the bundled fonts hold every character the sky and the sheet use', () {
      final brush = cmap('assets/fonts/QingbanBrush.ttf'), song = cmap('assets/fonts/QingbanSong-400.ttf'), bold = cmap('assets/fonts/QingbanSong-700.ttf');
      for (final t in solarTerms) {
        for (final c in t.zh.runes) {
          expect(brush, contains(c), reason: '${t.zh} in the brush font');
        }
        for (final s in [t.zh, t.xiu, ...t.hou, ...t.gloss]) {
          for (final c in s.runes.where((c) => c != 32)) {
            expect(song, contains(c), reason: '${String.fromCharCode(c)} of $s');
            expect(bold, contains(c), reason: '${String.fromCharCode(c)} of $s');
          }
        }
      }
      for (final c in '春夏秋冬'.runes) {
        expect(brush, contains(c));
      }
      for (final c in '節氣二十四节气此刻初候二候三候宿太阳在至〇一二三四五六七八九十廿月日'.runes) {
        expect(song, contains(c), reason: String.fromCharCode(c));
      }
    });
  });

  // Since 0.344.0 轻伴's group stands under the term's painting (test/qingban_friends_hero_test.dart). The paper sky with the
  // people on the mansion's stars is the page behind it: with Increase Contrast, and with the switch FrHero.on off, as here.
  group('the paper sky on Friends', () {
    tearDown(() => FrHero.on = true);
    // the middle of 大雪, ten minutes before the day 冬至 begins, and half an hour into it: the sky and the sheet must
    // agree on the term each time, which the real clock only tested on whatever day CI happened to run
    for (final at in [DateTime(2026, 12, 15, 12), DateTime(2026, 12, 21, 23, 50), DateTime(2026, 12, 22, 0, 30)]) {
      testWidgets('China: the day\'s term, its mansion, and the chip opens all 24 (${at.month}-${at.day} ${at.hour}:${at.minute})', (t) async {
        pinNow(at, t);
        FrHero.on = false;
        editionOverride = Edition.china;
        CloudCfg.cnForTests = ('https://cn.example.com', 'sb_publishable_cn');
        final now = termOfDay();
        await openFriends(t, fake: FakeFriends(groups: [FakeFriends.g('g1', '晨练小队', 6)]), lang: 'zh');
        await step(t, 1500);
        expect(find.text('${now.term.xiu}宿'), findsOneWidget);
        expect(k('frArt'), findsNothing, reason: 'no engraved star sign');
        expect(find.bySemanticsLabel(RegExp('^${now.term.zh}，')), findsOneWidget, reason: 'the term and its pentad read out once');
        await t.tap(k('frSign'));
        await step(t, 1200);
        expect(k('termRing'), findsOneWidget);
        for (final x in solarTerms) {
          expect(k('term-${x.k}'), findsOneWidget);
        }
        expect(k('termCard-${now.term.k}'), findsOneWidget, reason: 'opens on this term');
        expect(find.text('此刻'), findsOneWidget);
        final other = termAfter(now.term, 6);
        await t.tap(k('term-${other.k}'));
        await step(t, 600);
        expect(k('termCard-${other.k}'), findsOneWidget);
        expect(find.textContaining('太阳在${other.xiu}宿'), findsOneWidget);
        expect(find.text('此刻'), findsNothing);
        for (final h in other.hou) {
          expect(find.textContaining(h, findRichText: true), findsWidgets);
        }
        await settle(t);
      });
    }

    testWidgets('China: the ring is a dial that turns under the finger and rests on a term', (t) async {
      editionOverride = Edition.china;
      CloudCfg.cnForTests = ('https://cn.example.com', 'sb_publishable_cn');
      final now = termOfDay();
      int back(int n) => (now.i + n + 48) % 24;
      await openFriends(t, fake: FakeFriends(groups: [FakeFriends.g('g1', '晨练小队', 6)]), lang: 'zh');
      await step(t, 1500);
      await t.tap(k('frSign'));
      await step(t, 1200);
      expect(k('termPointer'), findsOneWidget);
      final box = t.getRect(k('termRing')), c = box.center, r = box.width * .38;
      // the right side of the ring drawn down: the dial turns clockwise and the term two before sits under the pointer
      var g = await t.startGesture(c + Offset(r, 0));
      for (var i = 0; i < 12; i++) {
        await g.moveBy(const Offset(0, 5));
        await t.pump(const Duration(milliseconds: 16));
      }
      await t.pump(const Duration(milliseconds: 400)); // a still finger: no flick
      await g.up();
      await step(t, 900);
      expect(k('termRing'), findsOneWidget, reason: 'turning the dial never pulls the sheet down');
      expect(k('termCard-${solarTerms[back(-2)].k}'), findsOneWidget);
      // and back up the other way, a quarter of the ring past where it was: one after where it started
      g = await t.startGesture(c + Offset(r, 0));
      for (var i = 0; i < 24; i++) {
        await g.moveBy(const Offset(0, -5));
        await t.pump(const Duration(milliseconds: 16));
      }
      await t.pump(const Duration(milliseconds: 400));
      await g.up();
      await step(t, 900);
      expect(k('termCard-${solarTerms[back(1)].k}'), findsOneWidget);
      // a tap still goes straight to a term, the short way round
      await t.tap(k('term-${solarTerms[now.i].k}'));
      await step(t, 900);
      expect(k('termCard-${now.term.k}'), findsOneWidget);
      expect(find.text('此刻'), findsOneWidget);
      await settle(t);
    });

    testWidgets('Bluemoon keeps the star signs', (t) async {
      await openFriends(t, fake: FakeFriends(groups: [FakeFriends.g('g1', 'Morning crew', 6)]));
      await step(t, 1500);
      expect(k('frXiu'), findsNothing);
      expect(k('frSign'), findsOneWidget);
      await t.tap(k('frSign'));
      await step(t, 1200);
      expect(k('termRing'), findsNothing);
      expect(k('skies'), findsOneWidget);
      await settle(t);
    });
  });
}
