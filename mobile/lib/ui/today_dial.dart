// 轻伴's Today while a fast runs (0.287.0; Tengbo, 2026-12-21: "一张图片里面有三个标识来表达时间的 有月亮 有时间 还有
// 时间线 三个东西其实都在说一样东西 … 必须保留的是 月亮 以及开始的时间 和 结束的时间 还有就是 身体的这个过程 我甚至觉得
// 这个过程比时间更重要"; picked "甲 月亮表盘", then asked for it to follow the earlier Figma draft "Today · fasting by day,
// fat burning"). The moon carries the progress alone: the stage now floats large at the light's edge and travels with it,
// the ones behind it stay smaller near where they began, the ones ahead are bare signs, none of them at a square angle
// ("看着好像太方方正正了 … 太死板了"). Since 0.290.0 they stand on two fine orbits, near and far, and can be touched
// (Tengbo, 2026-12-22: "加两个轨道 … 用户可以去interact", "用户可以转动这些小星体 但是还是最后会回到原点", "手机倾斜有一点
// 视觉差 还挺感兴趣的"; picked "按住看 + 拖动 + 倾斜"): holding a seal says that stage in the card, a drag takes them all
// round the moon and they swing home, and they shift a few points as the phone leans. The orbits are whole lines, never
// an arc that fills: the moon alone says how far the fast has come. Under the moon the body leads: the stage now in large type, and when the
// next one begins. The time is one row: 开始 (tap to edit), 还剩 or 已超出, 完成 (how long it has run: 轻伴 says it in the pill, Bluemoon after a tap on 还剩). No seconds on Today: they
// stay in the pull-down close-up.
//
// Information, never a score: no stage beyond the plan is shown, nothing past the goal lights, no stage in Care mode.
// Bluemoon's Today is untouched.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../core/core.dart';
import '../native/tilt.dart';
import '../screens/body_cn.dart' show cnStageHours, cnStageOwn;
import '../screens/body_sheet.dart' show nowTx;
import '../screens/friends_sky_cn.dart' show cnSong;
import 'body_signs.dart';
import 'fmt.dart';
import 'icons.dart';
import 'l10n.dart';
import 'ph.dart';
import 'qb_light.dart';
import 'sky.dart';
import 'spring_card.dart' show cardLine;
import 'spring_look.dart';
import 'theme.dart';

const _tab = [FontFeature.tabularFigures()];

class QbToday {
  /// The room round the disc's box the stages may take on each side (the stage now, with its ring, reaches furthest).
  static const pad = 16.0;

  /// The largest disc box (the disc itself is 168/236 of it, as for every Orb). 350 since 0.288.0 (it was 300): on a
  /// tall phone the moon takes the room that stood empty between the times and the button (Tengbo, 2026-12-21, on a
  /// 440 x 956 phone: "他好像太空了 … 开始结束 和 那个键的空隙 我的妈呀 太大了").
  static const discMax = 350.0;

  /// The box the stages' own sizes were drawn for: past it the moon grows and its seals keep their size.
  static const signBox = 300.0;

  /// The card under the moon that holds the body's lines and the row of times: its padding above and below and the
  /// hairline between the two, and its own half-point border twice (0.288.0).
  static const cardPad = 14.0 + 12.0 + 12.5 + 1.0;

  /// The card without its lower row (轻伴's Today with no fast, where Care mode has nothing to put there): its padding
  /// above and below and its border.
  static const cardBare = 14.0 + 12.0 + 1.0;

