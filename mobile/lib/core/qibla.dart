// Qibla (0.189.0, step 5 of 7): the web app's qibla, compassPoint, turnBy and magDecl (js/core.js, 0.122.0), and the sun's
// and moon's direction for phones without a compass (the research of 2026-12-09: "Qibla works without a compass. Use
// the sun or moon as the pointer, with the phone's gyroscope if it has one"). Pure maths, on the phone, nothing online.
import 'dart:math' as math;

const double _r = math.pi / 180;

/// The Kaaba.
const kaabaLat = 21.4225, kaabaLon = 39.8262;

/// The great-circle direction from a place to the Kaaba (degrees clockwise from true north, to a tenth) and the distance.
({double deg, double km}) qibla(double lat, double lon) {
  final a = lat * _r, b = kaabaLat * _r, dl = (kaabaLon - lon) * _r;
  final deg = math.atan2(math.sin(dl) * math.cos(b), math.cos(a) * math.sin(b) - math.sin(a) * math.cos(b) * math.cos(dl)) / _r;
  final h = math.pow(math.sin((b - a) / 2), 2) + math.cos(a) * math.cos(b) * math.pow(math.sin(dl / 2), 2);
  return (deg: (((deg % 360) + 360) % 360 * 10).round() / 10, km: 2 * 6371 * math.asin(math.min(1, math.sqrt(h))));
}

/// The sixteen-point name of a direction, as a key the app translates: 285 -> 'wnw'.
String compassPoint(double deg) => const ['n', 'nne', 'ne', 'ene', 'e', 'ese', 'se', 'sse', 's', 'ssw', 'sw', 'wsw', 'w', 'wnw', 'nw', 'nnw'][((((deg % 360) + 360) % 360) / 22.5).round() % 16];

/// How far to turn from [heading] to [target]: -180..180, positive = turn right (clockwise).
double turnBy(double target, double heading) => ((((target - heading) % 360) + 540) % 360) - 180;

/// The World Magnetic Model WMM2025 (NOAA/BGS, public domain), degree 12: phone compasses point to magnetic north, which is
/// 5 to 20 degrees off true north in many places. Good to about half a degree until its end date (November 2029).
const _wmmEpoch = 2025.0;
const _g = <double>[
  -29351.8,
  -1410.8,
  -2556.6,
  2951.1,
  1649.3,
  1361,
  -2404.1,
  1243.8,
  453.6,
  895,
  799.5,
  55.7,
  -281.1,
  12.1,
  -233.2,
  368.9,
  187.2,
  -138.7,
  -142,
  20.9,
  64.4,
  63.8,
  76.9,
  -115.7,
  -40.9,
  14.9,
  -60.7,
  79.5,
  -77,
  -8.8,
  59.3,
  15.8,
  2.5,
  -11.1,
  14.2,
  23.2,
  10.8,
  -17.5,
  2,
  -21.7,
  16.9,
  15,
  -16.8,
  0.9,
  4.6,
  7.8,
  3,
  -0.2,
  -2.5,
  -13.1,
  2.4,
  8.6,
  -8.7,
  -12.9,
  -1.3,
  -6.4,
  0.2,
  2,
  -1,
  -0.6,
  -0.9,
  1.5,
  0.9,
  -2.7,
  -3.9,
  2.9,
  -1.5,
  -2.5,
  2.4,
  -0.6,
  -0.1,
  -0.6,
  -0.1,
  1.1,
  -1,
  -0.2,
  2.6,
  -2,
  -0.2,
  0.3,
  1.2,
  -1.3,
  0.6,
  0.6,
  0.5,
  -0.1,
  -0.4,
  -0.2,
  -1.3,
  -0.7,
];
const _h = <double>[
  0,
  4545.4,
  0,
  -3133.6,
  -815.1,
  0,
  -56.6,
  237.5,
  -549.5,
  0,
  278.6,
  -133.9,
  212,
  -375.6,
  0,
  45.4,
  220.2,
  -122.9,
  43,
  106.1,
  0,
  -18.4,
  16.8,
  48.8,
  -59.8,
  10.9,
  72.7,
  0,
  -48.9,
  -14.4,
  -1,
  23.4,
  -7.4,
  -25.1,
  -2.3,
  0,
  7.1,
  -12.6,
  11.4,
  -9.7,
  12.7,
  0.7,
  -5.2,
  3.9,
  0,
  -24.8,
  12.2,
  8.3,
  -3.3,
  -5.2,
  7.2,
  -0.6,
  0.8,
  10,
  0,
  3.3,
  0,
  2.4,
  5.3,
  -9.1,
  0.4,
  -4.2,
  -3.8,
  0.9,
  -9.1,
  0,
  0,
  2.9,
  -0.6,
  0.2,
  0.5,
  -0.3,
  -1.2,
  -1.7,
  -2.9,
  -1.8,
  -2.3,
  0,
  -1.3,
  0.7,
  1,
  -1.4,
  0,
  0.6,
  -0.1,
  0.8,
  0.1,
  -1,
  0.1,
  0.2,
];
const _gd = <double>[
  12,
  9.7,
  -11.6,
  -5.2,
  -8,
  -1.3,
  -4.2,
  0.4,
  -15.6,
  -1.6,
  -2.4,
  -6,
  5.6,
  -7,
  0.6,
  1.4,
  0,
  0.6,
  2.2,
  0.9,
  -0.2,
  -0.4,
  0.9,
  1.2,
  -0.9,
  0.3,
  0.9,
  0,
  -0.1,
  -0.1,
  0.5,
  -0.1,
  -0.8,
  -0.8,
  0.8,
  -0.1,
  0.2,
  0,
  0.5,
  -0.1,
  0.3,
  0.2,
  0,
  0.2,
  0,
  -0.1,
  0.1,
  0.3,
  -0.3,
  0,
  0.3,
  -0.1,
  0.1,
  -0.1,
  0.1,
  0,
  0.1,
  0.1,
  0,
  -0.3,
  0,
  -0.1,
  -0.1,
  0,
  0,
  0,
  0,
  0,
  0,
  0,
  -0.1,
  0,
  0,
  -0.1,
  -0.1,
  -0.1,
  -0.1,
  0,
  0,
  0,
  0,
  0,
  0,
  0.1,
  0,
  0,
  0,
  -0.1,
  0,
  -0.1,
];
const _hd = <double>[
  0,
  -21.5,
  0,
  -27.7,
  -12.1,
  0,
  4,
  -0.3,
  -4.1,
  0,
  -1.1,
  4.1,
  1.6,
  -4.4,
  0,
  -0.5,
  2.2,
  0.4,
  1.7,
  1.9,
  0,
  0.3,
  -1.6,
  -0.4,
  0.9,
  0.7,
  0.9,
  0,
  0.6,
  0.5,
  -0.8,
  0,
  -1,
  0.6,
  -0.2,
  0,
  -0.2,
  0.5,
  -0.4,
  0.4,
  -0.5,
  -0.6,
  0.3,
  0.2,
  0,
  -0.3,
  0.3,
  -0.3,
  0.3,
  0.2,
  -0.1,
  -0.2,
  0.4,
  0.1,
  0,
  0,
  0,
  -0.2,
  0.1,
  -0.1,
  0.1,
  0,
  -0.1,
  0.2,
  0,
  0,
  0,
  0.1,
  0,
  0.1,
  0,
  0,
  0.1,
  0,
  0,
  0,
  0,
  0,
  0,
  0,
  -0.1,
  0.1,
  0,
  0,
  0,
  0,
  0,
  0,
  0,
  -0.1,
];

