// 轻伴's night sky on Today (0.294.0): the real stars over her city, glowing and twinkling.
//
// Tengbo, 2026-12-22, on the 70 white dots Today had: "月亮背景后的星空 … 我一直都不是很满意 它完全现在没有这个星空的感觉
// 对我看来只是点 没有这种blingbling的感觉", and from a page that moves (会闪的星, 加一条银河, 头顶真实的星) picked
// "丙 头顶真实的星". The stars are the ones the eye can see from a dark place (core/stars.dart), where they stand just
// now over the place the sky already comes from, as large as they are bright and in their own colour, each breathing
// on its own slow rhythm, and now and then one flares for a second.
//
// What stays out, so Today stays calm: nothing crosses the sky (no shooting star; the stars themselves turn with the
// Earth, a point or two a minute), no sound and no buzz, and with Reduce Motion, in Low Power Mode or with the switch
// off they stand still. Bluemoon has them too since 0.297.0 (Tengbo, 2026-12-22: "我想把这个星空也更新到bluemoon 上"),
// in its own sky box at the top of the screen.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../core/stars.dart';
import '../native/device.dart';
import 'today_parts.dart';

/// The switches and the numbers of 轻伴's night sky.
class QbSky {
  /// The real stars at all (false: the old dots), and whether they twinkle.
  static bool real = true, twinkle = true;

  /// How much of the stars shows for a sky that shows [stars] of the old dots. The season's paper night held the dots
  /// at half; real stars already come faint and few are bright, so there they show in full as soon as it is night.
  static double show(double stars, bool paper) => paper ? math.min(1.0, stars * 2) : stars;

  /// Which way the sky is looked at: to the south-west, well up, as on the page Tengbo picked from. From China's
  /// latitudes that is where the stars that have just passed their highest stand, and it takes in the sky from about
  /// twenty degrees up to straight overhead.
  static const az = 222.0, alt = 54.0;

  /// How much sky a point of screen is: 363 points a radian on a screen 393 wide (about 62 degrees from side to side),
  /// more on a wider one, so every phone sees the same piece of sky.
  static const scale = 363 / 393;

  /// Where the view's centre falls between the top of the screen and the foot of the sky.
  static const eye = 240 / 456;

  /// The stars are redrawn twenty times a second while they twinkle, by a timer and not by the screen's own clock, so
  /// the phone draws twenty pictures a second for them and not sixty or more.
  static const step = Duration(milliseconds: 50);

  /// The stars fade out over the last points above the foot of the sky, and from the moon's clearing outwards.
  static const fade = 56.0, rim = 20.0;

  /// A star flares about once in this many seconds, for [flareFor] seconds.
  static const flareEvery = 2.7, flareFor = 1.1;

  /// How large a star is drawn (its core's radius is .62 of this) and how strong, by its magnitude.
  static double size(double mag) => math.max(.45, 2.35 - .42 * mag);
  static double strength(double mag) => (1.05 - .17 * mag).clamp(.22, 1.0);

  /// Which of the four tints a star takes, by its colour index. On the season's paper the sky keeps to warm cream and
  /// a little gold; the everyday blue night may be cooler.
  static int tint(double bv, bool warm) => warm ? (bv > 1.1 ? 2 : (bv > .5 ? 1 : (bv < 0 ? 3 : 0))) : (bv > 1.1 ? 2 : (bv < .05 ? (bv < -.1 ? 3 : 1) : (bv > .6 ? 2 : 0)));
  static const warmTints = [Color(0xFFFFF6E6), Color(0xFFFFECD0), Color(0xFFFFE0AA), Color(0xFFF4EEE8)];
  static const coolTints = [Color(0xFFFFFFFF), Color(0xFFE2ECFF), Color(0xFFFFF4E0), Color(0xFFC8DCFF)];

  /// How much of a star at [p] shows: none on the moon ([disc], [discR]), all of it [rim] points outside its clearing,
  /// and fading to none over the last [fade] points above [floor], where the page's card begins.
  static double mask(Offset p, Offset disc, double discR, double floor) {
    final d = (p - disc).distance;
    final hole = ((d - discR) / rim).clamp(0.0, 1.0);
    final foot = ((floor - p.dy) / fade).clamp(0.0, 1.0);
    return hole * foot;
  }

  // a number between 0 and 1 that is always the same for the same star
  static double _h(int i, double a, double b) {
    final v = math.sin(i * a) * b;
    return v - v.floorToDouble();
  }

  /// How bright star [i] of magnitude [mag] is at [t] seconds, as a share of its own strength (about .6 to 1): two slow
  /// waves of its own, never in step with its neighbours. Standing still it is .8.
  static double breath(int i, double mag, double? t) {
    if (t == null) return .8;
    final f = _h(i, 12.9898, 43758.5453), f2 = _h(i, 78.233, 12543.21);
    final amp = mag < 1.2 ? .34 : (mag < 3 ? .4 : .3);
    return 1 - amp + amp * (.5 + .5 * math.sin(2 * math.pi * t / (2.6 + f * 4.2) + f * 6.28)) * (.7 + .3 * math.sin(2 * math.pi * t / (5 + f2 * 7) + f2 * 6.28));
  }