  /// The card's own look, the same with a fast and without one: a plain lift of white (Tengbo picked "甲 浮白").
  /// [lit]: the page has its light (0.295.0, lib/ui/qb_light.dart), so the card is a little whiter at the top and its
  /// edge is drawn by [QbLift]; still white and nothing else.
  static BoxDecoration card(SkyTheme c, {bool lit = false}) => lit
      ? QbLight.card(c)
      : BoxDecoration(
          color: c.dark ? const Color(0x12FFFFFF) : const Color(0xB3FFFFFF),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: c.ink.withValues(alpha: .08), width: .5),
        );

  /// The least room left above the moon and between the moon and the card, so nothing touches on a phone the moon fills.
  static const air = 20.0;

  /// The height of the body's lines under the disc.
  static const bodyH = 92.0;

  /// The height of the times row and the gap above it.
  static const timesH = 14.0 + 52.0;

  /// The stages' sizes follow the disc: 1 at the largest box.
  static double k(double box) => (box / signBox).clamp(.6, 1.0);

  /// What the seals can do since 0.290.0, each behind its own switch so one can be turned off alone: the two fine
  /// orbits they stand on, holding a seal to read its stage in the card, dragging them round the moon, and the few
  /// points they shift as the phone leans (iPhone only).
  static bool orbits = true, peek = true, spin = true, tilt = true;

  /// A cheat day and time off are laid out as every other day (0.343.0; Tengbo, 2027-01-01, picked "乙 一张卡说完"):
  /// the large moon and one card that says until when, with the way back a quiet word at its top right. False brings
  /// the page before back: the bar over a small moon, the words on the sky and the streak's own card.
  static bool offCard = true;

  /// The two orbits, from the disc's centre: the near one is where the stage now rides, the far one fifteen points on.
  /// Both stay inside [reach], so the page lays out as it did.
  static double orbR(double box, int n) => box * 84 / 236 + (n == 0 ? 30 : 45) * k(box);

  /// How far from the disc's rim each stage floats: near and far, so they don't stand in a square ("看着好像太方方正正了
  /// … 太死板了"). On the orbits, by turns; without them, each at its own distance.
  static const _lane = [4.0, 17.0, 8.0, 19.0, 11.0, 15.0];
  static double laneR(double box, int i) => orbits ? orbR(box, i.isEven ? 0 : 1) : box * 84 / 236 + (22 + _lane[i % _lane.length]) * k(box);

  /// How many points a thing at [r] from the centre shifts when the phone leans all the way: further out is nearer
  /// the eye and moves more (5 on the near orbit, 9 on the far one).
  static double depth(double box, double r) => (5 + 4 * ((r - box * 84 / 236) / k(box) - 30) / 15).clamp(3.0, 9.0) * k(box);

  /// And a few degrees off their hour, for the same reason (as a share of the turn; the first stays on the lit side).
  static const _off = [7 / 360, -9 / 360, 10 / 360, -8 / 360, 9 / 360, -7 / 360];
  static double restT(double t, int i) => t + _off[i % _off.length];

  /// Where the stage now floats: a little further out, with room for its ring.
  static double nowR(double box) => box * 84 / 236 + 30 * k(box);

  /// The farthest from the disc's centre anything of a stage reaches (the stage now, with its halo).
  static double reach(double box) => nowR(box) + 27 * k(box);

  /// The lit stages: seal red on the season's paper, the body sheet's warm orange otherwise.
  static Color lit(SkyTheme c) => c.paper ? (c.dark ? SpringColors.nightSeal : SpringColors.seal) : (c.dark ? const Color(0xFFFF9F0A) : const Color(0xFFF28A1B));
  static Color onLit(SkyTheme c) => c.paper ? const Color(0xFFFBF6EC) : const Color(0xFF1C1C1E);

  /// The point at [r] from [o] for a share [t] of the fast: 12 o'clock, then counter-clockwise, as the light grows.
  static Offset at(Offset o, double r, double t) {
    final a = -math.pi / 2 - t * 2 * math.pi;
    return o + Offset(math.cos(a), math.sin(a)) * r;
  }

  /// The stages this fast shows round the moon, with 0 ahead, 1 passed, 2 now. Never one that begins at or past the goal.
  static List<({String id, double t, int state})> stages(double elapsedH, double goalH) {
    final now = bodyStage(math.max(elapsedH, 0));
    return [
      for (var i = 0; i < body.length; i++)
        if (body[i].from < goalH) (id: body[i].id, t: body[i].from / goalH, state: i == now ? 2 : (i < now ? 1 : 0)),
    ];
  }

  /// Where each stage's seal stands, measured from the disc's centre, for the tap that opens its page (0.288.0; Tengbo,
  /// 2026-12-21: "点那个印记的时候 弹窗可以看到完整信息"). The same places [QbDial] draws them; one that has stepped back
  /// behind the stage now is left out, so the two never share a spot.
  static List<({String id, Offset at, int state})> spots(double box, List<({String id, double t, int state})> stages, double? edge, [QbPose pose = QbPose.rest]) {
    final kk = k(box), nowIx = stages.indexWhere((g) => g.state == 2), out = <({String id, Offset at, int state})>[];
    for (var i = 0; i < stages.length; i++) {
      final g = stages[i];
      if (g.state == 2) continue;
      final t = restT(g.t, i);
      if (edge != null && nowIx >= 0) {
        final d = ((t - edge + .5) % 1 - .5).abs();
        if ((d * 2 * math.pi * nowR(box) - 30 * kk) / (18 * kk) < .5) continue;
      }
      out.add((id: g.id, at: pose.at(Offset.zero, box, laneR(box, i), t), state: g.state));
    }
    if (nowIx >= 0) {
      final g = stages[nowIx];
      out.add((id: g.id, at: pose.at(Offset.zero, box, nowR(box), edge != null ? edge.clamp(g.t, 1.0) : restT(g.t, nowIx)), state: 2));
    }
    return out;
  }
}

/// How the dial stands at one moment: turned by [off] under a finger (radians, clockwise on the screen) and leaning
/// with the phone by [lean] (-1..1 each way). At rest it is the dial of 0.288.0.
class QbPose {
  final double off;
  final Offset lean;
  const QbPose({this.off = 0, this.lean = Offset.zero});
  static const rest = QbPose();

  /// The point at [r] from [o] for a share [t] of the fast: 12 o'clock, then counter-clockwise, as the light grows;
  /// turned, shifted on its layer and a little flattened by the lean.
  Offset at(Offset o, double box, double r, double t) {
    final a = -math.pi / 2 - t * 2 * math.pi + off;
    return o + lean * QbToday.depth(box, r) + Offset(math.cos(a) * r * (1 - .07 * lean.dx.abs()), math.sin(a) * r * (1 - .07 * lean.dy.abs()));
  }

  @override
  bool operator ==(Object other) => other is QbPose && other.off == off && other.lean == lean;
  @override
  int get hashCode => Object.hash(off, lean);
}

/// What moves on the dial, as plain numbers a test can step: the turn under a finger and its swing home, the lift of
/// the seal that is held, and the lean of the phone. Nothing here knows the fast; it only places what [QbDial] draws.
class QbMotion extends ChangeNotifier {
  /// The turn of every seal round the moon, radians.
  double off = 0;
  double _vel = 0, _target = 0;