/// Magnetic declination in degrees (east positive) at a place, [year] as a decimal (2027.1), [altKm] above sea level.
/// The spherical-harmonic sum of the WMM report, Schmidt semi-normalised, as in the web app.
double magDecl(double lat, double lon, double year, [double altKm = 0]) {
  const a = 6378.137, f = 1 / 298.257223563, re = 6371.2;
  final e2 = f * (2 - f), dt = year - _wmmEpoch, phi = lat * _r, sp = math.sin(phi);
  final n0 = a / math.sqrt(1 - e2 * sp * sp), p = (n0 + altKm) * math.cos(phi), z = (n0 * (1 - e2) + altKm) * sp;
  final rad = math.sqrt(p * p + z * z), phc = math.asin(z / rad), ct = math.sin(phc), st = math.cos(phc), lam = lon * _r;
  final pp = <List<double>>[
        [1],
      ],
      dp = <List<double>>[
        [0],
      ],
      s = <List<double>>[
        [1],
      ];
  var i = 0;
  var x = 0.0, y = 0.0, zz = 0.0;
  for (var n = 1; n <= 12; n++) {
    pp.add(List.filled(n + 1, 0));
    dp.add(List.filled(n + 1, 0));
    s.add(List.filled(n + 1, 0));
    for (var m = 0; m <= n; m++) {
      if (n == m) {
        pp[n][m] = st * pp[n - 1][m - 1];
        dp[n][m] = st * dp[n - 1][m - 1] + ct * pp[n - 1][m - 1];
      } else if (n == 1) {
        pp[n][m] = ct;
        dp[n][m] = -st;
      } else {
        final k = ((n - 1) * (n - 1) - m * m) / ((2 * n - 1) * (2 * n - 3));
        final p2 = m <= n - 2 ? pp[n - 2][m] : 0.0, d2 = m <= n - 2 ? dp[n - 2][m] : 0.0;
        pp[n][m] = ct * pp[n - 1][m] - k * p2;
        dp[n][m] = ct * dp[n - 1][m] - st * pp[n - 1][m] - k * d2;
      }
      s[n][m] = m == 0 ? (n == 1 ? 1 : s[n - 1][0] * (2 * n - 1) / n) : s[n][m - 1] * math.sqrt((n - m + 1) * (m == 1 ? 2 : 1) / (n + m));
      final gg = (_g[i] + dt * _gd[i]) * s[n][m], hh = (_h[i] + dt * _hd[i]) * s[n][m];
      final cm = math.cos(m * lam), sm = math.sin(m * lam), ar = math.pow(re / rad, n + 2).toDouble();
      i++;
      x += ar * (gg * cm + hh * sm) * dp[n][m];
      y += ar * m * (gg * sm - hh * cm) * pp[n][m] / (st == 0 ? 1e-9 : st);
      zz -= ar * (n + 1) * (gg * cm + hh * sm) * pp[n][m];
    }
  }
  final psi = phc - phi, xg = x * math.cos(psi) - zz * math.sin(psi);
  return math.atan2(y, xg) / _r;
}

