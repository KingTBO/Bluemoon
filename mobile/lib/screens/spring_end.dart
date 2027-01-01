// 轻伴's 「节后轻断季」: the sheet that ends a fast that reached its goal is a red envelope (0.303.0; Tengbo, 2026-12-23:
// "原本不是要给你发一个 summary 的一个小节嘛，那么我们其实可以把它这个小节做成就是一个红包的形态", then of the ways drawn:
// "还是 乙 升上来已经拆开吧 不过要写 节后轻断 第几天"). It is the same sheet with the same words, rising from the bottom
// as every sheet does (he turned a card in the middle of the screen down: "我还是喜欢从下往上的弹窗"), already open:
// a red flap with 「节后轻断 · 第 N 天」 and a gold 「福」 seal on top, the summary on cream paper under it, and as it
// lands gold leaf flies up from the seal once.
//
// Only for a fast that reached its goal (ending early is kind and never red, so that sheet stays as it is), only in
// the season with 节日外观 on, only in 轻伴. Nothing to tap, nothing to open, no prize and no count; with Reduce
// Motion nothing flies. A few words of her own on four of the season's days (lib/core/season.dart, springWish).

import 'package:flutter/widgets.dart';

import '../brand/brand.g.dart';
import '../ui/sheet.dart';
import '../ui/spring_card.dart';
import '../ui/spring_look.dart';
import '../ui/spring_moment.dart';
import '../ui/theme.dart';
import 'friends_sky_cn.dart' show cnSong;

class SpringEnvelope {
  SpringEnvelope._();

  /// The flap: how tall its picture is, how low its edge hangs at the sides and in the middle, and the seal on its tip.
  static const height = 130.0, side = 52.0, tip = 126.0, seal = 48.0, sealAt = 90.0;

  /// How far under the sheet's handle its words begin, so they start clear of the seal.
  static const under = 107.0;

  /// Envelope red, top to edge, and the deeper one a phone in dark mode gets; the gold of its line, words and seal.
  static const red = [Color(0xFFC63C2F), Color(0xFFAE2D27)], redDark = [Color(0xFFA5302A), Color(0xFF8C2420)];
  static const line = Color(0xFFE6C27A), words = Color(0xFFF0D391), sealGold = [Color(0xFFF6DF9E), Color(0xFFD9A93E)], sealInk = Color(0xFFA92A25);

  /// The paper under the flap, its ink and the handle: cream by day, the everyday dark sheet on a phone in dark mode
  /// (the season never tints a dark page).
  static SheetLook look(bool dark) => (bg: dark ? DarkColors.bg : SpringCard.paper, ink: dark ? DarkColors.label : SpringCard.ink, grab: const Color(0x8CFFFFFF));

  /// 「节后轻断 · 第 7 天」
  static String dayLine(int day) => '节后轻断 · 第 $day 天';

  /// The button's red, and the red of her line: seal red on the paper, the warmer one on a dark sheet.
  static Color ink(bool dark) => dark ? SpringColors.nightMark : SpringColors.seal;
}

/// The top of the envelope, as the sheet's crown: the flap, the day of the season on it, and the seal. When the sheet
/// has risen the seal swells once and the gold leaf leaves it.
class SpringEnvelopeTop extends StatefulWidget {
  final int day;
  const SpringEnvelopeTop({super.key, required this.day});

  @override
  State<SpringEnvelopeTop> createState() => SpringEnvelopeTopState();
}