  /// The seal under a finger, and the one whose lift is still showing.
  String? held, lifted;
  double lift = 0;

  /// The phone's lean as drawn, and where it is going.
  Offset lean = Offset.zero;
  Offset _leanV = Offset.zero, _leanTo = Offset.zero;
  Offset? _level;

  /// Reduce Motion: no swing home, no lean, no lift.
  bool reduce = false;

  QbPose get pose => QbPose(off: off, lean: lean);

  /// Whether anything is still moving by itself (a finger moves the dial without a clock).
  bool get busy => (held == null && (off != _target || _vel != 0)) || lift != (held != null ? 1 : 0) || lean != _leanTo || _leanV != Offset.zero;

  /// A finger takes a seal: whatever was swinging stops where it is, under the finger.
  void grab(String id) {
    held = lifted = id;
    _vel = 0;
    if (reduce) lift = 1;
    notifyListeners();
  }

  /// The finger went [d] radians round the moon.
  void turn(double d) {
    off += d;
    notifyListeners();
  }

  /// The finger let go at [v] radians a second: the seals carry that speed and swing home, a quick flick by way of
  /// one more turn. With Reduce Motion they are simply home.
  void release(double v) {
    held = null;
    if (reduce) {
      off = _target = _vel = lift = 0;
      lifted = null;
    } else {
      _vel = v.clamp(-16.0, 16.0);
      _target = 2 * math.pi * ((off + _vel * .32) / (2 * math.pi)).round();
    }
    notifyListeners();
  }

  static double _tanh(double x) {
    final e = math.exp(2 * x.clamp(-10.0, 10.0));
    return (e - 1) / (e + 1);
  }

  /// The phone's gravity as it lies in the screen ([g], -1..1 each way), [dt] seconds after the last. The lean is
  /// measured from how she has been holding the phone, which follows her over about three seconds, so any way of
  /// holding it comes to rest level. Null means rest (Low Power Mode, or the sensor stopped).
  void feed(Offset? g, double dt) {
    if (g == null || reduce) {
      _level = null;
      if (_leanTo == Offset.zero) return;
      _leanTo = Offset.zero;
      notifyListeners();
      return;
    }
    final was = _level ?? g, level = was + (g - was) * (1 - math.exp(-dt / 3));
    _level = level;
    final d = g - level, to = Offset(_tanh(d.dx * 3.5), _tanh(-d.dy * 3.5));
    // a phone held still costs nothing
    if ((to - _leanTo).distance < .01) return;
    _leanTo = to;
    notifyListeners();
  }

  /// One frame, [dt] seconds on.
  void tick(double dt) {
    dt = math.min(dt, 1 / 30);
    final up = held != null ? 1.0 : 0.0;
    lift += (up - lift) * math.min(1, dt * 18);
    if ((up - lift).abs() < .01) {
      lift = up;
      if (up == 0) lifted = null;
    }
    if (held == null && (off != _target || _vel != 0)) {
      // a spring home from wherever it is, at whatever speed it was let go (a little under-damped: it was thrown)
      const w = 2 * math.pi / .55, z = .82;
      _vel += (-w * w * (off - _target) - 2 * z * w * _vel) * dt;
      off += _vel * dt;
      if ((off - _target).abs() < .002 && _vel.abs() < .02) off = _target = _vel = 0;
    }
    if (lean != _leanTo || _leanV != Offset.zero) {
      // the lean follows without overshoot
      const w = 2 * math.pi / .6;
      _leanV += ((_leanTo - lean) * (w * w) - _leanV * (2 * w)) * dt;
      lean += _leanV * dt;
      if ((lean - _leanTo).distance < .002 && _leanV.distance < .01) {
        lean = _leanTo;
        _leanV = Offset.zero;
      }
    }
    notifyListeners();
  }
}

/// The stages round the moon, drawn in a square [box] + 2 × [QbToday.pad] wide, centred on the disc. [edge] is how far
/// the light has come (0..1): the stage now floats there, large, and the ones behind it stay small where they began.
class QbDial extends CustomPainter {
  final SkyTheme c;
  final double box;
  final List<({String id, double t, int state})> stages;
  final double? edge;

  /// The moment a new stage begins (0..1, 1 at rest): it grows up to its size while the one before settles behind it.
  final double pop;

  /// How the dial is turned and leans, and the seal a finger holds ([lift] 0..1: it rises a little).
  final QbPose pose;
  final String? lifted;
  final double lift;
  QbDial({required this.c, required this.box, required this.stages, this.edge, this.pop = 1, this.pose = QbPose.rest, this.lifted, this.lift = 0});

