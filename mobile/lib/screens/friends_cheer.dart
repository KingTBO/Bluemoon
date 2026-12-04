// Cheers you can see (0.144.0, Tengbo, 2026-12-04, picked "A + C + D" from the pictures in
// /mnt/project-files/fasting-app/cheer/cheer-fun-ideas.png):
//   A  hold Cheer (or tap it) and a shooting star flies from your star to theirs; cheers you got since you last looked fly
//      from each friend's star to yours when the group opens
//   C  every cheer today leaves a tiny star by the person it went to, and a gold line joins two friends where one cheered
//      the other; the sky starts plain again each day
//   D  someone who cheered you today has a Cheer back button
// Who cheered whom comes from group_cheers in supabase/friends.sql. Without it (an older database) the sky stays plain
// and your row keeps its count. Nothing here is ever a number, a ranking, or about the body.
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';

import '../native/haptics.dart';
import '../ui/theme.dart';

/// One star to fly: from a friend's star (or the top of the sky) to someone's star.
class FrFly {
  final String? from;
  final String to;
  const FrFly(this.from, this.to);
}

/// The flights waiting for the sky (a cheer can be sent from a sheet, or arrive before the sky is drawn).
class FrFx extends ChangeNotifier {
  final List<FrFly> _q = [];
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

/// The gold line between two friends: the same arc as the flight, a little flatter.
Path arc(Offset a, Offset b) {
  final k = (a + b) / 2 + (bend(a, b) - (a + b) / 2) * .5;
  return Path()
    ..moveTo(a.dx, a.dy)
    ..quadraticBezierTo(k.dx, k.dy, b.dx, b.dy);
}

/// C: the gold lines between friends who cheered each other today, under the stars.
class CheerLinks extends CustomPainter {
  final Map<String, Offset> at;
  final List<(String, String)> links;
  final bool dark;
  CheerLinks(this.at, this.links, this.dark);
  @override
  void paint(Canvas c, Size s) {
    final glow = Paint()
      ..color = frGold.withValues(alpha: dark ? .35 : .28)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    final line = Paint()
      ..color = frGold.withValues(alpha: dark ? .95 : .85)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in links) {
      final p = at[a], q = at[b];
      if (p == null || q == null) continue;
      // the arc the shooting star flew, so a line never runs straight through a third star
      final path = arc(p, q);
      c.drawPath(path, glow..style = PaintingStyle.stroke);
      c.drawPath(path, line..style = PaintingStyle.stroke);
    }
  }

  @override
  bool shouldRepaint(CheerLinks o) => o.links.length != links.length || o.dark != dark || o.at.length != at.length;
}

/// The places round a star where its tiny stars sit: above it and to the sides, away from the name below.
const _glintAt = [(-130.0, 33.0, 4.2), (-62.0, 35.0, 3.8), (-96.0, 41.0, 3.0), (-160.0, 31.0, 3.0)];

