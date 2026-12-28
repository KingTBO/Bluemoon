// 轻伴's day sky on Today (0.298.0): the sun's light breathes, and the season's paper is flecked with gold.
//
// Tengbo, 2026-12-22, once the night had its real stars: "如果我们在月亮后面加了星星 那么早上的太阳我们加什么呢". The answer
// he picked from a page that moves, "平日用甲，过年纸面加洒金": by day nothing is put into the sky, because nothing is
// there but the sun's light, so the light itself lives. The glow round the sun is a little wider than the still one
// of qb_light.dart and breathes, out and in about once in nine seconds. On the season's paper, where light cannot be
// added to cream, the sun warms the paper round it instead, and the paper is 洒金: flakes of gold leaf lie in it, as in
// 洒金宣, pale, and now and then one catches the light for a second.
//
// What stays out, so Today stays calm: nothing crosses the sky (no cloud, no bird, no mote that drifts; a flake only
// brightens where it lies), no sound and no buzz, and with Reduce Motion, in Low Power Mode, on another tab or in the
// background the light stands still at its middle and no flake glints. An everyday blue sky gets no specks of its own
// (the "光尘" of the same page read like stars by day and was not picked). The moon's light at night does not breathe.
// Bluemoon has none of it, and with Increase Contrast 轻伴 has none either.
//
// 0.302.0: the 洒金 is switched off (`QbDay.leaf`). Tengbo, 2026-12-23: "现在的节后轻断季 的太阳时候 会有这个小的金箔 把它取消掉吧 没什么必要我觉得 不好看 反而看着很碍眼".
// The season's paper by day is plain cream again, with the sun's warmth round the red sun.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'qb_light.dart';
import 'qb_stars.dart';
import 'sky.dart';

/// The switches and the numbers of 轻伴's day sky.
class QbDay {
  /// The sun's breathing light, and the gold leaf in the season's paper. The gold is off since 0.302.0 (Tengbo,
  /// 2026-12-23, with the gold moon and the red sun in front of him: "现在的节后轻断季 的太阳时候 会有这个小的金箔 把它取消掉吧 没什么必要我觉得 不好看 反而看着很碍眼"); the code and its tests stay behind the switch,
  /// which the tests turn on. Don't turn it back on without asking.
  static bool breath = true, leaf = false;

  /// Ten pictures a second are enough for a light that takes nine seconds to breathe once.
  static const step = Duration(milliseconds: 100);

  /// One breath, and a second, slower swell under it so no two breaths are quite alike.
  static const period = 9.0, swell = 23.0;

  /// How far out the light is after [t] seconds, 0 to 1. Without a clock it rests at its middle.
  static double breathAt(double? t) => t == null ? .5 : .5 + .34 * math.sin(t / period * 2 * math.pi) + .16 * math.sin(t / swell * 2 * math.pi + 1.3);

  /// A sun that has only begun to fill stands in a little less light than a full one.
  static double strength(double lit) => .8 + .4 * lit.clamp(0.0, 1.0);

  /// How much of the gold shows on this sky: all of it on the season's paper by day, less as the evening's stars come,
  /// none on the ink night or on any other sky.
  static double leafOn(SkyTheme c) => !c.paper || c.dark ? 0 : (1 - c.stars * 4).clamp(0.0, 1.0);

  /// A flake to about every 3,120 square points of sky: 57 over a phone 393 wide.
  static const per = 3120.0;

  /// The flakes keep this far from the disc and fade out over the last points above the card.
  static const rim = 8.0, rimFade = 18.0, foot = 52.0;

  static const gold = [Color(0xFFCD9E3C), Color(0xFFD8AE54)], glint = Color(0xFFFFECAA), wash = Color(0xFFE8B054);
}

/// One flake of gold leaf: its outline where it lies, how much of it shows, and the rhythm it catches the light by.
class QbFlake {
  final Path path;
  final Offset at;
  final double size, alpha, period, phase;
  final Color color;
  const QbFlake(this.path, this.at, this.size, this.alpha, this.period, this.phase, this.color);

