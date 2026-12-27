import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../native/haptics.dart';
import '../native/sounds.dart';
import 'ruler.dart';
import 'theme.dart';

/// A stretch of time on one arc: its start on the left, its end on the right, and room under the middle for how long
/// it is (Edit fast, 0.327.0; Tengbo, 2026-12-27, of the sheet with three rows and a wheel: "我们现在选择时间都是用弧尺
/// … 这个UI 有三个数据 可不可能merge成一个弧尺来做", and from two ways he could slide with a finger picked "乙 一条弧，
/// 左开始右结束").
///
/// It is setup's ruler twice on the same circle (the arc, the ticks and the mark are [Ruler]'s): each half is a scale of
/// clock time that slides under a mark that stays, and the two fade out where they would meet at the top, because the
/// hours between them are not drawn. Sliding the left half moves the start and the right half the end; a flick carries
/// the scale on and a tap beside a mark is one step. The ticks inside the stretch are bold. The scale ends at [now]:
/// no time that has not come can be chosen.
///
/// A step is five minutes. A time that is not touched keeps its own minute (and second); one that is moved rests on
/// the five minutes. Each step ticks and taps like the ruler. With Reduce Motion nothing glides.
class SpanArc extends StatefulWidget {
  /// The two times and the moment the scale ends at, in milliseconds.
  final int start, end, now;

  /// How long the stretch may be at most, in milliseconds: the start goes no further back from the end than this.
  final int longest;
  final ValueChanged<int> onStart, onEnd;
  final Color ink, ahead;

  /// The small word under a midnight's tick ("Today"), and the one over the scale's last tick ("Now").
  final String Function(int ms) day;
  final String nowWord;

  /// For a screen reader: what each half is, and how a time is said.
  final String startLabel, endLabel;
  final String Function(int ms) say;

  /// What stands under the middle of the arc (how long the stretch is).
  final Widget child;

  const SpanArc({
    super.key,
    required this.start,
    required this.end,
    required this.now,
    required this.longest,
    required this.onStart,
    required this.onEnd,
    required this.ink,
    required this.ahead,
    required this.day,
    required this.nowWord,
    required this.startLabel,
    required this.endLabel,
    required this.say,
    required this.child,
  });

  /// The height it takes, and where the middle of [child] stands in it.
  static const double height = 170, childAt = 131;

  /// A step, in minutes; and how far apart two minutes are on the arc, in degrees (an hour is 12°).
  static const int step = 5;
  static const double deg = .2;

  /// Where the two marks stand, as a share of the width from the middle (a quarter: the middle of each half).
  static const double markAt = .25;

  @override
  State<SpanArc> createState() => SpanArcState();
}

class SpanArcState extends State<SpanArc> with TickerProviderStateMixin {
  static const int _min = 60000;

  /// Where each scale is, in minutes since 1970 (a fraction while it moves): the time under its mark.
  late final List<AnimationController> _c = [
    AnimationController.unbounded(vsync: this, value: widget.start / _min),
    AnimationController.unbounded(vsync: this, value: widget.end / _min),
  ];
  late final List<int> _last = [widget.start, widget.end];
  int? _held;
  double _raw = 0, _width = 0;

