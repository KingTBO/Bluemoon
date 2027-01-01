// The real stars over a place at a moment, for 轻伴's Today at night (0.294.0; Tengbo, 2026-12-22, on the 70 white dots
// Today had: "它完全现在没有这个星空的感觉 对我看来只是点", then picked "丙 头顶真实的星"). Sums only, on the phone: the
// catalogue (star_cat.g.dart), the place the sky already comes from (a city's coordinates, never more) and the clock.
//
// Since 0.300.0 the sky can be read as the real one (Tengbo, 2026-12-22: "我完全看不出这个是真实星空 … 它看起来 毫无关系
// 就很普通", and picked "转向星座 + 按住看连线"): the view turns to the figure of the season people know best and keeps
// it beside the moon ([skyFigureAt], [skyAim]), the Milky Way is there as a faint light ([milkyWayAt]), and the
// figures' lines can be asked for ([SkyView.spot] with sky_figures.g.dart).
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'sky_figures.g.dart';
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
  double floor = skyGround,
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

/// One way of looking at the sky: from [lat], [lon] at [ms], facing [az] (degrees clockwise from north) and up by [alt]
/// degrees. It says where a place on the sphere falls in the picture ([spot]) and which place a point of the picture
/// shows ([sky]), in the same unit and the same stereographic view as [starsOver].
class SkyView {
  final double lat, lon, az, alt;
  final int ms;
  late final double _cl, _sl, _cp, _sp, _ce, _cn, _cu, _re, _rn, _ue, _un, _uu;

  SkyView({required this.lat, required this.lon, required this.ms, required this.az, required this.alt}) {
    final lst = siderealDeg(lon, ms) * _r, ph = lat * _r, a0 = az * _r, h0 = alt * _r;
    _cl = math.cos(lst);
    _sl = math.sin(lst);
    _cp = math.cos(ph);
    _sp = math.sin(ph);
    _ce = math.cos(h0) * math.sin(a0);
    _cn = math.cos(h0) * math.cos(a0);
    _cu = math.sin(h0);
    _re = math.cos(a0);
    _rn = -math.sin(a0);
    _ue = -math.sin(h0) * math.sin(a0);
    _un = -math.sin(h0) * math.cos(a0);
    _uu = math.cos(h0);
  }

  /// Where the place at right ascension [ra] and declination [dec] (degrees) falls: [x] to the right and [y] down from
  /// the view's centre, and how high it stands ([up], degrees above the horizon). Null for a place behind the viewer.
  ({double x, double y, double up})? spot(double ra, double dec) {
    final a = ra * _r, d = dec * _r, cra = math.cos(a), sra = math.sin(a), cde = math.cos(d), sde = math.sin(d);
    final ch = _cl * cra + _sl * sra, sh = _sl * cra - _cl * sra;
    final up = _sp * sde + _cp * cde * ch, east = -cde * sh, north = sde * _cp - cde * ch * _sp;
    final c = east * _ce + north * _cn + up * _cu;
    if (c < .2) return null;
    final k = 2 / (1 + c);
    return (x: k * (east * _re + north * _rn), y: -k * (east * _ue + north * _un + up * _uu), up: math.asin(up.clamp(-1.0, 1.0)) / _r);
  }

  /// The place the point [x], [y] of the picture shows: right ascension and declination (degrees), and how high it
  /// stands ([up], degrees above the horizon; below 0 it is ground).
  ({double ra, double dec, double up}) sky(double x, double y) {
    final rho = math.sqrt(x * x + y * y);
    double east = _ce, north = _cn, up = _cu;
    if (rho > 1e-9) {
      final c = 2 * math.atan(rho / 2), cc = math.cos(c), sc = math.sin(c) / rho;
      east = cc * _ce + sc * (x * _re - y * _ue);
      north = cc * _cn + sc * (x * _rn - y * _un);
      up = cc * _cu + sc * (-y * _uu);
    }
    final sde = (up * _sp + north * _cp).clamp(-1.0, 1.0), dec = math.asin(sde);
    // the hour angle, then back through the sidereal time
    final h = math.atan2(-east, up * _cp - north * _sp), lst = math.atan2(_sl, _cl);
    return (ra: (((lst - h) / _r) % 360 + 360) % 360, dec: dec / _r, up: math.asin(up.clamp(-1.0, 1.0)) / _r);
  }
}

