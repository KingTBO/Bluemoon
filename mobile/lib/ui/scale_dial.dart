import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Her weight as a scale she is standing on (轻伴's Days, 0.317.0; Tengbo, 2026-12-26: "当你站在体重秤上 这个红色的指针
/// 它是会摇摆的 然后最后在你的正中间 就是你现在体重 … 如果她一直都在左边 好像像没称重过一样 … 做的好像人是站在这个
/// 体重秤上面的一样"). The dial is centred on her weight now, so the needle rests in the middle whether she weighed once
/// or twenty times; where she started and where she wants to be are small rings on the dial, left or right of her, and
/// every weight she kept is a dot. When [play] changes the needle comes in from one side, swings over and
/// back once and comes to rest (0.335.1; Tengbo, 2026-12-29, passing on what people said of its seven quick swings:
/// "他们说晃得太频繁了 … 你人站在体重秤上的时候 最多晃个两三下就Ok了").
///
/// On the small dial of the tile the stretch from where she started to where she is now is filled in (0.319.0;
/// Tengbo, 2026-12-26: "每一个变化它会产生一个刻度的一个 gap … 应该在那个预览的那个小窗口上面应该加深一块 … 把那个 gap 给涂
/// 起来，这样子的话我们就知道大概是多少"): a band on the dial's own line, in ink, so the tile shows at a glance how far
/// she has come. It is a picture and never a number.
///
/// Its limits: only the picture moves (no sound, no buzz); with Reduce Motion the needle stands in the middle at once;
/// it never says how far she is from anything.
class ScaleDial extends StatefulWidget {
  /// Her weight now, where she started, and her goal if she set one, in the unit she reads ([jin]: 斤, else kilograms).
  final double value;
  final double? start, goal;

  /// The other weights she kept, as dots on the dial.
  final List<double> marks;
  final bool jin;

  /// The large dial of the open card, with numbers and the words on the rings; false is the small one on the tile.
  final bool big;

  /// A new number here makes the needle swing.
  final int play;
  final Color ink, mark, ground;

  /// The words over the two rings.
  final String startWord, goalWord;
  final String? fontFamily;
  const ScaleDial({
    super.key,
    required this.value,
    required this.jin,
    required this.play,
    required this.ink,
    required this.mark,
    required this.ground,
    this.start,
    this.goal,
    this.marks = const [],
    this.big = true,
    this.startWord = '',
    this.goalWord = '',
    this.fontFamily,
  });

  /// How long the needle swings.
  static const swing = Duration(milliseconds: 1600);

  /// Where the needle is at [t] of its swing (0 to 1), in degrees from the middle: it comes in from the left, goes
  /// about 11 degrees past the middle, comes back to about 2 on the left, and is in the middle at the end. Never more
  /// than three sways in all.
  static double needleAt(double t) => t >= 1 ? 0 : -24 * math.pow(1 - t, 1.7) * math.cos(2 * math.pi * 1.25 * t);

  static double heightOf(bool big) => big ? 118 : 34;

  /// One tick of the dial in the unit she reads (a tenth of a kilogram, a fifth of a 斤: the same weight), and how
  /// many degrees a tick is on the large dial and on the small one.
  static double tick(bool jin) => jin ? .2 : .1;
  static double degOf(bool big) => big ? .7 : .46;

  /// How thick the filled stretch of the small dial is, beside the dial's own line of 1.5.
  static const band = 4.0;

  /// The stretch of the dial that is filled, in degrees from the middle, where the needle rests: negative when she
  /// started lighter than she is now (the start is on the left), positive when she started heavier, 0 when she has
  /// no start or stands where she began. It ends at the dial's edge ([lim] degrees) when the start is further away.
  static double passed(double value, double? start, {required bool jin, required bool big, required double lim}) {
    final per = tick(jin);
    if (start == null || (start - value).abs() <= per / 2) return 0;
    return ((start - value) / per * degOf(big)).clamp(-lim, lim);
  }

  @override
  State<ScaleDial> createState() => ScaleDialState();
}

class ScaleDialState extends State<ScaleDial> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: ScaleDial.swing, value: 1);
  bool _first = true;

  /// For the tests: how far the needle stands from the middle, in degrees.
  @visibleForTesting
  double get needle => ScaleDial.needleAt(_c.value);

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_first) {
      _first = false;
      if (widget.play > 0 && !_still) _c.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(ScaleDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.play != oldWidget.play) {
      if (_still) {
        _c.value = 1;
      } else {
        _c.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: ScaleDial.heightOf(widget.big),
        width: double.infinity,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => CustomPaint(painter: _DialP(widget, ScaleDial.needleAt(_c.value))),
          ),
        ),
      );
}

