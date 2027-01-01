// Cheers you can see (0.144.0, Tengbo, 2026-12-04, picked "A + C + D" from the pictures in
// /mnt/project-files/fasting-app/cheer/cheer-fun-ideas.png):
//   A  hold Cheer (or tap it) and a shooting star flies from your star to theirs; cheers you got since you last looked fly
//      from each friend's star to yours when the group opens
//   C  every cheer today leaves a tiny star by the person it went to; the sky starts plain again each day (the gold line
//      between two friends shows only while the star flies, since 0.145.0)
//   D  someone who cheered you today has a Cheer back button
// Who cheered whom comes from group_cheers in supabase/friends.sql. Without it (an older database) the sky stays plain
// and your row keeps its count. Nothing here is ever a number, a ranking, or about the body.
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';

import '../native/haptics.dart';
import '../native/sounds.dart';
import '../ui/theme.dart';

/// One star to fly: from a friend's star (or the top of the sky) to someone's star. A cheer you send carries [tap], the middle
/// of the Cheer button you pressed (on the screen), and flies from there (0.152.0).
class FrFly {
  final String? from;
  final String to;
  final Offset? tap;
  const FrFly(this.from, this.to, {this.tap});
}

/// The flights waiting for the sky (a cheer can be sent from a sheet, or arrive before the sky is drawn).
class FrFx extends ChangeNotifier {
  final List<FrFly> _q = [];

  /// A star just landed (whose star, and a count so the same person can bounce twice): their star bounces.
  final landed = ValueNotifier<(String, int)?>(null);
  int _n = 0;
  void land(String uid) => landed.value = (uid, ++_n);

  void send(FrFly f) {
    _q.add(f);
    notifyListeners();
  }

  List<FrFly> take() {
    final out = [..._q];
    _q.clear();
    return out;
  }

  void clear() => _q.clear();
}

/// A tiny star, four points (the sky's sparkle).
Path sparkle(Offset c, double r) {
  const k = .26;
  return Path()
    ..moveTo(c.dx, c.dy - r)
    ..lineTo(c.dx + r * k, c.dy - r * k)
    ..lineTo(c.dx + r, c.dy)
    ..lineTo(c.dx + r * k, c.dy + r * k)
    ..lineTo(c.dx, c.dy + r)
    ..lineTo(c.dx - r * k, c.dy + r * k)
    ..lineTo(c.dx - r, c.dy)
    ..lineTo(c.dx - r * k, c.dy - r * k)
    ..close();
}

const frGold = Color(0xFFFFC400);

/// The bend of a cheer's path between two stars: up and away from the straight line, as the shooting star flies.
Offset bend(Offset a, Offset b) {
  final m = (a + b) / 2, d = b - a, len = d.distance;
  var n = Offset(d.dy, -d.dx) / (len == 0 ? 1 : len);
  if (n.dy > 0) n = -n;
  return m + n * math.min(70, len * .35);
}

// (0.144.0 also left a gold line in the sky between friends who cheered each other; Tengbo, 2026-12-04: "no need to
// keep that line there. It makes the UI messy afterwards". Since 0.145.0 the line is only the shooting star in flight.)

/// The places round a star where its tiny stars sit: above it and to the sides, away from the name below.
const _glintAt = [(-130.0, 33.0, 4.2), (-62.0, 35.0, 3.8), (-96.0, 41.0, 3.0), (-160.0, 31.0, 3.0)];

/// C: a tiny star by a person for each cheer they got today (four at most; it is a glow, not a count).
class CheerGlints extends CustomPainter {
  final Map<String, Offset> at;
  final Map<String, int> n;

