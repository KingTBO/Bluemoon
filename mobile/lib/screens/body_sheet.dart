// "Your body now": the sheet that Today's line and its swipe up open during a fast. On top a rough picture of where the
// body's energy comes from (the last meal, the sugar the liver stored, fat) with "now" on it; below it the stages of this
// fast on the person's own clock, each with its sign, the one the body is in opened.
//
// It is information, never a score: no numbers are read off the picture, no stage is a goal, a stage beyond the plan is
// never listed, and Care mode has no such sheet. Every claim keeps a source at the foot.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../core/core.dart';
import '../core/edition.dart';
import '../state/store.dart';
import '../ui/body_signs.dart';
import '../ui/fmt.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import '../core/now.dart';
import 'body_cn.dart';

int _now() => Now.ms();

/// What is happening in the body (the web app's NOWTX): n = name, s = the words after "Your body now:", t = the
/// explanation, m = what a person may notice (one calm line per stage, each backed by a source at the foot; 0.246.2).
const nowTx = <String, ({List<String> n, List<String> s, List<String> t, List<String> m})>{
  'digest': (
    n: ['Digesting', '消化中'],
    s: ['digesting', '消化中'],
    t: ['Your body is still running on your last meal. Blood sugar and insulin go up, then start to come down.', '身体还在用上一餐的能量。血糖和胰岛素先升高，然后开始回落。'],
    m: ['Comfortably full. There is nothing to notice yet, and water is fine at any time.', '饱腹感还在。这时不会有什么特别的感觉，随时都可以喝水。'],
  ),
  'settle': (
    n: ['Settling', '回落平稳'],
    s: ['settling', '回落平稳'],
    t: ['Digestion winds down. Blood sugar and insulin drift back to their resting levels.', '消化逐渐结束，血糖和胰岛素回到平时的水平。'],
    m: ['Usually nothing. A first light hunger can come and go on its own.', '通常没什么感觉。可能有一点轻微的饿，自己会过去。'],
  ),
  'sugar': (
    n: ['Stored sugar', '动用储存的糖'],
    s: ['using stored sugar', '动用储存的糖'],
    t: ['With no food coming in, your liver releases the sugar it stored (glycogen) to keep your blood sugar steady.', '没有食物进来，肝脏放出储存的糖（糖原），让血糖保持平稳。'],
    m: ['Hunger often comes around your usual mealtimes and eases by itself within an hour or so. Your thoughts may turn to food.', '饥饿感常在平时吃饭的时间出现，一小时左右会自己减轻。可能会更容易想到吃的。'],
  ),
  'switch': (
    n: ['Fat burning speeds up', '脂肪燃烧加快'],
    s: ['fat burning speeds up', '脂肪燃烧加快'],
    t: [
      'Fat release speeds up in this stretch, so more of your energy comes from fat. Your liver still holds a good part of its sugar, and ketones are only starting to rise. The timing differs with your last meal and how active you are.',
      '这一段脂肪释放加快，更多的能量来自脂肪。肝脏里储存的糖还剩不少，酮体才刚开始上升。具体时间因上一餐和活动量而不同。',
    ],
    m: ['Hunger comes in waves and passes. Energy can dip for a while and come back.', '饥饿感一阵一阵，会过去。精力可能有一阵低落，之后恢复。'],
  ),
  'fat': (
    n: ['New fuel', '新燃料'],
    s: ['running on the new fuel', '用上新燃料'],
    t: ['Fat is now the main fuel and ketones keep rising. Hunger tends to come in waves and pass.', '脂肪成为主要燃料，酮体继续上升。饥饿感往往一阵一阵，会过去。'],
    m: ['Hunger tends to come in waves rather than build. Your breath may smell a little different (that is the ketones), and a mild headache can come in your first long fasts. Drink water.', '饥饿感往往一阵一阵，而不是越来越重。呼出的气可能有一点特别的味道（那是酮体）；最初几次长时间断食可能有轻微头痛。多喝水。'],
  ),
  'long': (
    n: ['Long fast', '长时间断食'],
    s: ['a long fast', '长时间断食'],
    t: [
      'Ketones now supply more of your brain’s energy, and your body makes the sugar it still needs. Drink water, add a pinch of salt if you feel faint, and stop if you feel unwell.',
      '酮体为大脑提供更多能量，身体也会自己制造仍然需要的糖。多喝水，头晕时加一点点盐，不舒服就停下。',
    ],
    m: ['Feeling tired, a headache, light-headedness when you stand up, or a poor night’s sleep can all come. Sit down, drink water with a pinch of salt, and end the fast if it does not pass.', '可能会疲倦、头痛、站起来时头晕或睡不好。坐下来，喝点加了少许盐的水；不见好就结束断食。'],
  ),
};

