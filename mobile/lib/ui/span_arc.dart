import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/widgets.dart';

import '../core/now.dart';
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
/// [SpanArc.one] is the same scale once, its mark at the top of the arc, for a fast that still runs: only its start can
/// be moved ("When did you start?", 0.328.0; Tengbo, 2026-12-28, of its wheel: "还有这个也是一样的").
///
/// A step is one minute (it was five in 0.327.0; Tengbo, the same message: "为啥弧度都是每五分钟一度 这不合理 有很多时候
/// 我是20:39 断食 这个我就选不了了"), and the minutes stand far enough apart for a finger to stop on one. So that hours
/// are not a long way off, a flick runs on as far as a list does on an iPhone: one good flick is about three hours. A
/// time that is not touched keeps its own second. The scale ticks and taps like the ruler, at most every 40 ms, so a
/// flick over hours stays a soft patter. With Reduce Motion nothing glides: a flick is there at once.
class SpanArc extends StatefulWidget {
  /// The two times and the moment the scale ends at, in milliseconds.
  final int start, now;

  /// null: the stretch still runs, so there is only its start to slide ([SpanArc.one]).
  final int? end;

  /// How long the stretch may be at most, in milliseconds: the start goes no further back from the end than this.
  final int longest;
  final ValueChanged<int> onStart;
  final ValueChanged<int>? onEnd;
  final Color ink, ahead;

  /// The small word under a midnight's tick ("Today"), and the one over the scale's last tick ("Now").
  final String Function(int ms) day;
  final String nowWord;

  /// For a screen reader: what each half is, how a time is said, and the two longer steps ("One hour earlier", "One
  /// hour later"), because a minute at a time is a long way to an hour.
  final String startLabel, endLabel;
  final String Function(int ms) say;
  final (String, String) hourWords;

  /// What stands under the middle of the arc (how long the stretch is).
  final Widget child;

  const SpanArc({
    super.key,
    required this.start,
    required int this.end,
    required this.now,
    required this.longest,
    required this.onStart,
    required ValueChanged<int> this.onEnd,
    required this.ink,
    required this.ahead,
    required this.day,
    required this.nowWord,
    required this.startLabel,
    required this.endLabel,
    required this.say,
    required this.hourWords,
    required this.child,
  });

  const SpanArc.one({
    super.key,
    required this.start,
    required this.now,
    required this.longest,
    required this.onStart,
    required this.ink,
    required this.ahead,
    required this.day,
    required this.nowWord,
    required this.startLabel,
    required this.say,
    required this.hourWords,
    required this.child,
  })  : end = null,
        onEnd = null,
        endLabel = '';

  /// The height it takes, and where the middle of [child] stands in it.
  static const double height = 170, childAt = 131;

  /// A step, in minutes; and how far apart two minutes are on the arc, in degrees (nearly 5 points on a phone).
  static const int step = 1;
  static const double deg = .8;

  /// How far a flick carries a scale, in seconds at the finger's speed: what a list on an iPhone does (about .5).
  static const double carry = .45;

  /// Where the two marks stand, as a share of the width from the middle (a quarter: the middle of each half).
  static const double markAt = .25;

  @override
  State<SpanArc> createState() => SpanArcState();
}

class SpanArcState extends State<SpanArc> with TickerProviderStateMixin {
  static const int _min = 60000;

  /// Where each scale is, in minutes since 1970 (a fraction while it moves): the time under its mark.
  late final List<AnimationController> _c = [for (final v in _given) AnimationController.unbounded(vsync: this, value: _at(v))];
  late final List<int> _last = [..._given];

  List<int> get _given => [widget.start, if (widget.end != null) widget.end!];

  /// false: one scale, for a stretch that still runs
  bool get _two => widget.end != null;

