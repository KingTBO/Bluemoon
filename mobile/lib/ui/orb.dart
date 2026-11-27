import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../native/haptics.dart';
import 'sky.dart';

/// The shader and the baked moon surface, loaded once. Null when this phone can't run it: the flat disc is drawn instead.
class OrbAssets {
  final ui.FragmentProgram program;
  final ui.Image albedo, height;
  OrbAssets(this.program, this.albedo, this.height);

  static Future<OrbAssets?>? _f;
  static Future<OrbAssets?> load() => _f ??= _load();
  static Future<OrbAssets?> _load() async {
    try {
      final p = await ui.FragmentProgram.fromAsset('shaders/orb.frag');
      Future<ui.Image> img(String a) async {
        final d = await rootBundle.load(a);
        final c = await ui.instantiateImageCodec(d.buffer.asUint8List());
        return (await c.getNextFrame()).image;
      }

      return OrbAssets(p, await img('assets/moon_albedo.png'), await img('assets/moon_height.png'));
    } catch (_) {
      return null;
    }
  }
}

/// The moon and the sun of Today (the web app's js/sphere.js and drawDisc): a lit ball whose light fills as a wedge from
/// 12 o'clock, counter-clockwise, during a fast, and is taken away the same way through the eating window.
/// It turns from moon to sun with the real sunrise and sunset, tilts toward a finger, and blooms at the goal.
class Orb extends StatefulWidget {
  final double p; // 0..1, where the fast is
  final bool wane; // the eating window: the light is taken away
  final double moon; // 1 moon, 0 sun
  final bool night; // night, first light, evening: the unlit part is a brighter ghost
  final bool full; // past the goal: the glow stays up
  final int boost; // changes when the goal is reached: a short bloom
  final double size;
  final String label;
  final bool direct; // the caller animates p itself (setup's moon), so it is drawn as given
  /// Me, 3D moon and sun off: the flat disc everywhere.
  static bool flat = false;
  const Orb({
    super.key,
    required this.p,
    required this.wane,
    required this.moon,
    required this.night,
    required this.full,
    required this.boost,
    required this.label,
    this.size = 236,
    this.direct = false,
  });
  @override
  State<Orb> createState() => _OrbState();
}

class _Frame extends ChangeNotifier {
  void ping() => notifyListeners();
}

