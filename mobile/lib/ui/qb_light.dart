// 轻伴's Today has one light, the moon (0.295.0).
//
// Tengbo, 2026-12-22, of the page after the redo: "它还不太高级 … 怎么才能做的更加有高级感、有质感一点，有层次感一点？因为
// 现在就像一张平的纸，然后我们把东西只贴上去", and picked "甲 月光（淡）" from pictures of the real page (over a
// stronger light and over a paper look with fibres). Nothing is added to the page: the same moon, card, pills and
// button get what a flat page has not.
//
//  - The moon lights the sky round it: a wide glow and a brighter one at its edge, as strong as the moon is lit. On the
//    season's paper by day nothing glows; the moon and the sun cast a warm shadow on the paper instead.
//  - The card, the two pills and the button stand in front of the sky: a shadow that falls only outside them (they are
//    see-through, a shadow under them would dirty them), and light on their upper edge, brightest under the moon.
//  - The button is a little round: lighter above, darker at its foot.
//  - The sky has a fine grain and is a little darker toward the corners.
//
// All of it stands still: nothing here moves, twinkles or follows the phone. The card stays 浮白, a plain lift of white
// with no colour of its own. With Increase Contrast the page is as it was. Bluemoon has none of it.
//
// By day one part of the light does move since 0.298.0, in a layer of its own: the sun's glow breathes, and the
// season's paper has gold in it (qb_day.dart). What is drawn here stands still as before.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../core/edition.dart';
import 'platform_look.dart';
import 'sky.dart';

/// The card and the two pills are glass (0.336.0).
///
/// Tengbo, 2026-12-29, with Today's card on his phone: "Alicja和zuzan说 能不能试试看把这个换成liquid glass的样子 我们要不要
/// 做做看？", and from three ways on real pages (the card as it was, its edge alone, clear glass): "我觉得丙挺好的 不过
/// 那么上面两个小窗口 就是左上角和右上角 是不是应该也要这样？". So the card lets the sky through: far less white in it, what
/// is behind it a little blurred, its rim bright where the light comes in at the upper left and where it leaves at the
/// lower right, and a faint band of light just inside the rim, which is the glass's thickness. At night the stars go
/// on behind it (Today gives them a deeper sky, [under]) and show through as soft lights. The two pills get the same
/// rim; they were see-through already.
///
/// It is drawn, not Apple's own Liquid Glass, which bends what is behind it and exists only on iOS 26: Apple keeps
/// that for the bar and the controls ("Don't use Liquid Glass in the content layer", Human Interface Guidelines,
/// Materials), and the tab bar is the real one.
///
/// Its limits: it stands still (nothing in it moves or follows the phone); it has no colour of its own; nothing of the
/// figures' lines or names is drawn behind it; not on Android, whose surfaces have no blur (lib/ui/today_parts.dart,
/// `Glass`); not on the season's paper by day, where nothing is behind a card; and with Increase Contrast the page is
/// the plain one, as before.
class QbGlass {
  /// Each part has its switch: the card on Today, the two pills, and the cards of 轻伴's Days, which are Today's card.
  static bool card = true, pills = true, days = true;

  /// How much the glass blurs what is behind it, in the measure of `Glass.blur` (twice the blur's sigma).
  static const blur = 12.0;

  /// How far the stars go on behind Today's card, in points from its top. They fade out before they get there
  /// (`QbSky.fade`), so none shows under the card.
  static const under = 150.0;

  /// Where a card is glass: where the app's surfaces blur at all, and not on the season's paper by day.
  static bool at(SkyTheme c) => card && !androidLook && !(c.paper && !c.dark);

  /// The white in the glass, top and foot: about half of what the card had by night, and well under half by day,
  /// when the sky behind it is a colour worth seeing.
  static List<Color> body(SkyTheme c) => c.dark ? const [Color(0x12FFFFFF), Color(0x05FFFFFF)] : const [Color(0x66FFFFFF), Color(0x33FFFFFF)];

  /// The rim: how bright it is where the light comes in and goes out, and along the sides between.
  static double rimHi(SkyTheme c) => c.dark ? .8 : 1.0;
  static double rimLo(SkyTheme c) => c.dark ? .09 : .45;

  /// The band of light just inside the rim.
  static double band(SkyTheme c) => c.dark ? .12 : .5;
}