  /// where a time stands on the scale: on its minute, as the clock over it says, whatever its seconds are
  static double _at(int ms) => (ms / _min).floorToDouble();
  int? _held;
  int _felt = 0; // when the last tick was felt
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
    for (var i = 0; i < _c.length; i++) {
      _c[i].addListener(() => _moved(i));
    }
  }

  @override
  void didUpdateWidget(SpanArc oldWidget) {
    super.didUpdateWidget(oldWidget);
    // the owner changed a time (not this arc): go there
    _taking = true;
    for (final (i, v) in _given.indexed) {
      if (v == _last[i]) continue;
      _last[i] = v;
      if (_held != i) _c[i].value = _at(v);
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
  /// a minute before the end (or, while it still runs, now), the end a minute after the start and never after now
  (double, double) _range(int i) {
    final now = _at(widget.now), long = widget.longest / _min;
    if (!_two) return ((widget.now / _min - long).ceilToDouble(), now);
    return i == 0 ? ((_last[1] / _min - long).ceilToDouble(), _at(_last[1]) - SpanArc.step) : ((_last[0] / _min).ceilToDouble() + SpanArc.step, now);
  }

  /// The minute nearest to [v] that the scale may rest on; where there is none (a stretch that began under a minute
  /// before now), where it stands.
  double _snap(int i, double v) {
    final (lo, hi) = _range(i);
    return lo > hi ? _at(_last[i]) : v.roundToDouble().clamp(lo, hi);
  }

  void _moved(int i) {
    if (_taking) return;
    final v = _snap(i, _c[i].value);
    if (v == _at(_last[i])) return;
    _last[i] = (v * _min).round();
    final t = Now.ms();
    if ((t - _felt).abs() >= 40) {
      _felt = t;
      Haptics.play('select');
      Sounds.play('tick');
    }
    (i == 0 ? widget.onStart : widget.onEnd!)(_last[i]);
  }

  // ---------- the arc's shape, shared with the painter ----------
  static double edgeOf(double w) => math.asin((w / 2 / RulerState.radiusOf(w)).clamp(-1.0, 1.0));
  static double markOf(double w) => math.asin((w * SpanArc.markAt / RulerState.radiusOf(w)).clamp(-1.0, 1.0));

  void _measure() => _width = context.size?.width ?? _width;

  /// how many minutes one point of sliding is (none while it has no width yet)
  double get _perPx => _width <= 0 ? 0 : (180 / math.pi) / RulerState.radiusOf(_width) / SpanArc.deg;

  int _half(double x) => !_two || x < _width / 2 ? 0 : 1;

  /// where a scale's mark stands, in points from the left
  double _mark(int i) => _two ? _width / 2 + (i == 0 ? -1 : 1) * _width * SpanArc.markAt : _width / 2;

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
    // where the flick would carry it, then the nearest minute. The glide begins at the finger's own speed (its curve is
    // three times as fast at the start as on average), so nothing jumps when the finger lifts.
    final to = _snap(i, _c[i].value - vx * _perPx * SpanArc.carry);
    if (!to.isFinite) return;
    final far = _perPx <= 0 ? 0 : (to - _c[i].value).abs() / _perPx;
    _glide(i, to, vx == 0 ? 220 : (3000 * far / vx.abs()).clamp(220, 1500).round());
  }

  void _glide(int i, double to, int ms) {
    if (_still) {
      _c[i].value = to;
      return;
    }
    _c[i].animateTo(to, duration: Duration(milliseconds: ms), curve: Curves.easeOutCubic);
  }

  /// So many minutes earlier or later (a tap beside a mark, a screen reader's step).
  void _step(int i, int by) => _glide(i, _snap(i, _snap(i, _c[i].value) + by), by.abs() > 1 ? 400 : 160);

  /// The time one step from where a scale rests, for a screen reader.
  int _beside(int i, int by) => (_snap(i, _at(_last[i]) + by) * _min).round();

  @override
  Widget build(BuildContext context) {
    final w = widget;
    Widget half(int i) => Expanded(
          child: Semantics(
            container: true,
            slider: true,
            label: i == 0 ? w.startLabel : w.endLabel,
            value: w.say(_last[i]),
            increasedValue: w.say(_beside(i, 1)),
            decreasedValue: w.say(_beside(i, -1)),
            onIncrease: () => _step(i, 1),
            onDecrease: () => _step(i, -1),
            customSemanticsActions: {
              CustomSemanticsAction(label: w.hourWords.$1): () => _step(i, -60),
              CustomSemanticsAction(label: w.hourWords.$2): () => _step(i, 60),
            },
            child: const SizedBox.expand(),
          ),
        );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (d) => _measure(),
      onTapUp: (d) {
        _measure();
        // a tap beside a mark moves its scale one step that way
        final x = d.localPosition.dx, i = _half(x), mark = _mark(i);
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
          Positioned.fill(child: Row(children: [for (var i = 0; i < _c.length; i++) half(i)])),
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

  static String _pad(int n) => n.toString().padLeft(2, '0');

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
    const gap = .035, softOut = .2, softIn = .15;
    final r = RulerState.radiusOf(size.width), o = Offset(size.width / 2, RulerState.top + r), two = s._two;
    final edge = SpanArcState.edgeOf(size.width), m = SpanArcState.markOf(size.width), rad = SpanArc.deg * math.pi / 180;
    Offset pt(double a, double at) => o + Offset(at * math.sin(a), -at * math.cos(a));
    // the scale's last tick is the minute it is now; a stretch that still runs is bold to there
    final end = SpanArcState._at(w.now).round();
    final from = SpanArcState._at(s._last[0]), to = two ? SpanArcState._at(s._last[1]) : end;
    final fine = Paint()..strokeCap = StrokeCap.round;

    for (var i = 0; i < s._c.length; i++) {
      final left = i == 0, mark = !two ? 0.0 : (left ? -m : m), pos = s._c[i].value;
      final a0 = two && !left ? gap : -edge, a1 = two && left ? -gap : edge;
      final lo = (pos + (a0 - mark) / rad).floor(), hi = math.min((pos + (a1 - mark) / rad).ceil(), end);
      for (var v = lo; v <= hi; v++) {
        final a = mark + (v - pos) * rad;
        if (a < a0 || a > a1) continue;
        // toward a side a scale fades as a dial does; toward the middle, where the two would meet, it fades out
        final inner = !two ? 1.0 : (left ? a1 - a : a - a0), outer = !two ? edge - a.abs() : (left ? a - a0 : a1 - a);
        final fade = math.min(.22 + .78 * (outer / softOut).clamp(0.0, 1.0), (inner / softIn).clamp(0.0, 1.0));
        final t = DateTime.fromMillisecondsSinceEpoch(v * SpanArcState._min), hour = t.minute == 0, ten = t.minute % 10 == 0, five = t.minute % 5 == 0;
        final inside = v >= from && v <= to;
        fine
          ..color = (inside ? w.ink : w.ahead).withValues(alpha: (inside ? w.ink : w.ahead).a * fade)
          ..strokeWidth = inside ? 1.8 : (ten ? 1.5 : 1.1);
        canvas.drawLine(pt(a, r), pt(a, r - (hour ? 10 : (ten ? 8 : (five ? 6 : 4)))), fine);
        if (ten) {
          // bold when it is the minute under the mark
          final on = v == SpanArcState._at(s._last[i]);
          // the times leave the middle before the ticks do, so two of them never stand side by side there
          final fade0 = two ? math.min(fade, ((inner - .07) / .1).clamp(0.0, 1.0)) : fade;
          if (fade0 <= 0) continue;
          _text(canvas, '${_pad(t.hour)}:${_pad(t.minute)}', pt(a, r - 25), a, size: on ? 15 : 13, weight: on ? FontWeight.w700 : FontWeight.w500, color: w.ink.withValues(alpha: (on ? 1 : (hour ? .8 : .55)) * fade0));
          if (hour && t.hour == 0) _text(canvas, w.day(v * SpanArcState._min), pt(a, r - 41), a, size: 10, weight: FontWeight.w500, color: w.ink.withValues(alpha: .5 * fade0));
        }
        // the end of the scale says why it ends, once the mark has left it
        if (v == end && (two ? !left : true) && end - pos > 3) _text(canvas, w.nowWord, pt(a, r + 13), a, size: 10, weight: FontWeight.w600, color: w.ink.withValues(alpha: .62 * fade));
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