  /// true while the owner's own change is taken in: nothing is told back for it
  bool _taking = false;

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// For the tests: where a scale is now, in minutes since 1970, and how many minutes a point of sliding is.
  @visibleForTesting
  double pos(int i) => _c[i].value;
  @visibleForTesting
  double get perPx => _perPx;

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < 2; i++) {
      _c[i].addListener(() => _moved(i));
    }
  }

  @override
  void didUpdateWidget(SpanArc oldWidget) {
    super.didUpdateWidget(oldWidget);
    // the owner changed a time (not this arc): go there
    _taking = true;
    for (final (i, v) in [widget.start, widget.end].indexed) {
      if (v == _last[i]) continue;
      _last[i] = v;
      if (_held != i) _c[i].value = v / _min;
    }
    _taking = false;
  }

  @override
  void dispose() {
    for (final c in _c) {
      c.dispose();
    }
    super.dispose();
  }

  // ---------- what a time may be ----------
  /// the earliest and the latest a scale may rest, in minutes: the start no further back than the longest stretch and
  /// a step before the end, the end a step after the start and never after now
  (double, double) _range(int i) => i == 0 ? ((_last[1] - widget.longest) / _min, _last[1] / _min - SpanArc.step) : (_last[0] / _min + SpanArc.step, widget.now / _min);

  /// The step nearest to [v] that the scale may rest on; where there is none (a stretch that began under a step before
  /// now), where it stands.
  double _snap(int i, double v) {
    const s = SpanArc.step;
    final (lo, hi) = _range(i);
    final a = (lo / s).ceil() * s, b = (hi / s).floor() * s;
    if (a > b) return _last[i] / _min;
    return ((v / s).round() * s).clamp(a, b).toDouble();
  }

  void _moved(int i) {
    if (_taking) return;
    final v = (_snap(i, _c[i].value) * _min).round();
    if (v == _last[i]) return;
    _last[i] = v;
    Haptics.play('select');
    Sounds.play('tick');
    (i == 0 ? widget.onStart : widget.onEnd)(v);
  }

  // ---------- the arc's shape, shared with the painter ----------
  static double edgeOf(double w) => math.asin((w / 2 / RulerState.radiusOf(w)).clamp(-1.0, 1.0));
  static double markOf(double w) => math.asin((w * SpanArc.markAt / RulerState.radiusOf(w)).clamp(-1.0, 1.0));

  void _measure() => _width = context.size?.width ?? _width;

  /// how many minutes one point of sliding is (none while it has no width yet)
  double get _perPx => _width <= 0 ? 0 : (180 / math.pi) / RulerState.radiusOf(_width) / SpanArc.deg;

  int _half(double x) => x < _width / 2 ? 0 : 1;

  void _down(double x) {
    _measure();
    final i = _held = _half(x);
    _c[i].stop();
    _raw = _c[i].value;
  }

  void _drag(DragUpdateDetails d) {
    final i = _held;
    if (i == null) return;
    _raw -= d.delta.dx * _perPx;
    // past an end the scale gives a little, then comes back
    final (lo, hi) = _range(i);
    var p = _raw;
    if (p < lo) p = lo - (lo - p) * .35;
    if (p > hi) p = hi + (p - hi) * .35;
    _c[i].value = p;
  }

  void _up(double vx) {
    final i = _held;
    _held = null;
    if (i == null) return;
    _measure();
    // where the flick would carry it, then the nearest step
    final far = _c[i].value - (_still ? 0 : vx * _perPx * .22);
    if (!far.isFinite) return;
    _glide(i, _snap(i, far), null);
  }

  void _glide(int i, double to, int? ms) {
    if (_still) {
      _c[i].value = to;
      return;
    }
    final steps = (to - _c[i].value).abs() / SpanArc.step;
    _c[i].animateTo(to, duration: Duration(milliseconds: ms ?? (220 + 38 * math.sqrt(steps) * 4).clamp(220, 900).round()), curve: Curves.easeOutCubic);
  }

  /// One step earlier or later (a tap beside a mark, a screen reader's step).
  void _step(int i, int by) => _glide(i, _snap(i, _snap(i, _c[i].value) + by * SpanArc.step), 160);

  /// The time one step from where a scale rests, for a screen reader.
  int _beside(int i, int by) => (_snap(i, _snap(i, _last[i] / _min) + by * SpanArc.step) * _min).round();

  @override
  Widget build(BuildContext context) {
    final w = widget;
    Widget half(int i) => Expanded(
          child: Semantics(
            slider: true,
            label: i == 0 ? w.startLabel : w.endLabel,
            value: w.say(_last[i]),
            increasedValue: w.say(_beside(i, 1)),
            decreasedValue: w.say(_beside(i, -1)),
            onIncrease: () => _step(i, 1),
            onDecrease: () => _step(i, -1),
            child: const SizedBox.expand(),
          ),
        );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (d) => _measure(),
      onTapUp: (d) {
        _measure();
        // a tap beside a mark moves its scale one step that way
        final x = d.localPosition.dx, i = _half(x), mark = _width / 2 + (i == 0 ? -1 : 1) * _width * SpanArc.markAt;
        if ((x - mark).abs() > 22) _step(i, x > mark ? 1 : -1);
      },
      onHorizontalDragStart: (d) => _down(d.localPosition.dx),
      onHorizontalDragUpdate: _drag,
      onHorizontalDragEnd: (d) => _up(d.primaryVelocity ?? 0),
      onHorizontalDragCancel: () => _up(0),
      child: SizedBox(
        height: SpanArc.height,
        width: double.infinity,
        child: Stack(children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _SpanPainter(this, Listenable.merge(_c), scale: MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3))),
            ),
          ),
          Positioned.fill(child: Row(children: [half(0), half(1)])),
          Positioned(
            left: 0,
            right: 0,
            top: SpanArc.childAt - 30,
            height: 60,
            // between the hours that stand on the arc on both sides
            child: IgnorePointer(child: Center(child: FractionallySizedBox(widthFactor: .56, child: Center(child: w.child)))),
          ),
        ]),
      ),
    );
  }
}

