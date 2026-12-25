// "Your last fast": the quick look back that Today's swipe up (and the "Last fast" line) opens once a fast is over, in
// the eating window and after it, until the next fast starts. Tengbo, 2026-12-03 ("when the fasting is done, swipe up
// from the bottom can trigger the quick summary of your last fast"; picked "A · Quick summary").
//
// One screen: the hours, the goal, when it ran, the stages it passed with the flame lit, how it felt. Like "Your body
// now" it is information, never a score: no calories, no numbers read off a picture, and only the stages inside the
// plan (a 16 hour plan never lists the 18 hour stage, however long the fast ran). Care mode keeps the hours, the times
// and the feel; a Ramadan fast has no such sheet. Signed out, it keeps the offer to sign in that the end of this fast
// made (SaveCard), until its ✕ or a sign-in.
//
// Since 0.315.0 the stages are one line of time, in both apps (Tengbo, 2026-12-25, of the sheet on his phone: "我觉得
// 我们需要可以改进一下这个UI"; from three ways on real pages he picked "乙 一条时间线" over the same sheet tidied and over
// the line with a moon beside the hours). The hours stand on the sheet itself, no card round them; under them the
// stages go down one line, each with its sign, its name and the clock time the fast came to it; from "Fat burning
// speeds up" on the line is the body's warm orange and that row says for how long, once (the sentence under the
// stages said it a second time). The sheet wears the page's colours as "Your plan" does: ink where the yellow was, and
// in 轻伴's 节后轻断季 the paper, seal red and Song digits. "Edit times" is one quiet line: it is the step used least.
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../core/core.dart';
import '../core/edition.dart';
import '../native/haptics.dart';
import '../state/store.dart';
import '../ui/body_signs.dart';
import '../ui/fmt.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import '../ui/sky.dart';
import 'body_cn.dart' show CnBodyLook;
import 'body_sheet.dart' show FuelColors, nowTx;
import 'eat_again.dart';
import 'friends_sky_cn.dart' show cnSong;
import 'save_card.dart';
import 'today_sheets.dart' show editFastSheet;
import '../core/now.dart';

int _now() => Now.ms();

/// The fast the sheet looks back on: the last one that ended, while no fast runs. Null where there is nothing to show
/// (no fast yet, a fast running, or a Ramadan fast).
Fast? lastSheetFast(Store s) {
  if (s.cur != null) return null;
  final f = s.lastFast;
  if (f == null || !f.ended || f.plan == 'ramadan' || f.plan == 'sunna') return null;
  return f;
}

/// The page's colours for the sheet, as "Your plan" and "Moon and sun" have them (0.309.0): the paper's in 轻伴's
/// 节后轻断季, the phone's own everywhere else. Null on the Today of before 0.311.0.
CnBodyLook? _look(BuildContext context) => newToday ? CnBodyLook.of(SkyScope.of(context), Palette.of(context)) : null;
Widget _sheet(Store s, Fast f, CnBodyLook? cn) => cn?.wrap(_LastSheet(s: s, f: f, cn: cn)) ?? _LastSheet(s: s, f: f);
SheetLook? _frame(CnBodyLook? cn) => cn != null && cn.paper ? cn.sheet : null;

void lastFastSheet(BuildContext context, Store s) {
  final f = lastSheetFast(s);
  if (f == null) return;
  final cn = _look(context);
  showSheet(context, (c) => _sheet(s, f, cn), look: _frame(cn));
}

/// The same sheet under a finger: Today's swipe up after a fast. Null where a tap would open nothing.
SheetPull? pullLastSheet(BuildContext context, Store s) {
  final f = lastSheetFast(s);
  if (f == null) return null;
  final cn = _look(context);
  return SheetPull.start(context, (c) => _sheet(s, f, cn), look: _frame(cn));
}

