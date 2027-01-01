import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../native/haptics.dart';
import '../native/sounds.dart';
import 'theme.dart';

/// How a [Ruler] is drawn and moved.
enum RulerShape {
  /// The whole range lies on an arc and the mark moves along it (how long to fast). The part up to the mark is bold,
  /// with a soft wedge under it.
  arcRange,

  /// The mark stays at the top of the arc and the scale slides under it (a clock time, which goes round).
  arcSlide,

  /// A straight scale that slides under a mark in the middle (a weight).
  flat,
}

/// A scale you slide to choose a number (轻伴's setup, 0.278.0; Tengbo, 2026-12-20: "可以像一个scaler一样 滑动来调整时间",
/// and for its look the arc of Today in the team's Figma file: a wide circle whose top crosses the screen, fine ticks
/// with every fourth longer, bold where the value has passed and thin ahead, one taller mark at the value).
///
/// Values are whole steps from [min] to [max]; the owner says what a step is (an hour, a quarter of an hour, a 斤).
/// Each step ticks and taps like a wheel. With Reduce Motion nothing glides: the scale goes where the finger leaves it.
class Ruler extends StatefulWidget {
  final RulerShape shape;
  final int min, max, value;

  /// [RulerShape.arcSlide] only: the scale has no ends ([min] follows [max], as 23:45 is followed by 00:00).
  final bool loop;

  /// The values the mark may rest on (others are passed over), on the range arc and on a sliding arc with ends. Null:
  /// every step.
  final List<int>? allowed;

  /// A longer tick every [major] steps, and [sub] fine ticks drawn inside each step (only for looks).
  final int major, sub;

  /// The words under a tick, or null for none.
  final String? Function(int v) label;

  /// How far apart two steps are: points on the straight scale, degrees on the sliding arc.
  final double gap;

  /// [RulerShape.arcRange] only: small words under the two ends ("最短", "最长"), with the end's number below.
  final (String, String)? ends;
  final Color ink, ahead, mark;
  final ValueChanged<int> onChanged;
  final String semanticLabel;
  final String Function(int v) semanticValue;

  const Ruler({
    super.key,
    required this.shape,
    required this.min,
    required this.max,
    required this.value,
    required this.onChanged,
    required this.label,
    required this.ink,
    required this.ahead,
    required this.mark,
    required this.semanticLabel,
    required this.semanticValue,
    this.loop = false,
    this.allowed,
    this.major = 4,
    this.sub = 1,
    this.gap = 10,
    this.ends,
  });

  /// The height it takes: the arc dips at the sides, so it needs more room than the straight scale.
  static double heightOf(RulerShape s) => switch (s) { RulerShape.arcRange => 172, RulerShape.arcSlide => 150, RulerShape.flat => 96 };

  @override
  State<Ruler> createState() => RulerState();
}

class RulerState extends State<Ruler> with SingleTickerProviderStateMixin {
  /// Where the scale is, in steps (a fraction while it moves). On the range arc it is where the mark is drawn.
  late final AnimationController _c = AnimationController.unbounded(vsync: this, value: widget.value.toDouble());
  late int _last = widget.value;
  bool _held = false;
  double _width = 0;

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  int get _span => widget.max - widget.min + 1;
  bool get _range => widget.shape == RulerShape.arcRange;

  /// a sliding scale with ends whose owner names the values it may rest on (how long to fast: some hours are not open)
  bool get _gapped => !_range && !widget.loop && widget.allowed != null;

  /// For the tests: where the scale is now, in steps.
  @visibleForTesting
  double get pos => _c.value;

  @override
  void initState() {
    super.initState();
    _c.addListener(_moved);
  }

