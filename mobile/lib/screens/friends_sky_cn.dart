// 轻伴's Friends sky under the 24 solar terms (look A+C, Tengbo, 6 Dec 2026): 宣纸 paper instead of the lavender sky, the
// group as the term's lunar mansion (宿) in thin ink lines, and on the right the term's name in vertical brush script with a
// 节气 seal, its dates in Chinese numerals, and the pentad's old line (七十二候) with a plain gloss, which changes every five
// days. A chip at the bottom left opens all 24 terms. Only the China edition draws it; Bluemoon keeps the star signs.
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';

import '../core/solar_terms.dart';
import '../native/haptics.dart';
import '../ui/sheet.dart';
import '../ui/spring_look.dart';
import '../ui/theme.dart';
import 'friends_hero.dart';
import 'friends_sky.dart';

/// The two typefaces, bundled only with the characters the terms use (assets/fonts/, SIL OFL 1.1): Ma Shan Zheng for the
/// brush names and Noto Serif SC for the 宋体 lines.
const cnBrush = 'QingbanBrush', cnSong = 'QingbanSong';

/// 楷体 for the sentence under the moon on the pull-down page (0.316.0): LXGW WenKai, cut down to those sentences
/// (tool/cn_fonts.sh). The iPhone has no 楷 of its own (Kaiti SC is only there once someone downloads it), so it travels
/// with the app.
const cnKai = 'QingbanKai';

/// What the paper sky shows on one day.
class CnSky {
  final TermDay day;
  final List<List<int>> slots; // the term's ten places, lifted for a shorter panel
  const CnSky(this.day, this.slots);
  factory CnSky.of(TermDay d, [int up = 0]) => CnSky(d, termSlots(d.term, up));
  SolarTerm get term => day.term;
  Color get accent => Color(seasonInk[term.season]!);
}

/// The paper's colours: ink, the grey-brown of the dates, the gloss, 朱砂 seal red.
class CnInk {
  final bool dark;
  const CnInk(this.dark);
  Color get ink => dark ? const Color(0xFFEDE3D0) : const Color(0xFF2E2D2A);
  Color get soft => dark ? const Color(0xFFB3A891) : const Color(0xFF6D6658);
  Color get gloss => dark ? const Color(0xFFA39985) : const Color(0xFF7A7264);
  static const seal = Color(0xFFB7312C), sealText = Color(0xFFF6EBDD), ochre = Color(0xFFC08A4B);
}

/// Characters one under another, as old books are set.
class VText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final double step;
  const VText(this.text, {super.key, required this.style, required this.step});
  @override
  Widget build(BuildContext context) {
    final w = (style.fontSize ?? 14) * 1.25;
    return ExcludeSemantics(
      child: SizedBox(
        width: w,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final ch in text.runes.map(String.fromCharCode))
            ch == ' ' || ch == '　'
                ? SizedBox(height: ch == ' ' ? step * .5 : step)
                : SizedBox(height: step, child: Center(child: Text(ch, textScaler: TextScaler.noScaling, style: style.copyWith(height: 1)))),
        ]),
      ),
    );
  }
}

/// The 节气 seal: 朱砂 red with a thin paper line inside.
class CnSeal extends StatelessWidget {
  final String text;
  final double size, font;
  const CnSeal(this.text, {super.key, this.size = 30, this.font = 11});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: CnInk.seal, borderRadius: BorderRadius.circular(3)),
        child: Container(
          margin: const EdgeInsets.all(2.5),
          alignment: Alignment.center,
          decoration: BoxDecoration(border: Border.all(color: CnInk.sealText.withValues(alpha: .85), width: 1), borderRadius: BorderRadius.circular(1.5)),
          child: Text(text, textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: cnSong, fontSize: font, height: 1.05, fontWeight: FontWeight.w700, color: CnInk.sealText)),
        ),
      );
}