  void _bead(Canvas canvas, Offset q, double r, Color lit, double k) {
    // a little body: a soft shadow under it (a glow at night) and the light from the upper left, as on the moon
    canvas.drawCircle(
      q.translate(0, c.dark ? 0 : 2.5 * k),
      r,
      Paint()
        ..color = c.dark ? lit.withValues(alpha: .34) : const Color(0xFF3A2A1C).withValues(alpha: .26)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, (c.dark ? 7 : 4.5) * k),
    );
    final rect = Rect.fromCircle(center: q, radius: r);
    canvas.drawCircle(
      q,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.38, -.46),
          radius: 1.15,
          colors: [Color.lerp(lit, const Color(0xFFFFFFFF), .2)!, lit, Color.lerp(lit, const Color(0xFF000000), .14)!],
          stops: const [0, .55, 1],
        ).createShader(rect),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero), k = QbToday.k(box);
    final lit = QbToday.lit(c), on = QbToday.onLit(c);
    final nowIx = stages.indexWhere((g) => g.state == 2), e = edge;
    final ahead = nowIx < 0 ? stages.length : nowIx;
    // where each stage stands, and how much of it shows
    final spot = <Offset>[], show = <double>[];
    for (var i = 0; i < stages.length; i++) {
      final g = stages[i];
      if (g.state == 2) {
        spot.add(pose.at(o, box, QbToday.nowR(box), e != null ? e.clamp(g.t, 1.0) : QbToday.restT(g.t, i)));
        show.add(1);
        continue;
      }
      final t = QbToday.restT(g.t, i);
      // a stage steps back while the stage now floats past it, so the two never lie on each other
      var near = 1.0;
      if (e != null && nowIx >= 0) {
        final d = ((t - e + .5) % 1 - .5).abs();
        near = ((d * 2 * math.pi * QbToday.nowR(box) - 30 * k) / (18 * k)).clamp(0.0, 1.0);
      }
      spot.add(pose.at(o, box, QbToday.laneR(box, i), t));
      show.add(near);
    }
    if (QbToday.orbits && stages.isNotEmpty) {
      // the two orbits: whole hairlines, open where a stage stands
      canvas.saveLayer(Rect.fromCircle(center: o, radius: QbToday.orbR(box, 1) + 14 * k), Paint());
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8
        ..color = c.ink.withValues(alpha: c.dark ? .2 : .16);
      for (var n = 0; n < 2; n++) {
        final r = QbToday.orbR(box, n);
        canvas.drawOval(Rect.fromCenter(center: o + pose.lean * QbToday.depth(box, r), width: 2 * r * (1 - .07 * pose.lean.dx.abs()), height: 2 * r * (1 - .07 * pose.lean.dy.abs())), line);
      }
      final cut = Paint()..blendMode = BlendMode.clear;
      for (var i = 0; i < stages.length; i++) {
        if (show[i] >= .01) canvas.drawCircle(spot[i], (stages[i].state == 2 ? 28.5 : (stages[i].state == 1 ? 13 : 15)) * k, cut);
      }
      canvas.restore();
    }
    for (var i = 0; i < stages.length; i++) {
      final g = stages[i];
      if (g.state == 2) continue;
      final q = spot[i], near = show[i], up = g.id == lifted ? lift : 0.0;
      if (near < .01) continue;
      if (g.state == 1) {
        // passed: smaller the longer ago, as if further away
        final r = (11.5 - (ahead - i)).clamp(8.5, 10.5) * k * (i == ahead - 1 ? Curves.easeOut.transform(pop) : 1) * (1 + .12 * up);
        if (r < .5) continue;
        if (near < 1) canvas.saveLayer(Rect.fromCircle(center: q, radius: r + 12 * k), Paint()..color = Color.fromRGBO(0, 0, 0, near));
        _bead(canvas, q, r, lit, k);
        paintStageSign(canvas, g.id, q, r * 1.3, on, stroke: 1.8);
        if (near < 1) canvas.restore();
      } else {
        // ahead: the sign alone, quiet
        paintStageSign(canvas, g.id, q, 19 * k * (1 + .12 * up), c.ink.withValues(alpha: (.42 + .3 * up) * near));
      }
    }
    if (nowIx < 0) return;
    // now: large and near, with a ring round it, where the light has come
    final g = stages[nowIx], z = k * (.5 + .5 * Curves.easeOutBack.transform(pop)) * (1 + .12 * (g.id == lifted ? lift : 0));
    final q = spot[nowIx];
    canvas.drawCircle(q, 27 * z, Paint()..color = lit.withValues(alpha: .13));
    canvas.drawCircle(
      q,
      22.5 * z,
      Paint()
        ..color = lit
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4 * z,
    );
    _bead(canvas, q, 17 * z, lit, z);
    paintStageSign(canvas, g.id, q, 21 * z, on, stroke: 2);
  }

  @override
  bool shouldRepaint(QbDial o) => o.c != c || o.box != box || o.edge != edge || o.pop != pop || o.pose != pose || o.lifted != lifted || o.lift != lift || !_same(o.stages, stages);

  static bool _same(List<({String id, double t, int state})> a, List<({String id, double t, int state})> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The dial with its movements. When the fast comes to a new stage, that stage's sign grows up out of the light's edge
/// (Tengbo, 2026-12-21: "每次我们走到一个stage的时候 那个图片 应该被放大"); not on opening the page, and not with Reduce
/// Motion. And with a [motion] it follows the finger, swings home and leans with the phone (0.290.0): this widget keeps
/// the clock for that, and listens to the phone's lean only while Today shows, a fast runs and the phone is an iPhone.
class QbDialView extends StatefulWidget {
  final SkyTheme c;
  final double box;
  final List<({String id, double t, int state})> stages;
  final double? edge;
  final QbMotion? motion;
  const QbDialView({super.key, required this.c, required this.box, required this.stages, this.edge, this.motion});
  @override
  State<QbDialView> createState() => _QbDialViewState();
}

class _QbDialViewState extends State<QbDialView> with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 620), value: 1);
  late final Ticker _clock = createTicker(_frame);
  Duration _last = Duration.zero;
  StreamSubscription<Offset?>? _tilt;
  int _fedAt = 0;
  bool _awake = true;

  static int _now(QbDialView w) => w.stages.indexWhere((g) => g.state == 2);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.motion?.addListener(_moved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.motion?.reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _listen();
  }

  @override
  void didUpdateWidget(QbDialView old) {
    super.didUpdateWidget(old);
    if (old.motion != widget.motion) {
      old.motion?.removeListener(_moved);
      widget.motion?.addListener(_moved);
    }
    final a = _now(old), b = _now(widget);
    if (a >= 0 && b == a + 1 && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) _pop.forward(from: 0);
    _listen();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _awake = state == AppLifecycleState.resumed;
    _listen();
  }

  // the phone's lean is read only while it can be seen: an iPhone, Today in front, stages round the moon, no Reduce Motion
  void _listen() {
    final m = widget.motion;
    final want = m != null && QbToday.tilt && _awake && !m.reduce && widget.stages.isNotEmpty && TickerMode.valuesOf(context).enabled && !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    if (want == (_tilt != null)) return;
    if (!want) {
      _tilt?.cancel();
      _tilt = null;
      m?.feed(null, 0);
      return;
    }
    _fedAt = 0;
    _tilt = Tilt.watch().listen((g) {
      final at = DateTime.now().millisecondsSinceEpoch, dt = _fedAt == 0 ? 0.0 : (at - _fedAt) / 1000;
      _fedAt = at;
      m.feed(g, dt.clamp(0.0, 1.0));
    }, onError: (_) {});
  }

  // something moved: keep a clock only while it moves by itself
  void _moved() {
    final m = widget.motion;
    if (m == null || !mounted) return;
    if (m.busy && !_clock.isActive) {
      _last = Duration.zero;
      _clock.start();
    }
  }

  void _frame(Duration at) {
    final m = widget.motion, dt = (at - _last).inMicroseconds / 1e6;
    _last = at;
    if (m == null || !m.busy) {
      _clock.stop();
      return;
    }
    m.tick(dt);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.motion?.removeListener(_moved);
    _tilt?.cancel();
    _clock.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.motion;
    return AnimatedBuilder(
      animation: m == null ? _pop : Listenable.merge([_pop, m]),
      builder: (_, _) => CustomPaint(
        key: const ValueKey('qbDial'),
        painter: QbDial(c: widget.c, box: widget.box, stages: widget.stages, edge: widget.edge, pop: _pop.value, pose: m?.pose ?? QbPose.rest, lifted: m?.lifted, lift: m?.lift ?? 0),
      ),
    );
  }
}

