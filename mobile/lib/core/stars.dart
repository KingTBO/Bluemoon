// The real stars over a place at a moment, for 轻伴's Today at night (0.292.0; Tengbo, 2026-12-22, on the 70 white dots
// Today had: "它完全现在没有这个星空的感觉 对我看来只是点", then picked "丙 头顶真实的星"). Sums only, on the phone: the
// catalogue (star_cat.g.dart), the place the sky already comes from (a city's coordinates, never more) and the clock.
import 'dart:math' as math;
import 'dart:typed_data';

import 'star_cat.g.dart';

const _r = math.pi / 180;

/// One star as the view sees it: where it falls ([x] to the right and [y] down from the view's centre, in the view's own
/// unit, a radian of sky at the centre being 1), how bright ([mag], smaller is brighter), its colour ([bv]) and which
/// star of the catalogue it is ([i], so it keeps its own rhythm as the sky turns).
class SkyStar {
  final int i;
  final double x, y, mag, bv;
  const SkyStar(this.i, this.x, this.y, this.mag, this.bv);
}

/// Where each star of the catalogue is on the sphere, worked out once: the cosine and sine of its right ascension, and
/// of its declination.
final Float64List _unit = () {
  final u = Float64List(starCount * 4);
  for (var i = 0; i < starCount; i++) {
    final ra = starCat[i * 4] / 100 * _r, de = starCat[i * 4 + 1] / 100 * _r;
    u[i * 4] = math.cos(ra);
    u[i * 4 + 1] = math.sin(ra);
    u[i * 4 + 2] = math.cos(de);
    u[i * 4 + 3] = math.sin(de);
  }
  return u;
}();

/// The local sidereal time at longitude [lon] (degrees, east positive) at [ms], in degrees: which right ascension is
/// due south just now. The same sum as the Qibla compass's sun (core/qibla.dart).
double siderealDeg(double lon, int ms) {
  final d = ms / 86400000 + 2440587.5 - 2451545.0;
  return ((280.46061837 + 360.98564736629 * d + lon) % 360 + 360) % 360;
}

/// Where star [i] stands from latitude [lat] and longitude [lon] at [ms]: azimuth (degrees clockwise from north) and
/// altitude (degrees above the horizon). The catalogue's places are for the year 2000 and are used as they are: the
/// slow turn of the Earth's axis has moved the stars by about a third of a degree since, two or three points on the
/// screen, and the air's bending of light near the horizon is left out too.
({double az, double alt}) starAzAlt(int i, double lat, double lon, int ms) {
  final lst = siderealDeg(lon, ms) * _r, ph = lat * _r;
  final cra = _unit[i * 4], sra = _unit[i * 4 + 1], cde = _unit[i * 4 + 2], sde = _unit[i * 4 + 3];
  // the hour angle is the sidereal time less the right ascension
  final ch = math.cos(lst) * cra + math.sin(lst) * sra, sh = math.sin(lst) * cra - math.cos(lst) * sra;
  final east = -cde * sh, north = sde * math.cos(ph) - cde * ch * math.sin(ph), up = math.sin(ph) * sde + math.cos(ph) * cde * ch;
  return (az: ((math.atan2(east, north) / _r) % 360 + 360) % 360, alt: math.asin(up.clamp(-1.0, 1.0)) / _r);
}

/// The stars someone at [lat], [lon] sees at [ms] when facing [az] (degrees clockwise from north) and looking up by
/// [alt] degrees, the way a wide photograph of the sky shows them (a stereographic view: shapes keep their form, so
/// Orion looks like Orion wherever he stands in the picture). Only those that fall within [halfW] to either side and
/// between [top] above and [bottom] below the centre are given, in the view's unit (a radian at the centre is 1), and
/// none within [floor] degrees of the horizon, where haze and houses hide them. Brightest first.
List<SkyStar> starsOver({
  required double lat,
  required double lon,
  required int ms,
  required double az,
  required double alt,
  required double halfW,
  required double top,
  required double bottom,
  double floor = 3,
}) {
  final lst = siderealDeg(lon, ms) * _r, ph = lat * _r, a0 = az * _r, h0 = alt * _r;
  final cl = math.cos(lst), sl = math.sin(lst), cp = math.cos(ph), sp = math.sin(ph);
  // the view's three directions, in east, north and up: where it looks, what is to its right, what is up in it
  final ce = math.cos(h0) * math.sin(a0), cn = math.cos(h0) * math.cos(a0), cu = math.sin(h0);
  final re = math.cos(a0), rn = -math.sin(a0);
  final ue = -math.sin(h0) * math.sin(a0), un = -math.sin(h0) * math.cos(a0), uu = math.cos(h0);
  final low = math.sin(floor * _r);
  final out = <SkyStar>[];
  for (var i = 0; i < starCount; i++) {
    final cra = _unit[i * 4], sra = _unit[i * 4 + 1], cde = _unit[i * 4 + 2], sde = _unit[i * 4 + 3];
    final ch = cl * cra + sl * sra, sh = sl * cra - cl * sra;
    final up = sp * sde + cp * cde * ch;
    if (up < low) continue;
    final east = -cde * sh, north = sde * cp - cde * ch * sp;
    final c = east * ce + north * cn + up * cu;
    // far from where the view looks, the picture stretches without end: nothing from behind
    if (c < .2) continue;
    final k = 2 / (1 + c), x = k * (east * re + north * rn), y = -k * (east * ue + north * un + up * uu);
    if (x < -halfW || x > halfW || y < -top || y > bottom) continue;
    out.add(SkyStar(i, x, y, starCat[i * 4 + 2] / 100, starCat[i * 4 + 3] / 100));
  }
  return out;
}