  /// Which of [n] stars flares at [t] seconds and how far the flare has come (0 to 1 and back), or null when none does.
  static ({int k, double v})? flare(double? t, int n) {
    if (t == null || n <= 0) return null;
    final slot = (t / flareEvery).floor();
    final q = (t - slot * flareEvery - _h(slot + 1, 3.7717, 9631.17) * (flareEvery - flareFor)) / flareFor;
    if (q <= 0 || q >= 1) return null;
    return (k: (_h(slot + 1, 91.3458, 47453.5453) * n).floor().clamp(0, n - 1), v: math.sin(math.pi * q));
  }
}

/// The stars in view, worked out once a second at most (the sky turns a quarter of a degree a minute) and kept between
/// the twenty redraws a second.
class QbSkyView {
  int? _sec;
  double _lat = 0, _lon = 0, _w = 0, _floor = 0;
  List<SkyStar> _stars = const [];

  /// The stars over [lat], [lon] at [ms] for a sky [w] wide whose foot is at [floor], in points from its top left.
  List<SkyStar> at(double lat, double lon, int ms, double w, double floor) {
    final sec = ms ~/ 1000;
    if (sec == _sec && lat == _lat && lon == _lon && w == _w && floor == _floor) return _stars;
    _sec = sec;
    _lat = lat;
    _lon = lon;
    _w = w;
    _floor = floor;
    final r = w * QbSky.scale, cy = floor * QbSky.eye;
    return _stars = [
      for (final s in starsOver(lat: lat, lon: lon, ms: ms, az: QbSky.az, alt: QbSky.alt, halfW: (w / 2 + 10) / r, top: (cy + 10) / r, bottom: (floor - cy) / r)) SkyStar(s.i, w / 2 + s.x * r, cy + s.y * r, s.mag, s.bv),
    ];
  }
}

/// Draws them. It is a [StarsPainter] too, so what asks where the moon's clearing is asks both the same way.
class QbStarsPainter extends StarsPainter {
  final double lat, lon, floor;
  final int ms;
  final bool warm;

  /// The seconds the stars have twinkled for, or null when they stand still.
  final ValueListenable<double>? t;
  final QbSkyView view;
  QbStarsPainter(super.opacity, super.disc, super.discR, {required this.lat, required this.lon, required this.ms, required this.floor, required this.warm, required this.view, this.t}) : super(repaint: t);

  // a star's light: a bright heart and a soft fall to nothing, drawn at the size of one and stretched to each star's
  static final Map<int, ui.Shader> _glow = {}, _ray = {};
  static ui.Shader _glowOf(Color c) => _glow[c.toARGB32()] ??= ui.Gradient.radial(Offset.zero, 1, [c, c.withValues(alpha: .85), c.withValues(alpha: .22), c.withValues(alpha: .06), c.withValues(alpha: 0)], const [0, .12, .3, .6, 1]);
  static ui.Shader _rayOf(Color c) => _ray[c.toARGB32()] ??= ui.Gradient.linear(const Offset(-1, 0), const Offset(1, 0), [c.withValues(alpha: 0), c.withValues(alpha: .95), c.withValues(alpha: 0)], const [0, .5, 1]);
  // one fine ray, a unit long each way; a glint is two of them crossed
  static final Path _lens = Path()
    ..moveTo(-1, 0)
    ..quadraticBezierTo(0, -.04, 1, 0)
    ..quadraticBezierTo(0, .04, -1, 0)
    ..close();