///
/// Since 0.288.0 in 轻伴 and 0.314.0 in Bluemoon ([newStages]) the sheet is one page per stage (body_cn.dart), opened
/// on the stage [at] when a sign round Today's moon was tapped. The sheet below is Bluemoon's of before, behind that
/// switch.
void nowSheet(BuildContext context, Store s, {String? at}) {
  final cur = s.cur;
  if (cur == null || s.care) return;
  s.hintDo('body');
  if (newStages) return cnNowSheet(context, s, at: at);
  showSheet(context, (c) => _NowSheet(s: s, at: at));
}

/// The same sheet under a finger: Today's swipe up pulls it up. Null where a tap would open nothing.
SheetPull? pullNowSheet(BuildContext context, Store s) {
  if (s.cur == null || s.care) return null;
  s.hintDo('body');
  if (newStages) return cnPullNowSheet(context, s);
  return SheetPull.start(context, (c) => _NowSheet(s: s));
}

/// The colours of the fuel picture and of a lit stage: fat is the app's warm orange, sugar a cool grey, the
/// meal the palest. The part of the fast still ahead is the same three, paler.
class FuelColors {
  final bool dark;
  const FuelColors(this.dark);
  Color get fat => dark ? const Color(0xFFFF9F0A) : const Color(0xFFF28A1B);

  /// the orange for a sign or a line on a light surface, dark enough to read
  Color get fatInk => dark ? const Color(0xFFFF9F0A) : const Color(0xFFB85600);
  Color get onFat => const Color(0xFF1C1C1E);
  Color get fatAhead => dark ? const Color(0xFF8F5A12) : const Color(0xFFF7C58F);
  Color get sugar => dark ? const Color(0xFF6E7180) : const Color(0xFFB9BCC9);
  Color get sugarAhead => dark ? const Color(0xFF46484F) : const Color(0xFFD3D5DE);
  Color get meal => dark ? const Color(0xFF48484E) : const Color(0xFFE1E2E8);
  Color get mealAhead => dark ? const Color(0xFF2C2C30) : const Color(0xFFEDEEF2);
}

class _NowSheet extends StatefulWidget {
  final Store s;

  /// The stage to open on: a seal round Today's moon was tapped (0.311.0). Null opens on the stage now.
  final String? at;
  const _NowSheet({required this.s, this.at});
  @override
  State<_NowSheet> createState() => _NowSheetState();
}