/// The seals' touch (0.290.0): 44 points round each, wherever the dial has turned it. A tap opens the stage's page, as
/// before. Holding one says that stage in the card under the moon for as long as it is held, and a drag takes every
/// seal round the moon with the finger; let go, they swing home. A touch that begins on a seal belongs to the seals:
/// the page under it neither pulls down nor swipes to the next tab. Everywhere else the page is as it was.
class QbSeals extends StatefulWidget {
  final double box;
  final List<({String id, double t, int state})> stages;
  final double? edge;
  final QbMotion motion;
  final ValueChanged<String> onOpen;
  final ValueChanged<String?> onPeek;
  const QbSeals({super.key, required this.box, required this.stages, this.edge, required this.motion, required this.onOpen, required this.onPeek});
  @override
  State<QbSeals> createState() => _QbSealsState();
}

class _QbSealsState extends State<QbSeals> {
  /// How far a finger may wander and how long it may stay for a touch to be a tap; a hold says the stage a little sooner.
  static const _slop = 7.0, _tap = Duration(milliseconds: 320), _hold = Duration(milliseconds: 180);

  String? _on; // the seal the newest touch came down on
  int? _ptr;
  String? _id;
  Offset _from = Offset.zero;
  Duration _t0 = Duration.zero;
  double _a = 0, _far = 0;
  bool _said = false;
  Timer? _wait;
  final _trail = <(Duration, double)>[];

  Offset get _mid => Offset(widget.box / 2 + QbToday.pad, widget.box / 2 + QbToday.pad);

  void _say() {
    if (_said || !QbToday.peek || _id == null) return;
    _said = true;
    widget.onPeek(_id);
  }

