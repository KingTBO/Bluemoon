// The small window behind the pill 「已断食 9 小时」 (0.334.0; "Fasted 9 h" in Bluemoon since 0.340.0). Tengbo, 2026-12-28, of the sheet 月亮和太阳 that a tap on
// the pill had opened: "打开之后现在是日落的日出的时间其实不是很对 … 它就更不是要弹出来，它就一个窗口，就告诉你是这样子", and he left the
// form of it to us. So the pill opens where it stands into a small card that says the same fast a little closer: how
// long, to the minute, and how much of her goal that is. Not the goal's hours ("就因为大家都知道嘛": the plan's pill beside it has
// them), not the sky's name, nothing to count down. A tap anywhere closes it. It opens only by her own tap.
//
// Pill and window are one pane of glass (0.334.1): Tengbo, 2026-12-29, of the first build, whose edge was cut over a
// finished window: "这个小窗口 的动画效果看着有点卡卡的 尤其是从大窗口退回到小窗口的时候" (it stood still for most of the way back and then
// was gone at once). So everything the pill shows has its place in the window: the pane grows from the pill's shape to
// its own, "已断食 9 小时" is the same words all the way, the small moon turns into the ring, and only the minutes and the
// second line come and go. With no way to go it is the pill, to the point, so there is no step at either end.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../core/edition.dart';
import 'l10n.dart';
import 'qb_light.dart';
import 'sky.dart';
import 'today_parts.dart';

/// What the window says: 「已断食 9 小时 24 分」 over 「已完成 58%」 (「已达成」 from the goal on), and how full its ring is.
/// [head] is the part of [top] that the pill says too, 「已断食 9 小时」.
typedef Fasted = ({String head, String top, String sub, double p});

/// The pill as it stands on the screen: its shape, and in it the small moon and the words.
typedef FastedPill = ({Rect pane, Rect glyph, Rect words});

/// Opens the window out of the pill at [from], no wider than up to [right]; [glyph] is the pill's small moon or sun.
/// [type] is the page's own text style, so the words are the same letters in both.
/// [read] is asked again while it is open; when it has nothing more to say (the fast ended) the window closes. [gone] is
/// called in the very frame in which the window has become the pill again, so the pill can take its place.
void showFasted(BuildContext context, {required FastedPill from, required double right, required SkyTheme c, required Widget glyph, required TextStyle type, required Fasted? Function() read, required VoidCallback gone}) {
  final reduce = MediaQuery.of(context).disableAnimations;
  final route = _FastedRoute(reduce: reduce, zh: isChina || Lang.of(context), page: (a) => _FastedWindow(a: a, from: from, right: right, c: c, glyph: glyph, type: type, read: read, reduce: reduce));
  Navigator.of(context, rootNavigator: true).push(route);
  var told = false;
  void tell() {
    if (!told) gone();
    told = true;
  }

  route.animation?.addStatusListener((s) {
    if (s == AnimationStatus.dismissed) tell();
  });
  route.completed.then((_) => tell()); // taken away without its way back
}

/// Out and back on a spring without a bounce, which starts from where the window is and how fast it moves: a tap while it
/// still opens turns it round without a jolt. With Reduce Motion it only fades.
class _FastedRoute extends RawDialogRoute<void> {
  final bool reduce;
  _FastedRoute({required this.reduce, required bool zh, required Widget Function(Animation<double> a) page})
      : super(
          barrierDismissible: true,
          barrierLabel: zh ? '关闭' : 'Close',
          barrierColor: const Color(0x00000000),
          transitionDuration: Duration(milliseconds: reduce ? 160 : 400),
          transitionBuilder: (context, a, b, child) => child,
          pageBuilder: (context, a, b) => page(a),
        );

  @override
  Simulation? createSimulation({required bool forward}) {
    if (reduce) return null;
    // Apple's own numbers for a thing that changes its place: no overshoot, about .35 s out and a little less back
    final spring = SpringDescription.withDurationAndBounce(duration: Duration(milliseconds: forward ? 360 : 300));
    return SpringSimulation(spring, controller!.value, forward ? 1 : 0, controller!.velocity, tolerance: const Tolerance(distance: .002, velocity: .03), snapToEnd: true);
  }
}

