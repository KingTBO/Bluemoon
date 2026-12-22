// 轻伴's Today while a fast runs (0.287.0; Tengbo, 2026-12-21: "一张图片里面有三个标识来表达时间的 有月亮 有时间 还有
// 时间线 三个东西其实都在说一样东西 … 必须保留的是 月亮 以及开始的时间 和 结束的时间 还有就是 身体的这个过程 我甚至觉得
// 这个过程比时间更重要"; picked "甲 月亮表盘", then asked for it to follow the earlier Figma draft "Today · fasting by day,
// fat burning"). The moon carries the progress alone: the stage now floats large at the light's edge and travels with it,
// the ones behind it stay smaller near where they began, the ones ahead are bare signs, none of them on one ring or at a
// square angle ("看着好像太方方正正了 … 太死板了"). Under the moon the body leads: the stage now in large type, and when the
// next one begins. The time is one row: 开始 (tap to edit), 还剩 or 已超出 (tap for 已断食), 完成. No seconds on Today: they
// stay in the pull-down close-up.
//
// Information, never a score: no stage beyond the plan is shown, nothing past the goal lights, no stage in Care mode.
// Bluemoon's Today is untouched.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/core.dart';
import '../screens/body_sheet.dart' show nowTx;
import '../screens/friends_sky_cn.dart' show cnSong;
import 'body_signs.dart';
import 'fmt.dart';
import 'icons.dart';
import 'ph.dart';
import 'sky.dart';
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
  static BoxDecoration card(SkyTheme c) => BoxDecoration(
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

  /// How far from the disc's rim each stage floats: not one ring but near and far, so they don't stand in a square
  /// ("看着好像太方方正正了 … 太死板了").
  static const _lane = [4.0, 17.0, 8.0, 19.0, 11.0, 15.0];
  static double laneR(double box, int i) => box * 84 / 236 + (22 + _lane[i % _lane.length]) * k(box);

  /// And a few degrees off their hour, for the same reason (as a share of the turn; the first stays on the lit side).
  static const _off = [7 / 360, -9 / 360, 10 / 360, -8 / 360, 9 / 360, -7 / 360];
  static double restT(double t, int i) => t + _off[i % _off.length];

  /// Where the stage now floats: a little further out, with room for its ring.
  static double nowR(double box) => box * 84 / 236 + 30 * k(box);

  /// The farthest from the disc's centre anything of a stage reaches (the stage now, with its halo).
  static double reach(double box) => nowR(box) + 27 * k(box);

  /// The lit stages: seal red on the season's paper, the body sheet's warm orange otherwise.
  static Color lit(SkyTheme c) => c.paper ? SpringColors.seal : (c.dark ? const Color(0xFFFF9F0A) : const Color(0xFFF28A1B));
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
  static List<({String id, Offset at, int state})> spots(double box, List<({String id, double t, int state})> stages, double? edge) {
    final kk = k(box), nowIx = stages.indexWhere((g) => g.state == 2), out = <({String id, Offset at, int state})>[];
    for (var i = 0; i < stages.length; i++) {
      final g = stages[i];
      if (g.state == 2) continue;
      final t = restT(g.t, i);
      if (edge != null && nowIx >= 0) {
        final d = ((t - edge + .5) % 1 - .5).abs();
        if ((d * 2 * math.pi * nowR(box) - 30 * kk) / (18 * kk) < .5) continue;
      }
      out.add((id: g.id, at: at(Offset.zero, laneR(box, i), t), state: g.state));
    }
    if (nowIx >= 0) {
      final g = stages[nowIx];
      out.add((id: g.id, at: at(Offset.zero, nowR(box), edge != null ? edge.clamp(g.t, 1.0) : restT(g.t, nowIx)), state: 2));
    }
    return out;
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
  QbDial({required this.c, required this.box, required this.stages, this.edge, this.pop = 1});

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
    for (var i = 0; i < stages.length; i++) {
      final g = stages[i];
      if (g.state == 2) continue;
      final t = QbToday.restT(g.t, i), q = QbToday.at(o, QbToday.laneR(box, i), t);
      // a stage steps back while the stage now floats past it, so the two never lie on each other
      var near = 1.0;
      if (e != null && nowIx >= 0) {
        final d = ((t - e + .5) % 1 - .5).abs();
        near = ((d * 2 * math.pi * QbToday.nowR(box) - 30 * k) / (18 * k)).clamp(0.0, 1.0);
      }
      if (near < .01) continue;
      if (g.state == 1) {
        // passed: smaller the longer ago, as if further away
        final r = (11.5 - (ahead - i)).clamp(8.5, 10.5) * k * (i == ahead - 1 ? Curves.easeOut.transform(pop) : 1);
        if (r < .5) continue;
        if (near < 1) canvas.saveLayer(Rect.fromCircle(center: q, radius: r + 12 * k), Paint()..color = Color.fromRGBO(0, 0, 0, near));
        _bead(canvas, q, r, lit, k);
        paintStageSign(canvas, g.id, q, r * 1.3, on, stroke: 1.8);
        if (near < 1) canvas.restore();
      } else {
        // ahead: the sign alone, quiet
        paintStageSign(canvas, g.id, q, 19 * k, c.ink.withValues(alpha: .42 * near));
      }
    }
    if (nowIx < 0) return;
    // now: large and near, with a ring round it, where the light has come
    final g = stages[nowIx], z = k * (.5 + .5 * Curves.easeOutBack.transform(pop));
    final q = QbToday.at(o, QbToday.nowR(box), e != null ? e.clamp(g.t, 1.0) : QbToday.restT(g.t, nowIx));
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
  bool shouldRepaint(QbDial o) => o.c != c || o.box != box || o.edge != edge || o.pop != pop || !_same(o.stages, stages);

  static bool _same(List<({String id, double t, int state})> a, List<({String id, double t, int state})> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The dial with its one movement: when the fast comes to a new stage, that stage's sign grows up out of the light's edge
/// (Tengbo, 2026-12-21: "每次我们走到一个stage的时候 那个图片 应该被放大"). Not on opening the page, and not with Reduce Motion.
class QbDialView extends StatefulWidget {
  final SkyTheme c;
  final double box;
  final List<({String id, double t, int state})> stages;
  final double? edge;
  const QbDialView({super.key, required this.c, required this.box, required this.stages, this.edge});
  @override
  State<QbDialView> createState() => _QbDialViewState();
}

class _QbDialViewState extends State<QbDialView> with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 620), value: 1);

  static int _now(QbDialView w) => w.stages.indexWhere((g) => g.state == 2);

  @override
  void didUpdateWidget(QbDialView old) {
    super.didUpdateWidget(old);
    final a = _now(old), b = _now(widget);
    if (a >= 0 && b == a + 1 && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _pop,
        builder: (_, _) => CustomPaint(key: const ValueKey('qbDial'), painter: QbDial(c: widget.c, box: widget.box, stages: widget.stages, edge: widget.edge, pop: _pop.value)),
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
  const QbBody({super.key, required this.c, required this.el, required this.goal, required this.start, required this.stages, this.note, this.flame, this.onTap});

  /// The line under the stage.
  static String sub(double el, double goal, int start) {
    if (el >= goal) return '目标已达成，想什么时候结束都可以';
    final i = bodyStage(math.max(el, 0));
    final next = i + 1 < body.length && body[i + 1].from < goal ? body[i + 1] : null;
    return next == null ? '这次断食的最后一段' : '下一段：${nowTx[next.id]!.n[1]} · ${clockMs(start + next.from * H)}';
  }

  // Its three lines stand in a fixed height on Today, so larger text grows only as far as that height holds
  // (0.288.0: at 135% the lines ran 18 pt past it).
  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final small = TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.ink2, letterSpacing: .4, height: 1.3);
    final big = TextStyle(fontFamily: c.paper ? cnSong : null, fontSize: 30, fontWeight: c.paper ? FontWeight.w700 : FontWeight.w600, height: 1.25, letterSpacing: c.paper ? 1.5 : -.3, color: c.ink);
    final line = TextStyle(fontSize: 15, color: c.ink2, height: 1.35, fontFeatures: _tab);
    if (!stages) {
      final m = (math.max(el, 0) * 60).floor();
      return SizedBox(
        key: const ValueKey('qbBody'),
        height: QbToday.bodyH,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('已断食', style: small),
          const SizedBox(height: 4),
          Text(hmTxt(m, true), key: const ValueKey('qbStage'), style: big.copyWith(fontFeatures: _tab)),
        ]),
      );
    }
    final id = body[bodyStage(math.max(el, 0))].id, name = nowTx[id]!.n[1], under = note ?? sub(el, goal, start);
    return Semantics(
      button: true,
      label: '身体此刻：$name。$under',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('qbBody'),
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          height: QbToday.bodyH,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text('身体此刻', style: small),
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
            if (moon != null) ...[SkyGlyph(moon: moon!, rim: c.rim, size: 14), const SizedBox(width: 7)],
            Text(time, style: tm),
            if (edit) ...[const SizedBox(width: 7), LineIcon(Ph.pencil, size: 14, stroke: 1.8, color: c.ink2)],
          ]),
        ],
      ),
    );
  }
}

