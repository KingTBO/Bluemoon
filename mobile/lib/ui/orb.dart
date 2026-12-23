import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../native/device.dart';
import '../native/haptics.dart';
import 'l10n.dart';
import 'moon_closeup.dart';
import 'sky.dart';

/// The shader and the Moon's and the Sun's surfaces (NASA's maps, tool/bake_moon.py and tool/bake_sun.py), loaded once.
/// Null when this phone can't run it: the flat disc is drawn instead.
class OrbAssets {
  final ui.FragmentProgram program;
  final ui.Image albedo, relief;

  /// Null if the Sun's map could not be read: the shader then draws a sun of its own.
  final ui.Image? sun;
  OrbAssets(this.program, this.albedo, this.relief, this.sun);

  static Future<ui.Image> _img(String a, {int? width}) async {
    final d = await rootBundle.load(a);
    final c = await ui.instantiateImageCodec(d.buffer.asUint8List(), targetWidth: width);
    return (await c.getNextFrame()).image;
  }

  /// The same surface four times finer, for the close-up. It is large, so it is loaded when the close-up opens and
  /// the caller disposes of it when it closes.
  static Future<({ui.Image albedo, ui.Image relief})?> fine() async {
    try {
      final w = fineWidth;
      final a = await _img('assets/moon_albedo_hi.jpg', width: w);
      return (albedo: a, relief: await _img('assets/moon_relief_hi.jpg', width: w));
    } catch (_) {
      return null;
    }
  }

  /// The fine maps' width: their own 4096 points, or half (2048, a quarter of the memory) on a phone with little room
  /// (0.241.1, Device.smallMem), where three 32 MB maps could get the app closed; such a phone's screen shows no more.
  static int? get fineWidth => Device.smallMem ? 2048 : null;

  /// The Sun's surface three times finer, for the close-up by day. Loaded and disposed of the same way.
  static Future<ui.Image?> sunFine() async {
    try {
      return await _img('assets/sun_hi.jpg', width: fineWidth);
    } catch (_) {
      return null;
    }
  }

  static Future<OrbAssets?>? _f;
  static Future<OrbAssets?> load() => _f ??= _load();
  static Future<OrbAssets?> _load() async {
    try {
      final p = await ui.FragmentProgram.fromAsset('shaders/orb.frag');
      final a = await _img('assets/moon_albedo.jpg'), r = await _img('assets/moon_relief.jpg');
      ui.Image? s;
      try {
        s = await _img('assets/sun.jpg');
      } catch (_) {}
      return OrbAssets(p, a, r, s);
    } catch (_) {
      return null;
    }
  }
}

/// The moon and the sun of Today (the web app's js/sphere.js and drawDisc): a lit ball whose light fills as a wedge from
/// 12 o'clock, counter-clockwise, during a fast, and is taken away the same way through the eating window.
/// It turns from moon to sun with the real sunrise and sunset, tilts toward a finger, and blooms at the goal.
/// With [closeUp], a tap on the moon or the sun opens it large (ui/moon_closeup.dart).
class Orb extends StatefulWidget {
  final double p; // 0..1, where the fast is
  final bool wane; // the light is taken away from the left; unused since v0.142.0, where the moon rests in the eating window
  final double moon; // 1 moon, 0 sun
  final bool night; // night, first light, evening: the unlit part is a brighter ghost
  final bool full; // past the goal: the glow stays up
  final int boost; // changes when the goal is reached: a short bloom
  final double size;
  final String label;
  final bool direct; // the caller animates p itself (setup's moon), so it is drawn as given
  /// A Ramadan night (0.186.0, design B): the moon is tonight's real moon. [p] is then the lit share of the disc and
  /// [wane] lights it from the left (after full moon); the light is a real phase, as in the close-up, not a wedge.
  final bool real;
  /// What the close-up shows beside the moon or the sun. Null, or holding null: a tap opens nothing (no fast).
  final ValueListenable<MoonInfo?>? closeUp;
  /// 轻伴's 节后轻断季 on Today (0.211.0): a 朱砂 red sun and a gold moon on paper (0.302.0; Tengbo, 2026-12-23: "金月和红日 我比较喜欢"; shaders/orb.frag, uInk).
  final bool ink;