class _NowSheetState extends State<_NowSheet> with SingleTickerProviderStateMixin {
  int? _open;
  final _atKey = GlobalKey();
  // the picture draws in once, up to now, as the sheet arrives
  late final AnimationController _draw = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  bool _started = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // a tapped seal's stage is the one that stands open, and the list comes up only as far as it takes to show it;
    // never a stage that is not listed
    final cur = widget.s.cur, ix = widget.at == null ? -1 : body.indexWhere((b) => b.id == widget.at);
    if (cur != null && ix >= 0 && ix < bodyShown(math.max(0.0, (_now() - cur.start) / H), cur.goalH)) {
      _open = ix;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final row = _atKey.currentContext;
        if (mounted && row != null) Scrollable.ensureVisible(row, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd, duration: MediaQuery.of(context).disableAnimations ? Duration.zero : const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
      });
    }
    // "now" moves while the sheet is open
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Reduce Motion: the picture is simply there
    if (MediaQuery.of(context).disableAnimations) {
      _draw.value = 1;
    } else {
      _draw.forward();
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _draw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), fc = FuelColors(pal.dark), z = zh ? 1 : 0;
    final reduce = MediaQuery.of(context).disableAnimations;
    String l(String en, String zz) => zh ? zz : en;
    final cur = widget.s.cur;
    if (cur == null) return const SizedBox.shrink();
    final t = _now(), elH = math.max(0.0, (t - cur.start) / H), now = bodyStage(elH), n = bodyShown(elH, cur.goalH), open = _open ?? now;
    int at(int i) => cur.start + body[i].from * H;
    // a clock time; with its day when that is not today ("last night 22:45")
    String when(int ms, {bool cap = false}) => dayKey(ms) == dayKey(t) ? clockMs(ms) : nearTxt(ms, t, zh, cap: cap);
    final goalMs = cur.start + (cur.goalH * H).round();

    // ----- the fuel picture -----
    final span = math.max(cur.goalH, elH);
    final f = fuelAt(elH);
    final parts = [
      (v: f.meal, en: 'your last meal', zh: '上一餐'),
      (v: f.sugar, en: 'sugar', zh: '糖'),
      (v: f.fat, en: 'fat', zh: '脂肪'),
    ]..sort((a, b) => b.v.compareTo(a.v));
    final picture = l('A rough picture of your energy now: mostly ${parts[0].en}, then ${parts[1].en}.', '能量来源示意：现在主要是${parts[0].zh}，其次是${parts[1].zh}。');
    final ts = MediaQuery.textScalerOf(context).scale(100) / 100;
    final cs = ts.clamp(1.0, 1.35);
    final ticks = [
      for (final h in fuelTicks(cur.goalH, span))
        (h: h, txt: clockMs(cur.start + (h * H).round()), cap: h == 0 ? l('Start', '开始') : (h == cur.goalH ? l('Goal', '目标') : '')),
    ];
    final sinceTxt = now == 0 ? l('Since ${when(at(0))}', '${when(at(0))} 开始') : l('Since about ${when(at(now))}', '约 ${when(at(now))} 开始');

    Widget legend(Color c, String s) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(s, style: TextStyle(fontSize: 12, height: 1.3, color: pal.label2)),
        ]);

    final hero = Container(
      key: const ValueKey('bodyHero'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: fc.fat.withValues(alpha: pal.dark ? .2 : .14), shape: BoxShape.circle),
            child: StageSign(body[now].id, size: 24, color: fc.fatInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nowTx[body[now].id]!.n[z], key: const ValueKey('bodyStage'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: -.3, color: pal.label)),
              const SizedBox(height: 2),
              Text(sinceTxt, style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2, fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Semantics(
          label: picture,
          image: true,
          child: ExcludeSemantics(
            child: AnimatedBuilder(
              animation: _draw,
              builder: (context, _) => CustomPaint(
                key: const ValueKey('fuelPicture'),
                size: Size(double.infinity, FuelPainter.heightFor(cs)),
                painter: FuelPainter(
                  span: span,
                  nowH: elH,
                  reveal: Curves.easeOutCubic.transform(_draw.value),
                  fc: fc,
                  ink: pal.label,
                  ink2: pal.label2,
                  knob: pal.card,
                  nowTxt: l('Now', '现在'),
                  ticks: ticks,
                  ts: cs,
                  flame: flameAt(elH, cur.goalH) != null,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        ExcludeSemantics(
          child: Wrap(spacing: 14, runSpacing: 4, children: [
            legend(fc.meal, l('Last meal', '上一餐')),
            legend(fc.sugar, l('Sugar', '糖')),
            legend(fc.fat, l('Fat', '脂肪')),
          ]),
        ),
        const SizedBox(height: 10),
        Text(
          l('A rough picture of where your energy comes from. Bodies differ, and this is not a measurement.', '能量来源的大致示意。因人而异，并非测量。'),
          style: TextStyle(fontSize: 13, height: 1.4, color: pal.label2),
        ),
      ]),
    );

    // ----- the stages of this fast -----
    Widget stage(int i) {
      final b = body[i], tx = nowTx[b.id]!, isNow = i == now, done = i < now, isOpen = open == i;
      final start = at(i);
      final timeTxt = isNow ? '${when(start, cap: true)} · ${l('Now', '现在')}' : (done ? when(start, cap: true) : l('About ${when(start)}', '约 ${when(start)}'));
      // how far into this stage, up to where it ends in this fast: the next stage, or the goal when that comes first
      final endH = math.min(b.to?.toDouble() ?? double.infinity, cur.goalH), bar = isNow && elH < endH && endH > b.from;
      final endMs = cur.start + (endH * H).round(), toGoal = endH == cur.goalH;
      final circle = Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isNow ? fc.fat : (done ? (pal.dark ? pal.tint.withValues(alpha: .16) : const Color(0xFFFFF7D1)) : pal.card),
          border: isNow ? null : Border.all(color: done ? pal.tint : pal.label3, width: 1.5),
          boxShadow: isNow ? [BoxShadow(color: fc.fat.withValues(alpha: .2), spreadRadius: 5)] : null,
        ),
        child: StageSign(b.id, size: 22, color: isNow ? fc.onFat : (done ? (pal.dark ? pal.tint : const Color(0xFF7A5C00)) : pal.label2)),
      );
      final card = Container(
        key: ValueKey('bodyText$i'),
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tx.t[z], style: TextStyle(fontSize: 15, height: 1.45, color: pal.label)),
          if (tx.m[z].isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(l('You may notice', '你可能会感觉到'), style: TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w600, color: pal.label2)),
            const SizedBox(height: 2),
            Text(tx.m[z], style: TextStyle(fontSize: 15, height: 1.45, color: pal.label)),
          ],
          if (bar) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                key: const ValueKey('bodyBar'),
                height: 6,
                child: Stack(children: [
                  Positioned.fill(child: ColoredBox(color: pal.fill)),
                  FractionallySizedBox(widthFactor: ((elH - b.from) / (endH - b.from)).clamp(0.0, 1.0), heightFactor: 1, child: ColoredBox(color: fc.fat)),
                ]),
              ),
            ),
            const SizedBox(height: 6),
            // The two ends of the bar: side by side while they fit, one under the other when the right one grows
            // ("Next about tomorrow 00:00" late in the evening), so neither is ever cut off.
            SizedBox(
              width: double.infinity,
              child: Wrap(key: const ValueKey('bodyBarEnds'), alignment: WrapAlignment.spaceBetween, spacing: 8, runSpacing: 2, children: [
                Text(
                  l('${durTxt(elH - b.from, false)} in this stage', '此阶段已 ${durTxt(elH - b.from, true)}'),
                  style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
                Text(
                  toGoal ? l('Goal ${when(goalMs)}', '目标 ${when(goalMs)}') : l('Next about ${when(endMs)}', '下一阶段约 ${when(endMs)}'),
                  style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ]),
            ),
          ],
        ]),
      );
      return Semantics(
        key: body[i].id == widget.at ? _atKey : null,
        button: true,
        expanded: isOpen,
        child: Pressable(
          onTap: () => setState(() => _open = isOpen ? -1 : i),
          child: CustomPaint(
            painter: _Rail(up: i > 0 ? (i <= now ? pal.tint : pal.label3) : null, down: i < n - 1 ? (i < now ? pal.tint : pal.label3) : null),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                circle,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text(timeTxt, style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2, fontFeatures: const [FontFeature.tabularFigures()])),
                            Text(tx.n[z], style: TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w600, color: done || isNow ? pal.label : pal.label2)),
                          ]),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 8, right: 2),
                          child: AnimatedRotation(
                            turns: isOpen ? -.25 : .25,
                            duration: Duration(milliseconds: reduce ? 0 : 250),
                            child: LineIcon(LineIcon.chev, size: 12, box: 14, stroke: 2, color: pal.label3),
                          ),
                        ),
                      ]),
                    ),
                    AnimatedSize(
                      duration: Duration(milliseconds: reduce ? 0 : 250),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: isOpen ? card : const SizedBox(width: double.infinity),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(l('Your body now', '身体此刻')),
      hero,
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
        child: Text(l('Stages of this fast', '这次断食的阶段'), style: TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w600, color: pal.label2)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (var i = 0; i < n; i++) stage(i)]),
      ),
      Note(
        l(
          'General information, not medical advice. Sources: Anton et al., Obesity, 2018; Cahill, Annu. Rev. Nutr., 2006; Browning et al., J. Lipid Res., 2012; Klein et al., Am. J. Physiol., 1993; Natalucci et al., Eur. J. Endocrinol., 2005; Anderson, Obesity, 2015; Finnell et al., BMC Complement. Altern. Med., 2018.',
          '仅为一般知识，不是医疗建议。来源：Anton et al., Obesity, 2018；Cahill, Annu. Rev. Nutr., 2006；Browning et al., J. Lipid Res., 2012；Klein et al., Am. J. Physiol., 1993；Natalucci et al., Eur. J. Endocrinol., 2005；Anderson, Obesity, 2015；Finnell et al., BMC Complement. Altern. Med., 2018。',
        ),
        size: 13,
      ),
    ]);
  }
}

