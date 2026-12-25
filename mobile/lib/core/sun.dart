// Port of the sun and sky part of js/core.js: places, the NOAA sunrise and sunset sums, the sky stages,
// moon or sun, the next sunrise or sunset, and the body stages. Same answers as the web app (test/core_parity_test.dart).
import 'dart:math' as math;

import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'dates.dart';
import 'places.g.dart';
import 'now.dart';

export 'places.g.dart' show City, CITIES;

/// A place on Earth and the hours its clock is ahead of UTC.
class PlaceInfo {
  final double lat, lon, off;
  const PlaceInfo(this.lat, this.lon, this.off);
}

/// Where the sky comes from, like the web app's S.place:
/// {key:'zone'} the phone's own time zone, {key:'here', lat, lon, zone} a shared location,
/// {key:'pick', en, zh, lat, lon, zone} a city found by search, or the key of a listed city.
class Place {
  final String key;
  final double? lat, lon;
  final String? zone, en, zh;
  const Place(this.key, {this.lat, this.lon, this.zone, this.en, this.zh});
  static const zoneOnly = Place('zone');
  factory Place.fromJson(Map<String, dynamic>? j) {
    if (j == null || j['key'] is! String) return zoneOnly;
    return Place(j['key'] as String,
        lat: (j['lat'] as num?)?.toDouble(),
        lon: (j['lon'] as num?)?.toDouble(),
        zone: j['zone'] as String?,
        en: j['en'] as String?,
        zh: j['zh'] as String?);
  }
  Map<String, dynamic> toJson() => {
        'key': key,
        if (lat != null) 'lat': lat,
        if (lon != null) 'lon': lon,
        if (zone != null) 'zone': zone,
        if (en != null) 'en': en,
        if (zh != null) 'zh': zh,
      };
}

/// The phone's IANA time zone (Europe/Oslo). Set at start-up from Android; tests set it by hand.
String deviceZoneName = 'UTC';
String deviceZone() => deviceZoneName;

bool _tzReady = false;

/// Hours a time zone is ahead of UTC at a moment, like the web app's zoneOffset (whole minutes).
double zoneOffset(String zone, [int? at]) {
  final ms = at ?? Now.ms();
  try {
    if (!_tzReady) {
      tzdata.initializeTimeZones();
      _tzReady = true;
    }
    final loc = tz.getLocation(zone);
    return loc.timeZone(ms).offset.inMinutes / 60;
  } catch (_) {
    return DateTime.fromMillisecondsSinceEpoch(ms).timeZoneOffset.inMinutes / 60;
  }
}

Map<String, List<Object>>? _zones;

/// The main city of a time zone (from the tz database's zone.tab), or null.
({double lat, double lon, String cc})? zoneSpot(String? zone) {
  if (zone == null || zone.isEmpty) return null;
  if (_zones == null) {
    final z = <String, List<Object>>{};
    for (final g in ZT.split('|')) {
      final i = g.indexOf(':'), r = g.substring(0, i);
      for (final e in g.substring(i + 1).split(';')) {
        final x = e.split(',');
        z['$r/${x[0]}'] = [double.parse(x[1]), double.parse(x[2]), x[3]];
      }
    }
    for (final e in ZA.split(';')) {
      final x = e.split('=');
      if (z[x[1]] != null) z[x[0]] = z[x[1]]!;
    }
    _zones = z;
  }
  final z = _zones![zone];
  return z == null ? null : (lat: z[0] as double, lon: z[1] as double, cc: z[2] as String);
}

/// A shared location remembers the zone it was taken in; after a trip to another zone it is out of date.
bool hereStale(Place? p) => p != null && p.key == 'here' && p.zone != null && p.zone != deviceZone();

double _devOff(int? at) => DateTime.fromMillisecondsSinceEpoch(at ?? Now.ms()).timeZoneOffset.inMinutes / 60;

PlaceInfo placeInfo(Place? place, [int? at]) {
  final dev = _devOff(at);
  if (place != null && place.key == 'here' && place.lat != null && place.lat!.isFinite && !hereStale(place)) {
    return PlaceInfo(place.lat!, place.lon!, dev);
  }
  if (place != null && place.key == 'pick' && place.lat != null && place.lat!.isFinite) {
    return PlaceInfo(place.lat!, place.lon!, zoneOffset(place.zone ?? 'UTC', at));
  }
  if (place != null && (place.key == 'zone' || place.key == 'here')) {
    final z = zoneSpot(deviceZone());
    if (z != null) return PlaceInfo(z.lat, z.lon, dev);
  }
  final c = CITIES[place?.key] ?? CITIES['shanghai']!;
  return PlaceInfo(c.lat, c.lon, zoneOffset(c.zone, at));
}

/// Hours since midnight in the place's own clock.
double placeHour(PlaceInfo pi, [int? at]) {
  final t = (at ?? Now.ms()) / H + pi.off;
  return ((t % 24) + 24) % 24;
}

