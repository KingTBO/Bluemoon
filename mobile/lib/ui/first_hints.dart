import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'icons.dart';
import 'l10n.dart';
import 'sky.dart';
import 'today_parts.dart';

// First-time hints on Today (Tengbo picked "A · Apple-style tips" from pictures, 2026-12-04). Someone new meets five
// hints, one at a time: Start fast glows, then a label to pull up "Your body now", then a label to pull the moon (or the
// sun) down, then a tip under the plan and a tip under the sky pill. Which one shows, and when, is Today's business
// (screens/today.dart, Store.hintNext); these are only the looks. Motion plays a few times and rests; with Reduce
// Motion nothing moves, and Care mode gets the still ring. The ring flashes and goes (0.151.0).

/// The ring around Start fast (Tengbo picked "C · Sky ink", 2026-12-04): a crisp 2 pt line in the sky's own text colour
/// ([ink]: near-black by day, white at night), a clear gap outside the yellow button, and a soft light outside the line.
/// Since 0.151.0 it only flashes for awareness and then goes (Tengbo, 2026-12-04: "too long time just fixed over there.
/// It shall be flashing a bit then it's gone"): a short wait while Today settles (after setup the sun is still flying
/// into the disc), then the ring lights up and goes out twice, about 3 seconds in all. Since 0.156.0 that happens on
/// the first open only and never again (Tengbo, 2026-12-05): [onDone] tells Today it has been seen. If the person
/// leaves Today before it is over, it flashes again when Today comes back. [calm] (Care mode, Reduce Motion): the line
/// alone, still, for 3 seconds, then it fades.
class HintGlow extends StatefulWidget {
  final Widget child;
  final bool on, calm;
  final Color ink;
  final VoidCallback? onDone;

  /// Around a round button instead of Start fast: the line sits this far outside it on every side (the close-up's
  /// wallpaper button, 0.215.0). Null: Start fast's own place.
  final double? out;
  const HintGlow({super.key, required this.child, required this.on, required this.ink, this.calm = false, this.onDone, this.out});

  static const leadMs = 700, pulses = 2, pulseMs = 1100, holdMs = 3000, fadeMs = 500;
  @override
  State<HintGlow> createState() => _HintGlowState();
}

class _HintGlowState extends State<HintGlow> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // preserve: Reduce Motion would otherwise cut the still line's 3 s to a blink
  late final AnimationController _c = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve);
  bool _gone = false, _shown = true;

  /// how long the ring is there after the lead: the flashes, or the still line and its fade
  int get _showMs => widget.calm ? HintGlow.holdMs + HintGlow.fadeMs : HintGlow.pulses * HintGlow.pulseMs;
  int get _allMs => HintGlow.leadMs + _showMs;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((st) {
      if (st != AnimationStatus.completed || !mounted) return;
      setState(() => _gone = true);
      widget.onDone?.call();
    });
    WidgetsBinding.instance.addObserver(this);
    _go();
  }

  // Today back on screen (a swipe from another tab): flash again
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = TickerMode.valuesOf(context).enabled;
    if (shown && !_shown) _go();
    _shown = shown;
  }

  // the app opened again
  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.resumed && _shown) _go();
  }

  @override
  void didUpdateWidget(HintGlow old) {
    super.didUpdateWidget(old);
    if (!old.on && widget.on) _go();
  }

  void _go() {
    if (!widget.on) return;
    _gone = false;
    _c.duration = Duration(milliseconds: _allMs);
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final ms = _c.value * _allMs - HintGlow.leadMs;
        // the flashes: the ring lights up and goes out, twice (a sine bump each, so it starts and ends at nothing);
        // the still ring stays, then fades
        final o = widget.calm ? 1.0 : (ms <= 0 ? 0.0 : math.sin(math.pi * ((ms / HintGlow.pulseMs) % 1)));
        final hold = _showMs - HintGlow.fadeMs;
        final fade = !widget.calm ? o : (ms <= 0 ? 0.0 : ms <= hold ? 1.0 : (1 - (ms - hold) / HintGlow.fadeMs).clamp(0.0, 1.0));
        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (widget.on && !_gone)
              Positioned(
                key: const ValueKey('hintGlow'),
                // 8 pt outside the button (which sits 16 pt in from the edge): a 6 pt gap of sky, then the line
                left: widget.out == null ? 8 : -widget.out!,
                right: widget.out == null ? 8 : -widget.out!,
                top: -(widget.out ?? 8),
                bottom: -(widget.out ?? 8),
                child: IgnorePointer(
                  child: Opacity(
                    opacity: fade,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: widget.ink, width: 2),
                        // white light at night; by day a faint shadow of the same ink, since a light glow vanishes on a pale sky
                        boxShadow: widget.calm ? null : [BoxShadow(color: widget.ink.withValues(alpha: (widget.ink.computeLuminance() > .5 ? .5 : .18) * o), blurRadius: 14)],
                      ),
                    ),
                  ),
                ),
              ),
            child!,
          ],
        );
      },
      child: widget.child,
    );
  }
}

