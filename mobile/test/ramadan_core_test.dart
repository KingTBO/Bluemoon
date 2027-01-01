// Ramadan mode's rules (0.186.0): the calendar, the person's own first day and Eid, the day's phases, dawn and iftar
// from the prayer engine, the moon's phase and the streak's pause. Run with TZ=Europe/Oslo like the rest.
import 'package:fasting_app/core/dates.dart';
import 'package:fasting_app/core/prayer.dart';
import 'package:fasting_app/core/ramadan.dart';
import 'package:fasting_app/core/sun.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Ramadan 1448 is 8 February to 8 March 2027, 29 days', () {
    expect(ramadanCal('2027-02-07'), isNull);
    final s = ramadanSeason('2027-02-08')!;
    expect((s.start, s.days, s.n), ('2027-02-08', 29, 1));
    expect(ramadanDay('2027-02-20'), 13);
    expect(ramadanDay('2027-03-08'), 29);
    expect(ramadanDay('2027-03-09'), 0, reason: 'Eid');
    expect(nextRamadanStart('2026-12-09'), '2027-02-08');
    expect(nextRamadanStart('2027-02-09'), '2028-01-28');
  });

  test('the table has 29 or 30 days and about 354 days between seasons', () {
    for (var i = 0; i < ramadanTable.length; i++) {
      expect(ramadanTable[i].$2, anyOf(29, 30));
      if (i > 0) {
        final gap = ((keyToMs(ramadanTable[i].$1) - keyToMs(ramadanTable[i - 1].$1)) / D).round();
        expect(gap, inInclusiveRange(353, 356), reason: ramadanTable[i].$1);
      }
    }
  });

  test('day 1 a day later, and Eid announced or not', () {
    const later = RamAdjust(shift: {'2027-02-08'});
    expect(ramadanDay('2027-02-08', later), 0);
    expect(ramadanDay('2027-02-09', later), 1);
    expect(ramadanSeason('2027-02-09', later)!.cal, '2027-02-08');
    expect(ramadanDay('2027-03-09', later), 29);
    const thirty = RamAdjust(eid: {'2027-02-08': 'no'});
    expect(ramadanDay('2027-03-09', thirty), 30);
    const eid = RamAdjust(eid: {'2026-02-18': 'eid'});
    expect(ramadanDay('2026-03-19', eid), 0);
    expect(ramadanDay('2026-03-19'), 30);
  });

  test('the day: night before dawn, the fast, half an hour of iftar, then the night', () {
    // dawn 5.0, iftar 18.0, tomorrow's dawn 4.9
    expect(ramadanPhase(3.5, 5, 18, 4.9).k, 'night');
    expect(ramadanPhase(3.5, 5, 18, 4.9).count, isTrue, reason: 'last two hours count down');
    expect(ramadanPhase(1, 5, 18, 4.9).count, isFalse);
    final day = ramadanPhase(12, 5, 18, 4.9);
    expect((day.k, day.toSet), ('day', 6.0));
    expect(ramadanPhase(18.2, 5, 18, 4.9).k, 'iftar');
    final n = ramadanPhase(19, 5, 18, 4.9);
    expect(n.k, 'night');
    expect(n.toDawn, closeTo(9.9, 1e-9));
    expect(n.count, isFalse);
  });

  test('dawn and iftar come from the prayer engine, so iftar is the official time', () {
    // Oslo on day 13 (20 Feb 2027), Oslo's own method
    const oslo = PlaceInfo(59.9139, 10.7522, 1);
    final at = DateTime.utc(2027, 2, 20, 11).millisecondsSinceEpoch;
    final t = ramadanTimes(oslo, 'norway', at);
    final pd = prayerDay(oslo, 'norway', at: at, ramadan: true);
    expect(t.dawn, pd.fajr);
    expect(t.iftar, pd.maghrib);
    expect(t.dawnNext > t.iftar, isTrue);
    expect(t.goalH, inInclusiveRange(10.5, 12.5));
    expect(ramadanNow(oslo, 'norway', at).k, 'day');
    expect(ramadanNow(oslo, 'norway', t.iftar + 60000).k, 'iftar');
    expect(ramadanNow(oslo, 'norway', t.dawn - 60000).k, 'night');
  });

  test('the moon: Ramadan starts near new moon, mid-month is near full', () {
    final d1 = DateTime.utc(2027, 2, 8, 18).millisecondsSinceEpoch;
    final d14 = DateTime.utc(2027, 2, 21, 18).millisecondsSinceEpoch;
    expect(moonAge(d1), lessThan(2.5));
    expect(moonAge(d14), inInclusiveRange(12, 16));
  });

  test('a kept Ramadan fast holds the regular streak for the season up to today', () {
    final end = DateTime(2027, 2, 10, 18).millisecondsSinceEpoch;
    final now = DateTime(2027, 2, 12, 12).millisecondsSinceEpoch;
    expect(ramadanHold([end], now), ['2027-02-08', '2027-02-09', '2027-02-10', '2027-02-11', '2027-02-12']);
    expect(ramadanHold([], now), isEmpty);
  });
}