class SpringEnvelopeTopState extends State<SpringEnvelopeTop> with TickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final AnimationController _fly = AnimationController(vsync: this, duration: Duration(milliseconds: (SpringMoment.sprayFor * 1000).round()));
  final _seal = GlobalKey();
  Animation<double>? _rise;
  OverlayEntry? _entry;
  bool _done = false;

  /// Whether the gold leaf is in the air (the tests ask).
  bool get flying => _fly.isAnimating;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_rise != null || _done) return;
    final a = ModalRoute.of(context)?.animation;
    if (a == null) return;
    _rise = a;
    if (a.isCompleted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _open());
    } else {
      a.addStatusListener(_onRise);
    }
  }

  void _onRise(AnimationStatus st) {
    if (st == AnimationStatus.completed) _open();
  }

  // the sheet stands: once, the seal swells and the gold flies
  void _open() {
    _rise?.removeStatusListener(_onRise);
    if (_done || !mounted) return;
    _done = true;
    if (!SpringMoment.spray || MediaQuery.of(context).disableAnimations) return;
    final box = _seal.currentContext?.findRenderObject(), over = Overlay.maybeOf(context, rootOverlay: true);
    if (box is! RenderBox || !box.hasSize || over == null) return;
    final from = box.localToGlobal(box.size.center(Offset.zero));
    _pop.forward(from: 0);
    _entry = OverlayEntry(builder: (_) => Positioned.fill(child: IgnorePointer(child: ExcludeSemantics(child: RepaintBoundary(child: CustomPaint(painter: SpringSprayPainter(_fly, from)))))));
    over.insert(_entry!);
    _fly.forward(from: 0).whenCompleteOrCancel(_land);
  }

  void _land() {
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
  }

  @override
  void dispose() {
    _rise?.removeStatusListener(_onRise);
    _pop.dispose();
    _fly.dispose();
    _land();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Palette.of(context).dark;
    // out to 1.16 and back, as the gold leaves
    final swell = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.16).chain(CurveTween(curve: Curves.easeOut)), weight: 45),
      TweenSequenceItem(tween: Tween(begin: 1.16, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 55),
    ]).animate(_pop);
    return SizedBox(
      height: SpringEnvelope.height,
      child: Stack(
        children: [
          Positioned.fill(child: ExcludeSemantics(child: CustomPaint(painter: SpringFlap(dark)))),
          Positioned(
            left: 16,
            right: 16,
            top: 25,
            child: Text(
              SpringEnvelope.dayLine(widget.day),
              key: const ValueKey('envDay'),
              textAlign: TextAlign.center,
              maxLines: 1,
              style: const TextStyle(fontFamily: cnSong, fontSize: 13, fontWeight: FontWeight.w700, height: 1.4, letterSpacing: 2, color: SpringEnvelope.words),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: SpringEnvelope.sealAt - SpringEnvelope.seal / 2,
            child: Center(
              child: ExcludeSemantics(
                child: ScaleTransition(
                  key: const ValueKey('envSeal'),
                  scale: swell,
                  child: Container(
                    key: _seal,
                    width: SpringEnvelope.seal,
                    height: SpringEnvelope.seal,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(center: Alignment(-.3, -.4), radius: .8, colors: SpringEnvelope.sealGold),
                      boxShadow: [BoxShadow(color: Color(0x4D5A1E0A), blurRadius: 6, offset: Offset(0, 2))],
                    ),
                    // the Song 「福」 sits a hair low in its line: lifted to stand in the middle of the seal
                    child: const Padding(
                      padding: EdgeInsets.only(bottom: 2),
                      child: Text('福', style: TextStyle(fontFamily: cnSong, fontSize: 27, fontWeight: FontWeight.w700, height: 1.0, color: SpringEnvelope.sealInk)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The envelope's open flap: red from the sheet's top edge down to a curve that hangs lowest in the middle, with a
/// fine gold line just inside the curve.
class SpringFlap extends CustomPainter {
  final bool dark;
  const SpringFlap(this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, c = dark ? SpringEnvelope.redDark : SpringEnvelope.red;
    final flap = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, SpringEnvelope.side)
      ..quadraticBezierTo(w / 2, SpringEnvelope.tip, 0, SpringEnvelope.side)
      ..close();
    canvas.drawPath(flap, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c).createShader(Offset.zero & Size(w, SpringEnvelope.height)));
    final edge = Path()
      ..moveTo(0, SpringEnvelope.side - 7)
      ..quadraticBezierTo(w / 2, SpringEnvelope.tip - 7, w, SpringEnvelope.side - 7);
    canvas.drawPath(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = SpringEnvelope.line.withValues(alpha: .8),
    );
  }

  @override
  bool shouldRepaint(SpringFlap o) => o.dark != dark;
}

/// Her line on four of the season's days, in Song. It stays on one line where the phone is wide enough. Where it is
/// not, it breaks after its first sentence, so no line ends on a stray character or two (seen on the real page before
/// 0.303.0 went out: the last day's line left 「钱。」 alone on a second line).
class SpringWish extends StatelessWidget {
  const SpringWish(this.wish, {super.key, required this.dark});
  final String wish;
  final bool dark;

  /// The line in two, after its first sentence; as it is when it has only one.
  static String broken(String s) {
    final i = s.indexOf('。');
    return i < 0 || i == s.length - 1 ? s : '${s.substring(0, i + 1)}\n${s.substring(i + 1)}';
  }

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontFamily: cnSong, fontSize: 17, fontWeight: FontWeight.w700, height: 1.45, letterSpacing: .2, color: SpringEnvelope.ink(dark));
    return LayoutBuilder(builder: (c, box) {
      final one = '「$wish」';
      final tp = TextPainter(text: TextSpan(text: one, style: style), textDirection: TextDirection.ltr, maxLines: 1, textScaler: MediaQuery.textScalerOf(c))..layout();
      final fits = tp.width <= box.maxWidth;
      tp.dispose();
      return Text(fits ? one : '「${broken(wish)}」', key: const ValueKey('envWish'), style: style);
    });
  }
}