/// The faint things on the paper behind the group: the dotted 黄道 (the sun's path) and a few loose stars.
class CnPaper extends CustomPainter {
  final int seed;
  final bool dark;
  CnPaper(this.seed, this.dark);
  @override
  void paint(Canvas c, Size s) {
    final path = Path()
      ..moveTo(-10, 30)
      ..cubicTo(120, 130, 220, 250, 370, 352);
    final p = Paint()
      ..color = CnInk.ochre.withValues(alpha: dark ? .35 : .45)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 6) {
        final t = m.getTangentForOffset(d);
        if (t != null) c.drawCircle(t.position, .55, p..style = PaintingStyle.fill);
      }
    }
    final ink = CnInk(dark).ink;
    for (var i = 0; i < 8; i++) {
      final o = Offset(((i * 97 + seed * 53) % 240 + 15).toDouble(), ((i * 71 + seed * 37) % 300 + 30).toDouble());
      if (i % 3 == 0) {
        c.drawCircle(o, 2.2, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = ink.withValues(alpha: .3));
      } else {
        c.drawCircle(o, 1.6, Paint()..color = (i % 3 == 1 ? CnInk.seal : ink).withValues(alpha: .3));
      }
    }
  }

  @override
  bool shouldRepaint(CnPaper o) => o.seed != seed || o.dark != dark;
}

/// The mansion's lines: solid between two friends, dotted where a place is still open.
class CnLines extends CustomPainter {
  final List<List<int>> slots, edges;
  final int n; // people
  final Color c;

  /// The lit sky (0.259.0): the lines between people turn 朱砂 red, drawn one after another as [lit] goes 0 to 1.
  final double lit;
  final Color litC;
  CnLines(this.slots, this.edges, this.n, this.c, {this.lit = -1, this.litC = const Color(0x00000000)});
  @override
  void paint(Canvas canvas, Size size) {
    Offset p(int i) => Offset(slots[i][0].toDouble(), slots[i][1].toDouble());
    final solid = Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    final dot = Paint()
      ..color = c.withValues(alpha: c.a * .75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (final e in edges) {
      final a = p(e[0]), b = p(e[1]);
      if (e[0] < n && e[1] < n) {
        canvas.drawLine(a, b, solid);
      } else {
        final m = (Path()
              ..moveTo(a.dx, a.dy)
              ..lineTo(b.dx, b.dy))
            .computeMetrics()
            .first;
        for (var d = 0.0; d < m.length; d += 8) {
          canvas.drawPath(m.extractPath(d, math.min(d + 2, m.length)), dot);
        }
      }
    }
    if (lit > 0) {
      final red = Paint()
        ..color = litC
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      final on = [for (final e in edges) if (e[0] < n && e[1] < n) e];
      for (var i = 0; i < on.length; i++) {
        final k = (lit.clamp(0.0, 1.0) * on.length - i).clamp(0.0, 1.0);
        if (k <= 0) break;
        final a = p(on[i][0]), b = p(on[i][1]);
        canvas.drawLine(a, Offset.lerp(a, b, k)!, red);
      }
    }
  }

  @override
  bool shouldRepaint(CnLines o) => o.n != n || o.c != c || o.lit != lit || o.litC != litC || !identical(o.slots, slots);
}

/// The right-hand column and the bottom line of the paper sky (drawn over the board, under the stars).
List<Widget> cnSkyParts(BuildContext context, CnSky cn, {VoidCallback? onTerms}) {
  final ink = CnInk(Palette.of(context).dark), d = cn.day, t = cn.term;
  final song = TextStyle(fontFamily: cnSong, color: ink.ink);
  return [
    Positioned(right: 16, top: 18, child: VText(t.zh, step: 50, style: TextStyle(fontFamily: cnBrush, fontSize: 46, color: ink.ink))),
    Positioned(right: 66, top: 22, child: VText(termDates(d), step: 14.5, style: song.copyWith(fontSize: 12, color: ink.soft))),
    const Positioned(right: 24, top: 124, child: ExcludeSemantics(child: CnSeal('节\n气'))),
    Positioned(left: 295.25, top: 168, child: Container(width: 1.5, height: 150, color: cn.accent.withValues(alpha: .55))),
    Positioned(right: 18, top: 168, child: VText('${houNames[d.hou]}　${t.hou[d.hou]}', step: 18, style: song.copyWith(fontSize: 15, fontWeight: FontWeight.w700))),
    Positioned(right: 42, top: 168, child: VText(t.gloss[d.hou], step: 13.5, style: song.copyWith(fontSize: 11.5, color: ink.gloss))),
    // the whole line for a screen reader, once
    Positioned(
      right: 0,
      top: 0,
      width: 100,
      height: 330,
      child: Semantics(label: '${t.zh}，${termDates(d)}。${houNames[d.hou]}：${t.hou[d.hou]}，${t.gloss[d.hou]}', child: const SizedBox.expand()),
    ),
    Positioned(
      left: 12,
      bottom: 12,
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        if (onTerms != null)
          Semantics(
            button: true,
            label: '二十四节气',
            hint: '看看一年的二十四个节气',
            excludeSemantics: true,
            child: Pressable(key: const ValueKey('frSign'), scale: .97, haptic: 'light', onTap: onTerms, child: CnChip(ink: ink)),
          ),
        Padding(
          padding: EdgeInsets.only(left: onTerms != null ? 10 : 4),
          child: Text('${t.xiu}宿', key: const ValueKey('frXiu'), textScaler: TextScaler.noScaling, style: song.copyWith(fontSize: 12, letterSpacing: 2, color: ink.soft)),
        ),
      ]),
    ),
  ];
}