/// The small glass label that names a pull: "Pull down for the moon" under the nav, "See how your body is doing"
/// above the button. A tap does what the pull does, so nobody has to get the gesture right.
class PullLabel extends StatelessWidget {
  final SkyTheme c;
  final String text;
  final bool up;
  final VoidCallback onTap;
  const PullLabel({super.key, required this.c, required this.text, required this.up, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: text,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          // a 44 pt tap area around a 30 pt label
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          child: Glass(
            color: c.glass,
            radius: BorderRadius.circular(999),
            saturate: 1.8,
            edge: c.ink.withValues(alpha: .08),
            child: SizedBox(
              height: 30,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 13, 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    up
                        ? LineIcon(LineIcon.chevUp, size: 12, box: 14, stroke: 2, color: c.ink)
                        : LineIcon(LineIcon.chevDown, size: 9, box: 12, stroke: 2.2, color: c.ink),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.ink, letterSpacing: -.15, height: 1.2),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The words over Start fast on the very first open, while its ring flashes: the same glass as the pull labels, with
/// nothing to tap. They fade with the ring.
class HintWords extends StatelessWidget {
  final SkyTheme c;
  final String text;
  const HintWords({super.key, required this.c, required this.text});

  @override
  Widget build(BuildContext context) => Center(
        child: Glass(
          color: c.glass,
          radius: BorderRadius.circular(999),
          saturate: 1.8,
          edge: c.ink.withValues(alpha: .08),
          child: SizedBox(
            height: 30,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13),
              child: Center(
                widthFactor: 1,
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.ink, letterSpacing: -.15, height: 1.2),
                ),
              ),
            ),
          ),
        ),
      );
}

/// What a pull looks like, drawn over Today while its label shows: a soft light from the edge the finger starts at,
/// a touch dot gliding the way to pull with a trail behind it, and (pulling down) a faint ring where the moon grows to.
/// Plays twice and rests with only the light. Nothing of it is drawn with Reduce Motion.
class PullDemo extends StatefulWidget {
  final bool up, night;
  final Offset from, to; // the dot's path, in Today's own coordinates
  final Rect? disc; // the moon's place, for the ring it grows to (pulling down)
  const PullDemo({super.key, required this.up, required this.night, required this.from, required this.to, this.disc});
  @override
  State<PullDemo> createState() => _PullDemoState();
}

class _PullDemoState extends State<PullDemo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  int _loops = 0;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((st) {
      if (st != AnimationStatus.completed || !mounted) return;
      if (++_loops < 2) {
        _c.forward(from: 0);
      } else {
        setState(() {});
      }
    });
    // a beat after the label appears, so the eye finds the words first
    _wait = Timer(const Duration(milliseconds: 700), () {
      if (mounted) _c.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        key: const ValueKey('pullDemo'),
        size: Size.infinite,
        painter: _PullPainter(_c, widget.up, widget.night, widget.from, widget.to, widget.disc, () => _c.isAnimating),
      ),
    );
  }
}

class _PullPainter extends CustomPainter {
  final AnimationController a;
  final bool up, night;
  final Offset from, to;
  final Rect? disc;
  final bool Function() moving;
  _PullPainter(this.a, this.up, this.night, this.from, this.to, this.disc, this.moving) : super(repaint: a);

  static double _ease(double x) => Curves.easeOutCubic.transform(x.clamp(0, 1).toDouble());

  @override
  void paint(Canvas canvas, Size size) {
    final light = night ? const Color(0xFFAABEFF) : const Color(0xFFFFFFFF);
    final la = night ? .16 : .24;
    // the light from the edge the finger starts at (under the nav, or just above the tab bar), fading in and out so
    // it has no edge of its own
    final band = up ? Rect.fromLTRB(0, from.dy - 200, size.width, from.dy + 70) : Rect.fromLTRB(0, from.dy - 70, size.width, from.dy + 200);
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: up ? Alignment.bottomCenter : Alignment.topCenter,
          end: up ? Alignment.topCenter : Alignment.bottomCenter,
          colors: [light.withValues(alpha: 0), light.withValues(alpha: la), light.withValues(alpha: 0)],
          stops: const [0, .26, 1],
        ).createShader(band),
    );
    if (!moving()) return;
    final v = a.value;
    // 0 to .6 the dot travels, .6 to .8 it holds and fades
    final go = _ease(v / .6), fade = v < .15 ? v / .15 : (v < .6 ? 1.0 : (1 - (v - .6) / .2).clamp(0, 1).toDouble());
    final dot = Offset.lerp(from, to, go)!;
    // the trail behind the dot
    final tr = Rect.fromLTRB(dot.dx - 12, math.min(from.dy, dot.dy), dot.dx + 12, math.max(from.dy, dot.dy));
    if (tr.height > 1) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(tr, const Radius.circular(12)),
        Paint()
          ..shader = LinearGradient(
            begin: up ? Alignment.bottomCenter : Alignment.topCenter,
            end: up ? Alignment.topCenter : Alignment.bottomCenter,
            colors: [const Color(0x00FFFFFF), Color.fromRGBO(255, 255, 255, .34 * fade)],
          ).createShader(tr),
      );
    }
    // the moon grows toward the finger: a faint ring a little lower and larger
    final d = disc;
    if (!up && d != null) {
      final g = v < .1 ? 0.0 : (v < .6 ? _ease((v - .1) / .5) : (1 - (v - .6) / .25).clamp(0, 1).toDouble());
      if (g > 0) {
        final r = d.width * 84 / 236 * (1 + .13 * g), c = d.center.translate(0, 18 * g);
        canvas.drawCircle(c, r, Paint()..color = Color.fromRGBO(255, 255, 255, .07 * g));
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = Color.fromRGBO(255, 255, 255, (night ? .55 : .75) * g),
        );
      }
    }
    canvas.drawCircle(
      dot,
      15,
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, .12 * fade)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(dot, 15, Paint()..color = Color.fromRGBO(255, 255, 255, .72 * fade));
    canvas.drawCircle(
      dot,
      15,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Color.fromRGBO(255, 255, 255, .9 * fade),
    );
  }

  @override
  bool shouldRepaint(_PullPainter o) => o.from != from || o.to != to || o.disc != disc || o.night != night || o.up != up;
}