/// 开始 ✎ · 还剩 (or 已超出, or 已断食 after a tap) · 完成, on the 16 pt margins.
class QbTimes extends StatelessWidget {
  final SkyTheme c;
  final String a, b, midCap, mid;
  final bool gA, gB;
  final VoidCallback onEdit;
  final VoidCallback? onMid;
  const QbTimes({super.key, required this.c, required this.a, required this.b, required this.gA, required this.gB, required this.midCap, required this.mid, required this.onEdit, this.onMid});
  // one row in a fixed height: larger text grows as far as the row holds (0.288.0)
  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: _row());

  Widget _row() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
        child: SizedBox(
          height: 52,
          child: Stack(alignment: Alignment.topCenter, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(
                button: true,
                label: '开始 $a，修改',
                excludeSemantics: true,
                child: GestureDetector(key: const ValueKey('qbStart'), onTap: onEdit, behavior: HitTestBehavior.opaque, child: _End(c: c, cap: '开始', time: a, moon: gA, edit: true)),
              ),
              Semantics(label: '完成 $b', excludeSemantics: true, child: _End(key: const ValueKey('qbEnd'), c: c, cap: '完成', time: b, moon: gB, right: true)),
            ]),
            Semantics(
              button: onMid != null,
              label: '$midCap $mid',
              excludeSemantics: true,
              child: GestureDetector(
                key: const ValueKey('qbMid'),
                onTap: onMid,
                behavior: HitTestBehavior.opaque,
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: _End(c: c, cap: midCap, time: mid)),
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
  const QbRest({super.key, required this.c, required this.label, required this.big, this.unit, this.line = '', this.last, this.onLast, this.band});

  @override
  Widget build(BuildContext context) {
    final small = TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.ink2, letterSpacing: .4, height: 1.3);
    // on the season's paper the digits are Song type, as a calendar prints them
    final dg = TextStyle(fontFamily: c.paper ? cnSong : kFont, fontSize: 38, fontWeight: FontWeight.w400, height: 1.0, letterSpacing: c.paper ? -.4 : -1.2, color: c.ink, fontFeatures: _tab);
    final un = TextStyle(fontFamily: c.paper ? cnSong : null, fontSize: 24, fontWeight: c.paper ? FontWeight.w700 : FontWeight.w600, height: 1.0, letterSpacing: 1, color: c.ink);
    final ln = TextStyle(fontSize: 15, color: c.ink2, height: 1.35, fontFeatures: _tab);
    final said = unit == null ? big : '$big $unit';
    final head = Semantics(
      button: last != null,
      label: last != null ? '$label，$said。上次断食：$last，看这次断食' : '$label，$said。$line',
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
              Text(label, key: const ValueKey('readK'), maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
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
                    Text('上次断食：', style: ln),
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
      child: Container(
        key: const ValueKey('qbRest'),
        padding: const EdgeInsets.only(top: 14, bottom: 12),
        decoration: QbToday.card(c),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // its lines stand in a fixed height, as the body's do while a fast runs: larger text grows as far as that holds
          Padding(padding: const EdgeInsets.only(top: 4), child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: head)),
          if (band != null) ...[
            Container(key: const ValueKey('qbRestLine'), height: .5, margin: const EdgeInsets.fromLTRB(16, 12, 16, 0), color: c.ink.withValues(alpha: .12)),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
              child: SizedBox(height: 52, child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: Center(child: band!))),
            ),
          ],
        ]),
      ),
    );
  }
}