/// Sunrise and sunset as hours of the place's day. polar: 'night', 'day' or null.
class Sun {
  final double rise, set;
  final String? polar;
  const Sun(this.rise, this.set, this.polar);
}

double _jsMod(double a, double b) => a - b * (a / b).truncateToDouble();

/// NOAA solar equations. zenith 90.833 = sunrise and sunset, 108 = 18 degrees below the horizon.
Sun solar(PlaceInfo pi, int? at, [double zenith = 90.833]) {
  final ms = (at ?? Now.ms()) + pi.off * H;
  final d = DateTime.fromMillisecondsSinceEpoch(ms.floor(), isUtc: true);
  final y0 = DateTime.utc(d.year, 1, 0).millisecondsSinceEpoch;
  final n = ((ms - y0) / D).floor();
  final g = 2 * math.pi / 365 * (n - 1);
  final eq = 229.18 * (0.000075 + 0.001868 * math.cos(g) - 0.032077 * math.sin(g) - 0.014615 * math.cos(2 * g) - 0.040849 * math.sin(2 * g));
  final dec = 0.006918 - 0.399912 * math.cos(g) + 0.070257 * math.sin(g) - 0.006758 * math.cos(2 * g) + 0.000907 * math.sin(2 * g) - 0.002697 * math.cos(3 * g) + 0.00148 * math.sin(3 * g);
  final la = pi.lat * math.pi / 180;
  final c = math.cos(zenith * math.pi / 180) / (math.cos(la) * math.cos(dec)) - math.tan(la) * math.tan(dec);
  final polar = c > 1 ? 'night' : (c < -1 ? 'day' : null);
  final ha = math.acos(c.clamp(-1.0, 1.0)) * 180 / math.pi;
  return Sun(_jsMod((720 - 4 * (pi.lon + ha) - eq) / 60 + pi.off + 48, 24), _jsMod((720 - 4 * (pi.lon - ha) - eq) / 60 + pi.off + 48, 24), polar);
}

/// Where on the horizon the sun rises and sets on the place's day: compass bearings in degrees clockwise from north
/// (90 is due east, 270 due west). The same NOAA day angle as [solar]. null in the polar night or day.
({double rise, double set})? sunBearings(PlaceInfo pi, [int? at]) {
  final ms = (at ?? Now.ms()) + pi.off * H;
  final d = DateTime.fromMillisecondsSinceEpoch(ms.floor(), isUtc: true);
  final n = ((ms - DateTime.utc(d.year, 1, 0).millisecondsSinceEpoch) / D).floor();
  final g = 2 * math.pi / 365 * (n - 1);
  final dec = 0.006918 - 0.399912 * math.cos(g) + 0.070257 * math.sin(g) - 0.006758 * math.cos(2 * g) + 0.000907 * math.sin(2 * g) - 0.002697 * math.cos(3 * g) + 0.00148 * math.sin(3 * g);
  final la = pi.lat * math.pi / 180, z = 90.833 * math.pi / 180;
  if (solar(pi, at).polar != null) return null;
  final c = (math.sin(dec) - math.sin(la) * math.cos(z)) / (math.cos(la) * math.sin(z));
  final az = math.acos(c.clamp(-1.0, 1.0)) * 180 / math.pi;
  return (rise: az, set: 360 - az);
}

Sun sunTimes(PlaceInfo pi, [int? at]) {
  final s = solar(pi, at, 90.833);
  if (s.polar == 'night') return const Sun(12, 12, 'night');
  if (s.polar == 'day') return const Sun(0, 24, 'day');
  return s;
}

/// How high the sun stands (degrees above the horizon, below it when negative) and its hour angle in degrees (0 at noon,
/// under 0 in the morning, over 0 in the afternoon, 180 at midnight). The same NOAA sums as [solar], taken at the very
/// moment instead of once a day, so the sky can follow it without a step (0.291.0).
({double alt, double hour}) sunHeight(PlaceInfo pi, [int? at]) {
  final ms = (at ?? Now.ms()) + pi.off * H;
  final d = DateTime.fromMillisecondsSinceEpoch(ms.floor(), isUtc: true);
  final n = (ms - DateTime.utc(d.year, 1, 0).millisecondsSinceEpoch) / D;
  final g = 2 * math.pi / 365 * (n - 1.5);
  final eq = 229.18 * (0.000075 + 0.001868 * math.cos(g) - 0.032077 * math.sin(g) - 0.014615 * math.cos(2 * g) - 0.040849 * math.sin(2 * g));
  final dec = 0.006918 - 0.399912 * math.cos(g) + 0.070257 * math.sin(g) - 0.006758 * math.cos(2 * g) + 0.000907 * math.sin(2 * g) - 0.002697 * math.cos(3 * g) + 0.00148 * math.sin(3 * g);
  final mins = (ms / D - (ms / D).floorToDouble()) * 1440;
  final hour = ((mins + eq + 4 * pi.lon - 60 * pi.off) / 4) % 360 - 180;
  final la = pi.lat * math.pi / 180;
  final up = math.sin(la) * math.sin(dec) + math.cos(la) * math.cos(dec) * math.cos(hour * math.pi / 180);
  return (alt: math.asin(up.clamp(-1.0, 1.0)) * 180 / math.pi, hour: hour);
}

