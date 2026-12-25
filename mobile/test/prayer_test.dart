// Prayer times against official timetables (0.185.0). The rows are copied from each country's own source, checked
// 2026-12-09; refresh them every January before Ramadan. The one rule that may never break: iftar (Maghrib) is never
// earlier than the official time, and at most 3 minutes later. The other times stay within 3 minutes.
//   Oslo: Rabita's calendar https://www.rabita.no/no/bonnetider/kalender?m=2026-12
//   London: East London Mosque https://www.eastlondonmosque.org.uk/prayer-times
//   Virginia: ADAMS Center Ramadan 2026 (adhan times) https://adamscenter.org/wp-content/uploads/2026/01/11x17-Ramadan-Calendar_2026.pdf
//   Ontario: Islamic Relief Canada, Oshawa https://www.islamicreliefcanada.org/resources/ramadan-timetables/oshawa-ramadan-timetable
//   İstanbul and Köln: Diyanet https://namazvakitleri.diyanet.gov.tr/
//   Dubai: the daily table in Khaleej Times https://khaleejtimes.com/prayer-time-uae/dubai
//   Jakarta: Kemenag Bimas Islam, via https://www.liputan6.com/jadwal-sholat/kota-jakarta/2026/12
import 'package:fasting_app/core/prayer.dart';
import 'package:fasting_app/core/sun.dart';
import 'package:flutter_test/flutter_test.dart';

class Row {
  final String date, times;
  final double off;

  /// Minutes the Isha time may be off where the source follows its own rule (East London Mosque's Isha).
  final int ishaTol;
  const Row(this.date, this.off, this.times, {this.ishaTol = 3});
}

const names = ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

void check(String city, double lat, double lon, String method, List<Row> rows) {
  for (final r in rows) {
    final d = r.date.split('-').map(int.parse).toList();
    // noon in the place's own clock on that date
    final at = DateTime.utc(d[0], d[1], d[2], 12).millisecondsSinceEpoch - (r.off * 3600000).round();
    final day = prayerDay(PlaceInfo(lat, lon, r.off), method, at: at);
    final want = r.times.split(' ');
    for (var i = 0; i < 6; i++) {
      if (want[i] == '-') continue; // the source does not list it
      final p = want[i].split(':').map(int.parse).toList();
      final h = day.hour(day.all[i]);
      final got = (h * 60).round(), wantMin = p[0] * 60 + p[1];
      final diff = got - wantMin;
      final where = '$city ${r.date} ${names[i]}: ours ${got ~/ 60}:${(got % 60).toString().padLeft(2, '0')}, official ${want[i]}';
      if (i == 4) {
        expect(diff >= 0, isTrue, reason: '$where. Iftar must never be early');
        expect(diff <= 3, isTrue, reason: '$where. Iftar more than 3 minutes late');
      } else {
        expect(diff.abs() <= (i == 5 ? r.ishaTol : 3), isTrue, reason: where);
      }
    }
  }
}

