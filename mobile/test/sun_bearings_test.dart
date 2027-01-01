import 'package:fasting_app/core/sun.dart';
import 'package:flutter_test/flutter_test.dart';

/// Where the sun rises and sets on the horizon, for the compass on 轻伴's setup.
void main() {
  int at(int y, int m, int d) => DateTime.utc(y, m, d, 4).millisecondsSinceEpoch; // noon in China
  const shanghai = PlaceInfo(31.23, 121.47, 8), harbin = PlaceInfo(45.8, 126.53, 8), sydney = PlaceInfo(-33.87, 151.21, 10);

  test('at the equinox the sun rises due east and sets due west', () {
    final b = sunBearings(shanghai, at(2027, 3, 21))!;
    expect(b.rise, closeTo(90, 1.5));
    expect(b.set, closeTo(270, 1.5));
  });

  test('in winter it rises south of east, in summer north of east, and more so further north', () {
    final w = sunBearings(shanghai, at(2027, 2, 14))!, s = sunBearings(shanghai, at(2027, 6, 21))!, h = sunBearings(harbin, at(2027, 6, 21))!;
    expect(w.rise, closeTo(105.5, 1.5), reason: 'Shanghai, 14 February: about 15 degrees south of east');
    expect(w.set, closeTo(254.5, 1.5));
    expect(s.rise, closeTo(62, 1.5));
    expect(h.rise, lessThan(s.rise));
    expect(w.rise + w.set, closeTo(360, 1e-9), reason: 'the day is the same on both sides of the south');
  });

  test('south of the equator the same day leans the other way', () {
    final b = sunBearings(sydney, at(2027, 6, 21))!;
    expect(b.rise, lessThan(90), reason: 'June: the sun is north of east everywhere');
    expect(b.rise, closeTo(61.5, 2));
  });

  test('no bearings in the polar night or the polar day', () {
    const tromso = PlaceInfo(69.65, 18.96, 1);
    expect(sunBearings(tromso, at(2026, 12, 21)), isNull);
    expect(sunBearings(tromso, at(2027, 6, 21)), isNull);
  });
}
