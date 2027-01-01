// The three moments of 轻伴's 「节后轻断季」 that move (0.303.0; Tengbo, 2026-12-23). They are his own exception to
// "nothing crosses the sky", for the season only:
//
//  - Fireworks when a fast is started while the moon is up ("不如我们逆向思维 在晚上 她们开始断食的时候 如果在月亮的时候
//    我们开始断食 然后 放烟火": at the goal few would see them, at Start she is on Today). Three, behind the moon, about
//    three seconds, with the start sound and no sound of their own.
//  - Gold leaf that bursts from behind the red sun when a fast reaches its goal by day ("白天放金箔 … 要很多 然后要
//    一下子的那种感觉 哗啦一下", and of where it comes from: "选甲吧", from the sun). It plays at that second when Today
//    is open, and otherwise once, without a sound, the first time Today shows after it (his pick on the card:
//    "到点或之后第一次打开时").
//  - Gold leaf from the 「福」 seal of the red envelope, the sheet that ends a fast that reached its goal
//    (lib/screens/spring_end.dart).
//
// None of them with Reduce Motion, in Low Power Mode it still plays (it is three seconds, once), nothing loops, nothing
// makes a sound or a buzz of its own, and each has its switch. Pure sums below, the pictures after them.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Which of Today's two moments.
enum SpringShow { fire, burst }

class SpringMoment {
  SpringMoment._();

  /// The switches: the fireworks at a night Start, the gold leaf at a day goal, the gold leaf from the envelope's seal.
  ///
  /// The envelope's gold is off (Tengbo, 2026-12-23, with the real pages in front of him: "有这个太阳的金箔特效了 后面
  /// 结束断食 再加这个红包的金箔特效 是不是有点太多余了"): a fast that reached its goal by day has had its gold from the
  /// sun, often seconds before the sheet. The code and its tests stay; don't turn it on without asking.
  static bool fire = true, burst = true, spray = false;

  /// How long each lasts, in seconds, and how long a burst that was first seen later waits for the page to stand.
  static const fireFor = 2.8, burstFor = 3.1, sprayFor = 2.9, lead = .35;

  /// The fireworks: where each opens (in disc radii from the disc's centre), when, its colour and how far it reaches.
  static const shells = [
    (dx: -1.117, dy: -1.062, at: 0.0, color: Color(0xFFFFD98A), reach: .844),
    (dx: 1.203, dy: -.832, at: .35, color: Color(0xFFF2633E), reach: .709),
    (dx: .75, dy: -1.45, at: .7, color: Color(0xFFFFE9B8), reach: .556),
  ];
  static const sparks = 76, tail = 7, shellFor = 2.1;

  /// The sparks of a shell flicker in four rhythms, each spark by its number.
  static const rhythms = 4;

  /// How many flakes burst from the sun, and from the envelope's seal.
  static const flakes = 420, sprayFlakes = 320;

  /// The gold of the leaf, deep enough to read on cream paper, and the glint as a flake turns its face.
  static const gold = [Color(0xFFC98A12), Color(0xFFDFA31E), Color(0xFFEDB838), Color(0xFFB97A0C), Color(0xFFF2C955)];
  static const glint = Color(0xFFFFE08A), flash = Color(0xFFF0B03C), bloom = Color(0xFFFFECBE);

  /// The same number for the same [i], every time: nothing here is left to chance, so a picture can be checked.
  static double rnd(int i) {
    final x = math.sin(i * 127.1 + 311.7) * 43758.5453;
    return x - x.floorToDouble();
  }

  /// One spark of shell [b] at [t] seconds after the first shell opened, [k] steps back along its tail: where it is
  /// and how bright, or null when it is not there. [r] is the disc's radius.
  static ({Offset at, double a, double size})? spark(int b, int i, int k, double t, Offset disc, double r) {
    final s = shells[b], tt = t - s.at;
    if (tt < 0 || tt > shellFor) return null;
    final u = math.max(0.0, tt - k * .03);
    final an = i / sparks * 2 * math.pi + rnd(i + b * 50) * .25, v = s.reach * r * (.62 + rnd(i + b * 31) * .5);
    final e = 1 - math.exp(-u * 2.6), fade = math.max(0.0, 1 - tt / (shellFor - .1));
    final a = fade * (1 - k / tail) * (.6 + .4 * math.sin(tt * 16 + (i % rhythms) * 1.7));
    if (a <= 0) return null;
    final c = disc + Offset(s.dx * r, s.dy * r);
    return (at: c + Offset(math.cos(an) * v * e, math.sin(an) * v * e + 13 * u * u), a: a, size: k == 0 ? 2.2 : 1.5 - k * .13);
  }