  void _down(PointerDownEvent e) {
    final id = _on;
    _on = null;
    if (id == null || _ptr != null) return;
    _ptr = e.pointer;
    _id = id;
    _from = e.localPosition;
    _t0 = e.timeStamp;
    _far = 0;
    _said = false;
    final p = e.localPosition - _mid;
    _a = math.atan2(p.dy, p.dx);
    _trail
      ..clear()
      ..add((e.timeStamp, widget.motion.off));
    widget.motion.grab(id);
    _wait?.cancel();
    _wait = Timer(_hold, _say);
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _ptr) return;
    final p = e.localPosition - _mid, a = math.atan2(p.dy, p.dx);
    final d = (a - _a + math.pi) % (2 * math.pi) - math.pi;
    _a = a;
    _far = math.max(_far, (e.localPosition - _from).distance);
    if (_far < _slop) return;
    _say();
    if (!QbToday.spin) return;
    widget.motion.turn(d);
    _trail.add((e.timeStamp, widget.motion.off));
    while (_trail.length > 2 && e.timeStamp - _trail.first.$1 > const Duration(milliseconds: 90)) {
      _trail.removeAt(0);
    }
  }

  void _end(PointerEvent e, {bool gone = false}) {
    if (e.pointer != _ptr) return;
    final id = _id!, m = widget.motion;
    _wait?.cancel();
    _ptr = _id = null;
    final tap = !gone && _far < _slop && e.timeStamp - _t0 < _tap;
    // the speed of the last 90 ms of the drag, handed to the swing home
    final dt = (e.timeStamp - _trail.first.$1).inMicroseconds / 1e6;
    m.release(tap || gone || dt < .012 ? 0 : (m.off - _trail.first.$2) / dt);
    if (_said) widget.onPeek(null);
    _said = false;
    if (tap) widget.onOpen(id);
  }

  @override
  void dispose() {
    _wait?.cancel();
    if (_ptr != null) widget.motion.release(0);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _end,
        onPointerCancel: (e) => _end(e, gone: true),
        child: AnimatedBuilder(
          animation: widget.motion,
          builder: (_, _) => Stack(clipBehavior: Clip.none, children: [
            for (final sp in QbToday.spots(widget.box, widget.stages, widget.edge, widget.motion.pose))
              Positioned(
                left: _mid.dx + sp.at.dx - 22,
                top: _mid.dy + sp.at.dy - 22,
                width: 44,
                height: 44,
                child: Semantics(
                  button: true,
                  label: Lang.of(context)
                      ? '${nowTx[sp.id]!.n[1]}，${sp.state == 2 ? '现在' : (sp.state == 1 ? '已过' : '还没到')}，看这一段'
                      : '${nowTx[sp.id]!.n[0]}, ${sp.state == 2 ? 'now' : (sp.state == 1 ? 'passed' : 'not yet')}, open this stage',
                  onTap: () => widget.onOpen(sp.id),
                  excludeSemantics: true,
                  // the touch is the seal's from the first moment, so the page's own drags stand back
                  child: RawGestureDetector(
                    key: ValueKey('qbSeal_${sp.id}'),
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    gestures: {EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(EagerGestureRecognizer.new, (_) {})},
                    child: Listener(behavior: HitTestBehavior.opaque, onPointerDown: (_) => _on = sp.id),
                  ),
                ),
              ),
          ]),
        ),
      );
}

/// Under the moon: 身体此刻, the stage now in large type, and one line under it (when the next stage begins, the goal
/// reached, or [note] while it has something to say, such as a long fast's safety line). Opens "Your body now".
/// In Care mode, which has no stages, it says only how long the fast has run.
class QbBody extends StatelessWidget {
  final SkyTheme c;
  final double el, goal;
  final int start;
  final bool stages;
  final String? note;
  final Widget? flame;
  final VoidCallback? onTap;

  /// The stage whose seal is held (0.290.0): the card says that one for as long, by the hours it usually takes and by
  /// her own clock at [at], and goes back by itself. Words the stage's page already says; nothing new to read.
  final String? peek;
  final int? at;
  const QbBody({super.key, required this.c, required this.el, required this.goal, required this.start, required this.stages, this.note, this.flame, this.onTap, this.peek, this.at});

  /// The line under the stage.
  static String sub(double el, double goal, int start, {bool zh = true}) {
    if (el >= goal) return zh ? '目标已达成，想什么时候结束都可以' : 'Goal reached. End whenever you like';
    final i = bodyStage(math.max(el, 0));
    final next = i + 1 < body.length && body[i + 1].from < goal ? body[i + 1] : null;
    if (!zh) return next == null ? 'The last stage of this fast' : 'Next: ${nowTx[next.id]!.n[0]} · ${clockMs(start + next.from * H)}';
    return next == null ? '这次断食的最后一段' : '下一段：${nowTx[next.id]!.n[1]} · ${clockMs(start + next.from * H)}';
  }

  // Its three lines stand in a fixed height on Today, so larger text grows only as far as that height holds
  // (0.288.0: at 135% the lines ran 18 pt past it).
  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final zh = Lang.of(context), ni = zh ? 1 : 0;
    final small = TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.ink2, letterSpacing: .4, height: 1.3);
    final big = TextStyle(fontFamily: c.paper ? cnSong : null, fontSize: 30, fontWeight: c.paper ? FontWeight.w700 : FontWeight.w600, height: 1.25, letterSpacing: c.paper ? 1.5 : -.3, color: c.ink);
    final line = TextStyle(fontSize: 15, color: c.ink2, height: 1.35, fontFeatures: _tab);
    if (!stages) {
      final m = (math.max(el, 0) * 60).floor();
      return SizedBox(
        key: const ValueKey('qbBody'),
        height: QbToday.bodyH,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(zh ? '已断食' : 'Fasted', style: small),
          const SizedBox(height: 4),
          Text(hmTxt(m, zh), key: const ValueKey('qbStage'), style: big.copyWith(fontFeatures: _tab)),
        ]),
      );
    }
    final id = body[bodyStage(math.max(el, 0))].id, name = nowTx[id]!.n[ni], under = note ?? sub(el, goal, start, zh: zh);
    final pi = peek == null || peek == id || at == null ? -1 : body.indexWhere((b) => b.id == peek);
    final pb = pi < 0 ? null : body[pi];
    final pHours = pb == null ? '' : cnStageHours(pb, zh: zh), pName = pb == null ? '' : nowTx[pb.id]!.n[ni], pOwn = pb == null ? '' : cnStageOwn(pi, start: start, elH: math.max(el, 0), t: at!, zh: zh);
    return Semantics(
      button: true,
      label: pb == null ? (zh ? '身体此刻：$name。$under' : 'Your body now: $name. $under') : '$pName。$pHours。$pOwn',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('qbBody'),
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          height: QbToday.bodyH,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            // the stage whose seal is held takes the lines' place, and gives it back
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 140),
              child: pb != null
                  ? Column(key: ValueKey('qbPeek_${pb.id}'), children: [
                      Text(pHours, key: const ValueKey('qbPeekHours'), maxLines: 1, style: small.copyWith(fontFeatures: _tab)),
                      const SizedBox(height: 4),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(pName, key: const ValueKey('qbPeekName'), style: big)),
                      const SizedBox(height: 5),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(pOwn, key: const ValueKey('qbPeekOwn'), maxLines: 1, style: line)),
                    ])
                  : Column(key: const ValueKey('qbBodyNow'), children: [
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(zh ? '身体此刻' : 'Your body now', style: small),
                        const SizedBox(width: 4),
                        LineIcon(LineIcon.chevUp, key: const ValueKey('bodyUp'), size: 11, box: 13, stroke: 2, color: c.ink2),
                      ]),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (flame != null) ...[flame!, const SizedBox(width: 6)],
                          Text(name, key: const ValueKey('qbStage'), style: big),
                        ]),
                      ),
                      const SizedBox(height: 5),
                      Text(under, key: const ValueKey('qbSub'), maxLines: 1, overflow: TextOverflow.ellipsis, style: line),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// One end of the times row: a small word over a clock time.