/// The stages a finished fast passed: the ones it reached that begin inside its plan (the first always).
List<int> stagesPassed(Fast f) {
  final h = hours(f);
  return [
    for (var i = 0; i < body.length; i++)
      if (i == 0 || (body[i].from <= h && body[i].from < f.goalH)) i,
  ];
}

/// How long fat burning had sped up by the end of the fast, counted no further than the goal; null when the fast never
/// got there (shorter than 12 hours, or a plan of 12 hours or less, which never lights the flame).
double? flameSpell(Fast f) {
  final h = math.min(hours(f), f.goalH);
  if (f.goalH <= flameFromH || h <= flameFromH) return null;
  return h - flameFromH;
}

/// The stage signs' circle on the line of time, in points.
const double lastSign = 34;

class _LastSheet extends StatefulWidget {
  final Store s;
  final Fast f;

  /// The page's colours (null on the Today of before 0.311.0, which keeps the phone's own with the yellow).
  final CnBodyLook? cn;
  const _LastSheet({required this.s, required this.f, this.cn});
  @override
  State<_LastSheet> createState() => _LastSheetState();
}

class _LastSheetState extends State<_LastSheet> {
  late String? feel = widget.f.feel;

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), fc = FuelColors(pal.dark), z = zh ? 1 : 0, s = widget.s, f = widget.f;
    String l(String en, String zz) => zh ? zz : en;
    final cn = widget.cn, paper = cn?.paper ?? false;
    final t = _now(), hrs = hours(f), done = isDone(f), goal = durTxt(f.goalH, zh), cm = s.care;
    final m = (hrs * 60).round(), a = m ~/ 60, b = m % 60;
    // the mark and the warm colour: ink and the body's orange, and on the season's paper its seal red for both
    final mark = cn == null ? pal.tint : (paper ? cn.lit : pal.label), onMark = cn == null ? pal.onTint : (paper ? cn.onLit : pal.bg);
    final hot = paper ? cn!.lit : fc.fat, hotInk = paper ? cn!.litInk : fc.fatInk;
    final big = TextStyle(fontFamily: paper ? cnSong : null, fontSize: 48, fontWeight: FontWeight.w600, height: 1.05, letterSpacing: -1, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]);
    final small = big.copyWith(fontSize: 22, letterSpacing: 0, color: pal.label2);
    final num = TextStyle(fontSize: 13, height: 1.3, color: pal.label2, fontFeatures: const [FontFeature.tabularFigures()]);

    // the hours are the sheet's own first line: no card round them, so the one card below is the fast's line of time
    final hero = Padding(
      key: const ValueKey('lastHero'),
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(
          TextSpan(children: [
            TextSpan(text: '$a', style: big),
            TextSpan(text: l(' h', ' 小时'), style: small),
            if (b > 0) TextSpan(text: ' $b', style: big),
            if (b > 0) TextSpan(text: l(' m', ' 分'), style: small),
          ]),
          key: const ValueKey('lastHours'),
        ),
        const SizedBox(height: 10),
        Row(children: [
          if (done) ...[
            Container(
              key: const ValueKey('lastMark'),
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: mark, shape: BoxShape.circle),
              child: LineIcon(LineIcon.check, size: 14, stroke: 3, color: onMark),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              done ? l('Your $goal goal, reached', '你的 ${goal.replaceAll(' 小时', '小时')}目标，达成了') : l('of your $goal goal', '目标是 ${goal.replaceAll(' 小时', '小时')}'),
              style: TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.w600, color: pal.label),
            ),
          ),
        ]),
        const SizedBox(height: 4),
        Text(
          l('${nearTxt(f.start, t, zh, cap: true)} to ${nearTxt(f.end!, t, zh)}', '${nearTxt(f.start, t, zh)} 到${nearTxt(f.end!, t, zh)}'),
          key: const ValueKey('lastWhen'),
          style: num.copyWith(fontSize: 14),
        ),
      ]),
    );

    // ----- the stages it passed, down one line of time -----
    final passed = stagesPassed(f), spell = flameSpell(f);
    // where fat burning sped up: from that row on the line is warm
    final hotAt = spell == null ? -1 : passed.indexWhere((i) => body[i].id == 'switch');
    Widget line(bool show, bool warm) => Expanded(
          child: Container(width: 2, color: !show ? const Color(0x00000000) : (warm ? hot.withValues(alpha: .6) : pal.label3.withValues(alpha: .45))),
        );
    Widget stage(int k) {
      final i = passed[k], id = body[i].id, lit = k == hotAt, last = k == passed.length - 1;
      return IntrinsicHeight(
        key: ValueKey('lastStage$i'),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: lastSign,
            child: Column(children: [
              line(k > 0, hotAt >= 0 && k > hotAt),
              // every stage here was passed, so each sign stands in full ink, never grey (grey read as not reached:
              // Tengbo, 2026-12-05); the flame keeps its own orange, and on the season's paper it is the seal's red
              Container(
                width: lastSign,
                height: lastSign,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: lit ? hot.withValues(alpha: pal.dark ? .2 : .14) : pal.fill, shape: BoxShape.circle),
                child: lit && !paper ? const Flame(size: 19, box: 20) : StageSign(id, size: 17, color: lit ? hotInk : pal.label),
              ),
              line(!last, hotAt >= 0 && k >= hotAt),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(nowTx[id]!.n[z], style: TextStyle(fontSize: 16, height: 1.25, fontWeight: FontWeight.w600, color: pal.label)),
                // how long fat burning had sped up, said here and nowhere else on the sheet
                if (lit)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      l('For ${durTxt(spell!, false)} of this fast', '持续了 ${durTxt(spell, true)}'),
                      key: const ValueKey('lastSpell'),
                      style: TextStyle(fontSize: 13, height: 1.3, color: hotInk),
                    ),
                  ),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          Center(child: Text(clockMs(f.start + body[i].from * H), style: num.copyWith(fontSize: 15))),
        ]),
      );
    }

    final stages = Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Container(
        key: const ValueKey('lastStages'),
        padding: const EdgeInsets.fromLTRB(14, 4, 16, 4),
        decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
        child: Column(children: [for (var k = 0; k < passed.length; k++) stage(k)]),
      ),
    );

    const feels = ['easy', 'ok', 'hard'];
    final feelLbl = [l('Easy', '轻松'), l('Okay', '还行'), l('Hard', '有点难')];
    Widget label(String x) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
          child: Text(x, style: TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w600, color: pal.label2)),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(l('Your last fast', '上次断食')),
      hero,
      // after a fast of 24 hours or more: how to start eating again (lib/screens/eat_again.dart)
      if (eatAgainFor(s, f)) EatAgainCard(h: hours(f)),
      if (!cm) ...[label(l('Stages you passed', '这次经过的阶段')), stages],
      label(l('How did it feel?', '感觉怎么样？')),
      Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, s.saveAskOn(f) ? 16 : 8),
        child: Seg(
          key: const ValueKey('lastFeel'),
          labels: feelLbl,
          selected: feel == null ? null : feels.indexOf(feel!),
          onTap: (i) {
            Haptics.play('select');
            setState(() => feel = feel == feels[i] ? null : feels[i]);
            if (f.id != null) s.setFeel(f.id!, feel);
          },
        ),
      ),
      if (s.saveAskOn(f)) SaveCard(s: s, again: s.saveAskN > 1),
      // one quiet line: of all the sheet it is used least, and as a grey bar it was its largest button
      Btn(l('Edit times', '修改时间'), key: const ValueKey('lastEdit'), quiet: true, onTap: () {
        final ctx = Navigator.of(context).context;
        Navigator.of(context).pop();
        final latest = s.fasts.firstWhere((x) => x.id == f.id, orElse: () => f);
        editFastSheet(ctx, s, latest);
      }),
    ]);
  }
}