  /// One flake of the burst from behind the sun at [t] seconds: where, how large, how it is turned and how bright.
  static ({Offset at, double s, double turn, double flip, double a})? flake(int i, double t, Offset disc, double r) {
    final tt = t - rnd(i + 800) * .12;
    if (tt < 0) return null;
    final an = rnd(i) * 2 * math.pi, v = 170 + rnd(i + 400) * 520, e = (1 - math.exp(-tt * 3.4)) / 3.4, d = r * .85 + v * e;
    final life = 1.7 + rnd(i + 1600) * 1.1, a = math.min(1.0, tt / .06) * ((life - tt) / .7).clamp(0.0, 1.0);
    if (a <= 0) return null;
    return (
      at: disc + Offset(math.cos(an) * d + math.sin(tt * 2.3 + i) * 5, math.sin(an) * d * .92 + 46 * tt * tt),
      s: 2 + rnd(i + 1200) * 3.6,
      turn: rnd(i + 2000) * 2 * math.pi + tt * (1.5 + rnd(i + 7) * 3),
      flip: tt * (7 + rnd(i + 2400) * 9) + i,
      a: a * .96,
    );
  }

  /// One flake of the spray from the envelope's seal at [from]: up and out, then down.
  static ({Offset at, double s, double turn, double flip, double a})? sprayFlake(int i, double t, Offset from) {
    final tt = t - rnd(i + 800) * .1;
    if (tt < 0) return null;
    final an = -math.pi / 2 + (rnd(i) - .5) * 2.5, sp = 240 + rnd(i + 400) * 560, e = (1 - math.exp(-tt * 2.4)) / 2.4;
    final life = 1.5 + rnd(i + 1600) * 1.1, a = math.min(1.0, tt / .05) * ((life - tt) / .6).clamp(0.0, 1.0);
    if (a <= 0) return null;
    return (
      at: from + Offset(math.cos(an) * sp * e + math.sin(tt * 2.3 + i) * 6, math.sin(an) * sp * e + 150 * tt * tt),
      s: 2 + rnd(i + 1200) * 3.6,
      turn: rnd(i + 2000) * 2 * math.pi + tt * (1.5 + rnd(i + 7) * 3),
      flip: tt * (7 + rnd(i + 2400) * 9) + i,
      a: a * .96,
    );
  }
}

/// Many small four-cornered things in one go: each with its own place, colour and light.
class _Quads {
  _Quads(int n)
      : _xy = Float32List(n * 8),
        _rgba = Int32List(n * 4),
        _ix = Uint16List(n * 6);
  final Float32List _xy;
  final Int32List _rgba;
  final Uint16List _ix;
  int n = 0;

  void add(Offset a, Offset b, Offset c, Offset d, Color color, double alpha) {
    final v = n * 4, p = n * 8, q = n * 6, col = color.withValues(alpha: alpha.clamp(0.0, 1.0)).toARGB32();
    _xy[p] = a.dx;
    _xy[p + 1] = a.dy;
    _xy[p + 2] = b.dx;
    _xy[p + 3] = b.dy;
    _xy[p + 4] = c.dx;
    _xy[p + 5] = c.dy;
    _xy[p + 6] = d.dx;
    _xy[p + 7] = d.dy;
    for (var j = 0; j < 4; j++) {
      _rgba[v + j] = col;
    }
    _ix[q] = v;
    _ix[q + 1] = v + 1;
    _ix[q + 2] = v + 2;
    _ix[q + 3] = v;
    _ix[q + 4] = v + 2;
    _ix[q + 5] = v + 3;
    n++;
  }

  void draw(Canvas canvas, {BlendMode blend = BlendMode.srcOver}) {
    if (n == 0) return;
    final vs = ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.sublistView(_xy, 0, n * 8),
      colors: Int32List.sublistView(_rgba, 0, n * 4),
      indices: Uint16List.sublistView(_ix, 0, n * 6),
    );
    canvas.drawVertices(vs, BlendMode.dst, Paint()..blendMode = blend);
    vs.dispose();
  }
}