/// "二十四节气 ›" on the paper.
class CnChip extends StatelessWidget {
  final CnInk ink;
  const CnChip({super.key, required this.ink});
  @override
  Widget build(BuildContext context) => Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: (ink.dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF)).withValues(alpha: ink.dark ? .25 : .55),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ink.ink.withValues(alpha: .25), width: 1),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('二十四节气', textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: cnSong, fontSize: 13, height: 1.2, color: ink.ink)),
          const SizedBox(width: 6),
          Text('›', textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 14, height: 1.1, color: ink.soft)),
        ]),
      );
}

// ---------- all 24 (the chip) ----------
// In place of Bluemoon's "Skies of the year": the year's 24 terms on a ring, this one as a red seal at the top and the
// seasons in brush inside. A tap on any name shows when it comes, the mansion the sun is in, and its three pentads.
void frTermsSheet(BuildContext context, TermDay now) => frSheet(context, (c) => _Terms(now: now));

class _Terms extends StatefulWidget {
  final TermDay now;
  const _Terms({required this.now});
  @override
  State<_Terms> createState() => _TermsState();
}

class _TermsState extends State<_Terms> with SingleTickerProviderStateMixin {
  // The ring is a dial (Tengbo picked A, 6 Dec 2026): it turns under the finger, a flick keeps it going, and it comes to rest
  // with one term under the red pointer at the top. [_rot] is where it stands, in terms (24 a turn); the chosen term is
  // the one nearest the pointer, and the card below follows it with a light tick for each term that passes.
  late int _sel = widget.now.i;
  late double _rot = widget.now.i.toDouble();
  late final AnimationController _spin = AnimationController.unbounded(vsync: this)..addListener(_spun);
  bool _ticks = true; // a tap on a term goes straight there: no ticks, the card already shows it
  double? _last; // the finger's angle a moment ago

  static int _wrap(int i) => (i % 24 + 24) % 24;

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  void _spun() => _turnTo(_spin.value);

