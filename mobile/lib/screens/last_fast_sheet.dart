// "Your last fast": the quick look back that Today's swipe up (and the "Last fast" line) opens once a fast is over, in
// the eating window and after it, until the next fast starts. Tengbo, 2026-12-03 ("when the fasting is done, swipe up
// from the bottom can trigger the quick summary of your last fast"; picked "A · Quick summary").
//
// One screen: the hours, the goal, when it ran, the stages it passed with the flame lit, how it felt. Like "Your body
// now" it is information, never a score: no calories, no numbers read off a picture, and only the stages inside the
// plan (a 16 hour plan never lists the 18 hour stage, however long the fast ran). Care mode keeps the hours, the times
// and the feel; a Ramadan fast has no such sheet. Signed out, it keeps the offer to sign in that the end of this fast
// made (SaveCard), until its ✕ or a sign-in.
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../core/core.dart';
import '../native/haptics.dart';
import '../state/store.dart';
import '../ui/body_signs.dart';
import '../ui/fmt.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import 'body_sheet.dart' show FuelColors, nowTx;
import 'eat_again.dart';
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

void lastFastSheet(BuildContext context, Store s) {
  final f = lastSheetFast(s);
  if (f == null) return;
  showSheet(context, (c) => _LastSheet(s: s, f: f));
}

/// The same sheet under a finger: Today's swipe up after a fast. Null where a tap would open nothing.
SheetPull? pullLastSheet(BuildContext context, Store s) {
  final f = lastSheetFast(s);
  if (f == null) return null;
  return SheetPull.start(context, (c) => _LastSheet(s: s, f: f));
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

class _LastSheet extends StatefulWidget {
  final Store s;
  final Fast f;
  const _LastSheet({required this.s, required this.f});
  @override
  State<_LastSheet> createState() => _LastSheetState();
}

class _LastSheetState extends State<_LastSheet> {
  late String? feel = widget.f.feel;

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), fc = FuelColors(pal.dark), z = zh ? 1 : 0, s = widget.s, f = widget.f;
    String l(String en, String zz) => zh ? zz : en;
    final t = _now(), hrs = hours(f), done = isDone(f), goal = durTxt(f.goalH, zh), cm = s.care;
    final m = (hrs * 60).round(), a = m ~/ 60, b = m % 60;
    final big = TextStyle(fontSize: 44, fontWeight: FontWeight.w600, height: 1.05, letterSpacing: -1, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]);
    final small = big.copyWith(fontSize: 22, letterSpacing: 0);
    final num = TextStyle(fontSize: 13, height: 1.3, color: pal.label2, fontFeatures: const [FontFeature.tabularFigures()]);

    final hero = Container(
      key: const ValueKey('lastHero'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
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
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: pal.tint, shape: BoxShape.circle),
              child: LineIcon(LineIcon.check, size: 14, stroke: 3, color: pal.onTint),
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

    // ----- the stages it passed, in one row (two rows on a long plan) -----
    final passed = stagesPassed(f), spell = flameSpell(f);
    Widget stage(int i) {
      final id = body[i].id, hot = id == 'switch';
      // every stage here was passed, so each wears the "done" look of "Your body now" (gold ring, gold sign); grey ones
      // read as not reached (Tengbo, 2026-12-05). The flame keeps its own orange.
      return Column(key: ValueKey('lastStage$i'), children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: hot ? fc.fat.withValues(alpha: pal.dark ? .2 : .14) : (pal.dark ? pal.tint.withValues(alpha: .16) : const Color(0xFFFFF7D1)),
            border: hot ? null : Border.all(color: pal.tint, width: 1.5),
            shape: BoxShape.circle,
          ),
          child: hot ? const Flame(size: 22, box: 24) : StageSign(id, size: 20, color: pal.dark ? pal.tint : const Color(0xFF7A5C00)),
        ),
        const SizedBox(height: 6),
        // the time first, so the times stay in line when a name takes two lines
        Text(clockMs(f.start + body[i].from * H), style: num.copyWith(fontSize: 12)),
        const SizedBox(height: 1),
        Text(nowTx[id]!.n[z], textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.25, fontWeight: FontWeight.w600, color: hot ? fc.fatInk : pal.label)),
      ]);
    }

    final stages = Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
      decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(builder: (context, box) {
          final per = math.min(passed.length, 4), w = box.maxWidth / per;
          return Wrap(alignment: WrapAlignment.center, runSpacing: 12, children: [for (final i in passed) SizedBox(width: w, child: stage(i))]);
        }),
        if (spell != null) ...[
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 1), child: Flame(size: 16, box: 18)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l('Fat burning sped up for ${durTxt(spell, false)} of this fast.', '这次断食中，脂肪燃烧加快了 ${durTxt(spell, true)}。'),
                  key: const ValueKey('lastSpell'),
                  style: TextStyle(fontSize: 14, height: 1.4, color: pal.label),
                ),
              ),
            ]),
          ),
        ],
      ]),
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
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
      Btn(l('Edit times', '修改时间'), sec: true, onTap: () {
        final ctx = Navigator.of(context).context;
        Navigator.of(context).pop();
        final latest = s.fasts.firstWhere((x) => x.id == f.id, orElse: () => f);
        editFastSheet(ctx, s, latest);
      }),
    ]);
  }
}