class _FastedWindow extends StatefulWidget {
  final Animation<double> a;
  final FastedPill from;
  final double right;
  final SkyTheme c;
  final Widget glyph;
  final TextStyle type;
  final Fasted? Function() read;
  final bool reduce;
  const _FastedWindow({required this.a, required this.from, required this.right, required this.c, required this.glyph, required this.type, required this.read, required this.reduce});
  @override
  State<_FastedWindow> createState() => _FastedWindowState();
}

class _FastedWindowState extends State<_FastedWindow> {
  late Fasted _say = widget.read()!;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      final n = widget.read();
      if (n == null) {
        _close();
      } else if (n != _say) {
        setState(() => _say = n);
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _close() {
    _tick?.cancel();
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => DefaultTextStyle(
        style: widget.type,
        child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: Builder(builder: _pane)),
      );

  Widget _pane(BuildContext context) {
    final c = widget.c, from = widget.from;
    final head = _say.top.startsWith(_say.head) ? _say.head : _say.top, rest = _say.top.substring(head.length);
    // the pill's own letters at 17 instead of 15 points, the space between them grown alike
    final big = TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.ink, height: 1.2, letterSpacing: (widget.type.letterSpacing ?? 0) * 17 / 15, fontFeatures: const [FontFeature.tabularFigures()]);
    final small = TextStyle(fontSize: 14, color: c.ink2, height: 1.25, fontFeatures: const [FontFeature.tabularFigures()]);
    Size of(String t, TextStyle s) {
      var style = DefaultTextStyle.of(context).style.merge(s);
      if (MediaQuery.boldTextOf(context)) style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
      final p = TextPainter(text: TextSpan(text: t, style: style), textDirection: TextDirection.ltr, textScaler: MediaQuery.textScalerOf(context), maxLines: 1)..layout();
      final size = p.size;
      p.dispose();
      return size;
    }

    final h = of(head, big), r = of(rest, big), u = of(_say.sub, small);
    final spot = _Spot(words: Size(math.max(h.width + r.width, u.width), h.height + _Spot.gap + u.height));
    // on a narrow phone, or with large text, all of it a little smaller rather than cut
    spot.fit(math.min(widget.right, MediaQuery.sizeOf(context).width - 16) - from.pane.left);

    // a pane a little firmer than the pill's, for the moon's edge and a star may lie behind it
    // (the season's night has a white pane on dark ink, which would turn grey with more of it)
    final pale = c.dark && c.glass.computeLuminance() > .5;
    final face = c.glass.withValues(alpha: math.min(1, c.glass.a + (pale ? .07 : .22)));
    final still = widget.reduce ? const AlwaysStoppedAnimation(1.0) : widget.a;
    final inside = Flow.unwrapped(
      delegate: _Move(still, from, spot),
      children: [
        RepaintBoundary(child: widget.glyph),
        RepaintBoundary(child: CustomPaint(key: const ValueKey('fastedRing'), size: const Size.square(_Spot.ring), painter: FastedRing(_say.p.clamp(0.0, 1.0), c.ink))),
        RepaintBoundary(child: Text(head, key: const ValueKey('fastedTop'), maxLines: 1, style: big)),
        RepaintBoundary(child: Text(rest, key: const ValueKey('fastedRest'), maxLines: 1, style: big)),
        RepaintBoundary(child: Text(_say.sub, key: const ValueKey('fastedSub'), maxLines: 1, style: small)),
      ],
    );
    return Stack(children: [
      Positioned(
        left: from.pane.left,
        top: from.pane.top,
        child: Semantics(
          container: true,
          liveRegion: true,
          label: '${_say.top}${isChina || Lang.of(context) ? '，' : ', '}${_say.sub}',
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('fastedWindow'),
            behavior: HitTestBehavior.opaque,
            onTap: _close,
            child: AnimatedBuilder(
              animation: widget.a,
              builder: (context, child) {
                final k = still.value, radius = ui.lerpDouble(from.pane.height / 2, 24, k)!;
                final pane = QbLift(
                  c: c,
                  kind: QbLiftKind.pill,
                  radius: radius,
                  child: Glass(
                    color: Color.lerp(c.glass, face, k)!,
                    radius: BorderRadius.circular(radius),
                    child: SizedBox.fromSize(size: Size.lerp(from.pane.size, spot.size, k), child: child),
                  ),
                );
                return widget.reduce ? Opacity(opacity: widget.a.value.clamp(0.0, 1.0), child: pane) : pane;
              },
              child: inside,
            ),
          ),
        ),
      ),
    ]);
  }
}