  void _turnTo(double r) {
    final was = _sel;
    setState(() {
      _rot = r;
      if (_ticks) _sel = _wrap(r.round());
    });
    if (_ticks && _sel != was) Haptics.play('select');
  }

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Comes to rest on [to] (a whole term), starting at [v] terms a second.
  void _settle(double to, double v) {
    if (_still) {
      _spin.stop();
      _turnTo(to);
      _ticks = true;
      return;
    }
    _spin.value = _rot;
    _spin.animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 170, damping: 26), _rot, to, v)).whenCompleteOrCancel(() => _ticks = true);
  }

  void _pick(int i) {
    if (i == _sel) return;
    Haptics.play('select');
    final d = ((i - _sel) % 24 + 36) % 24 - 12; // the short way round
    _ticks = false;
    setState(() => _sel = i);
    _settle((_rot.round() + d).toDouble(), 0);
  }

  double _angle(Offset p, double ctr) => math.atan2(p.dy - ctr, p.dx - ctr);

  void _start(DragStartDetails d, double ctr) {
    _spin.stop();
    _ticks = true;
    _last = (d.localPosition - Offset(ctr, ctr)).distance > 16 ? _angle(d.localPosition, ctr) : null;
  }

  void _drag(DragUpdateDetails d, double ctr) {
    if ((d.localPosition - Offset(ctr, ctr)).distance < 16) return; // too near the middle to tell which way it turns
    final a = _angle(d.localPosition, ctr), was = _last;
    _last = a;
    if (was == null) return;
    var da = a - was;
    if (da > math.pi) da -= 2 * math.pi;
    if (da < -math.pi) da += 2 * math.pi;
    _turnTo(_rot - da / (2 * math.pi) * 24); // the ring goes the finger's way
  }

  void _end(DragEndDetails d, Offset at, double ctr) {
    _last = null;
    final rel = at - Offset(ctr, ctr), r2 = rel.distanceSquared, v = d.velocity.pixelsPerSecond;
    // the flick's speed round the middle, in terms a second (a quarter turn a second at most past a few terms)
    var tv = r2 < 256 ? 0.0 : -((rel.dx * v.dy - rel.dy * v.dx) / r2) / (2 * math.pi) * 24;
    tv = tv.clamp(-40.0, 40.0);
    final to = (_rot + (_still ? 0 : tv * .28)).roundToDouble();
    _settle(to, tv);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Palette.of(context).dark, ink = CnInk(dark);
    final now = widget.now, t = solarTerms[_sel], isNow = _sel == now.i;
    // when the chosen term comes next (or this one, now)
    final ahead = ((_sel - now.i) % 24 + 24) % 24;
    final span = isNow ? (now.from, now.to) : termSpan(t, now.from.add(Duration(days: (ahead * 15.22).round())));
    final days = isNow ? termDates(now) : termDates(TermDay(t, 0, span.$1, span.$2));
    final song = TextStyle(fontFamily: cnSong, color: ink.ink);
    // small red words on a dark sheet take the lighter red (the seal's own red is 2.6 to 1 there)
    final red = dark ? SpringColors.nightWord : CnInk.seal;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SheetHead('二十四节气', lede: '太阳每走十五度，便是一个节气。'),
      const SizedBox(height: 8),
      LayoutBuilder(builder: (context, box) {
        final w = math.min(box.maxWidth - 32, 312.0), r = w * .38, ctr = w / 2;
        double ang(int i) => ((i - _rot) / 24) * 2 * math.pi - math.pi / 2;
        Offset? at;
        return Center(
          child: Semantics(
            label: '二十四节气转盘',
            value: t.zh,
            increasedValue: solarTerms[_wrap(_sel + 1)].zh,
            decreasedValue: solarTerms[_wrap(_sel - 1)].zh,
            onIncrease: () => _pick(_wrap(_sel + 1)),
            onDecrease: () => _pick(_wrap(_sel - 1)),
            // the dial wins over the sheet's own pull: a turn starts after a few points of movement, before a scroll would
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(gestureSettings: const DeviceGestureSettings(touchSlop: 4)),
              child: GestureDetector(
                key: const ValueKey('termDial'),
                dragStartBehavior: DragStartBehavior.down, // the turn counts from where the finger came down
                behavior: HitTestBehavior.opaque,
                onPanStart: (d) => _start(d, ctr),
                onPanUpdate: (d) {
                  at = d.localPosition;
                  _drag(d, ctr);
                },
                onPanEnd: (d) => _end(d, at ?? Offset(ctr, 0), ctr),
                onPanCancel: () => _settle(_rot.roundToDouble(), 0),
                child: SizedBox(
                  key: const ValueKey('termRing'),
                  width: w,
                  height: w,
                  child: Stack(clipBehavior: Clip.none, children: [
                    Positioned.fill(child: CustomPaint(painter: _Ring(r, ink.ink, (_rot - _rot.floorToDouble()) / 24 * 2 * math.pi))),
                    Positioned(left: ctr - 6, top: ctr - r - 36, child: CustomPaint(key: const ValueKey('termPointer'), size: const Size(12, 8), painter: _Pointer(CnInk.seal))),
                    for (final (s, i) in [('春', 3), ('夏', 9), ('秋', 15), ('冬', 21)])
                      Positioned(
                        left: ctr + r * .5 * math.cos(ang(i)) - 18,
                        top: ctr + r * .5 * math.sin(ang(i)) - 18,
                        child: ExcludeSemantics(child: SizedBox(width: 36, height: 36, child: Center(child: Text(s, textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: cnBrush, fontSize: 28, color: (dark && s == '冬' ? ink.ink : Color(seasonInk[s]!)).withValues(alpha: dark ? .9 : 1)))))),
                      ),
                    for (var i = 0; i < 24; i++)
                      Positioned(
                        left: ctr + r * math.cos(ang(i)) - 22,
                        top: ctr + r * math.sin(ang(i)) - 22,
                        child: Semantics(
                          button: true,
                          selected: i == _sel,
                          label: solarTerms[i].zh,
                          child: GestureDetector(
                            key: ValueKey('term-${solarTerms[i].k}'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _pick(i),
                            child: SizedBox(
                              width: 44,
                              height: 44,
                              child: Center(
                                child: i == _sel
                                    ? CnSeal(solarTerms[i].zh, size: 34, font: 12)
                                    : Text(solarTerms[i].zh,
                                        textScaler: TextScaler.noScaling,
                                        style: song.copyWith(fontSize: 13, color: i == now.i ? red : ink.soft, fontWeight: i == now.i ? FontWeight.w700 : FontWeight.w400)),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          ),
        );
      }),
      const SizedBox(height: 8),
      Container(
        key: ValueKey('termCard-${t.k}'),
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(color: SkyInk.of(context).sky[1], borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Text(t.zh, textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: cnBrush, fontSize: 30, height: 1.1, color: ink.ink)),
            const SizedBox(width: 10),
            if (isNow) CnSeal('此刻', size: 26, font: 9.5),
          ]),
          const SizedBox(height: 6),
          Text('$days · 太阳在${t.xiu}宿', key: const ValueKey('termWhen'), style: song.copyWith(fontSize: 13, height: 1.4, color: ink.soft)),
          const SizedBox(height: 10),
          for (var h = 0; h < 3; h++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 40, child: Text(houNames[h], style: song.copyWith(fontSize: 13, height: 1.45, color: isNow && h == now.hou ? red : ink.soft, fontWeight: isNow && h == now.hou ? FontWeight.w700 : FontWeight.w400))),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: t.hou[h], style: song.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
                      TextSpan(text: '  ${t.gloss[h]}', style: song.copyWith(fontSize: 13, color: ink.gloss)),
                    ]),
                    style: const TextStyle(height: 1.4),
                  ),
                ),
              ]),
            ),
        ]),
      ),
      const SizedBox(height: 8),
    ]);
  }
}