class _SpanPainter extends CustomPainter {
  final SpanArcState s;
  final double scale;
  _SpanPainter(this.s, Listenable at, {required this.scale}) : super(repaint: at);

  SpanArc get w => s.widget;

  void _text(Canvas c, String t, Offset centre, double angle, {required double size, required FontWeight weight, required Color color}) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(fontFamily: kFont, fontSize: size * scale, fontWeight: weight, color: color, height: 1.1, fontFeatures: const [ui.FontFeature.tabularFigures()])),
      textDirection: TextDirection.ltr,
    )..layout();
    c.save();
    c.translate(centre.dx, centre.dy);
    c.rotate(angle);
    tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
    c.restore();
    tp.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    const step = SpanArc.step, gap = .035, softOut = .2, softIn = .15;
    final r = RulerState.radiusOf(size.width), o = Offset(size.width / 2, RulerState.top + r);
    final edge = SpanArcState.edgeOf(size.width), m = SpanArcState.markOf(size.width), rad = SpanArc.deg * math.pi / 180;
    Offset pt(double a, double at) => o + Offset(at * math.sin(a), -at * math.cos(a));
    final from = s._last[0] / SpanArcState._min, to = s._last[1] / SpanArcState._min;
    // the scale's last tick: the last whole step that has come
    final end = (w.now / SpanArcState._min / step).floor() * step;
    final fine = Paint()..strokeCap = StrokeCap.round;

    for (var i = 0; i < 2; i++) {
      final left = i == 0, mark = left ? -m : m, a0 = left ? -edge : gap, a1 = left ? -gap : edge, pos = s._c[i].value;
      final lo = ((pos + (a0 - mark) / rad) / step).ceil() - 1, hi = ((pos + (a1 - mark) / rad) / step).floor() + 1;
      for (var k = lo; k <= hi; k++) {
        final v = k * step;
        if (v > end) continue;
        final a = mark + (v - pos) * rad;
        if (a < a0 || a > a1) continue;
        // toward the side a scale fades as a dial does; toward the middle, where the two would meet, it fades out
        final out = ((left ? a - a0 : a1 - a) / softOut).clamp(0.0, 1.0), inn = ((left ? a1 - a : a - a0) / softIn).clamp(0.0, 1.0);
        final fade = math.min(.22 + .78 * out, inn);
        final t = DateTime.fromMillisecondsSinceEpoch(v * SpanArcState._min), big = t.minute == 0, mid = t.minute == 30;
        final inside = v >= from - .5 && v <= to + .5;
        fine
          ..color = (inside ? w.ink : w.ahead).withValues(alpha: (inside ? w.ink : w.ahead).a * fade)
          ..strokeWidth = inside ? 2 : (big ? 1.6 : 1.1);
        canvas.drawLine(pt(a, r), pt(a, r - (big ? 8 : (mid ? 6 : 4))), fine);
        if (big) {
          // bold when it is the time under the mark; one kept to its own minute (19:58) makes no hour bold
          final on = s._last[i] == v * SpanArcState._min;
          // the hours leave the middle before the ticks do, so two of them never stand side by side there
          final near = (((left ? a1 - a : a - a0) - .07) / .1).clamp(0.0, 1.0), fade0 = math.min(fade, near);
          if (fade0 <= 0) continue;
          _text(canvas, '${t.hour.toString().padLeft(2, '0')}:00', pt(a, r - 25), a, size: on ? 15 : 13, weight: on ? FontWeight.w700 : FontWeight.w500, color: w.ink.withValues(alpha: (on ? 1 : .6) * fade0));
          if (t.hour == 0) _text(canvas, w.day(v * SpanArcState._min), pt(a, r - 41), a, size: 10, weight: FontWeight.w500, color: w.ink.withValues(alpha: .5 * fade0));
        }
        // the end of the scale says why it ends, once the mark has left it
        if (!left && v == end && end - pos > step * 2) _text(canvas, w.nowWord, pt(a, r + 13), a, size: 10, weight: FontWeight.w600, color: w.ink.withValues(alpha: .62 * fade));
      }
      // the mark: a taller line with a small knob, as on the ruler
      canvas.drawLine(pt(mark, r + 12), pt(mark, r - 13), Paint()
        ..color = w.ink
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round);
      canvas.drawCircle(pt(mark, r + 12), 5, Paint()..color = w.ink);
    }
  }

  @override
  bool shouldRepaint(_SpanPainter o) => true;
}