  /// What is drawn for each star just now: where, how large, how strong, its tint, and its glint's length and strength
  /// (0 for none). The painting and the tests both read this.
  List<({Offset at, double r, double a, int tint, double ray, double rayA})> marks(Size size) {
    if (opacity <= .01) return const [];
    final stars = view.at(lat, lon, ms, size.width, floor), time = t?.value;
    // only a star that shows may flare, and only one of the brighter ones
    final bright = [
      for (final s in stars)
        if (QbSky.size(s.mag) > .9 && QbSky.mask(Offset(s.x, s.y), disc, discR, floor) > .5) s.i,
    ];
    final fl = QbSky.flare(time, bright.length);
    final out = <({Offset at, double r, double a, int tint, double ray, double rayA})>[];
    // faintest first, so the brightest lie on top
    for (final s in stars.reversed) {
      final p = Offset(s.x, s.y), m = QbSky.mask(p, disc, discR, floor);
      if (m <= 0) continue;
      final tw = QbSky.breath(s.i, s.mag, time), f = fl != null && bright[fl.k] == s.i ? fl.v : 0.0;
      final r0 = QbSky.size(s.mag), a = math.min(1.0, QbSky.strength(s.mag) * tw * (1 + f * .9)) * m * opacity;
      if (a <= .004) continue;
      // the brightest carry a small cross of light, and a flaring star grows one for its second
      final big = s.mag < 1.9, gl = (big ? .35 + .65 * tw : 0.0) + f;
      out.add((at: p, r: r0 * (1 + f * .7), a: a, tint: QbSky.tint(s.bv, warm), ray: gl > .02 ? (big ? 5 + r0 * 3.6 : 5.0) * (.55 + .45 * gl) * (1 + f * .45) : 0.0, rayA: math.min(1.0, a * gl * .9)));
    }
    return out;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final tints = warm ? QbSky.warmTints : QbSky.coolTints;
    final glow = Paint(), core = Paint(), ray = Paint();
    for (final s in marks(size)) {
      final c = tints[s.tint];
      canvas.save();
      canvas.translate(s.at.dx, s.at.dy);
      canvas.save();
      canvas.scale(s.r * 6.5);
      canvas.drawCircle(Offset.zero, 1, glow
        ..shader = _glowOf(c)
        ..color = Color.fromRGBO(255, 255, 255, s.a));
      canvas.restore();
      canvas.drawCircle(Offset.zero, s.r * .62, core..color = c.withValues(alpha: math.min(1.0, s.a * 1.1)));
      if (s.ray > 0) {
        ray
          ..shader = _rayOf(c)
          ..color = Color.fromRGBO(255, 255, 255, s.rayA);
        canvas.scale(s.ray);
        canvas.drawPath(_lens, ray);
        canvas.rotate(math.pi / 2);
        canvas.drawPath(_lens, ray);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(StarsPainter o) => o is! QbStarsPainter || o.opacity != opacity || o.disc != disc || o.discR != discR || o.ms ~/ 1000 != ms ~/ 1000 || o.lat != lat || o.lon != lon || o.floor != floor || o.warm != warm || o.t != t;
}

/// The clock a sky of 轻伴 lives by: a timer and not the screen's own clock, so the phone draws [step]'s few pictures a
/// second for it and not sixty or more. It runs only while the sky asks for it, the page is the one in front, the app
/// is open, the phone is not in Low Power Mode and nothing asks for stillness (Reduce Motion). The night's stars and
/// the day's light (qb_day.dart) each keep one.
mixin QbSkyClock<T extends StatefulWidget> on State<T>, WidgetsBindingObserver {
  /// Seconds the clock has run.
  final clock = ValueNotifier<double>(0);
  Timer? _timer;
  bool _saving = false, _front = true;

  /// How long between two pictures.
  Duration get step;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final at = SchedulerBinding.instance.lifecycleState;
    _front = at == null || at == AppLifecycleState.resumed;
    _askPower();
  }

  // asked when the sky first shows and each time the app comes back to the front, which is also what an iPhone does
  // to an app when its owner opens Control Centre to turn Low Power Mode on
  void _askPower() {
    Device.lowPower().then((v) {
      if (mounted && v != _saving) setState(() => _saving = v);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final front = state == AppLifecycleState.resumed;
    if (front) _askPower();
    if (front != _front) setState(() => _front = front);
  }

  /// Called from build: runs the clock if the sky [wants] it and nothing forbids it, stops it otherwise, and says
  /// which.
  bool keep(BuildContext context, bool wants) {
    final on = wants && _front && !_saving && TickerMode.valuesOf(context).enabled && !MediaQuery.of(context).disableAnimations;
    if (on && _timer == null) {
      _timer = Timer.periodic(step, (_) => clock.value += step.inMilliseconds / 1000);
    } else if (!on && _timer != null) {
      _timer!.cancel();
      _timer = null;
    }
    return on;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    clock.dispose();
    super.dispose();
  }
}

/// The night sky itself: the painter, and the clock its stars twinkle by. The clock runs only while the stars show,
/// the page is the one in front, the app is open, and nothing asks for stillness.
class QbStars extends StatefulWidget {
  final double opacity, discR, floor, lat, lon;
  final Offset disc;
  final int ms;
  final bool warm;
  const QbStars({super.key, required this.opacity, required this.disc, required this.discR, required this.floor, required this.lat, required this.lon, required this.ms, required this.warm});

  @override
  State<QbStars> createState() => _QbStarsState();
}

class _QbStarsState extends State<QbStars> with WidgetsBindingObserver, QbSkyClock<QbStars> {
  final _view = QbSkyView();

  @override
  Duration get step => QbSky.step;

  @override
  Widget build(BuildContext context) {
    final on = keep(context, QbSky.twinkle && widget.opacity > .01);
    return RepaintBoundary(
      child: CustomPaint(
        key: const ValueKey('stars'),
        painter: QbStarsPainter(widget.opacity, widget.disc, widget.discR, lat: widget.lat, lon: widget.lon, ms: widget.ms, floor: widget.floor, warm: widget.warm, view: _view, t: on ? clock : null),
        child: const SizedBox.expand(),
      ),
    );
  }
}