  @override
  void didUpdateWidget(Ruler oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == _last && oldWidget.min == widget.min && oldWidget.max == widget.max) return;
    // the owner changed the value (another unit, another answer): go there
    _last = widget.value.clamp(widget.min, widget.max);
    if (_held) return;
    final to = _near(_last);
    if (_still || !_range) {
      _c.value = to;
    } else {
      _c.animateTo(to, duration: const Duration(milliseconds: 180), curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  int _wrap(int v) => widget.loop ? widget.min + ((v - widget.min) % _span + _span) % _span : v.clamp(widget.min, widget.max);

  /// On a scale that goes round, the same value nearest to where the scale is now (so 23:45 to 00:00 is one step).
  double _near(int v) {
    if (!widget.loop) return v.toDouble();
    final here = _c.value, k = ((here - v) / _span).round();
    return (v + k * _span).toDouble();
  }

  void _moved() {
    if (_range) return; // the mark only follows there; the value is set by the finger
    final v = _gapped ? _nearestAllowed(_c.value) : _wrap(_c.value.round());
    if (v != _last) _set(v);
  }

  void _set(int v) {
    _last = v;
    Haptics.play('select');
    Sounds.play('tick');
    widget.onChanged(v);
  }

  // ---------- the arc's shape, shared with the painter ----------
  static double radiusOf(double w) => w * 336 / 393;
  static const double top = 26, side = 24;

  /// degrees between two steps on the range arc: the whole range between the side margins, never wider than 7°
  double _rangeDeg(double w) {
    final r = radiusOf(w), half = math.asin(((w / 2 - side - 6) / r).clamp(-1.0, 1.0)) * 180 / math.pi;
    return math.min(7.0, 2 * half / math.max(1, widget.max - widget.min));
  }

  int _nearestAllowed(double v) {
    final a = widget.allowed;
    if (a == null || a.isEmpty) return v.round().clamp(widget.min, widget.max);
    var best = a.first;
    for (final x in a) {
      if ((x - v).abs() < (best - v).abs()) best = x;
    }
    return best;
  }

  /// where a finger is on the range arc, in steps (a fraction between two values), never past an end
  double _rangePos(double x) {
    final w = _width, r = radiusOf(w), deg = _rangeDeg(w), mid = (widget.min + widget.max) / 2;
    final a = math.asin(((x - w / 2) / r).clamp(-1.0, 1.0)) * 180 / math.pi;
    return (mid + a / deg).clamp(widget.min.toDouble(), widget.max.toDouble());
  }

  /// the value under a finger on the range arc
  int _rangeAt(double x) => _nearestAllowed(_rangePos(x));

  /// The ruler's width, read again at every touch. A quick tap reaches the ruler first as a slide that did not happen
  /// (the cancel below), before the tap itself is told, so on the first touch nothing had measured it yet.
  void _measure() => _width = context.size?.width ?? _width;

  /// how many steps one point of sliding is (none while the ruler has no width yet)
  double get _perPx => widget.shape == RulerShape.flat ? 1 / widget.gap : (_width <= 0 ? 0 : (180 / math.pi) / radiusOf(_width) / widget.gap);

  void _down(double x) {
    _held = true;
    _c.stop();
    if (_range) _follow(x);
  }

  /// The mark goes to a value and rests there (a tap, a screen reader's step, the finger lifting).
  void _to(int v) {
    if (v != _last) _set(v);
    if (_still) {
      _c.value = v.toDouble();
    } else {
      _c.animateTo(v.toDouble(), duration: const Duration(milliseconds: 140), curve: Curves.easeOutCubic);
    }
  }

  /// On the range arc the mark is under the finger while it slides, like the scale of the other shapes, and the
  /// value is the open one nearest to it. It is set straight, never glided to: a glide started again on every move
  /// of the finger never got past its first frame, so the mark stood still until the finger stopped (Tengbo's
  /// phone, 2026-12-20: "这个动画实在是卡到不想用", the number changing while the mark waited at the end).
  void _follow(double x) {
    final v = _rangeAt(x);
    if (v != _last) _set(v);
    _c.value = _still ? v.toDouble() : _rangePos(x);
  }

  void _drag(DragUpdateDetails d) {
    if (_range) return _follow(d.localPosition.dx);
    var p = _c.value - d.delta.dx * _perPx;
    if (!widget.loop) {
      // past an end it gives a little, then comes back
      final lo = widget.min.toDouble(), hi = widget.max.toDouble();
      if (p < lo) p = lo - (lo - p) * .35;
      if (p > hi) p = hi + (p - hi) * .35;
    }
    _c.value = p;
  }

  void _up(double vx) {
    _held = false;
    _measure();
    // the range arc's mark comes to rest on the value it stands for
    if (_range) return _to(_last);
    // where the flick would carry it, then the nearest step
    var to = (_c.value - (_still ? 0 : vx * _perPx * .22)).roundToDouble();
    // Never glide to a place that is not a number. Before 0.324.2 a quick tap as the first touch did: the width was
    // still 0, a point of sliding was endless steps, and the scale ran off for good (the clock's arc was gone until
    // the page was opened again, the hours ran to the longest fast; Tengbo's friend, 2026-12-27: "她点了一下屏幕
    // 弧尺不见了").
    if (!to.isFinite) return;
    if (!widget.loop) to = to.clamp(widget.min.toDouble(), widget.max.toDouble());
    if (_gapped) to = _nearestAllowed(to).toDouble();
    if (_still) {
      _c.value = to;
      return;
    }
    final far = (to - _c.value).abs();
    _c.animateTo(to, duration: Duration(milliseconds: (220 + 38 * math.sqrt(far) * 4).clamp(220, 900).round()), curve: Curves.easeOutCubic);
  }

  /// the value one step up or down from where it is (the same value at an end)
  int _beside(int by) {
    if (_range || _gapped) {
      final a = widget.allowed ?? [for (var v = widget.min; v <= widget.max; v++) v], i = a.indexOf(_last) + by;
      return i >= 0 && i < a.length ? a[i] : _last;
    }
    return _wrap(_last + by);
  }

  void _step(int by) {
    final v = _beside(by);
    if (_range) return _to(v);
    final to = _near(v);
    if (_still) {
      _c.value = to;
    } else {
      _c.animateTo(to, duration: const Duration(milliseconds: 160), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget, h = Ruler.heightOf(w.shape);
    return Semantics(
      slider: true,
      label: w.semanticLabel,
      value: w.semanticValue(_last),
      increasedValue: w.semanticValue(_beside(1)),
      decreasedValue: w.semanticValue(_beside(-1)),
      onIncrease: () => _step(1),
      onDecrease: () => _step(-1),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => _measure(),
        onTapUp: (d) {
          _measure();
          if (_range) {
            _to(_rangeAt(d.localPosition.dx));
          } else {
            // a tap beside the mark moves one step that way
            final mid = _width / 2;
            if ((d.localPosition.dx - mid).abs() > 22) _step(d.localPosition.dx > mid ? 1 : -1);
          }
        },
        onHorizontalDragStart: (d) {
          _measure();
          _down(d.localPosition.dx);
        },
        onHorizontalDragUpdate: _drag,
        onHorizontalDragEnd: (d) => _up(d.primaryVelocity ?? 0),
        onHorizontalDragCancel: () => _up(0),
        child: SizedBox(
          height: h,
          width: double.infinity,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _RulerPainter(this, _c, scale: MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3)),
            ),
          ),
        ),
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  final RulerState s;
  final Animation<double> at;
  final double scale;
  _RulerPainter(this.s, this.at, {required this.scale}) : super(repaint: at);

  Ruler get w => s.widget;

  void _text(Canvas c, String t, Offset centre, {required double size, required FontWeight weight, required Color color, double angle = 0, TextAlign align = TextAlign.center, double space = 0}) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(fontFamily: kFont, fontSize: size * scale, fontWeight: weight, color: color, height: 1.1, letterSpacing: space, fontFeatures: const [ui.FontFeature.tabularFigures()])),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = align == TextAlign.left ? 0.0 : (align == TextAlign.right ? -tp.width : -tp.width / 2);
    if (angle == 0) {
      tp.paint(c, centre + Offset(dx, -tp.height / 2));
    } else {
      c.save();
      c.translate(centre.dx, centre.dy);
      c.rotate(angle);
      tp.paint(c, Offset(dx, -tp.height / 2));
      c.restore();
    }
    tp.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (w.shape == RulerShape.flat) return _flat(canvas, size);
    final r = RulerState.radiusOf(size.width), o = Offset(size.width / 2, RulerState.top + r), pos = at.value;
    final range = w.shape == RulerShape.arcRange;
    final deg = range ? s._rangeDeg(size.width) : w.gap, mid = (w.min + w.max) / 2;
    // a step's angle from straight up, in radians
    double ang(double v) => (range ? (v - mid) : (v - pos)) * deg * math.pi / 180;
    Offset pt(double a, double rad) => o + Offset(rad * math.sin(a), -rad * math.cos(a));
    final edge = math.asin((size.width / 2 / r).clamp(-1.0, 1.0));

    if (range) {
      // the soft wedge under the part that has passed
      final a0 = ang(w.min.toDouble()), a1 = ang(pos);
      if (a1 > a0 + .001) {
        final path = Path()..moveTo(o.dx, o.dy);
        const n = 28;
        for (var i = 0; i <= n; i++) {
          path.lineTo(pt(a0 + (a1 - a0) * i / n, r).dx, pt(a0 + (a1 - a0) * i / n, r).dy);
        }
        path.close();
        final y0 = RulerState.top;
        canvas.drawPath(
          path,
          Paint()..shader = ui.Gradient.linear(Offset(0, y0), Offset(0, y0 + 104), [w.ink.withValues(alpha: .11), w.ink.withValues(alpha: 0)]),
        );
      }
    }

    final fine = Paint()..strokeCap = StrokeCap.round;
    final sub = math.max(1, w.sub);
    final lo = range ? w.min * sub : ((pos - edge * 180 / math.pi / deg - 1) * sub).floor();
    final hi = range ? w.max * sub : ((pos + edge * 180 / math.pi / deg + 1) * sub).ceil();
    for (var i = lo; i <= hi; i++) {
      final v = i / sub;
      if (!range && !w.loop && (v < w.min || v > w.max)) continue;
      final a = ang(v);
      if (a.abs() > edge + .02) continue;
      final whole = i % sub == 0, step = whole ? i ~/ sub : 0;
      // an hour that is not open is drawn as a fine tick, with no number: the scale passes over it
      final open = range || !whole || w.allowed == null || w.allowed!.contains(step);
      final big = whole && open && (sub > 1 || step % w.major == 0);
      // toward the sides the sliding scale fades, as a dial does
      final fade = range ? 1.0 : (1 - (a.abs() / edge).clamp(0.0, 1.0) * .78);
      final passed = range && v <= pos + .001;
      fine
        ..color = (passed || (!range && big) ? w.ink : w.ahead).withValues(alpha: fade * (range || big ? 1 : .8))
        ..strokeWidth = passed ? 2 : (big && !range ? 1.6 : 1.1);
      canvas.drawLine(pt(a, r), pt(a, r - (big ? 8 : 4)), fine);
      if (whole) {
        final v0 = w.loop ? s._wrap(step) : step, t = w.label(v0);
        if (t != null) {
          final on = range ? v0 == s._last : (v - pos).abs() < .5;
          _text(canvas, t, pt(a, r - 25), size: on ? 15 : 13, weight: on ? FontWeight.w700 : FontWeight.w500, color: w.ink.withValues(alpha: (on ? 1 : .6) * fade), angle: a);
        }
      }
    }

    // the mark: a taller line with a small knob, at the value
    final am = range ? ang(pos) : 0.0;
    canvas.drawLine(pt(am, r + 12), pt(am, r - 13), Paint()
      ..color = w.mark
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round);
    canvas.drawCircle(pt(am, r + 12), 5, Paint()..color = w.mark);

    final e = w.ends;
    if (range && e != null) {
      final y = RulerState.top + (r - math.sqrt(r * r - math.pow(size.width / 2 - RulerState.side, 2))) + 44;
      for (final (i, t) in [e.$1, e.$2].indexed) {
        final x = i == 0 ? RulerState.side : size.width - RulerState.side, al = i == 0 ? TextAlign.left : TextAlign.right;
        _text(canvas, t, Offset(x, y), size: 11, weight: FontWeight.w600, color: w.ink.withValues(alpha: .62), align: al, space: .8);
        _text(canvas, '${i == 0 ? w.min : w.max}', Offset(x, y + 19), size: 19, weight: FontWeight.w700, color: w.ink, align: al);
      }
    }
  }

  void _flat(Canvas canvas, Size size) {
    final pos = at.value, mid = size.width / 2, g = w.gap;
    const y0 = 20.0;
    final p = Paint()..strokeCap = StrokeCap.round;
    final lo = math.max(w.min, (pos - mid / g - 1).floor()), hi = math.min(w.max, (pos + mid / g + 1).ceil());
    for (var v = lo; v <= hi; v++) {
      // ticks thin out toward the sides; a number goes before the edge of the screen can cut it
      final x = mid + (v - pos) * g, far = ((x - mid).abs() / mid).clamp(0.0, 1.0), fade = 1 - far * far * .85, word = ((1 - far) / .22).clamp(0.0, 1.0);
      final big = v % w.major == 0, on = (v - pos).abs() < .5;
      p
        ..color = (big ? w.ink : w.ahead).withValues(alpha: fade)
        ..strokeWidth = big ? 1.6 : 1.1;
      canvas.drawLine(Offset(x, y0), Offset(x, y0 + (big ? 22 : 12)), p);
      final t = w.label(v);
      if (t != null && word > 0) _text(canvas, t, Offset(x, y0 + 44), size: on ? 15 : 13, weight: on ? FontWeight.w700 : FontWeight.w500, color: w.ink.withValues(alpha: (on ? 1 : .6) * fade * word));
    }
    canvas.drawLine(Offset(mid, y0 - 12), Offset(mid, y0 + 30), Paint()
      ..color = w.mark
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round);
    canvas.drawCircle(Offset(mid, y0 - 12), 5, Paint()..color = w.mark);
  }

  @override
  bool shouldRepaint(_RulerPainter o) => true;
}
