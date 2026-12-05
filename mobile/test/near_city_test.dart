// A shared location is named by its city, as a weather app does (Tengbo, 2 Dec 2026), from the cities bundled for the
// search: nothing is looked up online.
import 'package:fasting_app/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => deviceZoneName = 'Europe/Oslo');

  test('the nearest listed city within 50 km, in both languages', () {
    expect(nearCity(59.91, 10.75)?.en, 'Oslo');
    expect(nearCity(59.91, 10.75)?.zh, '奥斯陆');
    expect(nearCity(59.89, 10.52)?.en, 'Oslo', reason: 'Sandvika, next to Oslo');
    expect(nearCity(30.66, 104.07)?.zh, '成都');
    expect(nearCity(63.43, 10.39), isNull, reason: 'Trondheim is not listed and far from every listed city');
    expect(nearCity(0, 179.99), isNull, reason: 'the open ocean at the date line');
  });

  test('the place name: the city for a shared location, the old words only when none is near', () {
    const oslo = Place('here', lat: 59.91, lon: 10.75, zone: 'Europe/Oslo');
    expect(placeName(oslo, false), 'Oslo');
    expect(placeName(oslo, true), '奥斯陆');
    expect(hereCity(oslo, false), 'Oslo');
    const far = Place('here', lat: 63.43, lon: 10.39, zone: 'Europe/Oslo');
    expect(hereCity(far, false), isNull);
    expect(placeName(far, false), 'Your location');
    expect(placeName(far, true), '当前位置');
    // saved before a trip: the phone's time zone names the place again
    deviceZoneName = 'Asia/Tokyo';
    expect(hereCity(oslo, false), isNull);
    expect(placeName(oslo, false), 'Tokyo');
    expect(hereCity(Place.zoneOnly, false), isNull);
  });
}