// a flake of gold leaf: a small torn square that turns ([turn]) and tumbles ([flip], thin when seen from its edge)
void _leaf(_Quads q, Offset at, double s, double turn, double flip, double a, int i) {
  final w = math.cos(flip).abs(), sy = .18 + .82 * w, co = math.cos(turn), si = math.sin(turn);
  Offset p(double x, double y) => at + Offset(x * co - y * sy * si, x * si + y * sy * co);
  q.add(p(-s, -s * .55), p(s * .75, -s * .8), p(s, s * .45), p(-s * .45, s * .8), w > .95 ? SpringMoment.glint : SpringMoment.gold[i % 5], a);
}

/// Today's moment, drawn: the fireworks behind the moon, or the gold leaf from behind the sun. Never on the disc,
/// never on a seal ([gaps]), and not below [floor], where the card begins.
class SpringMomentPainter extends CustomPainter {
  final SpringShow show;
  final Animation<double> at;
  final double seconds, lead, r, floor;
  final Offset disc;
  final List<Rect> gaps;
  SpringMomentPainter(this.show, this.at, {required this.seconds, required this.lead, required this.disc, required this.r, required this.floor, this.gaps = const []}) : super(repaint: at);

  @override
  void paint(Canvas canvas, Size size) {
    if (!at.isAnimating) return;
    final t = at.value * (seconds + lead) - lead;
    if (t < 0) return;
    canvas.save();
    final keep = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Rect.fromLTRB(0, 0, size.width, math.min(floor, size.height)))
      ..addOval(Rect.fromCircle(center: disc, radius: r + 1));
    for (final g in gaps) {
      // a round seal is a circle, the date seal a small rounded frame
      keep.addRRect(RRect.fromRectAndRadius(g, Radius.circular((g.width - g.height).abs() < .5 ? g.width / 2 : 6)));
    }
    canvas.clipPath(keep);
    show == SpringShow.fire ? _fire(canvas, t) : _burst(canvas, t);
    canvas.restore();
  }

  void _fire(Canvas canvas, double t) {
    final dot = Paint()
      ..strokeCap = StrokeCap.round
      ..blendMode = BlendMode.plus;
    final halo = Paint()
      ..strokeCap = StrokeCap.round
      ..blendMode = BlendMode.plus
      ..strokeWidth = 9
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    for (var b = 0; b < SpringMoment.shells.length; b++) {
      final s = SpringMoment.shells[b], tt = t - s.at;
      if (tt < 0 || tt > SpringMoment.shellFor) continue;
      if (tt < .25) {
        // the shell opens: a short bloom of light where it stands
        final c = disc + Offset(s.dx * r, s.dy * r), a = .5 * (1 - tt / .25);
        canvas.drawCircle(c, 46, Paint()..shader = ui.Gradient.radial(c, 46, [SpringMoment.bloom.withValues(alpha: a), SpringMoment.bloom.withValues(alpha: 0)]));
      }
      // sparks that flicker together are drawn together: one call for each step of the tail and each of four rhythms
      for (var k = 0; k < SpringMoment.tail; k++) {
        for (var ph = 0; ph < SpringMoment.rhythms; ph++) {
          final pts = <Offset>[];
          var a = 0.0, size = 0.0;
          for (var i = ph; i < SpringMoment.sparks; i += SpringMoment.rhythms) {
            final p = SpringMoment.spark(b, i, k, t, disc, r);
            if (p == null) continue;
            pts.add(p.at);
            a = p.a;
            size = p.size;
          }
          if (pts.isEmpty) continue;
          if (k == 0) canvas.drawPoints(ui.PointMode.points, pts, halo..color = s.color.withValues(alpha: a * .3));
          canvas.drawPoints(
            ui.PointMode.points,
            pts,
            dot
              ..strokeWidth = size * 2
              ..color = s.color.withValues(alpha: a),
          );
        }
      }
    }
  }

  void _burst(Canvas canvas, double t) {
    if (t < .3) {
      // the sun flashes once at its edge as the gold leaves it
      final a = .5 * (1 - t / .3);
      canvas.drawCircle(disc, r + 90, Paint()..shader = ui.Gradient.radial(disc, r + 90, [SpringMoment.flash.withValues(alpha: a), SpringMoment.flash.withValues(alpha: a), SpringMoment.flash.withValues(alpha: 0)], [0, r / (r + 90), 1]));
    }
    final q = _Quads(SpringMoment.flakes);
    for (var i = 0; i < SpringMoment.flakes; i++) {
      final f = SpringMoment.flake(i, t, disc, r);
      if (f != null) _leaf(q, f.at, f.s, f.turn, f.flip, f.a, i);
    }
    q.draw(canvas);
  }

  @override
  bool shouldRepaint(SpringMomentPainter o) => o.show != show || o.disc != disc || o.r != r || o.floor != floor || o.at != at;
}