/// Where the place at right ascension [ra] and declination [dec] (degrees) stands from [lat], [lon] at [ms]: azimuth
/// and altitude, in degrees.
({double az, double alt}) skyAzAlt(double ra, double dec, double lat, double lon, int ms) {
  final lst = siderealDeg(lon, ms) * _r, ph = lat * _r, h = lst - ra * _r, d = dec * _r;
  final east = -math.cos(d) * math.sin(h), north = math.sin(d) * math.cos(ph) - math.cos(d) * math.cos(h) * math.sin(ph), up = math.sin(ph) * math.sin(d) + math.cos(ph) * math.cos(d) * math.cos(h);
  return (az: ((math.atan2(east, north) / _r) % 360 + 360) % 360, alt: math.asin(up.clamp(-1.0, 1.0)) / _r);
}

/// A figure of the sky the view may turn to: one that people know by sight or by name. [ra], [dec] is its middle,
/// [weight] how much it is wanted against the others, and [turn], [reach] where it should stand beside the moon:
/// [turn] degrees up from straight to the right of the disc, [reach] disc radii from the disc's centre.
class SkyFigure {
  final String id;
  final double ra, dec, weight, turn, reach;
  const SkyFigure(this.id, this.ra, this.dec, this.weight, {this.turn = 15, this.reach = 1.35});
}

/// The figures, each the best known of its season from somewhere on Earth: Orion in winter, the Big Dipper and Leo in
/// spring, Scorpius and the Swan (in the brightest of the Milky Way) in summer, the square of Pegasus and Cassiopeia's
/// W in autumn, and the Southern Cross for the south.
const skyFigures = [
  SkyFigure('Ori', 83.8, -1.2, 1),
  SkyFigure('Sco', 252, -32, .95, turn: -25, reach: 1.2),
  SkyFigure('UMa', 186, 56, .8, turn: 45, reach: 1.7),
  SkyFigure('Cru', 187, -60, .8),
  SkyFigure('Leo', 163, 17, .75, turn: 45),
  SkyFigure('Cyg', 305.5, 40.3, .75, turn: 45, reach: 1.7),
  SkyFigure('Cas', 14.2, 60.7, .7),
  SkyFigure('Peg', 352, 21.5, .6),
];

/// How much a figure standing [alt] degrees up counts, 0 to 1: nothing below [skyFigureLow], in full from
/// [skyFigureFull], and less again above [skyFigureSteep], because a figure straight overhead can only stand over the
/// top of the moon, where the page has no room for it.
const skyFigureLow = 10.0, skyFigureFull = 25.0, skyFigureSteep = 58.0;
double skyFigureStands(double alt) => ((alt - skyFigureLow) / (skyFigureFull - skyFigureLow)).clamp(0.0, 1.0) * (1 - .7 * ((alt - skyFigureSteep) / 20).clamp(0.0, 1.0));

/// Which figure the sky over [lat], [lon] at [ms] turns to: the one most wanted of those that stand well, or null when
/// none of them is up (then the sky is looked at the plain way). A figure counts for more as it climbs, so the view
/// changes over to it once it stands well, and not at the horizon.
SkyFigure? skyFigureAt(double lat, double lon, int ms) {
  SkyFigure? best;
  var top = 0.0;
  for (final f in skyFigures) {
    final v = f.weight * skyFigureStands(skyAzAlt(f.ra, f.dec, lat, lon, ms).alt);
    if (v > top) {
      top = v;
      best = f;
    }
  }
  return best;
}

/// The view keeps between these heights: lower and the ground would rise into the picture, higher and "up" turns
/// about itself near the zenith. A page whose sky is deep asks for more than the lower one ([skyAim]'s low): the ground
/// is as far under the view's centre as the centre is high, so on a deep sky 40 degrees left it in sight.
const skyAimLow = 40.0, skyAimHigh = 76.0;

/// Stars this low and lower are not drawn (haze and houses): the ground of the picture.
const skyGround = 3.0;