class _DialP extends CustomPainter {
  final ScaleDial w;
  final double needle;
  _DialP(this.w, this.needle);

  @override
  void paint(Canvas canvas, Size size) {
    final big = w.big, cx = size.width / 2, top = big ? 34.0 : 10.0, r = size.width * (big ? .92 : 1.45), cy = top + r;
    // one tick is a tenth of a kilogram (a fifth of a 斤, the same weight); ten ticks to a number
    final per = ScaleDial.tick(w.jin), deg = ScaleDial.degOf(big);
    final lim = math.asin(((size.width / 2 - (big ? 6 : 4)) / r).clamp(0.0, 1.0)) * 180 / math.pi;
    double ang(double v) => (v - w.value) / per * deg;
    Offset pt(double v, double rad) {
      final a = ang(v) * math.pi / 180;
      return Offset(cx + rad * math.sin(a), cy - rad * math.cos(a));
    }

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final st = w.start, moved = st != null && (st - w.value).abs() > per / 2;
    final lo = ((w.value - lim / deg * per) / per).ceil(), hi = ((w.value + lim / deg * per) / per).floor();
    final line = Paint()..strokeCap = StrokeCap.butt;
    if (!big) {
      // the small dial: one fine arc with a tick at every number
      canvas.drawArc(Rect.fromCircle(center: Offset(cx, cy), radius: r), (-90 - lim) * math.pi / 180, 2 * lim * math.pi / 180, false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = w.ink.withValues(alpha: .3));
      // from where she started to where she is now the dial is filled in: how far, at a glance, never a number
      final gone = ScaleDial.passed(w.value, st, jin: w.jin, big: false, lim: lim);
      if (gone != 0) {
        canvas.drawArc(Rect.fromCircle(center: Offset(cx, cy), radius: r), (-90 + math.min(gone, 0)) * math.pi / 180, gone.abs() * math.pi / 180, false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = ScaleDial.band
              ..color = w.ink.withValues(alpha: .9));
      }
    }
    for (var i = lo; i <= hi; i++) {
      final v = i * per, major = i % 10 == 0, mid = i % 5 == 0;
      if (!big && !major) continue;
      // from where she started to where she is, the dial is bold: the way she has come, never a number for it
      final passed = moved && v >= math.min(st, w.value) - 1e-6 && v <= math.max(st, w.value) + 1e-6;
      line
        ..strokeWidth = passed ? 2 : 1
        ..color = w.ink.withValues(alpha: passed ? .95 : (major ? .6 : .3));
      canvas.drawLine(pt(v, r), pt(v, r - (big ? (major ? 16 : (mid ? 11 : 7)) : 6)), line);
      if (big && major) _text(canvas, w.jin ? '${(v).round()}' : '${v.round()}', pt(v, r - 31), 12, w.ink.withValues(alpha: .6));
    }
    void ring(double? v, String word) {
      if (v == null || ang(v).abs() > lim - 1) return;
      final c = pt(v, r + (big ? 12 : 0));
      canvas.drawCircle(c, big ? 5 : 3.5, Paint()..color = w.ground);
      canvas.drawCircle(
          c,
          big ? 5 : 3.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = w.ink);
      if (big && word.isNotEmpty) _text(canvas, word, c.translate(0, -15), 11, w.ink.withValues(alpha: .6));
    }

    ring(w.goal, w.goalWord);
    ring(st, w.startWord);
    if (big) {
      for (final m in w.marks) {
        if (ang(m).abs() > lim - 1) continue;
        canvas.drawCircle(pt(m, r + 12), 3, Paint()..color = w.ink.withValues(alpha: .5));
      }
    }
    // the needle turns about the dial's own centre, far below, so it sweeps along the scale as a real one does
    canvas.translate(cx, cy);
    canvas.rotate(needle * math.pi / 180);
    canvas.drawLine(
        Offset(0, -r - (big ? 24 : 7)),
        Offset(0, -r + (big ? 21 : 13)),
        Paint()
          ..strokeWidth = big ? 2.5 : 2
          ..strokeCap = StrokeCap.round
          ..color = w.mark);
    canvas.restore();
  }

  void _text(Canvas canvas, String s, Offset c, double size, Color color) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontFamily: w.fontFamily, fontSize: size, height: 1.2, color: color, fontFeatures: const [FontFeature.tabularFigures()])),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  @override
  bool shouldRepaint(_DialP o) =>
      o.needle != needle ||
      o.w.value != w.value ||
      o.w.start != w.start ||
      o.w.goal != w.goal ||
      o.w.jin != w.jin ||
      o.w.ink != w.ink ||
      o.w.mark != w.mark ||
      o.w.ground != w.ground ||
      o.w.marks.length != w.marks.length;
}
