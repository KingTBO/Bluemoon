// The small window behind 轻伴's pill 「已断食 9 小时」 (0.334.0). Tengbo, 2026-12-28, of the sheet 月亮和太阳 that a tap on
// the pill had opened: "打开之后现在是日落的日出的时间其实不是很对 … 它就更不是要弹出来，它就一个窗口，就告诉你是这样子", and he left the
// form of it to us. So the pill opens where it stands into a small card that says the same fast a little closer: how
// long, to the minute, and how much of her goal that is. Not the goal's hours ("就因为大家都知道嘛": the plan's pill beside it has
// them), not the sky's name, nothing to count down. A tap anywhere closes it. It opens only by her own tap.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:flutter/widgets.dart';

import 'qb_light.dart';
import 'sky.dart';
import 'today_parts.dart';

/// What the window says: 「已断食 9 小时 24 分」 over 「已完成 58%」 (「已达成」 from the goal on), and how full its ring is.
typedef Fasted = ({String top, String sub, double p});

/// Opens the window over the pill at [from] (on the screen), no wider than up to [right]. [read] is asked again while
/// it is open; when it has nothing more to say (the fast ended) the window closes. The answer comes once it is gone.
Future<void> showFasted(BuildContext context, {required Rect from, required double right, required SkyTheme c, required Fasted? Function() read}) {
  final reduce = MediaQuery.of(context).disableAnimations;
  final route = RawDialogRoute<void>(
    barrierDismissible: true,
    barrierLabel: '关闭',
    barrierColor: const Color(0x00000000),
    transitionDuration: Duration(milliseconds: reduce ? 160 : 360),
    transitionBuilder: (context, a, b, child) => child,
    pageBuilder: (context, a, b) => _FastedWindow(a: a, from: from, right: right, c: c, read: read, reduce: reduce),
  );
  Navigator.of(context, rootNavigator: true).push(route);
  return route.completed;
}

class _FastedWindow extends StatefulWidget {
  final Animation<double> a;
  final Rect from;
  final double right;
  final SkyTheme c;
  final Fasted? Function() read;
  final bool reduce;
  const _FastedWindow({required this.a, required this.from, required this.right, required this.c, required this.read, required this.reduce});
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
  Widget build(BuildContext context) {
    final c = widget.c, from = widget.from;
    final text = MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          CustomPaint(key: const ValueKey('fastedRing'), size: const Size.square(38), painter: FastedRing(_say.p.clamp(0.0, 1.0), c.ink)),
          const SizedBox(width: 12),
          Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_say.top, key: const ValueKey('fastedTop'), maxLines: 1, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.ink, height: 1.25, letterSpacing: -.1, fontFeatures: const [FontFeature.tabularFigures()])),
            const SizedBox(height: 2),
            Text(_say.sub, key: const ValueKey('fastedSub'), maxLines: 1, style: TextStyle(fontSize: 14, color: c.ink2, height: 1.25, fontFeatures: const [FontFeature.tabularFigures()])),
          ]),
        ]),
      ),
    );
    // a pane a little firmer than the pill's, for the moon's edge and a star may lie behind it
    // (the season's night has a white pane on dark ink, which would turn grey with more of it)
    final pale = c.dark && c.glass.computeLuminance() > .5;
    final face = c.glass.withValues(alpha: math.min(1, c.glass.a + (pale ? .07 : .22)));
    return Stack(children: [
      CustomSingleChildLayout(
        delegate: _At(from.topLeft, widget.right),
        child: AnimatedBuilder(
          animation: widget.a,
          builder: (context, child) {
            final k = widget.reduce ? 1.0 : const Cubic(.2, 1, .3, 1).transform(widget.a.value);
            return Opacity(
              opacity: (widget.a.value * (widget.reduce ? 1 : 3)).clamp(0.0, 1.0),
              child: _Grow(k: k, from: from.size, child: child!),
            );
          },
          child: Semantics(
            container: true,
            liveRegion: true,
            label: '${_say.top}，${_say.sub}',
            excludeSemantics: true,
            child: GestureDetector(
              key: const ValueKey('fastedWindow'),
              behavior: HitTestBehavior.opaque,
              onTap: _close,
              child: QbLift(
                c: c,
                kind: QbLiftKind.pill,
                radius: 24,
                child: Glass(
                  color: face,
                  radius: BorderRadius.circular(24),
                  child: Material(type: MaterialType.transparency, child: Padding(padding: const EdgeInsets.fromLTRB(14, 14, 18, 14), child: text)),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// Where the window stands: its corner on the pill's, and as far as [right] at most.
class _At extends SingleChildLayoutDelegate {
  final Offset at;
  final double right;
  _At(this.at, this.right);
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) => BoxConstraints(maxWidth: math.max(0, math.min(right, c.maxWidth - 16) - at.dx), maxHeight: c.maxHeight);
  @override
  Offset getPositionForChild(Size size, Size child) => at;
  @override
  bool shouldRelayout(_At o) => o.at != at || o.right != right;
}

/// The window as it opens: from the pill's own size to its own, its top left corner standing still.
class _Grow extends StatelessWidget {
  final double k;
  final Size from;
  final Widget child;
  const _Grow({required this.k, required this.from, required this.child});
  @override
  Widget build(BuildContext context) => k >= 1 ? child : ClipPath(clipper: _GrowClip(k, from), child: child);
}

class _GrowClip extends CustomClipper<Path> {
  final double k;
  final Size from;
  _GrowClip(this.k, this.from);
  @override
  Path getClip(Size size) => Path()
    ..addRRect(RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, ui.lerpDouble(math.min(from.width, size.width), size.width, k)!, ui.lerpDouble(math.min(from.height, size.height), size.height, k)!),
      Radius.circular(ui.lerpDouble(from.height / 2, 24, k)!),
    ));
  @override
  bool shouldReclip(_GrowClip o) => o.k != k || o.from != from;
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