/// Apple's tip: a title, one line, a close button, and an arrow up at what it is about. [arrowX] is where the arrow
/// sits, from the tip's left edge. A tap on the tip does what the thing it points at does; the cross only closes it.
class HintTip extends StatefulWidget {
  final SkyTheme c;
  final String title, message;
  final double arrowX;
  final VoidCallback onTap, onClose;
  const HintTip({super.key, required this.c, required this.title, required this.message, required this.arrowX, required this.onTap, required this.onClose});
  @override
  State<HintTip> createState() => _HintTipState();
}

class _HintTipState extends State<HintTip> with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 320))..forward();

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c, dark = c.dark;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final bg = dark ? const Color(0xF22C2C3A) : const Color(0xF7FFFFFF);
    final ink = dark ? const Color(0xFFFFFFFF) : const Color(0xFF1C1C1E), ink2 = dark ? const Color(0xC7EBEBF5) : const Color(0xD13C3C43);
    final tip = CustomPaint(
      painter: _TipShape(bg, widget.arrowX, dark),
      child: Padding(
        padding: const EdgeInsets.only(top: _TipShape.arrow),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 40, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.title,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink, height: 1.25, letterSpacing: -.2),
                  ),
                  const SizedBox(height: 2),
                  Text(widget.message, style: TextStyle(fontSize: 14, color: ink2, height: 1.3, letterSpacing: -.1)),
                ],
              ),
            ),
            Positioned(
              right: 0,
              top: 0,
              child: Semantics(
                button: true,
                label: L(context, 'Close tip', '关闭提示'),
                excludeSemantics: true,
                onTap: widget.onClose,
                child: GestureDetector(
                  key: const ValueKey('hintClose'),
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onClose,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: (dark ? const Color(0xFFFFFFFF) : const Color(0xFF787880)).withValues(alpha: .16),
                        ),
                        child: Center(child: LineIcon(LineIcon.close, size: 10, stroke: 2.4, color: ink2)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return AnimatedBuilder(
      animation: _in,
      builder: (context, child) {
        final v = Curves.easeOutCubic.transform(_in.value);
        return Opacity(
          opacity: v,
          child: reduce ? child : Transform.scale(scale: .92 + .08 * v, alignment: Alignment(-1 + 2 * (widget.arrowX / 260).clamp(0, 1), -1), child: child),
        );
      },
      child: Semantics(
        container: true,
        button: true,
        label: '${widget.title}. ${widget.message}',
        onTap: widget.onTap,
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: widget.onTap, child: tip),
      ),
    );
  }
}

/// The tip's surface: a rounded box with its arrow, in one path so the shadow follows both.
class _TipShape extends CustomPainter {
  static const arrow = 7.0;
  final Color bg;
  final double ax;
  final bool dark;
  _TipShape(this.bg, this.ax, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(Rect.fromLTWH(0, arrow, size.width, size.height - arrow), const Radius.circular(14));
    final x = ax.clamp(20.0, size.width - 20);
    final p = Path()
      ..addRRect(box)
      ..moveTo(x - 9, arrow + .5)
      ..quadraticBezierTo(x - 2.5, 1.2, x, .6)
      ..quadraticBezierTo(x + 2.5, 1.2, x + 9, arrow + .5)
      ..close();
    canvas.drawShadow(p, const Color(0xFF000000), 10, false);
    canvas.drawPath(p, Paint()..color = bg);
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .5
        ..color = dark ? const Color(0x26FFFFFF) : const Color(0x0F000000),
    );
  }

  @override
  bool shouldRepaint(_TipShape o) => o.bg != bg || o.ax != ax || o.dark != dark;
}