class QbLight {
  /// Each part has its switch, so one can be turned off alone: what the moon does to the sky, the shadows and edges of
  /// the card, the pills and the button, and the grain.
  static bool glow = true, lift = true, grain = true;

  /// 轻伴 only, and not with Increase Contrast, where the plain page reads best.
  static bool on(BuildContext context) => newToday && !MediaQuery.highContrastOf(context);

  static const _k = Color(0xFF000000);

  /// The shadows on the season's paper are warm, as a shadow on paper is.
  static const warm = Color(0xFF6B4A2A);

  /// What a shadow is made of on this sky: black at night, warm on the paper, the sky's own deep tone by day.
  static Color shade(SkyTheme c) => c.dark ? _k : (c.paper ? warm : Color.lerp(c.bands[9], const Color(0xFF0A1020), .72)!);

  /// The light itself: warm on the season's paper, a warm white from the sun, a cool one from the moon.
  static Color tint(SkyTheme c, bool sun) => c.paper ? const Color(0xFFF6E2BC) : (sun ? const Color(0xFFFFEFD2) : const Color(0xFFC9D8FF));

  /// The card: the same lift of white, a little more of it at the top, where the light falls. As [glass] it has far
  /// less white ([QbGlass.body]).
  static BoxDecoration card(SkyTheme c, {bool? glass}) => BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        // the plain card's hairline keeps its half point, so the page is laid out the same; [QbEdgePainter] draws on it
        border: Border.all(color: const Color(0x00000000), width: .5),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: glass ?? QbGlass.at(c) ? QbGlass.body(c) : (c.dark ? const [Color(0x1FFFFFFF), Color(0x0AFFFFFF)] : const [Color(0xEBFFFFFF), Color(0xA6FFFFFF)]),
        ),
      );

  /// The button's roundness: lighter above, darker at its foot. Over its colour, under its words.
  static BoxDecoration sheen(bool glass) => BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: glass ? const [Color(0x08FFFFFF), Color(0x00FFFFFF), Color(0x06000000)] : const [Color(0x0FFFFFFF), Color(0x00FFFFFF), Color(0x0D000000)],
          stops: const [0, .5, 1],
        ),
      );
}

/// What stands in front of the sky.
enum QbLiftKind { card, pill, button, glassButton }

/// A thing in front of the sky: its shadow behind it and the light on its edge over it. The child keeps its size and
/// its place. [scale]: the child is pressed and shrinks about its centre, and its shadow with it. [tone]: a solid
/// button's own colour, which its shadow takes. [glass]: a card or a pill has the glass's rim (left out: where
/// [QbGlass] says so). [blur]: a glass card also blurs what is behind it; only for a card something is behind.
class QbLift extends StatelessWidget {
  final SkyTheme c;
  final QbLiftKind kind;
  final double radius, scale;
  final Color? tone;
  final bool? glass;
  final bool blur;
  final Widget child;
  const QbLift({super.key, required this.c, required this.kind, this.radius = 999, this.scale = 1, this.tone, this.glass, this.blur = false, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!QbLight.lift || !QbLight.on(context)) return child;
    final edged = kind == QbLiftKind.card || kind == QbLiftKind.pill;
    final glass = edged && (this.glass ?? (QbGlass.at(c) && (kind == QbLiftKind.card || QbGlass.pills)));
    return CustomPaint(
      painter: QbShadowPainter(c, kind, radius, scale, tone),
      foregroundPainter: edged ? QbEdgePainter(c, kind, radius, glass: glass) : null,
      child: glass && blur && kind == QbLiftKind.card
          ? ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              // bounded, as the app's other glass is: it reads only what is under the card
              child: BackdropFilter(filterConfig: ImageFilterConfig.blur(sigmaX: QbGlass.blur / 2, sigmaY: QbGlass.blur / 2, bounded: true), child: child),
            )
          : child,
    );
  }
}

RRect _shape(Size size, double radius, [double scale = 1]) {
  final full = Offset.zero & size, r = Rect.fromCenter(center: full.center, width: size.width * scale, height: size.height * scale);
  return RRect.fromRectAndRadius(r, Radius.circular(math.min(radius, r.shortestSide / 2)));
}

