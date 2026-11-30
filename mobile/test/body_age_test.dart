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
}