class _OrbState extends State<Orb> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  final _frame = _Frame();
  OrbAssets? _assets;
  // each moon has its own shader: two moons on screen at once (setup over Today) must not share their numbers
  ui.FragmentShader? _shader;
  double shownP = -1, tiltX = 0, tiltY = 0, tgtX = 0, tgtY = 0, boost = 0, fullS = 0, night = 0, lx = 0, ly = 0, t = 0;
  Duration _last = Duration.zero;
  String _key = '';
  int _boostSeen = 0;

  @override
  void initState() {
    super.initState();
    _boostSeen = widget.boost;
    fullS = widget.full ? 1 : 0;
    night = widget.night ? 1 : 0;
    OrbAssets.load().then((a) {
      if (mounted) {
        setState(() {
          _assets = a;
          _shader = a?.program.fragmentShader();
        });
      }
    });
    _ticker.start();
  }

  @override
  void didUpdateWidget(Orb old) {
    super.didUpdateWidget(old);
    if (widget.boost != _boostSeen) {
      _boostSeen = widget.boost;
      boost = 1;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    _shader?.dispose();
    super.dispose();
  }

  void _onTick(Duration e) {
    final dt = math.min((e - _last).inMicroseconds / 1e6, .05);
    _last = e;
    t = e.inMicroseconds / 1e6;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final tgt = widget.p.clamp(0.0, 1.0);
    shownP = shownP < 0 || reduce || widget.direct ? tgt : shownP + (tgt - shownP) * math.min(dt * 5, 1);
    if ((shownP - tgt).abs() < .0004) shownP = tgt;
    tiltX += (tgtX - tiltX) * math.min(dt * 10, 1);
    tiltY += (tgtY - tiltY) * math.min(dt * 10, 1);
    boost = math.max(0, boost - dt / 2.5);
    fullS += ((widget.full ? 1 : 0) - fullS) * .12;
    night += ((widget.night ? 1 : 0) - night) * math.min(dt * 3, 1);
    lx = reduce ? 0 : math.sin(t * .07) * .05;
    ly = reduce ? 0 : math.sin(t * .05 + 1) * .035;
    final k = [
      shownP.toStringAsFixed(4),
      widget.wane,
      widget.moon.toStringAsFixed(3),
      tiltX.toStringAsFixed(3),
      tiltY.toStringAsFixed(3),
      night.toStringAsFixed(3),
      fullS.toStringAsFixed(3),
      boost.toStringAsFixed(3),
      lx.toStringAsFixed(3),
      ly.toStringAsFixed(3),
      reduce ? 0 : (widget.moon < .99 ? (t * 10).floor() : 0),
      _assets != null && !Orb.flat,
    ].join();
    if (k == _key) return;
    _key = k;
    _frame.ping();
  }

  void _pos(Offset o) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    final s = widget.size;
    tgtX = ((o.dx / s - .5) * 2).clamp(-1.0, 1.0) * 14;
    tgtY = ((o.dy / s - .5) * 2).clamp(-1.0, 1.0) * -14;
  }

  void _up() => tgtX = tgtY = 0;

  @override
  Widget build(BuildContext context) {
    final c = SkyScope.of(context);
    return Semantics(
      label: widget.label,
      image: true,
      child: Listener(
        onPointerDown: (e) {
          _pos(e.localPosition);
          Haptics.play('light');
        },
        onPointerMove: (e) => _pos(e.localPosition),
        onPointerUp: (_) => _up(),
        onPointerCancel: (_) => _up(),
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _assets == null || Orb.flat ? _FlatPainter(this, c, _frame) : _OrbPainter(this, _assets!, _frame),
          ),
        ),
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  final _OrbState s;
  final OrbAssets a;
  _OrbPainter(this.s, this.a, Listenable repaint) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final w = s.widget, sh = s._shader!;
    final p = s.shownP.clamp(0.0, 1.0);
    final glow = (1 - w.moon) * p * (.35 + .65 * s.fullS) + s.boost * .3, halo = w.moon * math.max(s.fullS, s.boost);
    final reduce = s.lx == 0 && s.ly == 0;
    final v = <double>[
      size.width, size.height, // uRes
      s.tiltX * math.pi / 180 * 1.6, s.tiltY * math.pi / 180 * 1.6, // uTilt
      s.lx, s.ly, // uLib
      p, w.wane ? -1 : 1, w.moon, reduce ? 0 : s.t, s.night, 1, glow, halo, 0, -1, // uP uW uMoon uTime uNight uAlpha uGlow uHalo uSw uPh
    ];
    for (var i = 0; i < v.length; i++) {
      sh.setFloat(i, v[i]);
    }
    sh.setImageSampler(0, a.albedo);
    sh.setImageSampler(1, a.height);
    canvas.drawRect(Offset.zero & size, Paint()..shader = sh);
  }

  @override
  bool shouldRepaint(_OrbPainter o) => o.a != a;
}

/// The flat disc (the web app's SVG fallback): an unlit circle and a soft-edged lit wedge, moon or sun colours.
class _FlatPainter extends CustomPainter {
  final _OrbState s;
  final SkyTheme c;
  _FlatPainter(this.s, this.c, Listenable repaint) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final w = s.widget, k = size.width / 236, ctr = size.center(Offset.zero), r = 84 * k;
    canvas.drawCircle(ctr, r, Paint()..color = c.unlit);
    canvas.drawCircle(ctr, r, Paint()
      ..color = c.rim
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * k);
    final p = s.shownP.clamp(0.0, 1.0);
    if (p <= .001) return;
    final rect = Rect.fromCircle(center: ctr, radius: r);
    Shader grad(List<Color> cs, Alignment at) => RadialGradient(center: at, radius: .78, colors: cs, stops: const [0, .55, 1]).createShader(rect);
    final moon = Paint()..shader = grad(const [Color(0xFFFFFFFF), Color(0xFFEEE8D9), Color(0xFFCFC7B2)], const Alignment(-.24, -.32));
    final sun = Paint()..shader = grad(const [Color(0xFFFFF6C2), Color(0xFFFFD21F), Color(0xFFF5A800)], const Alignment(-.2, -.28));
    final path = Path();
    if (p >= .999) {
      path.addOval(rect);
    } else {
      final a0 = w.wane ? (1 - p) * 2 * math.pi : 0.0, a1 = w.wane ? 2 * math.pi : p * 2 * math.pi;
      // angles count counter-clockwise from 12 o'clock
      path.moveTo(ctr.dx, ctr.dy);
      path.arcTo(rect, -math.pi / 2 - a0, -(a1 - a0), false);
      path.close();
    }
    canvas.saveLayer(rect.inflate(4), Paint());
    canvas.drawPath(path, Paint()
      ..color = const Color(0xFFFFFFFF)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 1.4 * k));
    canvas.drawCircle(ctr, r, moon..blendMode = BlendMode.srcIn);
    canvas.drawCircle(ctr, r, sun
      ..blendMode = BlendMode.srcATop
      ..color = Color.fromRGBO(0, 0, 0, 1 - w.moon));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlatPainter o) => o.c != c;
}