/// The line that joins the stages: through the middle of the 44 pt circles, above and below this row's own.
class _Rail extends CustomPainter {
  final Color? up, down;
  _Rail({this.up, this.down});
  @override
  void paint(Canvas canvas, Size size) {
    Paint p(Color c) => Paint()
      ..color = c
      ..strokeWidth = 2;
    if (up != null) canvas.drawLine(const Offset(22, 0), const Offset(22, 8), p(up!));
    if (down != null) canvas.drawLine(const Offset(22, 52), Offset(22, size.height), p(down!));
  }

  @override
  bool shouldRepaint(_Rail o) => o.up != up || o.down != down;
}

/// The fuel picture: three bands stacked to the full height (fat at the foot, the liver's sugar on it, the meal above),
/// across the hours of this fast. What is behind "now" is in full colour, what is ahead is pale.
class FuelPainter extends CustomPainter {
  final double span, nowH, reveal, ts;
  final FuelColors fc;
  final Color ink, ink2, knob;
  final String nowTxt;
  final List<({double h, String txt, String cap})> ticks;
  /// The flame sits on the dot for now once fat burning has sped up (flameAt), like the flame beside Today's line.
  final bool flame;
  FuelPainter({required this.span, required this.nowH, required this.reveal, required this.fc, required this.ink, required this.ink2, required this.knob, required this.nowTxt, required this.ticks, this.ts = 1, this.flame = false});

