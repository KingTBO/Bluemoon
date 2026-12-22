// A shared location is named by its city, as a weather app does (Tengbo, 2 Dec 2026), from the cities bundled for the
// search: nothing is looked up online.
import 'package:fasting_app/core/cn_cities.g.dart';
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

  // 0.300.1 (Tengbo, 2026-12-22: "她在商丘，她的地点没有写是商丘，她地点写的是当前位置"): the web app's list had some 35
  // Chinese cities, the nearest to 商丘 being 郑州, 189 km away. The app now carries China's cities and counties.
  group('the cities of China', () {
    test('商丘 is 商丘, in both languages', () {
      expect(nearCity(34.41, 115.65)?.zh, '商丘');
      expect(nearCity(34.41, 115.65)?.en, 'Shangqiu');
      const her = Place('here', lat: 34.39, lon: 115.63, zone: 'Asia/Shanghai');
      deviceZoneName = 'Asia/Shanghai';
      expect(placeName(her, true), '商丘');
      expect(placeName(her, false), 'Shangqiu');
    });

    test('the cities listed before keep their names', () {
      expect(nearCity(34.75, 113.63)?.zh, '郑州');
      expect(nearCity(34.34, 108.94)?.en, 'Xi’an');
      expect(nearCity(43.83, 87.62)?.zh, '乌鲁木齐');
      expect(nearCity(31.23, 121.47)?.zh, '上海');
      expect(nearCity(39.9, 116.4)?.zh, '北京');
    });

    test('two cities with one Latin name are both there', () {
      expect(nearCity(31.3, 120.6)?.zh, '苏州');
      expect(nearCity(33.64, 116.98)?.zh, '宿州');
      expect(nearCity(33.64, 116.98)?.en, 'Suzhou');
      expect(nearCity(26.07, 119.3)?.zh, '福州');
      expect(nearCity(27.96, 116.33)?.zh, '抚州');
    });

    test('a county town names only what is right by it', () {
      expect(nearCity(34.24, 116.13)?.zh, '夏邑', reason: 'in the county town');
      expect(nearCity(34.24, 116.13)?.en, 'Xiayi');
      // 28 km north of 夏邑 and 43 km from 商丘: not every county is listed, so out here it is the city
      expect(nearCity(34.49, 116.12)?.zh, '商丘');
      expect(nearTown, lessThanOrEqualTo(25));
      // 万州 is a district of 重庆 some 230 km from it, and is named itself
      expect(nearCity(30.81, 108.38)?.zh, '万州');
      // far from every city and town: the old words
      expect(nearCity(39, 83), isNull, reason: 'the Taklamakan');
      const far = Place('here', lat: 39, lon: 83, zone: 'Asia/Shanghai');
      deviceZoneName = 'Asia/Shanghai';
      expect(placeName(far, true), '当前位置');
    });

    test('the search finds them, and a city the web app had keeps its id', () {
      final h = searchCities('商丘', true).first;
      expect(h.name, '商丘');
      expect(h.sub, '中国');
      expect(h.place.key, 'pick');
      expect(h.place.zone, 'Asia/Shanghai');
      expect(h.place.lat, closeTo(34.41, .1));
      expect(searchCities('shangqiu', false).first.name, 'Shangqiu');
      expect(searchCities('成都', true).first.id, searchCities('成都', true, web: true).first.id);
      expect(searchCities('商丘', true, web: true), isEmpty, reason: 'the web app never had it');
      // the web app's cities still come first
      expect(searchCities('sh', false).first.name, searchCities('sh', false, web: true).first.name);
    });

    test('the list is whole and clean', () {
      final major = CN_MAJOR.split(';'), minor = CN_MINOR.split(';'), names = <String>{};
      expect(major.length, 297, reason: '4 municipalities and 293 prefecture-level cities');
      expect(minor.length, greaterThan(1200));
      for (final row in [...major, ...minor]) {
        final x = row.split('|');
        expect(x.length, 4, reason: row);
        expect(x[0].trim(), isNotEmpty, reason: row);
        expect(names.add(x[1]), isTrue, reason: 'two places called ${x[1]}');
        final lat = double.parse(x[2]), lon = double.parse(x[3]);
        expect(lat > 15 && lat < 54 && lon > 73 && lon < 136, isTrue, reason: '$row is not in China');
      }
      for (final zh in ['北京', '上海', '天津', '重庆', '商丘', '三亚', '拉萨', '乌鲁木齐', '哈尔滨', '深圳']) {
        expect(major.any((r) => r.split('|')[1] == zh), isTrue, reason: zh);
      }
    });
  });
}