/// Where the ring and the words stand in the open window.
class _Spot {
  static const ring = 38.0, gap = 2.0, pad = 14.0, end = 18.0, between = 12.0;
  final Size words;
  double s = 1;
  _Spot({required this.words});

  double get _tall => math.max(ring, words.height);
  void fit(double wide) => s = ((wide - pad - end) / (ring + between + words.width)).clamp(.1, 1.0);
  Size get size => Size(pad + (ring + between + words.width) * s + end, pad * 2 + _tall * s);
  Rect get ringAt => Rect.fromLTWH(pad, pad + (_tall - ring) / 2 * s, ring * s, ring * s);
  Offset get wordsAt => Offset(pad + (ring + between) * s, pad + (_tall - words.height) / 2 * s);

  @override
  bool operator ==(Object other) => other is _Spot && other.words == words && other.s == s;
  @override
  int get hashCode => Object.hash(words, s);
}

/// Every part on its way between the pill (0) and the window (1). Nothing is laid out again on the way, only moved.
class _Move extends FlowDelegate {
  final Animation<double> k;
  final FastedPill from;
  final _Spot to;
  _Move(this.k, this.from, this.to) : super(repaint: k);

  @override
  Size getSize(BoxConstraints constraints) => constraints.biggest;
  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) => const BoxConstraints();

  /// 0 before [a], 1 after [b], soft between.
  static double _ease(double v, double a, double b) {
    final t = ((v - a) / (b - a)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  @override
  void paintChildren(FlowPaintingContext context) {
    final v = k.value.clamp(0.0, 1.0), at = from.pane.topLeft;
    final glyph0 = context.getChildSize(0)!, head = context.getChildSize(2)!;
    void put(int i, Offset o, double s, double opacity) {
      if (opacity > 0) context.paintChild(i, transform: Matrix4.translationValues(o.dx, o.dy, 0)..scaleByDouble(s, s, 1, 1), opacity: opacity);
    }

    final disc = Rect.lerp(from.glyph.shift(-at), to.ringAt, v)!;
    put(0, disc.topLeft, disc.width / glyph0.width, 1 - _ease(v, .05, .5));
    put(1, disc.topLeft, disc.width / _Spot.ring, _ease(v, .2, .75));

    final s0 = from.words.width / head.width;
    final o = Offset.lerp(from.words.centerLeft - at - Offset(0, head.height * s0 / 2), to.wordsAt, v)!, s = ui.lerpDouble(s0, to.s, v)!;
    put(2, o, s, 1);
    put(3, o + Offset(head.width * s, 0), s, _ease(v, .35, .85));
    put(4, o + Offset(0, (head.height + _Spot.gap) * s), s, _ease(v, .4, .9));
  }

  @override
  bool shouldRepaint(_Move o) => o.k != k || o.from != from || o.to != to;
}

/// A ring that fills as the fast goes on.
class FastedRing extends CustomPainter {
  final double p;
  final Color ink;
  FastedRing(this.p, this.ink);
  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero), r = size.width / 2 - 2.25;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(o, r, pen..color = ink.withValues(alpha: .2));
    if (p >= .999) {
      canvas.drawCircle(o, r, pen..color = ink);
    } else if (p > .004) {
      canvas.drawArc(Rect.fromCircle(center: o, radius: r), -math.pi / 2, 2 * math.pi * p, false, pen..color = ink);
    }
  }

  @override
  bool shouldRepaint(FastedRing o) => o.p != p || o.ink != ink;
}