  static const plotH = 118.0;
  static double _top(double ts) => 15 * ts + 7;
  static double heightFor(double ts) => _top(ts) + plotH + 5 + 2 * 14 * ts;

  /// Where "now" was last drawn, 0..1 across the picture (tests).
  @visibleForTesting
  static double lastNow = -1;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, top = _top(ts), bottom = top + plotH;
    double x(double h) => span <= 0 ? 0 : (h / span).clamp(0.0, 1.0) * w;
    const steps = 96;
    final fat = Path()..moveTo(0, bottom), sugar = Path()..moveTo(0, bottom);
    for (var i = 0; i <= steps; i++) {
      final h = span * i / steps, f = fuelAt(h), px = w * i / steps;
      fat.lineTo(px, bottom - f.fat * plotH);
      sugar.lineTo(px, bottom - (f.fat + f.sugar) * plotH);
    }
    fat
      ..lineTo(w, bottom)
      ..close();
    sugar
      ..lineTo(w, bottom)
      ..close();
    final plot = Rect.fromLTWH(0, top, w, plotH);
    void bands(Color meal, Color sg, Color ft) {
      canvas.drawRect(plot, Paint()..color = meal);
      canvas.drawPath(sugar, Paint()..color = sg);
      canvas.drawPath(fat, Paint()..color = ft);
    }

    // before any fast (nowH under 0; 轻伴's Days, 0.325.0) there is no "now": the whole picture in its colours, no mark
    final ahead = nowH < 0;
    final nowAt = (ahead ? span : math.min(nowH, span)) * reveal, nx = x(nowAt);
    lastNow = w <= 0 || ahead ? -1 : nx / w;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(plot, const Radius.circular(10)));
    bands(fc.mealAhead, fc.sugarAhead, fc.fatAhead);
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, top, nx, bottom));
    bands(fc.meal, fc.sugar, fc.fat);
    canvas.restore();
    canvas.restore();

    // now: a line down the picture, its dot where fat's share ends, and the word above it
    final line = Paint()
      ..color = ink
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    if (!ahead) {
      canvas.drawLine(Offset(nx, top - 4), Offset(nx, bottom), line);
      final ky = bottom - fuelAt(nowAt).fat * plotH;
      final kr = flame ? 10.0 : 5.0;
      canvas.drawCircle(Offset(nx, ky), kr, Paint()..color = knob);
      canvas.drawCircle(
        Offset(nx, ky),
        kr,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      if (flame) paintFlame(canvas, Offset(nx, ky), 13);
    }
    TextPainter tp(String s, Color c, FontWeight fw, double fs) => TextPainter(
          text: TextSpan(text: s, style: TextStyle(fontFamily: kFont, fontSize: fs * ts, height: 1.2, fontWeight: fw, color: c, fontFeatures: const [FontFeature.tabularFigures()])),
          textDirection: TextDirection.ltr,
        )..layout();
    if (!ahead) {
      final np = tp(nowTxt, ink, FontWeight.w600, 12);
      np.paint(canvas, Offset((nx - np.width / 2).clamp(0.0, math.max(0.0, w - np.width)), 0));
    }

    // the clock under it: the start, a few steps, the goal
    for (final t in ticks) {
      final a = tp(t.txt, ink2, FontWeight.w400, 11), tx = x(t.h);
      double place(TextPainter p) => (t.h == 0 ? 0.0 : (tx - p.width / 2)).clamp(0.0, math.max(0.0, w - p.width));
      a.paint(canvas, Offset(place(a), bottom + 5));
      if (t.cap.isNotEmpty) {
        final b = tp(t.cap, ink2, FontWeight.w400, 11);
        b.paint(canvas, Offset(place(b), bottom + 5 + 14 * ts));
      }
    }
  }

  @override
  bool shouldRepaint(FuelPainter o) => o.span != span || o.nowH != nowH || o.reveal != reveal || o.fc.dark != fc.dark || o.ink != ink || o.nowTxt != nowTxt || o.ts != ts || o.flame != flame || o.ticks.length != ticks.length;
}