/// C: a tiny star by a person for each cheer they got today (four at most; it is a glow, not a count).
class CheerGlints extends CustomPainter {
  final Map<String, Offset> at;
  final Map<String, int> n;
  CheerGlints(this.at, this.n);
  @override
  void paint(Canvas c, Size s) {
    final halo = Paint()
      ..color = frGold.withValues(alpha: .45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    final fill = Paint()..color = frGold;
    for (final e in n.entries) {
      final o = at[e.key];
      if (o == null) continue;
      for (var i = 0; i < math.min(e.value, _glintAt.length); i++) {
        final (deg, r, size) = _glintAt[i];
        final p = o + Offset(math.cos(deg * math.pi / 180) * r, math.sin(deg * math.pi / 180) * r);
        c.drawCircle(p, size * 1.3, halo);
        c.drawPath(sparkle(p, size), fill);
      }
    }
  }

  @override
  bool shouldRepaint(CheerGlints o) => o.n.toString() != n.toString() || o.at.length != at.length;
}

/// A: the shooting stars. Each flies along a soft arc in 0.7 seconds, one after another, and lands with a ring and a tick.
class CheerFlights extends StatefulWidget {
  final FrFx fx;
  final Map<String, Offset> at;
  final double top; // where a star with no sender starts (the top of the sky)
  const CheerFlights({super.key, required this.fx, required this.at, this.top = 0});
  @override
  State<CheerFlights> createState() => _CheerFlightsState();
}

class _CheerFlightsState extends State<CheerFlights> with SingleTickerProviderStateMixin {
  static const fly = 700, land = 420, gap = 160;
  final List<FrFly> _q = [];
  FrFly? _on;
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: fly + land))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _next(after: gap);
    });
  bool _landed = false;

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
    if (TickerMode.valuesOf(context).enabled) SchedulerBinding.instance.addPostFrameCallback((_) => _pull());
  }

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
    _c.dispose();
    super.dispose();
  }

  void _pull() {
    // out of sight (another tab is showing) or the stars not placed yet: the flights wait
    if (!mounted || !TickerMode.valuesOf(context).enabled || widget.at.isEmpty) return;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final got = widget.fx.take();
    if (still) {
      // Reduce Motion: nothing flies; one tick says a cheer arrived or went
      if (got.isNotEmpty) Haptics.play('light');
      return;
    }
    _q.addAll(got.where((f) => widget.at.containsKey(f.to)));
    if (_on == null) _next();
  }

  void _next({int after = 0}) {
    if (!mounted) return;
    setState(() => _on = null);
    if (_q.isEmpty) return;
    Future<void>.delayed(Duration(milliseconds: after), () {
      if (!mounted || _q.isEmpty || _on != null) return;
      setState(() {
        _on = _q.removeAt(0);
        _landed = false;
      });
      _c.forward(from: 0);
    });
  }

  void _tick() {
    if (!_landed && _c.value >= fly / (fly + land)) {
      _landed = true;
      Haptics.play('light');
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = _on;
    if (f == null) return const SizedBox.shrink();
    final to = widget.at[f.to];
    if (to == null) return const SizedBox.shrink();
    final from = (f.from != null ? widget.at[f.from!] : null) ?? Offset(to.dx + 70, widget.top);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (c, _) => CustomPaint(size: Size.infinite, painter: _Flight(from, to, _c.value, Palette.of(context).dark)),
      ),
    );
  }
}

class _Flight extends CustomPainter {
  final Offset a, b;
  final double t;
  final bool dark;
  _Flight(this.a, this.b, this.t, this.dark);

  static const split = _CheerFlightsState.fly / (_CheerFlightsState.fly + _CheerFlightsState.land);

  // the arc bows up and away from the line between the two stars
  Offset _at(double u) {
    final k = bend(a, b);
    final v = 1 - u;
    return a * (v * v) + k * (2 * v * u) + b * (u * u);
  }

  @override
  void paint(Canvas c, Size s) {
    // lift off from the star's rim, not its middle
    if (t < split) {
      final u = Curves.easeInOutCubic.transform(t / split);
      const steps = 14;
      final tail = math.max(0.0, u - .28);
      for (var i = 0; i < steps; i++) {
        final u0 = tail + (u - tail) * i / steps, u1 = tail + (u - tail) * (i + 1) / steps;
        c.drawLine(
          _at(u0),
          _at(u1),
          Paint()
            ..color = frGold.withValues(alpha: .9 * (i + 1) / steps)
            ..strokeWidth = 1 + 2.6 * (i + 1) / steps
            ..strokeCap = StrokeCap.round,
        );
      }
      final h = _at(u);
      c.drawCircle(h, 11, Paint()
        ..color = frGold.withValues(alpha: .55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      c.drawPath(sparkle(h, 8), Paint()..color = const Color(0xFFFFE680));
      c.drawCircle(h, 2.2, Paint()..color = const Color(0xFFFFFFFF));
    } else {
      // landed: a ring opens from their star and fades
      final u = Curves.easeOutCubic.transform((t - split) / (1 - split));
      c.drawCircle(b, 22 + 18 * u, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4 * (1 - u) + .5
        ..color = frGold.withValues(alpha: (1 - u) * (dark ? .9 : .8)));
      c.drawCircle(b, 24, Paint()
        ..color = frGold.withValues(alpha: (1 - u) * .35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    }
  }

  @override
  bool shouldRepaint(_Flight o) => o.t != t;
}

/// A: the Cheer button. A tap sends the cheer; held, a gold ring runs round it first (the same hold that ends a fast),
/// and the cheer goes when the ring closes. With Reduce Motion the ring does not run.
class CheerButton extends StatefulWidget {
  final String label;
  final bool done, big;
  final VoidCallback? onCheer;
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
    widget.onCheer!();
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
