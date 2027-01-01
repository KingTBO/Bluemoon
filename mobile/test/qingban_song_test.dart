// 轻伴's Song type (assets/fonts/QingbanSong-400/700.ttf) is Noto Serif SC cut down to the characters the app sets in it
// (tool/cn_fonts.sh). A character that was not cut in is drawn in the phone's own font instead, one letter among the
// others: 0.287.0 put the body's stage under the moon in Song and went out with 肪, 烧 and 加 of 脂肪燃烧加快 missing. So
// this reads the two font files themselves and looks for every character Today sets in Song.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/lunar.dart';
import 'package:fasting_app/screens/body_sheet.dart';
import 'package:fasting_app/core/season.dart';
import 'package:fasting_app/core/still_words.dart';
import 'package:fasting_app/screens/spring_end.dart';
import 'package:fasting_app/ui/fmt.dart';

/// The characters a TrueType file has a drawing for (its cmap table, formats 4 and 12).
Set<int> drawn(String path) {
  final d = ByteData.sublistView(File(path).readAsBytesSync()), out = <int>{};
  final n = d.getUint16(4);
  var cmap = -1;
  for (var i = 0; i < n; i++) {
    final r = 12 + i * 16;
    if (String.fromCharCodes([for (var k = 0; k < 4; k++) d.getUint8(r + k)]) == 'cmap') cmap = d.getUint32(r + 8);
  }
  expect(cmap, greaterThan(0), reason: '$path has no cmap table');
  final tables = d.getUint16(cmap + 2);
  for (var t = 0; t < tables; t++) {
    final o = cmap + d.getUint32(cmap + 4 + t * 8 + 4), f = d.getUint16(o);
    if (f == 12) {
      final groups = d.getUint32(o + 12);
      for (var g = 0; g < groups; g++) {
        final a = d.getUint32(o + 16 + g * 12), b = d.getUint32(o + 20 + g * 12);
        for (var c = a; c <= b; c++) {
          out.add(c);
        }
      }
    } else if (f == 4) {
      final seg = d.getUint16(o + 6) ~/ 2, end = o + 14, start = end + seg * 2 + 2, delta = start + seg * 2, range = delta + seg * 2;
      for (var s = 0; s < seg; s++) {
        final a = d.getUint16(start + s * 2), b = d.getUint16(end + s * 2), dl = d.getUint16(delta + s * 2), ro = d.getUint16(range + s * 2);
        for (var c = a; c <= b && c != 0xFFFF; c++) {
          final g = ro == 0 ? (c + dl) & 0xFFFF : d.getUint16(range + s * 2 + ro + (c - a) * 2);
          if (g != 0) out.add(c);
        }
      }
    }
  }
  return out;
}

void main() {
  for (final w in ['400', '700']) {
    test('QingbanSong-$w has every character Today sets in Song', () {
      final has = drawn('assets/fonts/QingbanSong-$w.ttf');
      String missing(String s) => String.fromCharCodes(s.runes.where((c) => c != 0x20 && !has.contains(c)).toSet());
      // the parser reads the file: characters known to be in it, and one that is not
      expect(missing('节后轻断季0123456789:'), '');
      expect(missing('鑫'), '鑫');
      // the stage under the moon (QbBody): every stage's name, including the ones only a long fast reaches
      for (final b in body) {
        expect(missing(nowTx[b.id]!.n[1]), '', reason: 'the name of stage ${b.id}');
      }
      // the season's 「福」 seal under the date on Today (0.302.0, SpringFu)
      expect(missing('福'), '');
      // the season's red envelope at the end of a fast (0.303.0): the day on its flap, and her line on four days
      for (var d = 1; d <= 21; d++) {
        expect(missing(SpringEnvelope.dayLine(d)), '', reason: 'day $d');
      }
      for (final w in springWishes.values) {
        expect(missing('「$w」'), '', reason: w);
      }
      // (the sentence under the moon on the pull-down page is in 楷 since 0.316.0: its own test below)
      // 月亮和太阳 on the season's paper (0.313.0, _CnSky): the two clock times and how long the day is
      for (final h in [0.0, 6.55, 12.0, 17.75, 23.98]) {
        expect(missing(clockH(h)), '', reason: clockH(h));
      }
      // 轻伴's Days in 节后轻断季 (0.324.0, DaysSeason): its numbers, 62.5 and 1,234, and the month in the red head
      expect(missing('0123456789.,'), '');
      for (var m = 0; m < 12; m++) {
        expect(missing(cnMonthTitle(m)), '', reason: cnMonthTitle(m));
      }
      // Care mode has no stages: the hours stand there instead
      for (final m in [0, 7, 60, 792, 1439, 4320]) {
        expect(missing(hmTxt(m, true)), '', reason: hmTxt(m, true));
      }
    });
  }

  // the sentence under the moon is set in 楷 since 0.316.0 (assets/fonts/QingbanKai.ttf, LXGW WenKai cut down to the
  // sentences): a character missing from the cut would stand in the phone's own font, one black letter among the 楷
  test('QingbanKai has every character of every sentence under the moon', () {
    final has = drawn('assets/fonts/QingbanKai.ttf');
    String missing(String s) => String.fromCharCodes(s.runes.where((c) => c != 0x20 && c != 0x0a && !has.contains(c)).toSet());
    expect(missing('鑫'), '鑫', reason: 'the parser reads the file');
    expect(stillAll, isNotEmpty);
    for (final w in stillAll) {
      expect(missing(w), '', reason: w);
    }
  });
}