/// Which way to look from [lat], [lon] at [ms] so that the place at [ra], [dec] falls [x] to the right ([x] above 0)
/// and [y] down from the view's centre (the view's unit), or as near to there as the sky allows: a figure that stands
/// high can only be above the centre, never level with it. The view is what a head does: it turns to the left of the
/// figure and tilts; it never rolls.
///
/// Worked out on the sphere, from the triangle of the zenith, the view's centre and the figure: the figure's distance
/// from the zenith is known, its distance from the centre is what [x], [y] ask for, and so is the angle at the centre
/// between "up" and the figure. Of the two triangles that fit, the one that turns the head less than a quarter round
/// is taken, always, so there is no second answer to jump to. As the figure climbs towards where no triangle fits, the
/// turn is eased off before it gets there ([skyAimEase]) and the figure is let stand a little higher than asked: the
/// exact answer would swing the head faster and faster up to that point, and the sky with it.
///
/// [low] is the lowest the view may look on this page (never under [skyAimLow]): where it holds the view up, the
/// figure stands lower on the page than asked.
({double az, double alt}) skyAim({required double lat, required double lon, required int ms, required double ra, required double dec, required double x, required double y, double low = skyAimLow}) {
  final at = skyAzAlt(ra, dec, lat, lon, ms), side = x < 0 ? -1.0 : 1.0;
  // how far from the centre, and which way from "up" (0: straight above the centre, a quarter turn: level with it)
  final far = 2 * math.atan(math.sqrt(x * x + y * y) / 2), want = math.atan2(x.abs(), -y);
  final up = math.max(1e-6, (90 - at.alt) * _r);
  // the sine of the turn (the law of sines), eased towards its ceiling
  final exact = math.sin(far) * math.sin(want) / math.sin(up);
  final (from, top) = skyAimEase;
  final sinTurn = exact <= from ? exact : from + (top - from) * (1 - math.exp(-(exact - from) / (top - from)));
  final turn = math.asin(sinTurn);
  // and the way the figure then stands from "up": as asked while the turn is exact, nearer to "up" once it is eased
  var way = want;
  if (exact > from) {
    final near = math.asin((sinTurn * math.sin(up) / math.max(1e-9, math.sin(far))).clamp(0.0, 1.0));
    way = want > math.pi / 2 ? math.pi - near : near;
  }
  // the centre's own distance from the zenith (Napier's analogy): half of it has this tangent
  final t = math.tan((up + far) / 2) * math.cos((way + turn) / 2) / math.max(1e-9, math.cos((way - turn) / 2));
  final alt = (90 - 2 * math.atan(t) / _r).clamp(low, skyAimHigh);
  return (az: ((at.az - side * turn / _r) % 360 + 360) % 360, alt: alt);
}

/// From which sine of the turn [skyAim] eases off, and the sine it never passes (a turn of 76 degrees).
const skyAimEase = (.86, .97);

final Uint8List _milky = base64Decode(milkyMap);
// the galaxy's north pole and where its longitude starts, J2000
const _gpRa = 192.85948 * _r, _gpDec = 27.12825 * _r, _gpLon = 122.93192 * _r;

/// How bright the Milky Way is at right ascension [ra] and declination [dec] (degrees): 0 for dark sky, towards 1 at
/// the heart of the galaxy. Read from the map in sky_figures.g.dart, smoothly between its cells.
double milkyWayAt(double ra, double dec) {
  final a = ra * _r, d = dec * _r;
  final sb = math.sin(d) * math.sin(_gpDec) + math.cos(d) * math.cos(_gpDec) * math.cos(a - _gpRa);
  final b = math.asin(sb.clamp(-1.0, 1.0)) / _r;
  if (b <= -milkyHalf || b >= milkyHalf) return 0;
  final l = (_gpLon - math.atan2(math.cos(d) * math.sin(a - _gpRa), math.sin(d) * math.cos(_gpDec) - math.cos(d) * math.sin(_gpDec) * math.cos(a - _gpRa))) / _r;
  final fx = ((l % 360 + 360) % 360) / milkyCell, fy = ((b + milkyHalf) / milkyCell - .5).clamp(0.0, milkyRows - 1.0);
  final x0 = fx.floor() % milkyCols, x1 = (x0 + 1) % milkyCols, y0 = fy.floor(), y1 = math.min(y0 + 1, milkyRows - 1);
  final tx = fx - fx.floorToDouble(), ty = fy - y0;
  double at(int x, int y) => _milky[y * milkyCols + x] / 255;
  return (at(x0, y0) * (1 - tx) + at(x1, y0) * tx) * (1 - ty) + (at(x0, y1) * (1 - tx) + at(x1, y1) * tx) * ty;
}