  /// The season's gold moon where the disc is drawn without the shader: its pale gold, then toward the rim. The first is
  /// the shader's own pale gold, a tenth darker since 0.305.0 (Tengbo, 2026-12-23, of the full gold moon on his phone:
  /// "我感觉比之前要亮一倍", picked "暗一档" over "暗两档"); test/season_today_test.dart holds the two together and the
  /// gold between a floor and a ceiling, so don't make it brighter or darker without asking.
  static const goldMoon = [Color(0xFFE6D0A2), Color(0xFFBDA67A), Color(0xFF957D53)];
  /// 轻伴's Today while a fast runs (0.287.0): the light has no hard edge, it falls off wide and soft where the fast is now
  /// and comes up softly from 12 o'clock, and a halo stands round the ball, stronger on the lit side (shaders/orb.frag, uSoft).
  final bool soft;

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
    this.real = false,
    this.closeUp,
    this.ink = false,
    this.soft = false,
  });
  @override
  State<Orb> createState() => OrbState();
}

/// One frame of the ball, drawn by the shader into the square of [side] at [org] (the ball itself is 84/118 of it).
/// [k] is 0 for Today's look and 1 for the close-up's real moonlight; [tiltX] and [tiltY] are in radians.
/// [sun] is the Sun's surface and [sk] how much of it shows (1 wherever the map was read; 0 leaves the sun the shader
/// draws by itself).
void paintOrb(
  Canvas canvas,
  Rect area,
  ui.FragmentShader sh,
  ui.Image albedo,
  ui.Image relief, {
  required Offset org,
  required double side,
  required double p,
  required bool wane,
  required double moon,
  required double night,
  required double glow,
  required double halo,
  required double tiltX,
  required double tiltY,
  required double lx,
  required double ly,
  required double t,
  double k = 0,
  ui.Image? sun,
  double sk = 0,
  double ink = 0,
  double soft = 0,
}) {
  // the close-up's light: a real phase. None of the ball is lit at p = 0 and all of it at 1; a growing moon is lit from
  // the right, as it is seen from the north, and the light is taken away to the left
  final ph = math.acos(1 - 2 * p.clamp(0.0, 1.0)), sp = math.sin(ph);
  var x = (wane ? -1 : 1) * sp * .985, y = .17 * sp, z = -math.cos(ph);
  final n = math.sqrt(x * x + y * y + z * z);
  x /= n;
  y /= n;
  z /= n;
  final v = <double>[
    side, side, org.dx, org.dy, // uRes uOrg
    tiltX, tiltY, lx, ly, // uTilt uLib
    p, wane ? -1 : 1, moon, t, night, 1, glow, halo, 0, k, // uP uW uMoon uTime uNight uAlpha uGlow uHalo uSw uK
    x, y, z, // uL
    sun == null ? 0 : sk, // uSk
    ink, // uInk
    soft, // uSoft
  ];
  for (var i = 0; i < v.length; i++) {
    sh.setFloat(i, v[i]);
  }
  // smoothly between the map's points: Flutter's default takes the nearest point, and the close-up shows the map at about
  // twice its size on a phone, so the Moon came out in small squares and read as blurry (Tengbo's screenshot, 2026-12-05)
  const fq = FilterQuality.low;
  sh.setImageSampler(0, albedo, filterQuality: fq);
  sh.setImageSampler(1, relief, filterQuality: fq);
  // every picture the shader names must be given: without the Sun's, the Moon's stands in and is not looked at
  sh.setImageSampler(2, sun ?? albedo, filterQuality: fq);
  canvas.drawRect(area, Paint()..shader = sh);
}

class _Frame extends ChangeNotifier {
  void ping() => notifyListeners();
}