class _Ring extends CustomPainter {
  final double r, turn; // turn: how far the dial stands between two terms, so the dividers turn with it
  final Color c;
  _Ring(this.r, this.c, this.turn);
  @override
  void paint(Canvas canvas, Size s) {
    final o = s.center(Offset.zero), p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = c.withValues(alpha: .22);
    canvas.drawCircle(o, r + 24, p);
    canvas.drawCircle(o, r - 24, p);
    final tick = Paint()
      ..strokeWidth = 1
      ..color = c.withValues(alpha: .14);
    for (var i = 0; i < 24; i++) {
      final a = (i + .5) / 24 * 2 * math.pi - turn;
      canvas.drawLine(o + Offset(math.cos(a), math.sin(a)) * (r - 24), o + Offset(math.cos(a), math.sin(a)) * (r + 24), tick);
    }
  }

  @override
  bool shouldRepaint(_Ring o) => o.r != r || o.c != c || o.turn != turn;
}

/// The small red pointer above the dial: the term under it is the one on the card.
class _Pointer extends CustomPainter {
  final Color c;
  _Pointer(this.c);
  @override
  void paint(Canvas canvas, Size s) => canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(s.width, 0)
          ..lineTo(s.width / 2, s.height)
          ..close(),
        Paint()..color = c,
      );
  @override
  bool shouldRepaint(_Pointer o) => o.c != c;
}
