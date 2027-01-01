// About you's age goes up by itself (Tengbo, 2026-11-30): on the birthday when there is one, else once a year.
import 'package:fasting_app/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final at = DateTime(2026, 11, 30, 12).millisecondsSinceEpoch;
  test('no birthday: one year more on each anniversary of the day the age was given', () {
    final b = {'age': 30, 'at': at};
    expect(bodyAge(b, DateTime(2026, 11, 30, 12)), 30);
    expect(bodyAge(b, DateTime(2027, 11, 29, 23)), 30);
    expect(bodyAge(b, DateTime(2027, 11, 30, 0)), 31);
    expect(bodyAge(b, DateTime(2030, 12, 1)), 34);
  });
  test('with a birthday: one year more on the birthday', () {
    final b = {'age': 30, 'at': at, 'ageAt': at, 'bday': '03-14'};
    expect(bodyAge(b, DateTime(2026, 12, 31)), 30);
    expect(bodyAge(b, DateTime(2027, 3, 13)), 30);
    expect(bodyAge(b, DateTime(2027, 3, 14)), 31);
    expect(bodyAge(b, DateTime(2028, 3, 14)), 32);
  });
  test('a birthday later this year than the day the age was given', () {
    final b = {'age': 30, 'at': DateTime(2026, 2, 1).millisecondsSinceEpoch, 'bday': '12-24'};
    expect(bodyAge(b, DateTime(2026, 12, 23)), 30);
    expect(bodyAge(b, DateTime(2026, 12, 24)), 31);
  });
  test('29 February counts on 28 February in other years', () {
    final b = {'age': 30, 'ageAt': DateTime(2026, 6, 1).millisecondsSinceEpoch, 'bday': '02-29'};
    expect(bodyAge(b, DateTime(2027, 2, 27)), 30);
    expect(bodyAge(b, DateTime(2027, 2, 28)), 31);
    expect(bodyAge(b, DateTime(2028, 2, 29)), 32);
  });
  test('never goes down', () {
    expect(bodyAge({'age': 30, 'ageAt': at, 'bday': '11-30'}, DateTime(2026, 11, 30, 13)), 30);
  });

  // A birthday is a free day (Tengbo picked "Free day + quiet greeting", 2026-11-30): it keeps the streak like a break day.
  group('birthday free days', () {
    final saved = DateTime(2026, 11, 30, 12).millisecondsSinceEpoch;
    test('every birthday from the day it was given, up to today', () {
      const b = '1990-12-03';
      expect(bdayKeys(b, saved, DateTime(2026, 12, 2).millisecondsSinceEpoch), isEmpty);
      expect(bdayKeys(b, saved, DateTime(2026, 12, 3, 8).millisecondsSinceEpoch), ['2026-12-03']);
      expect(bdayKeys(b, saved, DateTime(2028, 1, 1).millisecondsSinceEpoch), ['2026-12-03', '2027-12-03']);
      // a birthday before the day it was given is not free
      expect(bdayKeys('1990-11-01', saved, DateTime(2027, 1, 1).millisecondsSinceEpoch), isEmpty);
      expect(bdayKeys('1996-02-29', saved, DateTime(2027, 3, 1).millisecondsSinceEpoch), ['2027-02-28']);
      expect(bdayKeys('1990-12-03', null, DateTime(2027, 1, 1).millisecondsSinceEpoch), isEmpty); // no bdayAt
      expect(bdayKeys(null, saved, saved), isEmpty);
      expect(bdayKeys('12-03', saved, DateTime(2026, 12, 3).millisecondsSinceEpoch), ['2026-12-03']); // older test builds
    });
    test('the streak holds over a birthday without growing', () {
      Fast done(int d) {
        final end = DateTime(2026, 12, d, 10).millisecondsSinceEpoch;
        return Fast(start: end - 16 * H, end: end, goalH: 16);
      }

      final fasts = [done(1), done(2), done(4)], now = DateTime(2026, 12, 4, 12).millisecondsSinceEpoch;
      expect(streak(fasts, const [], now), 1);
      expect(streak(fasts, bdayKeys('1990-12-03', saved, now), now), 3);
    });
    test('no cheat day on a birthday: it is already free', () {
      final now = DateTime(2026, 12, 3, 9).millisecondsSinceEpoch, k = dayKey(now);
      expect(flexBlock(k, flex: Flex(bank: 1), fasts: const [], now: now), '');
      expect(flexBlock(k, flex: Flex(bank: 1), fasts: const [], free: bdayKeys('1990-12-03', saved, now), now: now), 'free');
    });
  });
  test('age from a birthday with its year', () {
    expect(ageOn('1990-12-03', DateTime(2026, 12, 2)), 35);
    expect(ageOn('1990-12-03', DateTime(2026, 12, 3)), 36);
    expect(ageOn('1996-02-29', DateTime(2027, 2, 27)), 30);
    expect(ageOn('1996-02-29', DateTime(2027, 2, 28)), 31);
  });
}