class OrbState extends State<Orb> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  final _frame = _Frame();
  OrbAssets? _assets;
  OrbAssets? get assets => _assets;
  Listenable get frame => _frame;
  // the close-up has taken the moon: this one is not drawn until it is back
  bool _away = false;
  set away(bool v) {
    if (v == _away || !mounted) return;
    setState(() => _away = v);
  }

  double get glow => (1 - widget.moon) * shownP.clamp(0.0, 1.0) * (.35 + .65 * fullS) + boost * .3;
  double get halo => widget.moon * math.max(fullS, boost);

  // each moon has its own shader: two moons on screen at once (setup over Today) must not share their numbers
  ui.FragmentShader? _shader;
  double shownP = -1, tiltX = 0, tiltY = 0, tgtX = 0, tgtY = 0, boost = 0, fullS = 0, night = 0, lx = 0, ly = 0, t = 0;
  Duration _last = Duration.zero;
  // Resting (0.215.1): once nothing moves but the slow drift of the light, the ticker stops and [_rest] steps the drift
  // four times a second instead. The drift is drawn in steps of a thousandth, which change at most about three times a
  // second, so the moon looks the same, but the phone no longer makes a new frame on every refresh of the screen
  // (60 to 120 a second) for as long as Today is open. Anything that moves (a new fast, a finger, the goal's bloom,
  // sunrise) wakes the ticker again. [_base] is where the clock was when the ticker last started, so it runs on.
  Timer? _rest;
  bool _tried = false; // the shader and the maps have been asked for (null on a phone that can't run it: the flat disc)
  Duration _base = Duration.zero, _seen = Duration.zero;
  static const _restStep = Duration(milliseconds: 250);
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
          _tried = true;
        });
        _wake();
      }
    });
    _ticker.start();
  }

  /// Something may move: the ticker draws every frame again until it has settled.
  void _wake() {
    _rest?.cancel();
    _rest = null;
    if (!_ticker.isActive && mounted) {
      _base = _seen;
      _ticker.start();
    }
  }

  /// Nothing moves but the drift: the ticker stops and the drift is stepped by [_rest].
  void _sleep() {
    _ticker.stop();
    _rest ??= Timer.periodic(_restStep, (_) {
      // a hidden page (another tab, a page under the close-up's own) has its ticker muted: nothing to draw
      if (!mounted || _ticker.muted) return;
      _onTick(_seen - _base + _restStep);
    });
  }

  @override
  void didUpdateWidget(Orb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.boost != _boostSeen) {
      _boostSeen = widget.boost;
      boost = 1;
    }
    final o = oldWidget, w = widget;
    if ((o.p - w.p).abs() > .0004 || o.moon != w.moon || o.night != w.night || o.full != w.full || o.wane != w.wane || o.real != w.real || o.ink != w.ink || o.soft != w.soft || o.direct != w.direct || boost > 0) {
      _wake();
    }
  }

  @override
  void dispose() {
    _rest?.cancel();
    _ticker.dispose();
    _frame.dispose();
    _shader?.dispose();
    super.dispose();
  }

  void _onTick(Duration e0) {
    final e = _seen = _base + e0;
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
    final flicker = !reduce && _assets != null && !Orb.flat && _assets!.sun == null && widget.moon < .99;
    final k = [
      shownP.toStringAsFixed(4),
      widget.wane,
      widget.real,
      widget.moon.toStringAsFixed(3),
      tiltX.toStringAsFixed(3),
      tiltY.toStringAsFixed(3),
      night.toStringAsFixed(3),
      fullS.toStringAsFixed(3),
      boost.toStringAsFixed(3),
      lx.toStringAsFixed(3),
      ly.toStringAsFixed(3),
      // only the sun the shader draws by itself flickers; NASA's Sun is a picture and rests like the Moon (and the flat
      // disc has no surface to flicker)
      flicker ? (t * 10).floor() : 0,
      _assets != null && !Orb.flat,
    ].join();
    if (k != _key) {
      _key = k;
      _frame.ping();
    }
    // at rest? Settled values are set exactly, so the frames they would still creep by are not needed
    double near(double v, double to) => (v - to).abs() < 1e-4 ? to : v;
    tiltX = near(tiltX, tgtX);
    tiltY = near(tiltY, tgtY);
    fullS = near(fullS, widget.full ? 1 : 0);
    night = near(night, widget.night ? 1 : 0);
    final still = _tried &&
        shownP == tgt &&
        tiltX == tgtX &&
        tiltY == tgtY &&
        boost == 0 &&
        fullS == (widget.full ? 1 : 0) &&
        night == (widget.night ? 1 : 0) &&
        !flicker;
    if (still) {
      if (_ticker.isActive) _sleep();
    } else if (!_ticker.isActive) {
      _wake();
    }
  }

  void _pos(Offset o) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    final s = widget.size;
    tgtX = ((o.dx / s - .5) * 2).clamp(-1.0, 1.0) * 14;
    tgtY = ((o.dy / s - .5) * 2).clamp(-1.0, 1.0) * -14;
    _wake();
  }

  void _up() {
    tgtX = tgtY = 0;
    _wake();
  }

  bool get _opens => widget.closeUp?.value != null && _assets != null && !Orb.flat;

  void _open() {
    if (!_opens || _away) return;
    _up();
    MoonCloseUp.open(context, this, widget.closeUp!);
  }

  /// Whether the close-up can open now: for a pull down on Today, which starts beside the moon as well as on it.
  bool get opens => _opens && !_away;

  /// Opens the close-up as a tap does (Reduce Motion: a clear swipe down).
  void open() => _open();

  /// A finger pulls the moon out: it opens small and follows [MoonCloseUp.pull] until [MoonCloseUp.release].
  bool pullOpen() {
    if (!opens) return false;
    _up();
    return MoonCloseUp.open(context, this, widget.closeUp!, pulled: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = SkyScope.of(context);
    final opens = _opens;
    return Semantics(
      label: widget.label,
      image: true,
      button: opens,
      hint: opens ? (widget.moon >= .5 ? L(context, 'Opens the moon large', '放大看月亮') : L(context, 'Opens the sun large', '放大看太阳')) : null,
      onTap: opens ? _open : null,
      child: Listener(
        onPointerDown: (e) {
          _pos(e.localPosition);
          Haptics.play('light');
        },
        onPointerMove: (e) => _pos(e.localPosition),
        onPointerUp: (_) => _up(),
        onPointerCancel: (_) => _up(),
        child: GestureDetector(
          onTap: widget.closeUp != null ? _open : null,
          child: RepaintBoundary(
            child: Opacity(
              opacity: _away ? 0 : 1,
              child: CustomPaint(
                size: Size.square(widget.size),
                painter: _assets == null || Orb.flat ? _FlatPainter(this, c, _frame) : _OrbPainter(this, _assets!, _frame),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  final OrbState s;
  final OrbAssets a;
  _OrbPainter(this.s, this.a, Listenable repaint) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final w = s.widget;
    paintOrb(
      canvas,
      Offset.zero & size,
      s._shader!,
      a.albedo,
      a.relief,
      org: Offset.zero,
      side: size.width,
      p: s.shownP.clamp(0.0, 1.0),
      wane: w.wane,
      moon: w.moon,
      night: s.night,
      glow: s.glow,
      halo: s.halo,
      tiltX: s.tiltX * math.pi / 180 * 1.6,
      tiltY: s.tiltY * math.pi / 180 * 1.6,
      lx: s.lx,
      ly: s.ly,
      t: s.lx == 0 && s.ly == 0 ? 0 : s.t,
      k: w.real ? 1 : 0,
      sun: a.sun,
      sk: 1,
      ink: w.ink ? 1 : 0,
      soft: w.soft ? 1 : 0,
    );
  }

  @override
  bool shouldRepaint(_OrbPainter o) => o.a != a;
}

/// The flat disc (the web app's SVG fallback): an unlit circle and a soft-edged lit wedge, moon or sun colours.
class _FlatPainter extends CustomPainter {
  final OrbState s;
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
    // the season's paper (w.ink): a gold moon and a 朱砂 red sun, in the shader's own colours
    final moon = Paint()..shader = grad(w.ink ? Orb.goldMoon : const [Color(0xFFFFFFFF), Color(0xFFEEE8D9), Color(0xFFCFC7B2)], const Alignment(-.24, -.32));
    final sun = Paint()..shader = grad(w.ink ? const [Color(0xFFFF7A4A), Color(0xFFEF6239), Color(0xFFE04A28)] : const [Color(0xFFFFF6C2), Color(0xFFFFD21F), Color(0xFFF5A800)], const Alignment(-.2, -.28));
    final path = Path();
    if (p >= .999) {
      path.addOval(rect);
    } else if (w.real) {
      // tonight's moon: the lit limb on one side, the terminator an ellipse (bulging out for a crescent, in for gibbous)
      final side = w.wane ? -1.0 : 1.0, tx = r * (1 - 2 * p) * side;
      path.moveTo(ctr.dx, ctr.dy - r);
      path.arcToPoint(Offset(ctr.dx, ctr.dy + r), radius: Radius.circular(r), clockwise: side > 0);
      path.arcToPoint(Offset(ctr.dx, ctr.dy - r), radius: Radius.elliptical(tx.abs().clamp(.01, r), r), clockwise: (tx > 0) != (side > 0) ? side > 0 : side < 0);
      path.close();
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
