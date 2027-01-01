import 'dart:math' as math;
import 'dart:ui' show Color;

/// Colours mixed the way the eye sees them (OKLCH, Björn Ottosson's OKLab in polar form): lightness, strength and hue
/// each move evenly, so blue to orange passes through a sunset pink. Mixing red, green and blue instead (Color.lerp)
/// goes grey in the middle. Opaque colours only; [Color.a] is not carried.
class Oklch {
  /// lightness 0..1, strength (0 = grey), hue in radians
  final double l, c, h;
  const Oklch(this.l, this.c, this.h);

  static double _lin(double v) => v <= .04045 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble();
  static double _enc(double v) => v <= .0031308 ? 12.92 * v : 1.055 * math.pow(v, 1 / 2.4) - .055;
  static double _cbrt(double v) => v <= 0 ? 0 : math.pow(v, 1 / 3).toDouble();

  factory Oklch.of(Color x) {
    final r = _lin(x.r), g = _lin(x.g), b = _lin(x.b);
    final l = _cbrt(.4122214708 * r + .5363325363 * g + .0514459929 * b);
    final m = _cbrt(.2119034982 * r + .6806995451 * g + .1073969566 * b);
    final s = _cbrt(.0883024619 * r + .2817188376 * g + .6299787005 * b);
    final a = 1.9779984951 * l - 2.428592205 * m + .4505937099 * s, bb = .0259040371 * l + .7827717662 * m - .808675766 * s;
    return Oklch(.2104542553 * l + .793617785 * m - .0040720468 * s, math.sqrt(a * a + bb * bb), math.atan2(bb, a));
  }

  static (double, double, double) _rgb(double l0, double c, double h) {
    final a = c * math.cos(h), b = c * math.sin(h);
    final l1 = l0 + .3963377774 * a + .2158037573 * b, m1 = l0 - .1055613458 * a - .0638541728 * b, s1 = l0 - .0894841775 * a - 1.291485548 * b;
    final l = l1 * l1 * l1, m = m1 * m1 * m1, s = s1 * s1 * s1;
    return (
      4.0767416621 * l - 3.3077115913 * m + .2309699292 * s,
      -1.2684380046 * l + 2.6097574011 * m - .3413193965 * s,
      -.0041960863 * l - .7034186147 * m + 1.707614701 * s,
    );
  }

  static bool _shows((double, double, double) v) {
    bool ok(double x) => x >= -1e-4 && x <= 1.0001;
    return ok(v.$1) && ok(v.$2) && ok(v.$3);
  }

  /// The colour for the screen. One the screen cannot show keeps its lightness and hue and loses strength until it can.
  Color get color {
    var v = _rgb(l, c, h);
    if (!_shows(v)) {
      var lo = 0.0, hi = c;
      for (var i = 0; i < 14; i++) {
        final mid = (lo + hi) / 2;
        _shows(_rgb(l, mid, h)) ? lo = mid : hi = mid;
      }
      v = _rgb(l, lo, h);
    }
    double ch(double x) => _enc(x.clamp(0.0, 1.0)).clamp(0.0, 1.0);
    return Color.from(alpha: 1, red: ch(v.$1), green: ch(v.$2), blue: ch(v.$3));
  }

  /// [a] to [b], the hue going the short way round. A colour that is almost grey has no hue of its own to turn from, so
  /// it goes to the other in a straight line instead. The two ways run into each other between [_grey] and [_own], never
  /// at one strength: a near-black night that borrowed the dusk's hue jumped the moment it had one of its own (0.333.0).
  static Oklch lerp(Oklch a, Oklch b, double t) {
    if (t <= 0) return a;
    if (t >= 1) return b;
    var d = (b.h - a.h) % (2 * math.pi); // 0..2pi
    if (d > math.pi) d -= 2 * math.pi;
    final l = a.l + (b.l - a.l) * t, c = a.c + (b.c - a.c) * t, h = a.h + d * t;
    final own = ((math.min(a.c, b.c) - _grey) / (_own - _grey)).clamp(0.0, 1.0);
    if (own >= 1) return Oklch(l, c, h);
    double mix(double Function(double) f) => (a.c * f(a.h) * (1 - t) + b.c * f(b.h) * t) * (1 - own) + c * f(h) * own;
    final x = mix(math.cos), y = mix(math.sin);
    return Oklch(l, math.sqrt(x * x + y * y), math.atan2(y, x));
  }

  static const _grey = .012, _own = .03;
}