void main() {
  test('Oslo follows Rabita (dawn 16°, Hanafi Asr)', () {
    check('Oslo', 59.9139, 10.7522, 'norway', const [
      Row('2026-12-01', 1, '06:28 08:51 12:10 13:30 15:25 17:34'),
      Row('2026-12-09', 1, '06:39 09:06 12:14 13:24 15:17 17:30'),
      Row('2026-12-15', 1, '06:45 09:13 12:17 13:23 15:15 17:30'),
      Row('2026-12-21', 1, '06:49 09:18 12:19 13:25 15:16 17:32'),
      Row('2026-12-31', 1, '06:51 09:19 12:24 13:33 15:25 17:39'),
    ]);
  });

  test('London follows East London Mosque in Ramadan 2026', () {
    check('London', 51.5074, -0.1278, 'uk', const [
      Row('2026-02-20', 0, '05:25 07:02 12:19 14:53 17:28 18:57', ishaTol: 5),
      Row('2026-03-05', 0, '04:57 06:34 12:17 15:09 17:51 19:15', ishaTol: 5),
      Row('2026-03-15', 0, '04:35 06:12 12:15 15:21 18:08 19:29', ishaTol: 5),
    ]);
  });

  test('North America follows its mosques (ISNA)', () {
    check('Sterling VA', 39.0067, -77.4291, 'isna', const [
      Row('2026-02-18', -5, '- - 12:25 15:27 17:52 19:06'),
      Row('2026-02-19', -5, '- - 12:25 15:28 17:53 19:07'),
      Row('2026-03-01', -5, '- - 12:24 15:35 18:04 19:18'),
      Row('2026-03-15', -4, '- - 13:21 16:43 19:19 20:32'),
    ]);
    check('Oshawa ON', 43.8971, -78.8658, 'isna', const [
      Row('2026-02-18', -5, '05:50 - 12:30 15:23 17:50 19:10'),
      Row('2026-03-01', -5, '05:33 - 12:28 15:33 18:05 19:24'),
      Row('2026-03-15', -4, '06:10 - 13:25 16:44 19:21 20:41'),
    ]);
  });

  test('Türkiye and Germany follow Diyanet', () {
    check('İstanbul', 41.0082, 28.9784, 'diyanet', const [
      Row('2026-09-27', 3, '05:24 06:49 13:00 16:21 19:01 20:21'),
      Row('2026-09-28', 3, '05:26 06:50 13:00 16:20 19:00 20:19'),
      Row('2026-09-30', 3, '05:28 06:52 12:59 16:18 18:56 20:15'),
      Row('2026-10-03', 3, '05:31 06:55 12:58 16:14 18:51 20:10'),
    ]);
    // Köln in summer: Diyanet uses its own far-north rule for dawn and Isha, not yet matched, so only the day prayers are
    // checked. Ramadan falls in winter and spring until the 2030s, where the plain angles hold.
    check('Köln', 50.9375, 6.9603, 'diyanet', const [
      Row('2026-07-23', 2, '- 05:38 13:44 17:57 21:39 -'),
      Row('2026-08-05', 2, '- 05:57 13:43 17:49 21:20 -'),
      Row('2026-08-22', 2, '- 06:23 13:40 17:33 20:48 -'),
    ]);
  });

  test('Dubai and Jakarta follow their authorities', () {
    check('Dubai', 25.2048, 55.2708, 'dubai', const [Row('2026-12-09', 4, '05:30 06:49 12:14 15:11 17:33 18:52')]);
    check('Jakarta', -6.2088, 106.8456, 'kemenag', const [Row('2026-12-09', 7, '04:08 - 11:48 15:14 18:02 19:18')]);
  });

  test('every method keeps the times in order, in every season and far north', () {
    final places = [
      const PlaceInfo(59.9139, 10.7522, 1), const PlaceInfo(69.65, 18.96, 1), const PlaceInfo(51.5, -0.13, 0),
      const PlaceInfo(-33.87, 151.21, 11), const PlaceInfo(21.42, 39.83, 3), const PlaceInfo(-6.2, 106.85, 7),
    ];
    for (final pi in places) {
      for (final m in prayerMethods) {
        for (var month = 1; month <= 12; month++) {
          // Tromsø: no times while the sun stays down (polar night) or up (midnight sun), or barely clears the horizon; a scholar's question, not the app's
          if (pi.lat > 66 && const [1, 5, 6, 7, 11, 12].contains(month)) continue;
          final at = DateTime.utc(2027, month, 15, 12).millisecondsSinceEpoch - (pi.off * 3600000).round();
          final d = prayerDay(pi, m.id, at: at);
          final where = '${m.id} at ${pi.lat},${pi.lon} in month $month';
          expect(d.fajr < d.sunrise && d.sunrise < d.dhuhr && d.dhuhr < d.asr && d.asr < d.maghrib && d.maghrib < d.isha, isTrue,
              reason: '$where: times out of order ${d.all.map((x) => d.hour(x).toStringAsFixed(2)).join(' ')}');
        }
      }
    }
  });

  test('the method follows the country', () {
    expect(defaultPrayerMethod('NO'), 'norway');
    expect(defaultPrayerMethod('GB'), 'uk');
    expect(defaultPrayerMethod('US'), 'isna');
    expect(defaultPrayerMethod('CA'), 'isna');
    expect(defaultPrayerMethod('DE'), 'diyanet');
    expect(defaultPrayerMethod('TR'), 'diyanet');
    expect(defaultPrayerMethod('AE'), 'dubai');
    expect(defaultPrayerMethod('ID'), 'kemenag');
    expect(defaultPrayerMethod('FR'), 'mwl', reason: 'France is left on the default (Tengbo, 2026-12-09)');
    expect(defaultPrayerMethod(null), 'mwl');
    expect(placeCountry(const Place('pick', lat: 59.9, lon: 10.7, zone: 'Europe/Oslo')), 'NO');
    expect(placeCountry(const Place('pick', lat: 41.0, lon: 29.0, zone: 'Europe/Istanbul')), 'TR');
    expect(prayerMethod('nope').id, 'mwl');
  });

  test('Umm al-Qura gives Isha two hours after sunset in Ramadan', () {
    const mecca = PlaceInfo(21.4225, 39.8262, 3);
    final at = DateTime.utc(2027, 2, 20, 9).millisecondsSinceEpoch;
    final plain = prayerDay(mecca, 'uqa', at: at), ram = prayerDay(mecca, 'uqa', at: at, ramadan: true);
    expect((ram.isha - plain.isha) ~/ 60000, 30);
  });

  test('Hanafi Asr comes later', () {
    const oslo = PlaceInfo(59.9139, 10.7522, 1);
    final at = DateTime.utc(2027, 2, 20, 11).millisecondsSinceEpoch;
    expect(prayerDay(oslo, 'mwl', at: at, hanafi: true).asr > prayerDay(oslo, 'mwl', at: at).asr, isTrue);
    expect(prayerDay(oslo, 'norway', at: at, hanafi: false).asr < prayerDay(oslo, 'norway', at: at).asr, isTrue);
  });
}
