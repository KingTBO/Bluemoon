// 轻伴's winter-night aurora on Today (0.338.0): lib/core/aurora.dart, lib/ui/aurora.dart.
import 'package:fasting_app/core/aurora.dart';
import 'package:fasting_app/core/core.dart';
import 'package:fasting_app/core/edition.dart';
import 'package:fasting_app/ui/aurora.dart';
import 'package:fasting_app/ui/moon_closeup.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fasting_app/cloud/cloud.dart';
import 'package:fasting_app/state/store.dart';
import 'package:fasting_app/ui/orb.dart';
import 'package:http/http.dart' as http;

import 'qingban_today_test.dart' show openFast, k, step;

/// A number whose night of [at] has an aurora, or has none.
int seedFor(DateTime at, bool yes) => [for (var i = 1; i < 500; i++) i].firstWhere((i) => auroraOn(at.millisecondsSinceEpoch, i) == yes);

String key(int d) => dayKey(DateTime(2026, 12, 27 + d, 12).millisecondsSinceEpoch);
void main() {
  setUp(() {
    Orb.flat = false;
    QbAurora.sky = true;
    QbAurora.scale = .05;
  });
  tearDown(() {
    MoonCloseUp.reset();
    editionOverride = null;
    CloudCfg.cnForTests = null;
    Cloud.client = http.Client.new;
    QbAurora.sky = false;
  });

  final night = DateTime(2027, 1, 10, 21, 30);
  Future<Store> open(WidgetTester t, {double? inH = 9, bool china = true, bool yes = true, DateTime? at}) async {
    await t.runAsync(OrbAssets.load);
    final s = await openFast(t, inH: inH, lastH: inH == null ? 30 : null, china: china, season: false, at: at ?? night);
    s.auroraSeed = seedFor(at ?? night, yes);
    s.save();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await step(t, 4600);
    return s;
  }

  testWidgets('on its night the aurora stands behind the moon, with a fast and without one; the large moon is as it was', (t) async {
    for (final inH in [9.0, null]) {
      await open(t, inH: inH);
      expect(k('aurora'), findsOneWidget, reason: 'fast: $inH');
      final a = t.widget<QbAuroraSky>(k('aurora'));
      expect(a.opacity, greaterThan(.9));
      expect(a.foot, greaterThan(a.disc.dy), reason: 'it hangs behind the moon');
      expect(a.foot, lessThan(a.disc.dy + a.r));
      expect(t.takeException(), isNull);
      await t.tap(k('orb'));
      await step(t, 2000);
      expect(k('moonCloseUp'), findsOneWidget);
      expect(find.descendant(of: k('moonCloseUp'), matching: find.byType(QbAuroraSky)), findsNothing);
      expect(MoonCloseUp.lastDisc!.r, closeTo(393, .5));
      expect(t.takeException(), isNull);
      await t.tap(k('moonClose'));
      await step(t, 2000);
      expect(k('moonCloseUp'), findsNothing);
      await t.pumpWidget(const SizedBox());
      MoonCloseUp.reset();
    }
  });

  testWidgets('on any other night, by day and in Bluemoon there is none', (t) async {
    await open(t, yes: false);
    expect(k('aurora'), findsNothing);
    await t.pumpWidget(const SizedBox());
    await open(t, at: DateTime(2027, 1, 10, 13));
    expect(k('aurora'), findsNothing, reason: 'by day');
    await t.pumpWidget(const SizedBox());
    editionOverride = null;
    await open(t, china: false);
    expect(k('aurora'), findsNothing);
  });

  test('chance picks two or three nights a week before the launch, and one after it', () {
    final seen = <int>{}, one = <int>{};
    for (var seed = 1; seed < 400; seed++) {
      // the week from Sunday 27 December is a testing week; every day of it names the same nights
      final n = auroraNights('2026-12-27', seed * 7919);
      seen.add(n.length);
      expect(n.length, inInclusiveRange(2, 3));
      for (var d = 1; d < 7; d++) {
        expect(auroraNights(key(d), seed * 7919), n);
      }
      expect(n.every((d) => d >= 0 && d < 7), isTrue);
      final w = auroraNights('2027-02-14', seed * 7919);
      expect(w.length, 1);
      one.addAll(w);
    }
    expect(seen, {2, 3});
    expect(one, {0, 1, 2, 3, 4, 5, 6}, reason: 'any night of the week can be the one');
  });

  test('the season has three nights, one in each of its weeks, and people do not share them', () {
    final sets = <String>{};
    for (var seed = 1; seed < 60; seed++) {
      final nights = [
        for (var d = 0; d < 21; d++)
          if (auroraOn(DateTime(2027, 2, 14 + d, 21).millisecondsSinceEpoch, seed * 104729)) d,
      ];
      expect([for (final n in nights) n ~/ 7], [0, 1, 2]);
      sets.add('$nights');
    }
    expect(sets.length, greaterThan(40));
  });

  test('a night runs on past midnight, and spring and summer have none', () {
    for (var seed = 1; seed < 40; seed++) {
      for (var d = 0; d < 7; d++) {
        final eve = auroraOn(DateTime(2027, 1, 4 + d, 22).millisecondsSinceEpoch, seed);
        expect(auroraOn(DateTime(2027, 1, 5 + d, 5).millisecondsSinceEpoch, seed), eve, reason: 'the same night at five in the morning');
      }
    }
    expect(auroraTime('2026-12-29'), isTrue);
    expect(auroraTime('2027-03-06'), isTrue);
    expect(auroraTime('2027-03-07'), isFalse);
    expect(auroraTime('2027-07-15'), isFalse);
    expect(auroraTime('2027-11-06'), isFalse, reason: '立冬 is 7 or 8 November');
    expect(auroraTime('2027-11-09'), isTrue);
    expect(auroraTime('2028-02-02'), isTrue);
    expect(auroraTime('2028-02-05'), isFalse, reason: '立春 has come');
  });
}