  /// How brightly it catches the light after [t] seconds: nothing most of the time, then a second or so of gold.
  double glint(double? t) => t == null ? 0 : math.pow(math.max(0.0, math.sin(t / period * 2 * math.pi + phase)), 14).toDouble();
}

/// The gold in a sheet of paper [size] large whose sky ends at [floor], round a disc of radius [r] at [disc]. The same
/// sheet every time: the flakes are scattered by a fixed seed.
List<QbFlake> qbFlakes(Size size, double floor, Offset disc, double r) {
  final rnd = math.Random(77), out = <QbFlake>[];
  final w = size.width, n = (w * floor / QbDay.per).round();
  for (var i = 0; i < n * 8 && out.length < n; i++) {
    final x = 6 + rnd.nextDouble() * (w - 12), y = 4 + rnd.nextDouble() * (floor - 4);
    final s = 1.1 + math.pow(rnd.nextDouble(), 2.2) * 2.7, k = 3 + rnd.nextInt(3), rot = rnd.nextDouble() * 2 * math.pi;
    final pts = <Offset>[];
    for (var j = 0; j < k; j++) {
      final th = j / k * 2 * math.pi + rnd.nextDouble() * .9 + rot, rr = s * (.55 + rnd.nextDouble() * .6);
      pts.add(Offset(x + math.cos(th) * rr, y + math.sin(th) * rr * (.6 + rnd.nextDouble() * .5)));
    }
    final alpha = .29 + rnd.nextDouble() * .24, period = 7 + rnd.nextDouble() * 11, phase = rnd.nextDouble() * 2 * math.pi;
    final color = QbDay.gold[rnd.nextBool() ? 0 : 1];
    // every flake takes the same numbers from the seed, wherever the disc stands, so the sheet is the same sheet
    final d = (Offset(x, y) - disc).distance - r - QbDay.rim;
    if (d < 0) continue;
    final m = math.min(1.0, .25 + .75 * d / QbDay.rimFade) * ((floor - y) / QbDay.foot).clamp(0.0, 1.0);
    if (m <= 0) continue;
    out.add(QbFlake(Path()..addPolygon(pts, true), Offset(x, y), s.toDouble(), alpha * m, period, phase, color));
  }
  return out;
}

/// The day's light and gold. [r]: the disc's radius. [lit]: how much of it is lit. [leaf]: how much of the gold
/// shows, 0 for none. [t]: the clock, or none when all of it stands still. [spot] and [self] as in [QbGlowPainter].
class QbDayPainter extends CustomPainter {
  final SkyTheme c;
  final Offset disc;
  final double r, lit, floor, leaf;
  final GlobalKey? spot, self;
  final ValueListenable<double>? t;
  QbDayPainter(this.c, this.disc, this.r, this.lit, {required this.floor, this.leaf = 0, this.spot, this.self, this.t}) : super(repaint: t);

  Offset get at => qbDiscAt(spot, self, disc);

  static (Size, double, Offset, double)? _sheet;
  static List<QbFlake> _flakes = const [];