  /// Round a face in a list (轻伴's page under the painting, 0.344.0): close on its right rim, between the face and the name,
  /// clear of the crown at its upper left and of the rows above and below.
  final bool tight;
  CheerGlints(this.at, this.n, {this.tight = false});
  static const _tightAt = [(-42.0, 24.0, 3.6), (-8.0, 25.0, 3.0), (24.0, 24.0, 2.6), (-74.0, 24.0, 2.6)];
  @override
  void paint(Canvas c, Size s) {
    final halo = Paint()
      ..color = frGold.withValues(alpha: .45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    final fill = Paint()..color = frGold;
    for (final e in n.entries) {
      final o = at[e.key];
      if (o == null) continue;
      final spots = tight ? _tightAt : _glintAt;
      for (var i = 0; i < math.min(e.value, spots.length); i++) {
        final (deg, r, size) = spots[i];
        final p = o + Offset(math.cos(deg * math.pi / 180) * r, math.sin(deg * math.pi / 180) * r);
        c.drawCircle(p, size * 1.3, halo);
        c.drawPath(sparkle(p, size), fill);
      }
    }
  }

  @override
  bool shouldRepaint(CheerGlints o) => o.n.toString() != n.toString() || o.at.length != at.length || (tight && o.at.toString() != at.toString());
}

/// A: the shooting stars (0.152.0, "Cheer that you can't miss", Tengbo's testers: "really easy to be missed"). A cheer you send
/// leaves the Cheer button you pressed and flies up the screen to their star (if their star is out of sight, the page first glides
/// just enough to show it); cheers you got fly from each friend's star to yours. The flight takes 0.95 seconds, one after another,
/// and lands with C: their star bounces, a soft gold flash, a ring and eight tiny stars, all gone 0.8 seconds later. The stars are
/// drawn above the page (an overlay), so a flight from the list is not cut off at the sky's edge.
class CheerFlights extends StatefulWidget {
  final FrFx fx;
  final Map<String, Offset> at;
  final double top; // where a star with no sender starts (the top of the sky)
  const CheerFlights({super.key, required this.fx, required this.at, this.top = 0});
  @override
  State<CheerFlights> createState() => _CheerFlightsState();
}

class _CheerFlightsState extends State<CheerFlights> with SingleTickerProviderStateMixin {
  static const fly = 950, land = 800, gap = 160, glide = 340;
  final List<FrFly> _q = [];
  FrFly? _on;
  OverlayEntry? _entry;
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: fly + land))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _next(after: gap);
    });
  bool _landed = false;
  // where the sky sat on the screen when the flight began: a button's spot moves with the page by as much as the sky does
  Offset _sky0 = Offset.zero;

  @override
  void initState() {
    super.initState();
    widget.fx.addListener(_pull);
    _c.addListener(_tick);
    SchedulerBinding.instance.addPostFrameCallback((_) => _pull());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // the tab coming into view (its tickers turn on): cheers that came while it was out of sight fly now
    if (TickerMode.valuesOf(context).enabled) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _pull());
    } else {
      _away();
    }
  }

  /// Another tab took the screen mid-flight. The star is drawn above every tab (the root overlay) and its clock stops with
  /// the tab's tickers, so it would hang frozen over Today or Me (Tengbo, 2026-12-16: "that star animation shape just stay
  /// there on the screen"). Take it down; a cheer to you that had not landed flies again when Friends shows, one you sent
  /// lands quietly (its button already says Cheered).
  void _away() {
    final f = _on;
    _entry?.remove();
    _entry = null;
    if (f == null) return;
    _c.stop();
    _on = null;
    if (_landed) return;
    _landed = true;
    if (f.tap == null) {
      _q.insert(0, f);
    } else {
      widget.fx.land(f.to);
    }
  }

  bool get _seen => mounted && TickerMode.valuesOf(context).enabled;

  @override
  void didUpdateWidget(CheerFlights o) {
    super.didUpdateWidget(o);
    if (o.fx != widget.fx) {
      o.fx.removeListener(_pull);
      widget.fx.addListener(_pull);
    }
    if (o.at.isEmpty && widget.at.isNotEmpty) SchedulerBinding.instance.addPostFrameCallback((_) => _pull());
  }

  @override
  void dispose() {
    widget.fx.removeListener(_pull);
    _entry?.remove();
    _entry = null;
    _c.dispose();
    super.dispose();
  }

  void _pull() {
    // out of sight (another tab is showing) or the stars not placed yet: the flights wait
    if (!mounted || !TickerMode.valuesOf(context).enabled || widget.at.isEmpty) return;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final got = widget.fx.take();
    if (still) {
      // Reduce Motion: nothing flies or bounces; one tick says a cheer arrived or went
      if (got.isNotEmpty) {
        Haptics.play('light');
        Sounds.play(got.any((f) => f.tap != null) ? 'cheer_send' : 'cheer_get');
      }
      return;
    }
    _q.addAll(got.where((f) => widget.at.containsKey(f.to)));
    if (_on == null) _next();
  }

  RenderBox? get _box {
    final r = context.findRenderObject();
    return r is RenderBox && r.attached && r.hasSize ? r : null;
  }

  /// A point of the sky (its own 358-point board) on the screen.
  Offset? _g(Offset p) => _box?.localToGlobal(p);

  void _next({int after = 0}) {
    if (!mounted) return;
    _entry?.remove();
    _entry = null;
    setState(() => _on = null);
    if (_q.isEmpty) return;
    Future<void>.delayed(Duration(milliseconds: after), () async {
      if (!mounted || _q.isEmpty || _on != null) return;
      final f = _q.removeAt(0);
      // measured before the glide, so the button's spot moves with the page through it
      _sky0 = _g(Offset.zero) ?? Offset.zero;
      // the tab went out of sight while it waited: the flight waits for Friends to show again
      if (!_seen) return _q.insert(0, f);
      if (f.tap != null) await _show(f.to);
      if (!mounted) return;
      if (!_seen) return _q.insert(0, f);
      final o = Overlay.maybeOf(context, rootOverlay: true);
      if (o == null) return;
      setState(() {
        _on = f;
        _landed = false;
      });
      // a star you send leaves with a quick upward twinkle; one sent to you lands with a falling one (_tick)
      if (f.tap != null) Sounds.play('cheer_send');
      final dark = Palette.of(context).dark;
      _entry = OverlayEntry(
        builder: (_) => IgnorePointer(
          child: AnimatedBuilder(
            animation: _c,
            builder: (c, _) {
              final e = _ends(f);
              if (e == null) return const SizedBox.shrink();
              return CustomPaint(key: const ValueKey('frCheerFlight'), size: Size.infinite, painter: _Flight(e.$1, e.$2, _c.value, dark));
            },
          ),
        ),
      );
      o.insert(_entry!);
      _c.forward(from: 0);
    });
  }

  /// Where this flight starts and lands on the screen, worked out on every frame (the page can move under it).
  (Offset, Offset)? _ends(FrFly f) {
    final to = widget.at[f.to], b = to == null ? null : _g(to);
    if (b == null) return null;
    if (f.tap != null) return (f.tap! + ((_g(Offset.zero) ?? _sky0) - _sky0), b);
    final from = f.from != null ? widget.at[f.from!] : null;
    return (_g(from ?? Offset(to!.dx + 70, widget.top)) ?? b, b);
  }

  /// Their star out of sight (scrolled up under the top, or below the tab bar): the page glides just enough to show it.
  Future<void> _show(String uid) async {
    final to = widget.at[uid], p = to == null ? null : _g(to), pos = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (p == null || pos == null) return;
    final mq = MediaQuery.of(context), top = mq.padding.top + 96, bottom = mq.size.height - mq.padding.bottom - 120;
    final d = p.dy < top ? p.dy - top : (p.dy > bottom ? p.dy - bottom : 0.0);
    if (d == 0) return;
    final want = (pos.pixels + d).clamp(pos.minScrollExtent, pos.maxScrollExtent);
    if ((want - pos.pixels).abs() < 1) return;
    await pos.animateTo(want, duration: const Duration(milliseconds: glide), curve: const Cubic(.32, .72, 0, 1));
  }

  void _tick() {
    final f = _on;
    if (!_landed && f != null && _c.value >= _Flight.split) {
      _landed = true;
      widget.fx.land(f.to);
      Haptics.play(f.tap != null ? 'medium' : 'light');
      if (f.tap == null) Sounds.play('cheer_get');
    }
  }

  // the flights themselves are drawn above the page; this keeps the sky's place for them
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

