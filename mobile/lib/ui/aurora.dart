// The winter-night aurora of 轻伴 (0.338.0).
//
// Tengbo, 2026-12-29, after the birthday's colours: "极光这个东西 什么时候放比较好呢？ … 尤其是冬天晚上的时候，他可能都想看到
// 极光". From a page that moves he picked the fainter light ("淡一点好，不要亮一点") for Today, with a fast and without one. The
// large moon was tried lower, with the sky and the aurora over it, and he took that back: on a day without them the sky over
// the Sun stood empty ("这个太阳上面这么空 不会很奇怪吗？ … 不要大月亮页上了"). Which nights have one is chance (lib/core/aurora.dart): the app never says when, before or after.
//
// It is his own exception to "nothing crosses the sky": the curtains hang where they are and only fold, too slowly to
// catch the eye. No sound, no buzz, no words, nothing to tap. It is there while the sky is dark, stands still with Reduce
// Motion, on another tab and in the background, and is not there with Increase Contrast or in Bluemoon.
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/edition.dart';
import 'qb_light.dart';
import 'qb_stars.dart';

/// The switches and the numbers of the aurora.
class QbAurora {
  static bool sky = true;
  static bool get on => isChina && sky;

  /// The strength he picked, the fainter of two.
  static const gain = .62;

  /// The light's own time runs with the clock and begins where the picture he saw stood.
  static const start = 40.0;
  static const step = Duration(milliseconds: 80);

  /// It is worked out at half the page's points and stretched: it is soft everywhere. (Less in tests, which have no
  /// graphics chip.)
  static double scale = .5;

  /// Where the curtains' foot hangs beside a disc at [y] with radius [r]: behind the moon, a little under its middle.
  static double foot(double y, double r) => y + r * .63;

  static Future<ui.FragmentProgram?>? _f;
  static Future<ui.FragmentProgram?> load() => _f ??= () async {
        try {
          return await ui.FragmentProgram.fromAsset('shaders/aurora.frag');
        } catch (_) {
          return null; // a phone that cannot run it has its everyday night
        }
      }();
}

/// The light, over the sky's colours and under the stars. [disc] and [r] as the page reckons the disc, [spot] the disc's
/// own box where the page has one, [foot] where the curtains hang to, [floor] where nothing of them is left.
class QbAuroraSky extends StatefulWidget {
  final double opacity, foot, floor, r;
  final Offset disc;
  final GlobalKey? spot;
  const QbAuroraSky({super.key, required this.opacity, required this.foot, required this.floor, this.disc = Offset.zero, this.r = 0, this.spot});

  @override
  State<QbAuroraSky> createState() => _QbAuroraSkyState();
}

class _QbAuroraSkyState extends State<QbAuroraSky> with WidgetsBindingObserver, QbSkyClock<QbAuroraSky> {
  final _self = GlobalKey(debugLabel: 'qbAurora');
  ui.FragmentShader? _sh;

  @override
  Duration get step => QbAurora.step;

  // one night a week: Low Power Mode does not stop it, as it does not stop the stars
  @override
  bool get sparing => false;

  @override
  void initState() {
    super.initState();
    QbAurora.load().then((p) {
      if (mounted && p != null) setState(() => _sh = p.fragmentShader());
    });
  }

  @override
  void dispose() {
    _sh?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sh = _sh, on = keep(context, sh != null && widget.opacity > .01);
    if (sh == null || widget.opacity <= .01) return const SizedBox.expand();
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.of(context).disableAnimations ? Duration.zero : const Duration(milliseconds: 1600),
        curve: Curves.easeOut,
        builder: (_, a, _) => RepaintBoundary(
          child: CustomPaint(
            key: _self,
            painter: QbAuroraPainter(sh, a * widget.opacity, widget.foot, widget.floor, widget.disc, widget.r, spot: widget.spot, self: _self, t: clock, moving: on),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class QbAuroraPainter extends CustomPainter {
  final ui.FragmentShader sh;
  final double a, foot, floor, r;
  final Offset disc;
  final GlobalKey? spot, self;
  final ValueListenable<double> t;
  final bool moving;
  QbAuroraPainter(this.sh, this.a, this.foot, this.floor, this.disc, this.r, {this.spot, this.self, required this.t, this.moving = true}) : super(repaint: moving ? t : null);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || a <= 0) return;
    final k = QbAurora.scale;
    final h = floor.clamp(1.0, size.height), pw = (size.width * k).ceil(), ph = (h * k).ceil();
    var i = 0;
    for (final v in [size.width * k, QbAurora.start + t.value, QbAurora.gain, foot / size.width, foot / size.width * .668, floor / size.width]) {
      sh.setFloat(i++, v);
    }
    final rec = ui.PictureRecorder();
    Canvas(rec).drawRect(Rect.fromLTWH(0, 0, pw.toDouble(), ph.toDouble()), Paint()..shader = sh);
    final pic = rec.endRecording(), im = pic.toImageSync(pw, ph);
    pic.dispose();
    canvas.save();
    // nothing of it inside the disc, whose unlit part is see-through
    if (r > 0) {
      canvas.clipPath(Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addOval(Rect.fromCircle(center: qbDiscAt(spot, self, disc), radius: r * .992)));
    }
    canvas.drawImageRect(
      im,
      Rect.fromLTWH(0, 0, pw.toDouble(), ph.toDouble()),
      Rect.fromLTWH(0, 0, pw / k, ph / k),
      Paint()
        ..filterQuality = FilterQuality.low
        ..color = Color.fromRGBO(0, 0, 0, a.clamp(0.0, 1.0)),
    );
    canvas.restore();
    im.dispose();
  }

  @override
  bool shouldRepaint(QbAuroraPainter o) => spot != null || o.sh != sh || o.a != a || o.foot != foot || o.floor != floor || o.disc != disc || o.r != r || o.moving != moving;
}