/// The shadow, only outside the shape: the card and the pills are see-through, and a shadow under them would show
/// through as a second, dirty edge.
class QbShadowPainter extends CustomPainter {
  final SkyTheme c;
  final QbLiftKind kind;
  final double radius, scale;
  final Color? tone;
  QbShadowPainter(this.c, this.kind, this.radius, this.scale, this.tone);

  /// Colour, blur and how far down it falls.
  List<(Color, double, Offset)> get shadows {
    final s = QbLight.shade(c);
    const k = Color(0xFF000000);
    return switch (kind) {
      QbLiftKind.card => c.dark
          ? [(const Color(0x5A000000), 40, const Offset(0, 20))]
          : [(s.withValues(alpha: .12), 34, const Offset(0, 16)), (s.withValues(alpha: .085), 4, const Offset(0, 1.5))],
      QbLiftKind.pill => c.dark
          ? [(const Color(0x3E000000), 20, const Offset(0, 8))]
          : [(s.withValues(alpha: .09), 18, const Offset(0, 8)), (s.withValues(alpha: .07), 3, const Offset(0, 1))],
      // a quarter of what 0.295.0 had: in the button's own colour it read as a glow under it, not as a shadow
      QbLiftKind.button => [((tone ?? k).withValues(alpha: .0875), 26, const Offset(0, 12)), (k.withValues(alpha: .045), 3, const Offset(0, 1))],
      // a glass button's shadow stays under it: with a fall it would show through the glass
      QbLiftKind.glassButton => [(k.withValues(alpha: c.dark ? .0875 : .025), 26, Offset.zero)],
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rr = _shape(size, radius, scale);
    canvas.save();
    canvas.clipPath(Path()
      ..fillType = PathFillType.evenOdd
      ..addRect((Offset.zero & size).inflate(120))
      ..addRRect(rr));
    for (final (color, blur, fall) in shadows) {
      canvas.drawRRect(
        rr.shift(fall),
        Paint()
          ..color = color
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur * .57),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(QbShadowPainter o) => o.c != c || o.kind != kind || o.radius != radius || o.scale != scale || o.tone != tone;
}

/// The light on the upper edge: a hairline that is bright at the top and fades down the sides. On the card it is
/// brightest in the middle, under the moon, and at night a little of the light lies on the card's top as well.
class QbEdgePainter extends CustomPainter {
  final SkyTheme c;
  final QbLiftKind kind;
  final double radius;

  /// The rim of glass ([QbGlass]) in place of the light on the upper edge.
  final bool glass;
  QbEdgePainter(this.c, this.kind, this.radius, {this.glass = false});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(.5);
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(math.min(radius - .5, rect.shortestSide / 2)));
    const w = Color(0xFFFFFFFF);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    if (kind == QbLiftKind.card) {
      if (c.dark) {
        // by day the card is white already, and light over its words would wash them out
        final t = QbLight.tint(c, false);
        canvas.save();
        canvas.clipRRect(rr);
        canvas.drawRect(rect, Paint()..shader = ui.Gradient.radial(rect.topCenter - const Offset(0, 30), rect.width * .62, [t.withValues(alpha: .10), t.withValues(alpha: 0)]));
        canvas.restore();
      }
      if (glass) return _rim(canvas, rect, rr, 14, 6);
      final a = c.dark ? const [.62, .16, .05, .12] : const [1.0, .8, .4, .7];
      line.shader = ui.Gradient.radial(rect.topCenter, rect.height * 1.05, [for (final x in a) w.withValues(alpha: x)], const [0, .45, .8, 1]);
    } else {
      if (glass) return _rim(canvas, rect, rr, 8, 3.5);
      final a = c.dark ? const [.38, .08, .10] : const [1.0, .5, .65];
      line.shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, [for (final x in a) w.withValues(alpha: x)], const [0, .55, 1]);
    }
    canvas.drawRRect(rr, line);
  }

  /// Where the rim is brightest and how bright, for the tests: at the upper left and the lower right.
  static const rimStops = [0.0, .36, .64, 1.0];