class _Flight extends CustomPainter {
  final Offset a, b;
  final double t;
  final bool dark;
  _Flight(this.a, this.b, this.t, this.dark);

  static const split = _CheerFlightsState.fly / (_CheerFlightsState.fly + _CheerFlightsState.land);

  // the arc bows up and away from the line between the start and their star
  Offset _at(double u) {
    final k = bend(a, b);
    final v = 1 - u;
    return a * (v * v) + k * (2 * v * u) + b * (u * u);
  }

  @override
  void paint(Canvas c, Size s) {
    if (t < split) {
      final u = Curves.easeInOutCubic.transform(t / split);
      // a long tail, brighter and wider towards the head
      const steps = 22;
      final tail = math.max(0.0, u - .42);
      for (var i = 0; i < steps; i++) {
        final u0 = tail + (u - tail) * i / steps, u1 = tail + (u - tail) * (i + 1) / steps;
        c.drawLine(
          _at(u0),
          _at(u1),
          Paint()
            ..color = frGold.withValues(alpha: .9 * (i + 1) / steps)
            ..strokeWidth = 1.4 + 4.2 * (i + 1) / steps
            ..strokeCap = StrokeCap.round,
        );
      }
      // stardust falling off the tail
      for (var j = 1; j <= 7; j++) {
        final uu = u - j * .075;
        if (uu <= 0) break;
        final p = _at(uu), f = 1 - j / 8;
        c.drawPath(sparkle(p + Offset(math.sin(j * 2.1) * 7, j * 2.2), 2.6 * f + .8), Paint()..color = const Color(0xFFFFE680).withValues(alpha: .9 * f));
      }
      final h = _at(u);
      c.drawCircle(h, 15, Paint()
        ..color = frGold.withValues(alpha: .6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
      c.drawPath(sparkle(h, 12), Paint()..color = const Color(0xFFFFE680));
      c.drawCircle(h, 3, Paint()..color = const Color(0xFFFFFFFF));
    } else {
      // C: landed. A soft flash behind their star, a ring that opens, and eight tiny stars thrown out; all gone together
      final u = (t - split) / (1 - split), e = Curves.easeOutCubic.transform(u);
      c.drawCircle(b, 60, Paint()
        ..shader = RadialGradient(colors: [const Color(0xFFFFD640).withValues(alpha: .55 * (1 - e)), const Color(0x00FFD640)]).createShader(Rect.fromCircle(center: b, radius: 60)));
      c.drawCircle(b, 24 + 34 * e, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * (1 - u) + .6
        ..color = frGold.withValues(alpha: (1 - u) * .95));
      final edge = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8
        ..color = const Color(0xFFD68C00).withValues(alpha: .7 * (1 - u));
      for (var i = 0; i < 8; i++) {
        final an = -math.pi / 2 + i * math.pi / 4 + .2, d = 28 + 32 * e, r = (i.isOdd ? 4.2 : 6.0) * (1 - .5 * u);
        final p = sparkle(b + Offset(math.cos(an) * d, math.sin(an) * d), r);
        c.drawPath(p, Paint()
          ..color = (i.isOdd ? const Color(0xFFFFD65A) : frGold).withValues(alpha: 1 - u)
          ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 2));
        // a fine darker edge keeps them clear on the pale day sky
        if (!dark) c.drawPath(p, edge);
      }
    }
  }

  @override
  bool shouldRepaint(_Flight o) => o.t != t || o.a != a || o.b != b;
}

/// C: their star bounces when a cheer lands on it (a quick spring, 0.8 seconds). Still with Reduce Motion.
class CheerBump extends StatefulWidget {
  final FrFx? fx;
  final String uid;
  final Widget child;
  const CheerBump({super.key, required this.fx, required this.uid, required this.child});
  @override
  State<CheerBump> createState() => _CheerBumpState();
}

class _CheerBumpState extends State<CheerBump> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));

  @override
  void initState() {
    super.initState();
    widget.fx?.landed.addListener(_hit);
  }

  @override
  void didUpdateWidget(CheerBump o) {
    super.didUpdateWidget(o);
    if (o.fx != widget.fx) {
      o.fx?.landed.removeListener(_hit);
      widget.fx?.landed.addListener(_hit);
    }
  }

  @override
  void dispose() {
    widget.fx?.landed.removeListener(_hit);
    _c.dispose();
    super.dispose();
  }

  void _hit() {
    if (widget.fx?.landed.value?.$1 == widget.uid && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) _c.forward(from: 0);
  }

  /// Up to about 1.2 and back, settling with one small rebound.
  static double scale(double t) => t <= 0 || t >= 1 ? 1 : 1 + .24 * math.exp(-6 * t * .8) * math.sin(t * .8 * math.pi * 2.6);

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (c, child) => Transform.scale(scale: scale(_c.value), child: child),
  );
}