  /// The flakes for this page, made once and kept while the page and its disc stay where they are.
  static List<QbFlake> flakes(Size size, double floor, Offset disc, double r) {
    final key = (size, floor, Offset(disc.dx.roundToDouble(), disc.dy.roundToDouble()), r);
    if (_sheet != key) {
      _sheet = key;
      _flakes = qbFlakes(size, floor, key.$3, r);
    }
    return _flakes;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final disc = at, now = t?.value;
    if (QbDay.breath) {
      final b = QbDay.breathAt(now), m = QbDay.strength(lit);
      canvas.save();
      canvas.clipPath(Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addOval(Rect.fromCircle(center: disc, radius: r * .992)));
      if (c.paper && !c.dark) {
        // light cannot be added to cream paper: the sun warms the paper round it
        final k = (.5 + .5 * b) * m * .45, big = r * 2.5;
        canvas.drawCircle(
          disc,
          big,
          Paint()
            ..shader = ui.Gradient.radial(
              disc,
              big,
              [QbDay.wash.withValues(alpha: .30 * k + .06), const Color(0xFFECBE6E).withValues(alpha: .13 * k + .03), const Color(0xFFF0CC8C).withValues(alpha: .03 * k), const Color(0x00F0CC8C)],
              const [.36, .55, .81, 1],
            ),
        );
      } else {
        // a bright sky swallows light laid over it, a dimmed one (the phone in dark mode) shows every bit of it;
        // both under half of what was first built (1.6 and .6), which Tengbo found too much
        final tint = c.dark ? QbLight.tint(c, true) : const Color(0xFFFFF8EA), gain = c.dark ? .27 : .72;
        final k = (.55 + .45 * b) * m * gain, k2 = (.4 + .6 * b) * m * gain, big = r * 3.3, near = r * 1.5;
        double a(double x) => math.min(.9, x);
        canvas.drawCircle(disc, big, Paint()..shader = ui.Gradient.radial(disc, big, [for (final x in const [.34, .17, .05, .0]) tint.withValues(alpha: a(x * k))], const [.29, .445, .68, 1]));
        // the breath shows most right at the sun's edge
        canvas.drawCircle(disc, near, Paint()..shader = ui.Gradient.radial(disc, near, [for (final x in const [.42, .14, .0]) tint.withValues(alpha: a(x * k2))], const [.653, .792, 1]));
      }
      canvas.restore();
    }
    if (leaf > .01) {
      final paint = Paint();
      for (final f in flakes(size, floor, disc, r * 95 / 84)) {
        canvas.drawPath(f.path, paint..color = f.color.withValues(alpha: f.alpha * leaf));
        final g = f.glint(now);
        if (g <= .01) continue;
        final a = g * leaf * math.min(1.0, f.alpha * 2);
        canvas.drawPath(f.path, paint..color = QbDay.glint.withValues(alpha: a));
        if (g > .05 && f.size > 1.6) {
          final halo = f.size * 5;
          canvas.drawCircle(f.at, halo, Paint()..shader = ui.Gradient.radial(f.at, halo, [for (final x in const [.8, .2, .05, .0]) QbDay.glint.withValues(alpha: x * a * .55)], const [.14, .34, .62, 1]));
        }
      }
    }
  }

  @override
  // with [spot] the disc may have moved without the page's own sum changing: a few gradients and paths, drawn again
  bool shouldRepaint(QbDayPainter o) => spot != null || o.c != c || o.disc != disc || o.r != r || o.lit != lit || o.floor != floor || o.leaf != leaf || o.t != t;
}

/// The day sky's own layer for Today's stack, over the still light and the grain, under everything else. It takes no
/// touches. [sun]: whether the sun is the disc just now; at night the layer fades out and its clock stops.
class QbDaySky extends StatefulWidget {
  final SkyTheme c;
  final Offset disc;
  final double r, lit, floor;
  final bool sun;
  final GlobalKey? spot;
  const QbDaySky({super.key, required this.c, required this.disc, required this.r, required this.lit, required this.floor, required this.sun, this.spot});

  @override
  State<QbDaySky> createState() => _QbDaySkyState();
}

class _QbDaySkyState extends State<QbDaySky> with WidgetsBindingObserver, QbSkyClock<QbDaySky> {
  final _self = GlobalKey(debugLabel: 'qbDay');

  @override
  Duration get step => QbDay.step;

  @override
  bool get sparing => true;

  @override
  Widget build(BuildContext context) {
    final leaf = QbDay.leaf ? QbDay.leafOn(widget.c) : 0.0;
    final on = keep(context, widget.sun && (QbDay.breath || leaf > .01));
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: widget.sun ? 1 : 0,
        duration: MediaQuery.of(context).disableAnimations ? Duration.zero : const Duration(milliseconds: 800),
        child: RepaintBoundary(
          child: CustomPaint(
            key: _self,
            // the fill in hundredths, as the still light takes it
            painter: QbDayPainter(widget.c, widget.disc, widget.r, (widget.lit * 100).round() / 100, floor: widget.floor, leaf: leaf, spot: widget.spot, self: _self, t: on ? clock : null),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}