class _End extends StatelessWidget {
  final SkyTheme c;
  final String cap, time;
  final bool? moon; // the sky's glyph beside the time; null in the middle
  final bool right, edit;
  const _End({super.key, required this.c, required this.cap, required this.time, this.moon, this.right = false, this.edit = false});
  @override
  Widget build(BuildContext context) {
    final capS = TextStyle(fontSize: 12, fontWeight: FontWeight.w600, height: 1.2, letterSpacing: .24, color: c.ink2);
    final tm = TextStyle(fontSize: 18, fontWeight: FontWeight.w600, height: 1.2, letterSpacing: -.18, color: c.ink, fontFeatures: _tab);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: moon == null ? CrossAxisAlignment.center : (right ? CrossAxisAlignment.end : CrossAxisAlignment.start),
        children: [
          Text(cap, style: capS),
          const SizedBox(height: 3),
          Row(mainAxisSize: MainAxisSize.min, children: [
            if (moon != null) ...[SkyGlyph(moon: moon!, rim: c.rim, size: 14, ink: c.paper), const SizedBox(width: 7)],
            Text(time, style: tm),
            if (edit) ...[const SizedBox(width: 7), LineIcon(Ph.pencil, size: 14, stroke: 1.8, color: c.ink2)],
          ]),
        ],
      ),
    );
  }
}

/// 开始 ✎ · 还剩 (or 已超出) · 完成, on the 16 pt margins.
class QbTimes extends StatelessWidget {
  final SkyTheme c;
  final String a, b, midCap, mid;
  final bool gA, gB;
  final VoidCallback onEdit;
  const QbTimes({super.key, required this.c, required this.a, required this.b, required this.gA, required this.gB, required this.midCap, required this.mid, required this.onEdit});
  // one row in a fixed height: larger text grows as far as the row holds (0.288.0)
  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: _row(Lang.of(context)));

  Widget _row(bool zh) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
        child: SizedBox(
          height: 52,
          child: Stack(alignment: Alignment.topCenter, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(
                button: true,
                label: zh ? '开始 $a，修改' : 'Start $a, edit',
                excludeSemantics: true,
                child: GestureDetector(key: const ValueKey('qbStart'), onTap: onEdit, behavior: HitTestBehavior.opaque, child: _End(c: c, cap: zh ? '开始' : 'Start', time: a, moon: gA, edit: true)),
              ),
              Semantics(label: zh ? '完成 $b' : 'Finish $b', excludeSemantics: true, child: _End(key: const ValueKey('qbEnd'), c: c, cap: zh ? '完成' : 'Finish', time: b, moon: gB, right: true)),
            ]),
            Semantics(
              label: '$midCap $mid',
              excludeSemantics: true,
              // it lets a touch through: it lies over the end of the start, where the pencil is
              child: IgnorePointer(
                child: Padding(key: const ValueKey('qbMid'), padding: const EdgeInsets.symmetric(horizontal: 12), child: _End(c: c, cap: midCap, time: mid)),
              ),
            ),
          ]),
        ),
      );
}

/// 轻伴's Today with no fast running (0.289.0; Tengbo, 2026-12-22, picked "丙 一张卡，圆点在卡里" after the page was
/// found a generation behind the fasting one: a small sun, an empty stretch over the button, seconds before a first
/// fast). The card stands where the fasting card stands and is as tall, so at Start the moon and the card stay where
/// they are and only the words change. Above the hairline: what comes next in small words, then one large line, a
/// clock time (the next fast, or the planned start that has passed) or the plan's hours before a fast ("16 小时",
/// never seconds), then one quiet line: the last fast, which opens its summary, or Today's own sentence. Under the
/// hairline [band]: the season's days, or the week and the cheat days.
///
/// The eating window keeps its rule: a clock time that stands still, the hours and minutes small beside the words,
/// nothing that counts down or runs out.
class QbRest extends StatelessWidget {
  final SkyTheme c;