  // glass: a band of light just inside the edge, [wide] across and [soft] blurred, then the rim itself
  void _rim(Canvas canvas, Rect rect, RRect rr, double wide, double soft) {
    const w = Color(0xFFFFFFFF);
    canvas.save();
    canvas.clipRRect(rr);
    canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = wide
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, soft)
          ..color = w.withValues(alpha: QbGlass.band(c)));
    canvas.restore();
    final hi = QbGlass.rimHi(c), lo = QbGlass.rimLo(c);
    canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..shader = ui.Gradient.linear(rect.topLeft, rect.bottomRight, [w.withValues(alpha: hi), w.withValues(alpha: lo), w.withValues(alpha: lo), w.withValues(alpha: hi * .7)], rimStops));
  }

  @override
  bool shouldRepaint(QbEdgePainter o) => o.c != c || o.kind != kind || o.radius != radius || o.glass != glass;
}

/// Where the disc really stands in the layer keyed [self]: the centre of the box keyed [spot], or [fallback] (the
/// page's own sum, which is some points off on a squeezed page) while either is not laid out yet.
Offset qbDiscAt(GlobalKey? spot, GlobalKey? self, Offset fallback) {
  final a = spot?.currentContext?.findRenderObject(), b = self?.currentContext?.findRenderObject();
  if (a is! RenderBox || b is! RenderBox || !a.hasSize || !a.attached || !b.attached) return fallback;
  return b.globalToLocal(a.localToGlobal(a.size.center(Offset.zero)));
}

/// What the moon does to the sky round it: its light on a dark sky, the sun's light on a blue one, and on the season's
/// paper by day the shadow the disc casts. Then the corners, a little darker. Nothing of it is drawn inside the disc,
/// whose unlit part is see-through. [r]: the disc's radius. [lit]: how much of it is lit, 0 to 1.
///
/// [disc] is where the page reckons the disc stands. A light that is a few points off its moon looks broken (a pale
/// sickle under the disc on a phone where the page is squeezed), so on Today the painter asks the disc itself: [spot]
/// is the disc's box and [self] this layer's own, and where both are laid out their centres decide.
class QbGlowPainter extends CustomPainter {
  final SkyTheme c;
  final Offset disc;
  final double r, lit;
  final bool sun;
  final GlobalKey? spot, self;
  QbGlowPainter(this.c, this.disc, this.r, this.lit, {this.sun = false, this.spot, this.self});

  Offset get at => qbDiscAt(spot, self, disc);

  /// The light is never out: a moon that has only begun still stands in a faint glow.
  static double strength(double lit) => .3 + .7 * lit.clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, all = Offset.zero & size, disc = at;
    const none = Color(0x00000000);
    final shadowed = c.paper && !c.dark;
    canvas.save();
    canvas.clipPath(Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(all)
      ..addOval(Rect.fromCircle(center: disc, radius: r * .992)));
    if (shadowed) {
      final pool = disc - Offset(0, r * .5);
      canvas.drawCircle(pool, r * 3.2, Paint()..shader = ui.Gradient.radial(pool, r * 3.2, const [Color(0x80FFFFFF), Color(0x00FFFFFF)]));
      canvas.drawCircle(
        disc + Offset(0, r * .22),
        r * .95,
        Paint()
          ..color = QbLight.warm.withValues(alpha: .12)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .17),
      );
      canvas.drawCircle(
        disc + Offset(0, r * .05),
        r * .99,
        Paint()
          ..color = QbLight.warm.withValues(alpha: .104)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    } else {
      // a light sky is bright already: the sun's light shows less on it than the moon's on the night
      final k = strength(lit) * (c.dark ? .4 : .28);
      final t = c.dark ? QbLight.tint(c, sun) : const Color(0xFFFFFFFF);
      final big = r * 3.7;
      canvas.drawCircle(disc, big, Paint()..shader = ui.Gradient.radial(disc, big, [for (final a in const [.30, .13, .04, .0]) t.withValues(alpha: a * k)], const [0, .3, .62, 1]));
      // strongest right at the disc's edge
      canvas.drawCircle(disc, r * 1.9, Paint()..shader = ui.Gradient.radial(disc, r * 1.9, [for (final a in const [.0, .34, .10, .0]) t.withValues(alpha: a * k)], const [0, .53, .68, 1]));
    }
    canvas.restore();
    final edge = c.dark ? const Color(0x61000000) : QbLight.shade(c).withValues(alpha: c.paper ? .16 : .10);
    canvas.drawRect(all, Paint()..shader = ui.Gradient.radial(Offset(w / 2, h * (c.dark ? .40 : .42)), h * .80, [none, edge], [c.dark ? .48 : .5, 1]));
  }

  @override
  // with [spot] the disc may have moved without the page's own sum changing: a few gradients, drawn again
  bool shouldRepaint(QbGlowPainter o) => spot != null || o.c != c || o.disc != disc || o.r != r || o.lit != lit || o.sun != sun;
}