/// Today's layer for the two moments, over the sky and the stars, under the disc and everything else. It takes no
/// touches. [fire] and [burst] count up: each step asks for that moment once. One that is asked for while the page
/// is not the one in front (another tab, the app in the background) waits until it is; with Reduce Motion it is
/// dropped. [late]: the goal was passed before Today showed, so the burst waits a moment for the page to stand.
/// [on]: Today wears the season's paper; without it nothing is drawn (no gold on any other sky).
class SpringMomentLayer extends StatefulWidget {
  final int fire, burst;
  final bool on, late;
  final Offset disc;
  final double r, floor;
  final List<Rect> gaps;
  const SpringMomentLayer({super.key, this.on = true, required this.fire, required this.burst, this.late = false, required this.disc, required this.r, required this.floor, this.gaps = const []});

  @override
  State<SpringMomentLayer> createState() => SpringMomentLayerState();
}

class SpringMomentLayerState extends State<SpringMomentLayer> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _c = AnimationController(vsync: this);
  SpringShow? _want, _show;
  double _lead = 0;
  bool _front = true;

  /// What is playing just now, if anything (the tests ask).
  SpringShow? get playing => _c.isAnimating ? _show : null;

  /// What waits for the page to come to the front.
  SpringShow? get waiting => _want;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final at = SchedulerBinding.instance.lifecycleState;
    _front = at == null || at == AppLifecycleState.resumed;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _front = state == AppLifecycleState.resumed;
    if (_play()) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _play();
  }

  @override
  void didUpdateWidget(SpringMomentLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.fire != oldWidget.fire && SpringMoment.fire) {
      _want = SpringShow.fire;
      _lead = 0;
    }
    if (widget.burst != oldWidget.burst && SpringMoment.burst) {
      _want = SpringShow.burst;
      _lead = widget.late ? SpringMoment.lead : 0;
    }
    _play();
  }

  // starts what waits, if the page is in front and may move; says whether it did. Called on the way into a build
  // (new counters, new surroundings), which then draws it, and when the app comes back to the front
  bool _play() {
    final want = _want;
    if (want == null || !mounted) return false;
    if (MediaQuery.of(context).disableAnimations) {
      _want = null; // nothing moves: the moment is the sound and the light, as on any other day
      return false;
    }
    if (!_front || !TickerMode.valuesOf(context).enabled) return false;
    _want = null;
    _show = want;
    final secs = (want == SpringShow.fire ? SpringMoment.fireFor : SpringMoment.burstFor) + _lead;
    _c
      ..duration = Duration(milliseconds: (secs * 1000).round())
      ..forward(from: 0);
    return true;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final show = _show;
    return IgnorePointer(
      child: show == null || !widget.on
          ? const SizedBox.expand()
          : RepaintBoundary(
              child: CustomPaint(
                painter: SpringMomentPainter(show, _c, seconds: show == SpringShow.fire ? SpringMoment.fireFor : SpringMoment.burstFor, lead: _lead, disc: widget.disc, r: widget.r, floor: widget.floor, gaps: widget.gaps),
                child: const SizedBox.expand(),
              ),
            ),
    );
  }
}

/// The gold leaf from the envelope's seal, over the whole screen for under three seconds, then gone.
class SpringSprayPainter extends CustomPainter {
  final Animation<double> at;
  final Offset from;
  SpringSprayPainter(this.at, this.from) : super(repaint: at);

  @override
  void paint(Canvas canvas, Size size) {
    if (!at.isAnimating) return;
    final t = at.value * SpringMoment.sprayFor, q = _Quads(SpringMoment.sprayFlakes);
    for (var i = 0; i < SpringMoment.sprayFlakes; i++) {
      final f = SpringMoment.sprayFlake(i, t, from);
      if (f != null) _leaf(q, f.at, f.s, f.turn, f.flip, f.a, i);
    }
    q.draw(canvas);
  }

  @override
  bool shouldRepaint(SpringSprayPainter o) => o.from != from || o.at != at;
}
