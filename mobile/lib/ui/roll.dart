import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The big number rolls like an odometer when the plan changes (the web app's odo): each digit spins up to its value,
/// the last one a little longer.
class Roll extends StatefulWidget {
  final String text;
  final int play;
  final TextStyle style;
  const Roll({super.key, required this.text, required this.play, required this.style});
  @override
  State<Roll> createState() => RollState();
}

class RollState extends State<Roll> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1110));
  @override
  void didUpdateWidget(Roll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.play != widget.play && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) c.forward(from: 0);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // measured with the same font the Text below draws in (a TextPainter reads no default text style)
    final st = DefaultTextStyle.of(context).style.merge(widget.style), h = st.fontSize! * st.height!;
    final tp = TextPainter(text: TextSpan(text: '0', style: st), textDirection: TextDirection.ltr)..layout();
    final dw = tp.width;
    final digits = widget.text.split('');
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        if (!c.isAnimating) return Text(widget.text, style: st);
        final cols = <Widget>[];
        for (var i = 0; i < digits.length; i++) {
          final d = int.tryParse(digits[i]);
          if (d == null) {
            cols.add(Text(digits[i], style: st));
            continue;
          }
          final k = digits.length - 1 - i, loops = math.max(1, 3 - k), total = (loops + 1) * 10;
          final ms = 850 + i * 130, v = const Cubic(.16, 1, .3, 1).transform((c.value * 1110 / ms).clamp(0.0, 1.0));
          final to = (loops * 10 + d) / total;
          // The window is one line tall, so mid-roll two digits share it. A soft fade at its top and bottom edges
          // keeps the half digits from reading as broken shapes; the resting digit sits inside the clear middle.
          cols.add(SizedBox(
            width: dw,
            height: h,
            child: ShaderMask(
              key: ValueKey('rollMask$i'),
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
                stops: [0, .14, .86, 1],
              ).createShader(r),
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  maxHeight: h * total,
                  child: Transform.translate(
                    offset: Offset(0, -h * total * to * v),
                    child: Column(children: [for (var j = 0; j < total; j++) SizedBox(height: h, child: Center(child: Text('${j % 10}', style: st)))]),
                  ),
                ),
              ),
            ),
          ));
        }
        return Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          // keeps the baseline for the "hours fasting" beside it
          SizedBox(width: 0, child: Opacity(opacity: 0, child: Text('0', style: st))),
          ...cols.map((w) => Baseline(baseline: tp.computeDistanceToActualBaseline(TextBaseline.alphabetic), baselineType: TextBaseline.alphabetic, child: w)),
        ]);
      },
    );
  }
}