/// The sky's grain: fine specks, light and dark, that stand still. One small tile is drawn once and laid over the
/// whole sky, so a frame costs one rectangle however many specks there are.
class QbGrainPainter extends CustomPainter {
  final SkyTheme c;
  final double dpr;
  QbGrainPainter(this.c, this.dpr);

  /// The tile's side in points, and how many points of sky there are to one speck.
  static const side = 200.0, per = 13.0;

  static final _tiles = <int, (ui.Image, ui.Image)?>{};

  /// The light specks and the dark ones, as two masks: the colour comes when they are laid.
  static (ui.Image, ui.Image)? tiles(double dpr) => _tiles.putIfAbsent((dpr * 100).round(), () {
        try {
          final rnd = math.Random(11), n = (side * side / per).round(), px = (side * dpr).round();
          final pts = [<Offset>[], <Offset>[]];
          for (var i = 0; i < n; i++) {
            pts[i % 2].add(Offset(rnd.nextDouble() * side, rnd.nextDouble() * side));
          }
          ui.Image one(List<Offset> p) {
            final rec = ui.PictureRecorder(), cv = Canvas(rec);
            cv.scale(dpr);
            cv.drawPoints(
              ui.PointMode.points,
              p,
              Paint()
                ..strokeWidth = .7
                ..color = const Color(0xFFFFFFFF),
            );
            final pic = rec.endRecording(), img = pic.toImageSync(px, px);
            pic.dispose();
            return img;
          }

          return (one(pts[0]), one(pts[1]));
        } catch (_) {
          // a phone that cannot make the tile has a sky without grain
          return null;
        }
      });

  /// How strong the light specks and the dark ones are on this sky. The paper takes more of the light ones (they are
  /// nearly its own colour); a blue sky by day takes few of either.
  static (double, double) alphas(SkyTheme c) => c.dark ? (.05, .16) : (c.paper ? (.38, .075) : (.10, .05));

  @override
  void paint(Canvas canvas, Size size) {
    final t = tiles(dpr);
    if (t == null) return;
    final m = Matrix4.diagonal3Values(1 / dpr, 1 / dpr, 1).storage;
    final (light, dark) = alphas(c);
    void lay(ui.Image img, Color color, double alpha) => canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = ui.ImageShader(img, TileMode.repeated, TileMode.repeated, m)
            ..colorFilter = ColorFilter.mode(color.withValues(alpha: 1), BlendMode.srcIn)
            ..color = Color.fromRGBO(0, 0, 0, alpha),
        );
    lay(t.$1, const Color(0xFFFFFFFF), light);
    lay(t.$2, QbLight.shade(c), dark);
  }

  @override
  bool shouldRepaint(QbGrainPainter o) => o.c.dark != c.dark || o.c.paper != c.paper || o.dpr != dpr || (!c.dark && !c.paper && o.c.bands[9] != c.bands[9]);
}

final _glowKey = GlobalKey(debugLabel: 'qbGlow');

/// The sky's light and grain, as layers for Today's stack: over the sky's colours, under the stars. They take no
/// touches. [spot]: the disc's own box, which the light follows.
List<Widget> qbSkyLight(BuildContext context, SkyTheme c, Offset disc, double r, double lit, {required bool sun, GlobalKey? spot}) => [
      if (QbLight.glow)
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              // the fill in hundredths, so a running fast changes it a hundred times and not every second
              child: CustomPaint(key: _glowKey, painter: QbGlowPainter(c, disc, r, (lit * 100).round() / 100, sun: sun, spot: spot, self: _glowKey)),
            ),
          ),
        ),
      if (QbLight.grain)
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(key: const ValueKey('qbGrain'), painter: QbGrainPainter(c, MediaQuery.devicePixelRatioOf(context))),
            ),
          ),
        ),
    ];