/// A: the Cheer button. A tap sends the cheer; held, a gold ring runs round it first (the same hold that ends a fast),
/// and the cheer goes when the ring closes. With Reduce Motion the ring does not run.
class CheerButton extends StatefulWidget {
  final String label;
  final bool done, big;
  /// Gets the middle of the button on the screen, where the star sets off from (0.152.0).
  final ValueChanged<Offset?>? onCheer;
  const CheerButton({super.key, required this.label, required this.done, this.big = false, this.onCheer});
  @override
  State<CheerButton> createState() => _CheerButtonState();
}

class _CheerButtonState extends State<CheerButton> with SingleTickerProviderStateMixin {
  late final AnimationController _ring = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _go();
    });
  bool _sent = false, _down = false;

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  bool get _live => !widget.done && widget.onCheer != null;

  void _go() {
    if (_sent || !_live) return;
    _sent = true;
    final r = context.findRenderObject();
    widget.onCheer!(r is RenderBox && r.hasSize ? r.localToGlobal(r.size.center(Offset.zero)) : null);
    _ring.value = 0;
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), w = widget, big = w.big;
    final bg = w.done ? Color.alphaBlend(pal.tint.withValues(alpha: .38), pal.card) : (big ? pal.tint : pal.fill);
    final fg = w.done ? pal.label : (big ? pal.onTint : pal.label2);
    final pill = AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      height: big ? 44 : null,
      padding: big ? const EdgeInsets.symmetric(horizontal: 22) : const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      alignment: big ? Alignment.center : null,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(w.label, style: TextStyle(fontSize: big ? 15 : 13, height: 1, fontWeight: FontWeight.w600, color: fg)),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _live
          ? (_) {
              _sent = false;
              setState(() => _down = true);
              if (!(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) _ring.forward(from: 0);
            }
          : null,
      onTapCancel: () {
        setState(() => _down = false);
        _ring.value = 0;
      },
      onTapUp: _live
          ? (_) {
              setState(() => _down = false);
              _go();
            }
          : null,
      child: Container(
        constraints: BoxConstraints(minHeight: 44),
        padding: big ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 2),
        alignment: Alignment.center,
        child: AnimatedScale(
          scale: _down ? .95 : 1,
          duration: const Duration(milliseconds: 140),
          curve: const Cubic(.32, .72, 0, 1),
          child: AnimatedBuilder(
            animation: _ring,
            child: pill,
            builder: (c, child) => CustomPaint(foregroundPainter: _Ring(_ring.value), child: child),
          ),
        ),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  final double t;
  _Ring(this.t);
  @override
  void paint(Canvas c, Size s) {
    if (t <= 0) return;
    final r = RRect.fromRectAndRadius((Offset.zero & s).inflate(2.5), Radius.circular(s.height / 2 + 2.5));
    // from the top middle, clockwise, as the End fast hold fills
    final path = Path()..addRRect(r);
    final m = path.computeMetrics().first, start = r.width / 2 - r.tlRadiusX, len = m.length;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = frGold;
    final end = start + len * t;
    if (end <= len) {
      c.drawPath(m.extractPath(start, end), p);
    } else {
      c.drawPath(m.extractPath(start, len), p);
      c.drawPath(m.extractPath(0, end - len), p);
    }
  }

  @override
  bool shouldRepaint(_Ring o) => o.t != t;
}

/// "✦ from Maya", "✦ from Maya and Arjun", "✦ from Maya, Arjun and 2 more" (中文: "✦ Maya 为你加油", "✦ Maya、Arjun 为你加油",
/// "✦ Maya、Arjun 等 4 人为你加油").
String frCheeredBy(List<String> names, bool zh) {
  if (zh) {
    if (names.length <= 2) return '✦ ${names.join('、')} 为你加油';
    return '✦ ${names.take(2).join('、')} 等 ${names.length} 人为你加油';
  }
  if (names.length == 1) return '✦ from ${names[0]}';
  if (names.length == 2) return '✦ from ${names[0]} and ${names[1]}';
  return '✦ from ${names[0]}, ${names[1]} and ${names.length - 2} more';
}

/// The button's word: Cheer, or Cheer back to someone who cheered you today.
String frCheerWord(bool back, bool zh) => back ? (zh ? '回个加油' : 'Cheer back') : (zh ? '加油' : 'Cheer');

/// What a screen reader says for the button.
String frCheerSaid(String name, bool back, bool zh) => back ? (zh ? '给$name回个加油' : 'Cheer $name back') : (zh ? '给$name加油' : 'Cheer $name');