/// The year as a decimal, for [magDecl].
double decYear(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true), y0 = DateTime.utc(d.year).millisecondsSinceEpoch;
  return d.year + (ms - y0) / (365.25 * 86400000);
}

/// Where a body with right ascension [ra] and declination [dec] (degrees) stands from a place at moment [ms]: azimuth
/// (degrees clockwise from true north) and altitude (degrees above the horizon).
({double az, double alt}) _sky(double ra, double dec, double lat, double lon, int ms) {
  final d = ms / 86400000 + 2440587.5 - 2451545.0;
  final lst = ((280.46061837 + 360.98564736629 * d + lon) % 360 + 360) % 360;
  final h = (lst - ra) * _r, de = dec * _r, ph = lat * _r;
  final alt = math.asin(math.sin(ph) * math.sin(de) + math.cos(ph) * math.cos(de) * math.cos(h));
  final az = math.atan2(-math.cos(de) * math.sin(h), math.sin(de) * math.cos(ph) - math.cos(de) * math.cos(h) * math.sin(ph));
  return (az: ((az / _r) % 360 + 360) % 360, alt: alt / _r);
}

/// The sun's direction and height from a place at [ms] (the Astronomical Almanac's low-precision formulae, within about
/// a hundredth of a degree for our use).
({double az, double alt}) sunAzAlt(double lat, double lon, int ms) {
  final d = ms / 86400000 + 2440587.5 - 2451545.0;
  final g = (357.529 + 0.98560028 * d) * _r, q = 280.459 + 0.98564736 * d;
  final l = (q + 1.915 * math.sin(g) + 0.020 * math.sin(2 * g)) * _r, e = (23.439 - 0.00000036 * d) * _r;
  final ra = math.atan2(math.cos(e) * math.sin(l), math.cos(l)) / _r, dec = math.asin(math.sin(e) * math.sin(l)) / _r;
  return _sky(ra, dec, lat, lon, ms);
}

/// The moon's direction and height from a place at [ms] (the Astronomical Almanac's low-precision formulae, within about
/// half a degree, seen from the place: the parallax is taken off the height).
({double az, double alt}) moonAzAlt(double lat, double lon, int ms) {
  final t = (ms / 86400000 + 2440587.5 - 2451545.0) / 36525;
  double sd(double x) => math.sin(x * _r);
  final lam =
      218.32 +
      481267.881 * t +
      6.29 * sd(135.0 + 477198.87 * t) -
      1.27 * sd(259.3 - 413335.36 * t) +
      0.66 * sd(235.7 + 890534.22 * t) +
      0.21 * sd(269.9 + 954397.74 * t) -
      0.19 * sd(357.5 + 35999.05 * t) -
      0.11 * sd(186.5 + 966404.03 * t);
  final bet = 5.13 * sd(93.3 + 483202.02 * t) + 0.28 * sd(228.2 + 960400.89 * t) - 0.28 * sd(318.3 + 6003.15 * t) - 0.17 * sd(217.6 - 407332.21 * t);
  final par = 0.9508 + 0.0518 * math.cos((135.0 + 477198.87 * t) * _r) + 0.0095 * math.cos((259.3 - 413335.36 * t) * _r) + 0.0078 * math.cos((235.7 + 890534.22 * t) * _r);
  final e = (23.439 - 0.0130 * t) * _r, l = lam * _r, b = bet * _r;
  final ra = math.atan2(math.sin(l) * math.cos(e) - math.tan(b) * math.sin(e), math.cos(l)) / _r;
  final dec = math.asin(math.sin(b) * math.cos(e) + math.cos(b) * math.sin(e) * math.sin(l)) / _r;
  final p = _sky(ra, dec, lat, lon, ms);
  return (az: p.az, alt: p.alt - par * math.cos(p.alt * _r));
}