double smooth(double x) {
  x = x.clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

/// How near it is to midnight on a clock there: 0 until 21:00, 1 at 00:00, 0 again from 03:00 (0.291.0). Only as far as
/// the night is really dark: nothing before the sun is 12 degrees down, all of it from 18, so a light northern summer
/// night has none. [hp]: the hour there ([placeHour]); [alt]: the sun's height ([sunHeight]).
double midnightAmt(double hp, double alt) => smooth(1 - math.min(hp, 24 - hp) / 3) * smooth((-alt - 12) / 6);

const double fade = 1 / 3;
double dist(double a, double b) {
  var d = a - b;
  if (d > 12) d -= 24;
  if (d < -12) d += 24;
  return d;
}

/// 1 = moon, 0 = sun, with a 40 minute cross-fade centred on sunrise and sunset.
double moonAmt(double hDay, Sun sun) {
  hDay = ((hDay % 24) + 24) % 24;
  final up = smooth((dist(hDay, sun.rise) + fade) / (2 * fade)), down = smooth((dist(hDay, sun.set) + fade) / (2 * fade));
  final day = dist(hDay, sun.rise) >= -fade && dist(hDay, sun.set) <= fade;
  return day ? 1 - up * (1 - down) : 1;
}

/// The seven skies of Today, in the web app's order: index, id, English, Chinese.
class Sky {
  final int i;
  final String id, en, zh;
  const Sky(this.i, this.id, this.en, this.zh);
}

const skies = [
  Sky(0, 'night', 'Night', '深夜'),
  Sky(1, 'first', 'First light', '破晓'),
  Sky(2, 'dawn', 'Dawn', '黎明'),
  Sky(3, 'morning', 'Morning', '清晨'),
  Sky(4, 'day', 'Day', '白天'),
  Sky(5, 'sunset', 'Sunset', '日落'),
  Sky(6, 'evening', 'Evening', '傍晚'),
];

Sky skyAt(double hDay, Sun sun) {
  hDay = ((hDay % 24) + 24) % 24;
  final r = sun.rise, st = sun.set;
  int k;
  if (hDay >= r - 1.2 && hDay < r - .3) {
    k = 1;
  } else if (hDay >= r - .3 && hDay < r + .9) {
    k = 2;
  } else if (hDay >= r + .9 && hDay < r + 3.5) {
    k = 3;
  } else if (hDay >= r + 3.5 && hDay < st - 1.4) {
    k = 4;
  } else if (hDay >= st - 1.4 && hDay < st + .35) {
    k = 5;
  } else if (hDay >= st + .35 && hDay < st + 1.6) {
    k = 6;
  } else {
    k = 0;
  }
  return skies[k];
}

/// The next sunrise or sunset after hDay, within 24 hours.
class Turn {
  final String k; // 'rise' or 'set'
  final double inH, at;
  const Turn(this.k, this.inH, this.at);
}

Turn nextTurn(double hDay, Sun sun) {
  final a = ((sun.rise - hDay) % 24 + 24) % 24, b = ((sun.set - hDay) % 24 + 24) % 24;
  return a < b ? Turn('rise', a, sun.rise) : Turn('set', b, sun.set);
}

/// Phase of the disc: 0 new to 1 full.
double discFill(double elapsedH, double goalH) => (elapsedH / goalH).clamp(0.0, 1.0);

/// What is happening in the body, by hours since the fast began (a rough guide, see js/core.js).
class BodyStage {
  final String id;
  final int from;
  final int? to;
  const BodyStage(this.id, this.from, this.to);
}

const body = [
  BodyStage('digest', 0, 4),
  BodyStage('settle', 4, 8),
  BodyStage('sugar', 8, 12),
  BodyStage('switch', 12, 18),
  BodyStage('fat', 18, 24),
  BodyStage('long', 24, null),
];

int bodyStage(double elapsedH) {
  var i = 0;
  for (var k = 0; k < body.length; k++) {
    if (elapsedH >= body[k].from) i = k;
  }
  return i;
}

/// The stages a fast shows: reached ones and the ones that begin before its goal.
int bodyShown(double elapsedH, double goalH) {
  final now = bodyStage(math.max(elapsedH, 0)), n0 = [0];
  for (var i = 0; i < body.length; i++) {
    if (body[i].from < goalH || i <= now) n0[0] = i + 1;
  }
  return n0[0];
}
