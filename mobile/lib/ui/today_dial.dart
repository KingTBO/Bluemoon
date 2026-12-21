// 轻伴's Today while a fast runs (0.287.0; Tengbo, 2026-12-21: "一张图片里面有三个标识来表达时间的 有月亮 有时间 还有
// 时间线 三个东西其实都在说一样东西 … 必须保留的是 月亮 以及开始的时间 和 结束的时间 还有就是 身体的这个过程 我甚至觉得
// 这个过程比时间更重要"; picked "甲 月亮表盘", then asked for it to follow the earlier Figma draft "Today · fasting by day,
// fat burning"). The moon carries the progress alone: the stages of the fast float round it, each where the light's edge
// will be when it begins (the light grows counter-clockwise from 12 o'clock), lit once reached, the one now on a disc
// with a ring. Under the moon the body leads: the stage now in large type, and when the next one begins. The time is one
// row: 开始 (tap to edit), 还剩 or 已超出 (tap for 已断食), 完成. No seconds on Today: they stay in the pull-down close-up.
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

const _tab = [FontFeature.tabularFigures()];

class QbToday {
  /// The room round the disc's box the stages may take on each side.
  static const pad = 6.0;

  /// The largest disc box (the disc itself is 168/236 of it, as for every Orb).
  static const discMax = 300.0;

  /// The height of the body's lines under the disc.
  static const bodyH = 92.0;

  /// The height of the times row and the gap above it.
  static const timesH = 14.0 + 52.0;

  /// Where the stages sit from the disc's centre: the disc's own radius and a little air.
  static double ringR(double box) => box * 84 / 236 + 24;

  /// The lit stages: seal red on the season's paper, the body sheet's warm orange otherwise.
  static Color lit(SkyTheme c) => c.paper ? SpringColors.seal : (c.dark ? const Color(0xFFFF9F0A) : const Color(0xFFF28A1B));
  static Color onLit(SkyTheme c) => c.paper ? const Color(0xFFFBF6EC) : const Color(0xFF1C1C1E);

  /// The point on the ring for a share [t] of the fast: 12 o'clock, then counter-clockwise, as the light grows.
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
}

/// The stages round the moon, drawn in a square [box] + 2 × [QbToday.pad] wide, centred on the disc.
class QbDial extends CustomPainter {
  final SkyTheme c;
  final double box;
  final List<({String id, double t, int state})> stages;
  QbDial({required this.c, required this.box, required this.stages});

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero), r = QbToday.ringR(box);
    final lit = QbToday.lit(c), on = QbToday.onLit(c);
    for (final g in stages) {
      final q = QbToday.at(o, r, g.t);
      switch (g.state) {
        case 2:
          // now: a full disc, a gap of sky, and a ring round it
          canvas.drawCircle(q, 19, Paint()..color = lit.withValues(alpha: .16));
          canvas.drawCircle(
            q,
            17.5,
            Paint()
              ..color = lit
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.4,
          );
          canvas.drawCircle(q, 13, Paint()..color = lit);
          paintStageSign(canvas, g.id, q, 16, on, stroke: 2);
        case 1:
          canvas.drawCircle(q, 10.5, Paint()..color = lit);
          paintStageSign(canvas, g.id, q, 13.5, on, stroke: 1.8);
        default:
          // ahead: the sign alone, quiet
          paintStageSign(canvas, g.id, q, 19, c.ink.withValues(alpha: .42));
      }
    }
  }

  @override
  bool shouldRepaint(QbDial o) => o.c != c || o.box != box || !_same(o.stages, stages);

  static bool _same(List<({String id, double t, int state})> a, List<({String id, double t, int state})> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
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

  @override
  Widget build(BuildContext context) {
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
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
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