  /// The small words on top: 下次断食 · 6 小时后, 计划开始, 准备好了, 首次断食.
  final String label;

  /// The large line: a clock time, or the plan's hours with [unit] beside them.
  final String big;
  final String? unit;

  /// The quiet line under it, when there is no last fast to show.
  final String line;

  /// How long the last fast ran; with it the upper half opens that fast's summary.
  final String? last;
  final VoidCallback? onLast;

  /// The lower row; without one (Care mode before a first fast) the card ends at the quiet line.
  final Widget? band;

  /// One quiet word at the card's top right, level with [label]: the way back from a cheat day or time off (收回,
  /// 结束休息; 0.343.0). The label keeps as much room free on its other side, so it stays in the middle.
  final String? action;
  final VoidCallback? onAction;
  const QbRest({super.key, required this.c, required this.label, required this.big, this.unit, this.line = '', this.last, this.onLast, this.band, this.action, this.onAction});

  /// The action's own words end this far from the card's edge, as the lower row does.
  static const actEdge = 18.0;

  @override
  Widget build(BuildContext context) {
    final small = TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.ink2, letterSpacing: .4, height: 1.3);
    // on the season's paper the digits are Song type, as a calendar prints them
    final dg = TextStyle(fontFamily: c.paper ? cnSong : kFont, fontSize: 38, fontWeight: FontWeight.w400, height: 1.0, letterSpacing: c.paper ? -.4 : -1.2, color: c.ink, fontFeatures: _tab);
    final un = TextStyle(fontFamily: c.paper ? cnSong : null, fontSize: 24, fontWeight: c.paper ? FontWeight.w700 : FontWeight.w600, height: 1.0, letterSpacing: 1, color: c.ink);
    final ln = TextStyle(fontSize: 15, color: c.ink2, height: 1.35, fontFeatures: _tab);
    final said = unit == null ? big : '$big $unit', zh = Lang.of(context);
    final act = TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.ink2, letterSpacing: .2, height: 1.3);
    // how wide the action's word is, so the label can leave it room on both sides and stay centred
    var inset = 0.0;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.1);
    if (action != null) {
      final tp = TextPainter(
        text: TextSpan(text: action, style: DefaultTextStyle.of(context).style.merge(act)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      inset = math.max(0.0, tp.width + actEdge + 8 - 24);
      tp.dispose();
    }
    final head = Semantics(
      button: last != null,
      label: last != null ? (zh ? '$label，$said。上次断食：$last，看这次断食' : '$label, $said. Last fast: $last, open it') : '$label，$said。$line',
      excludeSemantics: true,
      child: GestureDetector(
        key: last != null ? const ValueKey('lastLine') : null,
        onTap: last != null ? onLast : null,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          height: QbToday.bodyH,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(children: [
              if (action == null)
                Text(label, key: const ValueKey('readK'), maxLines: 1, overflow: TextOverflow.ellipsis, style: small)
              else
                // a line too long for the room beside the word gets smaller rather than cut, in a row as tall as always
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: inset),
                  child: SizedBox(
                    height: scaler.scale(13) * 1.3,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(height: scaler.scale(13) * 1.3, child: Text(label, key: const ValueKey('readK'), maxLines: 1, style: small)),
                    ),
                  ),
                ),
              // the large line takes the room between the two small ones (8 pt above and below it), and gives way
              // first when larger text makes them taller
              Expanded(
                child: Center(
                  child: FittedBox(
                    key: const ValueKey('digits'),
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                      Text(big, key: const ValueKey('qbRestBig'), style: dg),
                      if (unit != null) ...[const SizedBox(width: 6), Text(unit!, style: un)],
                    ]),
                  ),
                ),
              ),
              if (last != null)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(zh ? '上次断食：' : 'Last fast: ', style: ln),
                    Text(last!, key: const ValueKey('qbRestLast'), style: ln.copyWith(fontWeight: FontWeight.w600, color: c.ink)),
                    const SizedBox(width: 5),
                    LineIcon(LineIcon.chevUp, key: const ValueKey('lastUp'), size: 11, box: 13, stroke: 2, color: c.ink2),
                  ]),
                )
              else
                FittedBox(fit: BoxFit.scaleDown, child: Text(line, key: const ValueKey('tip'), maxLines: 1, style: ln)),
            ]),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: QbLift(c: c, kind: QbLiftKind.card, radius: 26, blur: true, child: Container(
        key: const ValueKey('qbRest'),
        decoration: QbToday.card(c, lit: QbLight.lift && QbLight.on(context)),
        child: Stack(children: [
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // its lines stand in a fixed height, as the body's do while a fast runs: larger text grows as far as that holds
              Padding(padding: const EdgeInsets.only(top: 4), child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: head)),
              if (band != null) ...[
                cardLine(c, key: const ValueKey('qbRestLine')),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                  child: SizedBox(height: 52, child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: Center(child: band!))),
                ),
              ],
            ]),
          ),
          // level with the label's line (18 pt from the card's top, about 17 pt tall), in a box a finger can hit
          if (action != null)
            Positioned(
              top: 18 + 8.5 - 22,
              right: actEdge - 14,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.1,
                child: Semantics(
                  button: true,
                  label: action,
                  onTap: onAction,
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: const ValueKey('qbRestAct'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onAction,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Text(action!, maxLines: 1, style: act),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      )),
    );
  }
}
