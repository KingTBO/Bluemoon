import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../core/core.dart';
import '../core/edition.dart';
import '../core/season.dart';
import '../native/haptics.dart';
import '../state/season.dart';
import '../state/store.dart';
import '../ui/day_ring.dart';
import '../ui/fmt.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/sky.dart' show SkyScope;
import '../ui/span_arc.dart';
import '../ui/spring_card.dart';
import '../ui/theme.dart';
import '../ui/toast.dart';
import '../ui/wheel.dart';
import 'body_cn.dart' show CnBodyLook;
import 'eat_again.dart';
import 'friends_sky_cn.dart' show cnSong;
import 'save_card.dart';
import 'spring_end.dart';
import 'today.dart';
import '../core/now.dart';

export 'body_sheet.dart' show nowTx, nowSheet, pullNowSheet;

int _now() => Now.ms();

/// Swap the open sheet for another (the web app replaces the sheet's content).
void _swap(BuildContext c, void Function() open) {
  Navigator.of(c).pop();
  open();
}

String _zhProgress(String l) => l
    .replaceAllMapped(RegExp(r'(\d+) of (\d+) fasts of (\d+) h or more'), (m) => '${m[3]} 小时以上 ${m[1]}/${m[2]} 次')
    .replaceAllMapped(RegExp(r'(\d+) of (\d+) of 18 h or more'), (m) => '18 小时以上 ${m[1]}/${m[2]} 次')
    .replaceAllMapped(RegExp(r'week (\d+) of (\d+)'), (m) => '第 ${m[1]}/${m[2]} 周')
    .replaceAllMapped(RegExp(r'(\d+) of (\d+) fast of 24 h'), (m) => '24 小时断食 ${m[1]}/${m[2]} 次')
    .replaceAll('First finish a 24 h fast, ', '先完成一次 24 小时断食，')
    .replaceAll('24 h done, ', '24 小时已完成，');

// ---------- the plan sheet ----------
bool _moreOpen = false;

void planSheet(BuildContext context, Store s, TodayState today) {
  s.hintDo('plan');
  final cn = _cnLook(context);
  showSheet(context, (c) => _cnWear(cn, _PlanSheet(s: s, today: today, cn: cn)), look: _cnFrame(cn));
}

/// 轻伴's two sheets behind Today's pills wear the page's own colours (0.309.0; Tengbo, 2026-12-24, of 你的计划 and
/// 月亮和太阳: "内容都很好 但你觉得还有什么提升的必要或者点吗？优化一下？"; from three ways on real pages he picked the one
/// that changes the colours and says each thing once): on the season's paper the paper's, as 身体此刻 has them, and on
/// an everyday page the phone's own sheet with ink where the yellow was. Null in Bluemoon, whose sheets are as they were.
CnBodyLook? _cnLook(BuildContext context) => newToday ? CnBodyLook.of(SkyScope.of(context), Palette.of(context)) : null;
Widget _cnWear(CnBodyLook? cn, Widget sheet) => cn?.wrap(sheet) ?? sheet;
SheetLook? _cnFrame(CnBodyLook? cn) => cn != null && cn.paper ? cn.sheet : null;

class _PlanSheet extends StatefulWidget {
  final Store s;
  final TodayState today;

  /// 轻伴's look (null in Bluemoon): each row says its name, when it is done and its two numbers, once; the chosen
  /// row is tinted and carries a filled mark, the others an empty ring, and Done is a solid ink button.
  final CnBodyLook? cn;
  const _PlanSheet({required this.s, required this.today, this.cn});
  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  Store get s => widget.s;
  String? _bump;

  void _pick(String id) {
    final now = _now(), p = planById(id, s.customH);
    if (p.long) {
      final st = s.longSt(p.fast, now);
      if (st.st != 'ok') return;
      if (st.exp == true) return _swap(context, () => longWarn(widget.today.context, s, widget.today, p, st));
      return _longPick(p);
    }
    if (!s.planOk(id)) return;
    // during a fast, a custom number past its check (24 hours, or over 36) opens the wheel first, so any number can be
    // chosen (Tengbo, 2026-12-14: with 48 saved, 17 could not be picked without going through 48's check); the goal
    // only changes once a number is chosen, and one past its check waits for it ("Check, then set 48 hours")
    if (p.custom && s.cur != null && longTier(p.fast) > longTier(s.cur!.goalH)) {
      s.planId = 'custom';
      s.save();
      Haptics.play('select');
      return setState(() {});
    }
    final soft = s.pst(id).st == 'soft';
    s.choosePlan(id, now);
    setState(() => _bump = soft ? id : null);
    Haptics.play(soft ? 'nope' : 'select');
  }

  void _longPick(Plan p) {
    if (s.cur != null) return _swap(context, () => longSafety(widget.today.context, s, widget.today, p));
    s.planId = p.id;
        s.friends.onceDone();
    s.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), cur = s.cur, sel = cur?.planId ?? s.planId, pal = Palette.of(context);
    String l(String en, String z) => zh ? z : en;
    final top = [for (final p in plans.where((p) => p.top)) _row(p, sel, zh)].whereType<Widget>().toList();
    final more = [for (final p in plans.where((p) => !p.top)) _row(p, sel, zh)].whereType<Widget>().toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(
        l('Your plan', '你的计划'),
        lede: cur != null ? l('Switching now keeps your start time. The disc refills to the new goal.', '现在切换会保留开始时间，圆盘按新目标重新计算。') : l('This is the plan your next fast uses. Times are if you start now.', '下一次断食就用这个计划，从现在开始算。'),
      ),
      Group(children: top),
      if (s.pst(sel).st == 'soft') Note(planStepNote(zh, past16: sel == '20' && s.planEarned('18')), key: const ValueKey('stepNote'), size: 13),
      Group(children: [
        Pressable(
          onTap: () => setState(() => _moreOpen = !_moreOpen),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                Expanded(child: Text(l('More plans', '更多计划'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: pal.label))),
                AnimatedRotation(turns: _moreOpen ? .25 : 0, duration: const Duration(milliseconds: 300), child: LineIcon(LineIcon.chev, size: 14, box: 14, stroke: 2, color: pal.label3)),
              ]),
            ),
          ),
        ),
        if (_moreOpen) ...more,
        if (_moreOpen && s.profile.safety)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(l('Long fasts aren’t offered based on your answers. If you’d like to fast longer, please talk to a doctor first.', '根据你的回答，不提供长时间断食。如果想断食更久，请先咨询医生。'), style: TextStyle(fontSize: 13, color: pal.label2)),
          ),
      ]),
      if (widget.cn != null)
        Btn(l('Done', '完成'), key: const ValueKey('planDone'), fill: pal.label, ink: pal.bg, onTap: () => Navigator.of(context).pop())
      else
        Btn(l('Done', '完成'), sec: true, onTap: () => Navigator.of(context).pop()),
    ]);
  }

  Widget? _row(Plan p, String sel, bool zh) {
    String l(String en, String z) => zh ? z : en;
    final pal = Palette.of(context), now = _now(), cn = widget.cn;
    final pl = p.custom ? planById('custom', s.customH) : p, lab = planLabel(pl);
    var sub = '', dis = false;
    String? pill;
    double? bar;
    var dayBar = false;
    if (p.long) {
      final st = s.longSt(p.fast, now);
      if (st.st == 'hidden') {
        dis = true;
        pill = l('Not offered', '不提供');
      } else if (st.st == 'locked') {
        dis = true;
        pill = l('Locked', '未解锁');
        sub = zh ? _zhProgress(st.label ?? '') : (st.label ?? '');
        bar = st.pct ?? 0;
      } else if (st.st == 'paused') {
        dis = true;
        pill = l('Paused', '已暂停');
        sub = l('You said you felt unwell. Available again ', '你说过身体不适，可用时间：') + dateLbl(st.until!, zh);
      } else if (st.st == 'wait') {
        dis = true;
        pill = l('Rest first', '先休息');
        sub = st.rest36 == true ? l('Opens again ${dateLbl(st.until!, zh)}', '${dateLbl(st.until!, zh)}再开放') : l('Available again ', '可用时间：') + dateLbl(st.until!, zh);
      } else if (st.exp == true) {
        pill = l('Advanced', '进阶');
        sub = p.fast == 24 ? l('Only if you have done it before. Once a week at most.', '先做过一次再选，每周最多一次。') : l('Only if you have done it before. Twice a month at most.', '先做过一次再选，每月最多两次。');
        if (st.note != null) sub = l('Maybe rest a few more days first.', '也许再多休息几天。');
      } else {
        sub = l('Unlocked. Water and electrolytes recommended.', '已解锁。建议补充水分和电解质。');
      }
    } else {
      final ps = s.pst(p.id);
      if (ps.st == 'hidden') return null;
      if (ps.st == 'locked') {
        dis = true;
        pill = l('Locked', '未解锁');
        sub = zh ? _zhProgress(planStatusLabel(ps)) : planStatusLabel(ps);
        bar = ps.pct ?? 0;
      } else {
        if (p.custom) {
          final r = s.cRange(now);
          sub = l('Choose $customMin to ${r.max} hours', '$customMin 到 ${r.max} 小时之间');
          if (r.until > 0) {
            sub += r.max < 36 ? l('. Longer again ${dateLbl(r.until, zh)}', '，${dateLbl(r.until, zh)}起可以更长') : l('. Over 36 h again ${dateLbl(r.until, zh)}', '，${dateLbl(r.until, zh)}起可超过 36 小时');
          } else if (r.max > 23) {
            sub += l('. From 24 h, a short check first', '，24 小时起先做个确认');
          }
          sub += zh ? '。' : '.';
          if (pl.longGoal) pill = l('Advanced', '进阶');
        } else {
          final end = (s.cur?.start ?? now) + p.fast * H;
          // 轻伴 says it once: the two numbers on the right are the hours, so the line under the name is only when it
          // is done, in the word Today's card uses (完成)
          sub = cn != null ? (end <= now ? l('Reached', '已达成') : l('Finish ${clockMs(end)}', '完成 ${clockMs(end)}')) : l('Fast ${p.fast} hours', '断食 ${p.fast} 小时') + (end <= now ? l(', reached', '，已达成') : l(', until ', '，到 ') + clockMs(end));
        }
        dayBar = pl.eat > 0 && cn == null; // the bar drew the two numbers a second time
        if (ps.st == 'soft') pill = l('Advanced', '进阶');
      }
    }
    final selected = sel == p.id;
    final row = Opacity(
      opacity: dis ? .55 : 1,
      child: Pressable(
        onTap: dis ? () {} : () => _pick(p.id),
        child: Container(
          key: cn != null && selected ? const ValueKey('planChosen') : null,
          color: cn != null && selected ? pal.fill : null,
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(zh ? p.zh : p.name, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.25, color: pal.label)),
                  if (sub.isNotEmpty) Padding(padding: EdgeInsets.only(top: cn != null ? 2 : 0), child: Text(sub, style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2))),
                  if (bar != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: SizedBox(
                          height: 4,
                          child: Stack(children: [
                            Positioned.fill(child: ColoredBox(color: pal.fill2)),
                            FractionallySizedBox(widthFactor: bar.clamp(0, 1), child: ColoredBox(color: cn != null ? pal.label2 : pal.tint)),
                          ]),
                        ),
                      ),
                    ),
                  if (dayBar)
                    Padding(
                      padding: const EdgeInsets.only(top: 7, bottom: 2),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 232),
                        child: SizedBox(
                          height: 6,
                          child: Row(children: [
                            Expanded(flex: pl.fast, child: Container(decoration: BoxDecoration(color: pal.tint, borderRadius: BorderRadius.circular(3)))),
                            const SizedBox(width: 3),
                            Expanded(flex: math.max(pl.eat, 0), child: Container(decoration: BoxDecoration(color: pal.fill2, borderRadius: BorderRadius.circular(3)))),
                          ]),
                        ),
                      ),
                    ),
                ]),
              ),
              if (pill != null)
                Container(
                  margin: const EdgeInsets.only(left: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(999)),
                  child: Text(pill, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: pal.label2)),
                ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 58),
                child: Text(lab, textAlign: TextAlign.right, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()])),
              ),
              const SizedBox(width: 12),
              if (cn == null)
                Opacity(opacity: selected ? 1 : 0, child: LineIcon(LineIcon.check, size: 22, stroke: 2, color: pal.link))
              else
                // 轻伴: a filled mark on the chosen row (seal red on the season's paper, ink otherwise), an empty ring on
                // a row that can be chosen, nothing on one that cannot
                Container(
                  key: ValueKey(selected ? 'planMarkOn' : dis ? 'planMarkNone${p.id}' : 'planMarkOff${p.id}'),
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? (cn.paper ? cn.lit : pal.label) : null,
                    border: selected || dis ? null : Border.all(color: cn.paper ? pal.separator : pal.label3.withValues(alpha: .5), width: 1.2),
                  ),
                  child: selected ? LineIcon(LineIcon.check, size: 16, stroke: 2.6, color: cn.paper ? cn.onLit : pal.bg) : null,
                ),
            ]),
          ),
        ),
      ),
    );
    final bumped = _bump == p.id
        ? TweenAnimationBuilder<double>(
            key: ValueKey('bump$p'),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 600),
            builder: (c, v, child) => Transform.translate(offset: Offset(math.sin(v * math.pi * 6) * 6 * (1 - v), 0), child: child),
            child: row,
          )
        : row;
    if (p.custom && (sel == 'custom' || s.customWaits())) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        bumped,
        _CustomWheel(s: s, onChange: () => setState(() {})),
        if (s.customH < shortUnder && !s.care)
          Padding(
            key: const ValueKey('customShort'),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Text(l(shortLine[0], shortLine[1]), style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2)),
          ),
        if (s.customWaits())
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Btn(
              l('Check, then set ${s.customH} hours', '确认后设为 ${s.customH} 小时'),
              key: const ValueKey('customCheck'),
              onTap: () => _swap(context, () => longSafety(widget.today.context, s, widget.today, planById('custom', s.customH))),
            ),
          ),
      ]);
    }
    return bumped;
  }
}

/// The custom plan's wheel: 10 hours up to 72 (Care mode: its own cap), as the web app's goalField('cH'): a "Fasting
/// goal (hours)" row under Custom whose wheel opens with "hours" fixed beside the numbers. Hours not open yet are grey,
/// and stopping on one says what opens it and keeps the highest open hour (Tengbo picked "甲 一直显示到 72，没解锁的变灰", 0.273.0).
class _CustomWheel extends StatefulWidget {
  final Store s;
  final VoidCallback? onChange;
  const _CustomWheel({required this.s, this.onChange});
  @override
  State<_CustomWheel> createState() => _CustomWheelState();
}

/// The line under the wheel for a grey hour (customLock).
String customLockLine(({String k, int until}) lk, bool zh) {
  String l(String en, String z) => zh ? z : en;
  switch (lk.k) {
    case 'base':
      return l('Finish 3 fasts of 13 hours or more first, then you can pick up to 23 hours.', '先完成 3 次 13 小时以上的断食，才能选到 23 小时。');
    case 'd24':
      return l('Finish one 24-hour fast first, then you can pick 24 to 36 hours.', '先完成一次 24 小时断食，才能选 24 到 36 小时。');
    case 'd36':
      return l('Finish one 36-hour fast first, then you can pick more than 36 hours.', '先完成一次 36 小时断食，才能选 36 小时以上。');
    case 'gap':
      return l('Over 36 hours once a month. Again from ${dateLbl(lk.until, zh)}.', '超过 36 小时每月一次，${dateLbl(lk.until, zh)}起可以再选。');
    default:
      return l('Rest first. Longer again from ${dateLbl(lk.until, zh)}.', '先休息一下，${dateLbl(lk.until, zh)}起可以更长。');
  }
}

class _CustomWheelState extends State<_CustomWheel> {
  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context);
    return PkField(
      key: const ValueKey('cH'),
      label: zh ? '断食目标（小时）' : 'Fasting goal (hours)',
      value: '${widget.s.customH}',
      wheel: (c) => _CustomWheelOpen(s: widget.s, onChange: () {
        setState(() {});
        widget.onChange?.call();
      }),
    );
  }
}

/// The open wheel and, under it, why a grey hour is grey. Made again each time the wheel opens, so the line never
/// outlives the hour it was about.
class _CustomWheelOpen extends StatefulWidget {
  final Store s;
  final VoidCallback onChange;
  const _CustomWheelOpen({required this.s, required this.onChange});
  @override
  State<_CustomWheelOpen> createState() => _CustomWheelOpenState();
}

class _CustomWheelOpenState extends State<_CustomWheelOpen> {
  int? _peek; // a grey hour the wheel stands on, never saved

  @override
  Widget build(BuildContext context) {
    final s = widget.s, now = _now(), max = s.cMax(now), top = s.cTop(), zh = Lang.of(context), pal = Palette.of(context);
    final lk = _peek == null ? null : s.cLock(_peek!, now);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      WheelBox(unit: zh ? '小时' : 'hours', columns: [
        KeptPicker(
          key: const ValueKey('customWheel'),
          index: s.customH - customMin,
          onSelectedItemChanged: (i) {
            Haptics.play('select');
            final h = customMin + i;
            s.setCustom(math.min(h, max), _now()); // a grey hour keeps the highest open one
            setState(() => _peek = h <= max ? null : h);
            widget.onChange();
          },
          children: [for (var h = customMin; h <= math.max(top, max); h++) WheelBox.unitRow(Text('$h', style: WheelBox.text(pal, off: h > max)))],
        ),
      ]),
      if (lk != null)
        Padding(
          key: const ValueKey('customLocked'),
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
          child: Text(customLockLine(lk, zh), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2)),
        ),
    ]);
  }
}

// ---------- 24 h and 36 h ----------
String _longNoteTxt(LongNote? n, bool zh) {
  if (n == null) return '';
  String l(String en, String z) => zh ? z : en;
  if (n.k == 'unwell') return l('You said you felt unwell recently. Wait until you feel well.', '你最近说过身体不适，等恢复了再试。');
  if (n.k == 'gap') return l('Your last long fast ended under 3 days ago. Rest a little more.', '上一次长时间断食结束还不到 3 天，再休息一下。');
  if (n.k == 'week') return l('You did a 24-hour fast this week. Once a week is plenty.', '你这周已做过 24 小时断食，每周一次就够了。');
  return l('You did two 36-hour fasts in the last 30 days. Two a month is plenty.', '过去 30 天你已做过两次 36 小时断食，每月两次就够了。');
}

void longWarn(BuildContext context, Store s, TodayState today, Plan p, LongResult st) {
  Haptics.play('warn');
  showSheet(context, (c) {
    final zh = Lang.of(c), pal = Palette.of(c), is24 = p.fast == 24, note = _longNoteTxt(st.note, zh);
    String l(String en, String z) => zh ? z : en;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(
        child: Container(
          width: 56,
          height: 56,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(color: pal.orange, shape: BoxShape.circle),
          child: const Center(child: Text('!', style: TextStyle(color: Color(0xFFFFFFFF), fontSize: 30, fontWeight: FontWeight.w700))),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(is24 ? l('Done a 24-hour fast before?', '以前做过 24 小时断食吗？') : l('Done a 36-hour fast before?', '以前做过 36 小时断食吗？'),
            textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: pal.label)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: Text(l('Only if you have done it before. ', '先做过一次再选。') + (is24 ? l('Once a week at most.', '每周最多一次。') : l('Twice a month at most.', '每月最多两次。')),
            textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: pal.label2)),
      ),
      if (note.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), child: Text(note, style: TextStyle(fontSize: 15, color: pal.orange))),
      Btn(l('Yes, I have done this before', '是的，我以前做过'), onTap: () {
        if (s.cur != null) return _swap(c, () => longSafety(today.context, s, today, p));
        s.planId = p.id;
        s.friends.onceDone();
        s.save();
        _swap(c, () => planSheet(today.context, s, today));
      }),
      Btn(l('Not now', '以后再说'), sec: true, onTap: () => _swap(c, () => planSheet(today.context, s, today))),
    ]);
  });
}

/// What someone confirms before a fast of [h] hours: three lines up to 36 hours, five over it (food in the last days,
/// medicine, salt every day; 0.252.0, Tengbo picked "乙" from the board that showed them).
List<String> longChecks(int h, bool zh) {
  String l(String en, String z) => zh ? z : en;
  if (h <= 36) {
    return [
      l('I feel well today and have no fever or illness', '我今天感觉良好，没有发烧或生病'),
      l('I will drink water, and add a pinch of salt or electrolytes if I feel faint', '我会多喝水，头晕时加一点点盐或电解质'),
      l('I will stop if I feel dizzy, unwell, or unsafe', '如果头晕、不舒服或觉得不安全，我会停下'),
    ];
  }
  return [
    l('I feel well today and have no fever or illness', '我今天感觉良好，没有发烧或生病'),
    l('I ate normal meals the last few days', '前几天我都正常吃饭'),
    l('I take no medicine that needs food, like insulin or diabetes pills', '我没有在吃需要配餐的药，比如胰岛素或降糖药'),
    l('Each day I will drink water with a pinch of salt or electrolytes', '每天我会喝水，加一点盐或电解质'),
    l('I will stop if I feel dizzy, my heart races, or I feel unwell', '如果头晕、心跳很快或不舒服，我会停下'),
  ];
}

void longSafety(BuildContext context, Store s, TodayState today, Plan p) {
  showSheet(context, (c) => _LongSafety(s: s, today: today, p: p));
}

class _LongSafety extends StatefulWidget {
  final Store s;
  final TodayState today;
  final Plan p;
  const _LongSafety({required this.s, required this.today, required this.p});
  @override
  State<_LongSafety> createState() => _LongSafetyState();
}

class _LongSafetyState extends State<_LongSafety> {
  late final _ck = List.filled(longChecks(widget.p.fast, false).length, false);
  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), p = widget.p, s = widget.s;
    String l(String en, String z) => zh ? z : en;
    final items = longChecks(p.fast, zh);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(l('Before a ${p.fast}-hour fast', '开始 ${p.fast} 小时断食之前'), lede: p.fast > 36 ? l('Longer than 36 hours. Check each line.', '超过 36 小时，请逐条确认。') : l('A short check. This takes ten seconds.', '简单确认一下，只要十秒。')),
      Group(children: [
        for (var i = 0; i < items.length; i++)
          Semantics(
            checked: _ck[i],
            child: Pressable(
              haptic: 'light',
              onTap: () => setState(() => _ck[i] = !_ck[i]),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _ck[i] ? pal.tint : const Color(0x00000000),
                      border: Border.all(color: _ck[i] ? pal.tint : pal.label3, width: 1.5),
                    ),
                    child: _ck[i] ? Center(child: LineIcon(LineIcon.check, size: 16, stroke: 2.6, color: pal.onTint)) : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(items[i], style: TextStyle(fontSize: 15, color: pal.label))),
                ]),
              ),
            ),
          ),
      ]),
      Btn(l('Start ${p.fast}-hour fast', '开始 ${p.fast} 小时断食'), onTap: _ck.every((x) => x)
          ? () {
              Navigator.of(context).pop();
              final cur = s.cur;
              s.planId = p.id;
        s.friends.onceDone();
              if (cur != null) {
                cur.planId = p.id;
                cur.goalH = p.fast.toDouble();
                cur.reached = false;
                s.save();
              } else {
                s.save();
                widget.today.beginFast(p);
              }
            }
          : null),
      Btn(l('Not now', '以后再说'), sec: true, onTap: () => Navigator.of(context).pop()),
    ]);
  }
}

// ---------- moon and sun ----------
/// [plain]: opened from the pill of 轻伴's close-up (0.334.0), so the sheet's line says what the sheet shows and where, and
/// nothing of the top of Today.
void skySheet(BuildContext context, Store s, {bool plain = false}) {
  s.hintDo('sky');
  final cn = _cnLook(context);
  if (cn != null) {
    showSheet(context, (c) => _cnWear(cn, _CnSky(s: s, cn: cn, plain: plain)), look: _cnFrame(cn));
    return;
  }
  showSheet(context, (c) {
    final zh = Lang.of(c), now = _now(), sk = SkyNow.of(s, now), pol = sk.sun.polar != null;
    String l(String en, String z) => zh ? z : en;
    final lede = l('The pill counts to the next sunrise or sunset. It’s not your fast.', '顶部的小标签显示的是距离下一次日出或日落的时间，不是你的断食时间。');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(l('Moon and sun', '月亮和太阳'), lede: lede),
      Group(children: [
        ValueRow(l('Sunrise', '日出'), value: pol ? '–' : clockH(sk.sun.rise)),
        ValueRow(l('Sunset', '日落'), value: pol ? '–' : clockH(sk.sun.set)),
      ]),
    ]);
  });
}

/// The sheet behind the place pill of the new Today, whose pill names the place and the clock time of the sky's next
/// turn (0.301.0), so the line says that. Under it one card with a picture of the day and its three numbers: the 24
/// hours as a ring ([DayRing], 0.313.0, in both apps), gold where the sun is up and the night's blue where it is
/// not, the sun where the clock has it, how long the day is in the middle and the two clock times beside it, sunrise on
/// the left. Where the sun does not rise or set (the polar night or day) there is no day to draw, and the two rows stand
/// as before.
class _CnSky extends StatelessWidget {
  final Store s;
  final CnBodyLook cn;
  final bool plain;
  const _CnSky({required this.s, required this.cn, this.plain = false});

  /// How many steps the ring's colours take once round (a quarter of an hour each).
  static const steps = 96;

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), now = _now(), sk = SkyNow.of(s, now), sun = sk.sun, zh = Lang.of(context);
    String l(String en, String z) => zh ? z : en;
    final head = SheetHead(l('Moon and sun', '月亮和太阳'), lede: l('The top shows the next sunrise or sunset${placeWord(s.place, false).isEmpty ? '' : ' in ${placeWord(s.place, false)}'}. It’s not your fast.', plain ? '${placeWord(s.place, true)}今天的日出和日落。' : '顶部写的是${placeWord(s.place, true)}下一次日出或日落的时间，不是你的断食时间。'));
    if (sun.polar != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        head,
        Group(children: [ValueRow(l('Sunrise', '日出'), value: '–'), ValueRow(l('Sunset', '日落'), value: '–')]),
      ]);
    }
    // the day's length from the two times as they are written, so the three numbers agree to the minute
    final len = (((sun.set * 60).round() - (sun.rise * 60).round()) % 1440 + 1440) % 1440;
    // the ring's colours from the sun's real height there through this day, from the middle of the day once round
    final noon = sun.rise + ((sun.set - sun.rise + 24) % 24) / 2;
    final tints = [
      for (var i = 0; i <= steps; i++) dayRingTint(sunHeight(sk.pi, (now + (noon + 24 * i / steps - sk.hp) * H).round()).alt, paper: cn.paper, dark: cn.dark),
    ];
    // on the season's paper the numbers are in Song, as Today's are
    TextStyle num(double size) => TextStyle(
          fontFamily: cn.paper ? cnSong : null,
          fontSize: size,
          fontWeight: cn.paper ? FontWeight.w700 : FontWeight.w600,
          height: 1.2,
          letterSpacing: cn.paper ? .2 : -.2,
          color: pal.label,
          fontFeatures: const [FontFeature.tabularFigures()],
        );
    Widget beside(String name, String at, CrossAxisAlignment side, Key key) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(crossAxisAlignment: side, mainAxisSize: MainAxisSize.min, children: [
            Text(name, style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2)),
            Text(at, key: key, style: num(20)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      head,
      Container(
        key: const ValueKey('skyDay'),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
        decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Expanded(child: Align(alignment: Alignment.centerLeft, child: beside(l('Sunrise', '日出'), clockH(sun.rise), CrossAxisAlignment.start, const ValueKey('skyRise')))),
          SizedBox(
            width: DayRing.size,
            height: DayRing.size,
            child: Stack(alignment: Alignment.center, children: [
              ExcludeSemantics(
                child: DayRing(
                  key: const ValueKey('skyRing'),
                  rise: sun.rise,
                  set: sun.set,
                  hour: sk.hp,
                  tints: tints,
                  // by day a white sun in a gold line on the gold; on paper the season's seal red. By night its ring
                  sun: cn.paper ? cn.lit : const Color(0xFFFFFFFF),
                  rim: cn.paper ? (dayRingAt(sun.rise, sun.set, sk.hp).up ? cn.onLit : cn.lit) : (dayRingAt(sun.rise, sun.set, sk.hp).up ? const Color(0xFFFFB84D) : const Color(0xFFFFC94D)),
                  glow: cn.paper ? cn.lit : const Color(0xFFFFC94D),
                  card: pal.card,
                  edge: pal.label.withValues(alpha: .07),
                ),
              ),
              // in the room inside the ring, clear of its inner edge
              SizedBox(
                width: DayRing.room - 16,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(l('Daylight', '白天'), style: TextStyle(fontSize: 12, height: 1.3, color: pal.label2)),
                    Text(hmTxt(len, zh), key: const ValueKey('skyLen'), style: num(16)),
                  ]),
                ),
              ),
            ]),
          ),
          Expanded(child: Align(alignment: Alignment.centerRight, child: beside(l('Sunset', '日落'), clockH(sun.set), CrossAxisAlignment.end, const ValueKey('skySet')))),
        ]),
      ),
    ]);
  }
}

// ---------- cheat days and breaks ----------
/// [day] is the day to use it for (Days: today, or yesterday before noon); Today uses today.
void cheatSheet(BuildContext context, Store s, [TodayState? today, String? day]) {
  final now = _now();
  if (s.offNow(now) != null || s.care) return;
  s.flexTick(now);
  showSheet(context, (c) => _CheatSheet(s: s, day: day));
}

/// Today's streak card: this week's days, then the cheat days (Tengbo picked "say it on the card", 2026-12-01).
/// [head] is the card's own line ("2 days in a row"); [week] its seven days, oldest first, today last.
void streakSheet(BuildContext context, Store s, String head, List<({String status, bool today})> week) {
  final now = _now();
  if (s.offNow(now) != null || s.care) return;
  s.flexTick(now);
  showSheet(context, (c) => _CheatSheet(s: s, streak: (head: head, week: week)));
}

class _CheatSheet extends StatefulWidget {
  final Store s;
  final String? day;
  final ({String head, List<({String status, bool today})> week})? streak;
  const _CheatSheet({required this.s, this.day, this.streak});
  @override
  State<_CheatSheet> createState() => _CheatSheetState();
}

class _CheatSheetState extends State<_CheatSheet> with SingleTickerProviderStateMixin {
  late final AnimationController _hold = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed) _use();
    });

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  String _blockOf(String k, int now) {
    final s = widget.s, cur = s.cur;
    return flexBlock(k, flex: s.flex, fasts: s.fasts, off: s.off, free: s.bdays(now), cur: cur == null ? null : Fast(start: cur.start, goalH: cur.goalH), now: now);
  }

  /// The day the button is for, and why it can't be used ('' when it can). A day picked on Days is that day. Otherwise
  /// it is today, or tomorrow once today is settled (its goal reached): the sheet picks, the person doesn't
  /// (Tengbo, 2026-12-01).
  ({String k, String blk, bool ahead}) _target(int now) {
    final day = widget.day, today = dayKey(now);
    if (day != null) return (k: day, blk: _blockOf(day, now), ahead: false);
    final blk = _blockOf(today, now), tom = addDays(today, 1);
    if (blk == 'used') return (k: today, blk: blk, ahead: false);
    if (widget.s.flex.used.contains(tom)) return (k: tom, blk: 'used', ahead: true); // one is set ahead: show it, with its way back
    if (blk.isEmpty) return (k: today, blk: blk, ahead: false);
    final a = widget.s.cheatAheadBlock(now);
    if (a == 'window' || a == 'break') return (k: today, blk: blk, ahead: false);
    return (k: addDays(today, 1), blk: a, ahead: true);
  }

  void _use() {
    final zh = Lang.of(context), now = _now(), s = widget.s, tg = _target(now);
    Haptics.play('medium');
    Navigator.of(context).pop();
    if (tg.blk.isNotEmpty) return Toast.show(context, zh ? '这天不能使用弹性日。' : 'A cheat day can’t be used for that day.');
    s.useCheat(tg.k);
    Toast.show(context, tg.ahead ? (zh ? '弹性日已设好，连续记录不断。' : 'Cheat day set. Your streak holds.') : (zh ? '已使用弹性日，连续记录保住了。' : 'Cheat day used. Your streak holds.'));
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), s = widget.s, now = _now(), tg = _target(now), k = tg.k;
    String l(String en, String z) => zh ? z : en;
    final used = s.flex.used.contains(k), blk = tg.blk == 'used' ? '' : tg.blk, b = s.flex.bank ?? 0, today = dayKey(now);
    // "Tomorrow, Wed, Dec 2": the day a cheat day set ahead is for
    final tom = zh ? '明天，${dateLbl(keyToMs(k), true)}' : 'Tomorrow, ${dateLbl(keyToMs(k), false)}';
    // Tengbo, 2026-12-01: a cheat day set ahead is "from 8 tonight to 8 tomorrow night", the fast it skips and the hour
    // fasting starts again, not a calendar day. Without a planned fast to skip it stays "tomorrow, Wed, Dec 2".
    final span = tg.ahead ? s.cheatSpan(k) : null;
    final tonight = span != null && dayKey(span.a) == today && DateTime.fromMillisecondsSinceEpoch(span.a).hour >= 18;
    final why = tg.ahead
        ? switch (blk) {
            // today is settled, so the cheat day skips the next fast: say so, or why it can't
            '' when !used && span != null => tonight
                ? l('It skips tonight’s fast, and you start again tomorrow night.', '跳过今晚这次断食，明晚再开始。')
                : l('It skips your next fast, and you start again a day later.', '跳过下一次断食，晚一天再开始。'),
            '' when !used => l('Today already counts, so it will be used ${tom.replaceFirst('T', 't')}.', '今天已经计入连续记录，所以会用在$tom。'),
            'free' => l('Tomorrow is your birthday, so the day is already free.', '明天是你的生日，本来就是自由日。'),
            'bank' => l('None left for now.', '暂时用完了。'),
            'week' => l('Two in a week is the limit, so you still fast at least five days.', '一周最多两个，这样每周至少断食五天。'),
            _ => '',
          }
        : switch (blk) {
            'fasted' => l('You fasted today, so you don’t need one.', '今天你已经断食了，用不上弹性日。'),
            'fasting' => l('You’re fasting now. End the fast first.', '你正在断食，先结束这次断食。'),
            'free' => l('It’s your birthday, so the day is already free.', '今天是你的生日，本来就是自由日。'),
            'bank' => l('None left for now.', '暂时用完了。'),
            'week' => l('Two in a week is the limit, so you still fast at least five days.', '一周最多两个，这样每周至少断食五天。'),
            _ => '',
          };
    final sk = widget.streak;
    // Tengbo, 2026-12-01: "a new one every Monday" read as wrong in the first week, when none arrives yet. The rule
    // is said once, exactly, and the row under the bank gives the real day the next one comes.
    // Tengbo, 2026-12-09: one at a time, so the rule says that, and the date row shows only once it has been used
    final rule = l('You get one at a time. Once it’s used, a new one arrives on a Monday.', '一次只有一个，用掉后周一补充。');
    // a cheat day already set for tomorrow: what it does, and that it is never wasted
    final set = span != null
        ? l('Your streak holds. To fast after all, take it back first.', '连续记录不会断。想断食的话，先收回弹性日。')
        : l('Tomorrow keeps your streak. To fast after all, take it back first.', '明天的连续记录不会断。想断食的话，先收回弹性日。');
    final note = tg.ahead && used
        ? set
        : sk == null
            ? (why.isNotEmpty ? why : rule)
            : '${l('A day off that keeps your streak.', '休息一天，连续记录不断。')}${zh ? '' : ' '}${why.isNotEmpty ? why : rule}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (sk == null)
        SheetHead(l('Cheat days', '弹性日'), lede: l('A day off from fasting. Your streak keeps going.', '休息一天不断食，连续记录也不会断。'))
      else ...[
        SheetHead(l('Your streak', '连续记录'), lede: zh ? '${sk.head}。达成目标的那天才算数。' : '${sk.head}. A day counts when you reach your goal.'),
        Group(children: [_Week(sk.week, now: now, zh: zh)]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: Wrap(spacing: 16, runSpacing: 6, children: [
            for (final (st, en, z) in const [('done', 'Goal reached', '达成目标'), ('none', 'Not reached', '未达成'), ('flex', 'Cheat day', '弹性日')])
              Row(mainAxisSize: MainAxisSize.min, children: [
                CustomPaint(size: const Size.square(12), painter: _WeekDot(st, false, pal.label, pal.label2)),
                const SizedBox(width: 6),
                Text(zh ? z : en, style: TextStyle(fontSize: 13, color: pal.label2)),
              ]),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 6),
          child: Text(l('Cheat days', '弹性日'), key: const ValueKey('stCheatHead'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, letterSpacing: .07, color: pal.label2)),
        ),
      ],
      Group(children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              for (var i = 0; i < flexCap; i++)
                Container(
                  width: 24,
                  height: 24,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: i < b ? pal.moon : null, border: Border.all(color: i < b ? pal.moonEdge : pal.label2, width: 1.5)),
                ),
              const Spacer(),
              Text(l('$b left', '$b 个可用'), style: TextStyle(fontSize: 17, color: pal.label2)),
            ]),
          ),
        ),
        // one is set ahead: only when it ends, since it starts the moment the button is held (Tengbo, 2026-12-01);
        // or the day it is for
        if (tg.ahead && used && span != null)
          ValueRow(l('Cheat day ends', '弹性日结束'), key: const ValueKey('cheatSet'), value: nearTxt(span.b, now, zh, cap: true))
        else if (tg.ahead && used)
          ValueRow(l('Cheat day', '弹性日'), key: const ValueKey('cheatSet'), value: tom),
        // only once it has been used: the day the next one arrives (Tengbo, 2026-12-09: "if users didn't use the cheat
        // day, then we shouldn't say next available is when")
        if (b < flexCap) ValueRow(l('New one arrives', '下次补充'), key: const ValueKey('cheatNext'), value: dateLbl(keyToMs(s.flexNextKey(now)), zh)),
      ]),
      Note(note, size: sk == null ? 15 : 13),
      if (used)
        Btn(k == today ? l('Take today’s cheat day back', '收回今天的弹性日') : (tg.ahead ? (span != null ? l('Take this cheat day back', '收回这个弹性日') : l('Take tomorrow’s cheat day back', '收回明天的弹性日')) : l('Take this cheat day back', '收回这天的弹性日')), key: const ValueKey('cheatBack'), sec: true, onTap: () {
          s.undoCheat(k);
          Navigator.of(context).pop();
        })
      else
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Opacity(
            opacity: blk.isNotEmpty ? .4 : 1,
            child: GestureDetector(
              onTapDown: blk.isNotEmpty ? null : (_) {
                Haptics.play('light');
                _hold.forward(from: 0);
              },
              onTapUp: (_) => _hold.isCompleted ? null : _hold.reverse(),
              onTapCancel: () => _hold.isCompleted ? null : _hold.reverse(),
              child: AnimatedBuilder(
                animation: _hold,
                builder: (c, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 52,
                    color: pal.tint,
                    child: Stack(children: [
                      FractionallySizedBox(widthFactor: _hold.value, child: const ColoredBox(color: Color(0x29000000), child: SizedBox.expand())),
                      Center(child: Text(_hold.value > 0 ? l('Keep holding…', '继续按住…') : l('Hold to use a cheat day', '按住使用弹性日'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: pal.onTint))),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      Btn(l('Close', '关闭'), sec: true, onTap: () => Navigator.of(context).pop()),
    ]);
  }
}

/// The last seven days with their weekday under each, today last (the streak card's dots, bigger).
class _Week extends StatelessWidget {
  final List<({String status, bool today})> week;
  final int now;
  final bool zh;
  const _Week(this.week, {required this.now, required this.zh});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), d0 = DateTime.fromMillisecondsSinceEpoch(now);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Row(
        key: const ValueKey('stWeek'),
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var i = 0; i < week.length; i++)
            SizedBox(
              width: 28,
              child: Column(children: [
                CustomPaint(size: const Size.square(14), painter: _WeekDot(week[i].status, week[i].today, pal.label, pal.label2)),
                const SizedBox(height: 8),
                Text(
                  (zh ? '一二三四五六日' : 'MTWTFSS')[DateTime(d0.year, d0.month, d0.day - (week.length - 1 - i)).weekday - 1],
                  style: TextStyle(fontSize: 13, height: 1.2, fontWeight: week[i].today ? FontWeight.w600 : FontWeight.w400, color: week[i].today ? pal.label : pal.label2),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}

/// A day: filled when the goal was reached, a dashed ring for a cheat day or a break, a plain ring otherwise.
class _WeekDot extends CustomPainter {
  final String status;
  final bool today;
  final Color ink, ink2;
  _WeekDot(this.status, this.today, this.ink, this.ink2);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    if (today) {
      canvas.drawCircle(c, r + 1.5, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = ink.withValues(alpha: .3));
    }
    if (status == 'done') {
      canvas.drawCircle(c, r, Paint()..color = ink);
      return;
    }
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = ink2;
    if (status == 'flex' || status == 'off') {
      for (var i = 0; i < 8; i++) {
        canvas.drawArc(Rect.fromCircle(center: c, radius: r - .75), i * math.pi / 4, math.pi / 8, false, ring);
      }
    } else {
      canvas.drawCircle(c, r - .75, ring);
    }
  }

  @override
  bool shouldRepaint(_WeekDot o) => o.status != status || o.today != today || o.ink != ink || o.ink2 != ink2;
}

// ---------- times ----------
/// "Today", "Yesterday", or the day of the month: the day a time on the arc belongs to.
String _arcDay(int ms, int now, bool zh) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms), t = DateTime.fromMillisecondsSinceEpoch(now);
  final diff = DateTime.utc(t.year, t.month, t.day).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
  if (diff == 0) return zh ? '今天' : 'Today';
  if (diff == 1) return zh ? '昨天' : 'Yesterday';
  return zh ? '${d.month}月${d.day}日' : dateLbl(ms, false).split(', ').last;
}

String _arcWhen(int ms, int now, bool zh) => '${_arcDay(ms, now, zh)}${zh ? ' ' : ', '}${clockMs(ms)}';

(String, String) _arcHours(bool zh) => zh ? ('早一小时', '晚一小时') : ('One hour earlier', 'One hour later');

/// A length of time as one line, its numbers large and its units small beside them.
TextSpan _durSpan(String t, TextStyle big, TextStyle unit) => TextSpan(children: [for (final m in RegExp(r'\d+|\D+').allMatches(t)) TextSpan(text: m[0], style: RegExp(r'^\d').hasMatch(m[0]!) ? big : unit)]);

/// "When did you start?" for the running fast: Edit fast's arc with only the start on it (0.329.0; Tengbo, 2026-12-28, of
/// the wheel that stood here: "还有这个也是一样的"). The time stands large over the mark and how long she has fasted
/// under it; the scale ends at now (v0.128.0) and goes back 72 hours.
void startEdit(BuildContext context, Store s) {
  final cur = s.cur;
  if (cur == null) return;
  final look = CnBodyLook.of(SkyScope.of(context), Palette.of(context)); // the season's paper, as Edit fast has it
  showSheet(context, (c) => look.wrap(_StartSheet(s: s, start: cur.start)), look: look.paper ? look.sheet : null);
}

class _StartSheet extends StatefulWidget {
  final Store s;
  final int start;
  const _StartSheet({required this.s, required this.start});
  @override
  State<_StartSheet> createState() => _StartSheetState();
}

class _StartSheetState extends State<_StartSheet> {
  late int v = widget.start;

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), now = _now(), pal = Palette.of(context);
    String l(String en, String z) => zh ? z : en;
    const tab = [FontFeature.tabularFigures()];
    final num = TextStyle(fontSize: 22, height: 1.15, fontWeight: FontWeight.w600, color: pal.label, fontFeatures: tab), unit = num.copyWith(fontSize: 15);
    final long = durTxt(math.max(0, now - v) / H, zh);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(l('When did you start?', '你是什么时候开始的？')),
      const SizedBox(height: 10),
      ExcludeSemantics(
        child: Column(key: const ValueKey('seV'), children: [
          Text(_arcDay(v, now, zh), style: TextStyle(fontSize: 15, height: 1.3, fontWeight: FontWeight.w500, color: pal.label2)),
          Text(clockMs(v), style: TextStyle(fontSize: 48, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -1, color: pal.label, fontFeatures: tab)),
        ]),
      ),
      const SizedBox(height: 4),
      SpanArc.one(
        key: const ValueKey('seArc'),
        start: v,
        now: now,
        longest: 72 * H,
        onStart: (x) => setState(() => v = x),
        ink: pal.label,
        ahead: pal.label.withValues(alpha: pal.dark ? .5 : .45),
        day: (ms) => _arcDay(ms, now, zh),
        nowWord: l('Now', '现在'),
        startLabel: l('Started', '开始'),
        say: (ms) => _arcWhen(ms, now, zh),
        hourWords: _arcHours(zh),
        child: Column(key: const ValueKey('seT'), mainAxisSize: MainAxisSize.min, children: [
          Text(l('Fasted', '已断食'), style: TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w500, color: pal.label2)),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text.rich(_durSpan(long, num, unit), maxLines: 1))),
        ]),
      ),
      const SizedBox(height: 10),
      Btn(l('Save', '保存'), key: const ValueKey('seSave'), fill: pal.label, ink: pal.bg, onTap: () {
        final err = widget.s.editStart(v, _now());
        if (err == 'old') return Toast.show(context, l('That’s more than 72 hours ago.', '这已经超过 72 小时了。'));
        if (err == 'clash') return Toast.show(context, l('That overlaps another fast.', '和另一次断食时间重叠了。'));
        Navigator.of(context).pop();
      }),
    ]);
  }
}

/// Edit fast or Add a fast: the start and the end on one arc with the total between them, the goal, How did it feel,
/// Save and Delete (0.327.0; before, three rows and a wheel: the web app's fastSheet).
/// [addKey] is the day to add a fast to; [onSaved] gets the day the saved fast ended on (Days opens it); [days] says
/// that Days opened it from a page that goes by the phone's light or dark and not by the sky (in 节后轻断季 only with
/// Increase Contrast since 0.335.0: the page itself stands on the season's Today).
void editFastSheet(BuildContext context, Store s, Fast f) => fastSheet(context, s, f);

void fastSheet(BuildContext context, Store s, Fast? f, {String? addKey, ValueChanged<String>? onSaved, bool days = false}) {
  // 轻伴's 节后轻断季: the season's paper, as 上次断食 and Days wear it; any other day the phone's own sheet
  final sky = SkyScope.of(context), pal = Palette.of(context), look = days ? CnBodyLook.days(sky, pal) : CnBodyLook.of(sky, pal);
  final thumb = look.paper && look.dark ? const Color(0xFF574B40) : null; // the chosen answer: warm on the ink paper, not grey
  showSheet(context, (c) => look.wrap(_FastSheet(s: s, f: f, addKey: addKey, onSaved: onSaved, thumb: thumb)), look: look.paper ? look.sheet : null);
}

/// The goal of a fast on this sheet, in whole hours.
const int fastGoalMin = 1, fastGoalMax = 36;

class _FastSheet extends StatefulWidget {
  final Store s;
  final Fast? f;
  final String? addKey;
  final ValueChanged<String>? onSaved;
  final Color? thumb;
  const _FastSheet({required this.s, this.f, this.addKey, this.onSaved, this.thumb});
  @override
  State<_FastSheet> createState() => _FastSheetState();
}

class _FastSheetState extends State<_FastSheet> {
  late int a, b, goal;
  String? feel;

  @override
  void initState() {
    super.initState();
    final f = widget.f, now = _now();
    if (f == null) {
      // a new fast on the chosen day: it ends at noon that day (or now, today), and lasts the plan's hours
      final k = widget.addKey ?? dayKey(now);
      var end = k == dayKey(now) ? now : keyToMs(k) + 12 * H;
      if (end > now) end = now;
      a = end - widget.s.plan.fast * H;
      b = end;
      goal = widget.s.plan.fast;
    } else {
      a = f.start;
      b = f.end ?? now;
      goal = f.goalH.round();
      feel = feelOf(f);
    }
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), now = _now(), pal = Palette.of(context), f = widget.f, s = widget.s;
    String l(String en, String z) => zh ? z : en;
    final isNew = f == null, ram = f?.plan == 'ramadan';
    const fk = ['easy', 'ok', 'hard'];
    final fl = [l('Easy', '轻松'), l('Okay', '还行'), l('Hard', '有点难')];
    const tab = [FontFeature.tabularFigures()];

    // a time stands over its mark on the arc: the start over the left one, the end over the right one
    Widget time(String key, String name, int ms) => Expanded(
          child: Column(key: ValueKey(key), mainAxisSize: MainAxisSize.min, children: [
            Text(name, style: TextStyle(fontSize: 12, height: 1.3, fontWeight: FontWeight.w500, color: pal.label2)),
            const SizedBox(height: 2),
            FittedBox(fit: BoxFit.scaleDown, child: Text(_arcWhen(ms, now, zh), maxLines: 1, style: TextStyle(fontSize: 18, height: 1.25, fontWeight: FontWeight.w600, color: pal.label, fontFeatures: tab))),
          ]),
        );

    // how long it is, under the middle of the arc: the numbers large, their units small beside them
    final big = TextStyle(fontSize: 36, height: 1.1, fontWeight: FontWeight.w700, letterSpacing: -.5, color: pal.label, fontFeatures: tab);
    final unit = big.copyWith(fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: 0);
    final total = b > a ? durTxt((b - a) / H, zh) : '–';
    final totalLine = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text.rich(
        _durSpan(total, big, unit),
        key: const ValueKey('fsT'),
        maxLines: 1,
        semanticsLabel: l('Total $total', '总时长 $total'),
      ),
    );

    // the goal, one hour at a time; a small check when this fast reached it, and nothing in its place when it did not
    final reached = b - a >= goal * H;
    Widget by(int d, String key, String say) {
      final can = goal + d >= fastGoalMin && goal + d <= fastGoalMax;
      return Semantics(
        button: true,
        enabled: can,
        label: say,
        child: Pressable(
          key: ValueKey(key),
          scale: .94,
          onTap: () {
            // asked again at the tap: two quick ones can come before the next frame
            if (goal + d < fastGoalMin || goal + d > fastGoalMax) return;
            Haptics.play('select');
            setState(() => goal += d);
          },
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Opacity(
                opacity: can ? 1 : .35,
                child: Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
                  child: ExcludeSemantics(child: LineIcon(d > 0 ? LineIcon.plus : LineIcon.minus, size: 16, stroke: 2, color: pal.label)),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final goalRow = Row(key: const ValueKey('fsG'), mainAxisAlignment: MainAxisAlignment.center, children: [
      by(-1, 'fsGless', l('Goal, one hour less', '目标减一小时')),
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 132),
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(text: l('Goal ', '目标 ')),
              TextSpan(text: durTxt(goal.toDouble(), zh), style: TextStyle(fontWeight: FontWeight.w600, color: pal.label)),
            ]),
            key: const ValueKey('fsGoal'),
            style: TextStyle(fontSize: 15, height: 1.3, fontWeight: FontWeight.w500, color: pal.label2, fontFeatures: tab),
          ),
          if (reached) Padding(padding: const EdgeInsets.only(left: 5), child: LineIcon(LineIcon.check, key: const ValueKey('fsReached'), size: 15, stroke: 2.4, color: pal.label2)),
        ]),
      ),
      by(1, 'fsGmore', l('Goal, one hour more', '目标加一小时')),
    ]);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetHead(isNew ? l('Add a fast', '补记断食') : l('Edit fast', '编辑断食')),
      const SizedBox(height: 8),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [time('fsS', l('Started', '开始'), a), time('fsE', l('Ended', '结束'), b)]),
      SpanArc(
        key: const ValueKey('fsArc'),
        start: a,
        end: b,
        now: now,
        longest: 72 * H,
        onStart: (x) => setState(() => a = x),
        onEnd: (x) => setState(() => b = x),
        ink: pal.label,
        ahead: pal.label.withValues(alpha: pal.dark ? .5 : .45),
        day: (ms) => _arcDay(ms, now, zh),
        nowWord: l('Now', '现在'),
        startLabel: l('Started', '开始'),
        endLabel: l('Ended', '结束'),
        say: (ms) => _arcWhen(ms, now, zh),
        hourWords: _arcHours(zh),
        child: totalLine,
      ),
      goalRow,
      const SizedBox(height: 14),
      if (!ram)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.only(left: 2, bottom: 6), child: Text(l('How did it feel?', '感觉怎么样？'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: pal.label2))),
            Seg(
              key: const ValueKey('fsFeel'),
              thumb: widget.thumb,
              labels: fl,
              selected: feel == null ? null : fk.indexOf(feel!),
              onTap: (i) {
                Haptics.play('select');
                setState(() => feel = feel == fk[i] ? null : fk[i]);
              },
            ),
          ]),
        ),
      // ink where the yellow was, as "Your plan" and "Your last fast" have it
      Btn(l('Save', '保存'), key: const ValueKey('fsSave'), fill: pal.label, ink: pal.bg, onTap: () {
        final err = s.saveFast(f?.id, a, b, goal, feel, _now(), keepFeel: ram);
        if (err == 'order') return Toast.show(context, l('The end has to be after the start.', '结束时间必须晚于开始时间。'));
        if (err == 'long') return Toast.show(context, l('Fasts longer than 72 hours aren’t supported.', '不支持超过 72 小时的断食。'));
        if (err == 'goal') return Toast.show(context, l('Goal must be between 1 and 36 hours.', '目标需在 1 到 36 小时之间。'));
        if (err == 'clash') return Toast.show(context, l('That overlaps another fast.', '和另一次断食时间重叠了。'));
        Navigator.of(context).pop();
        widget.onSaved?.call(dayKey(math.min(b, _now())));
        Toast.show(context, l('Saved.', '已保存。'));
      }),
      // Delete is one quiet line at the foot
      if (!isNew)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Pressable(
            key: const ValueKey('fsDel'),
            scale: .97,
            onTap: () {
              s.deleteFast(f.id ?? '');
              Navigator.of(context).pop();
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              child: Text(l('Delete this fast', '删除这次断食'), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: pal.red)),
            ),
          ),
        ),
    ]);
  }
}

// ---------- the end of a fast ----------
/// [cheatBack]: this fast reached its goal on a cheat day, so the cheat day went back to the bank.
void endSheet(BuildContext context, Store s, Fast f, List<String> news, {bool cheatBack = false}) {
  // 轻伴's 节后轻断季 (0.303.0; Tengbo picked "乙 升上来已经拆开"): a fast that reached its goal ends in a red envelope,
  // the same sheet under a red flap (lib/screens/spring_end.dart). An early end keeps the plain sheet: it is never red
  final t = _now(), day = isChina && isDone(f) && s.springLook(t) ? s.springDay(t) : null;
  if (day != null) {
    final dark = Palette.of(context).dark, days = s.springSeason(t)?.days ?? 0;
    showSheet(context, (c) => _EndSheet(s: s, f: f, news: news, cheatBack: cheatBack, wish: springWishes[springWish(day, days)], envelope: true), look: SpringEnvelope.look(dark), crown: SpringEnvelopeTop(day: day));
    return;
  }
  showSheet(context, (c) => _EndSheet(s: s, f: f, news: news, cheatBack: cheatBack));
}

class _EndSheet extends StatefulWidget {
  final Store s;
  final Fast f;
  final List<String> news;
  final bool cheatBack;

  /// The season's envelope: the sheet stands under its red flap, and on four of the season's days has a line of her own.
  final bool envelope;
  final String? wish;
  const _EndSheet({required this.s, required this.f, required this.news, this.cheatBack = false, this.envelope = false, this.wish});
  @override
  State<_EndSheet> createState() => _EndSheetState();
}

class _EndSheetState extends State<_EndSheet> {
  String? feel;
  bool ask = false, again = false; // signed out: the offer to sign in and back up (SaveCard, 0.176.0)

  @override
  void initState() {
    super.initState();
    final s = widget.s;
    ask = s.saveAskDue(widget.f, _now());
    if (ask) {
      again = s.saveAskN > 0;
      s.saveAskMade(widget.f, _now());
    }
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), s = widget.s, f = widget.f;
    String l(String en, String z) => zh ? z : en;
    final hrs = hours(f), done = isDone(f), st = s.curStreak(_now()), cm = s.care, goal = durTxt(f.goalH, zh);
    final eat = eatAgainFor(s, f);
    final reduce = MediaQuery.of(context).disableAnimations;
    Widget hoursText(double v) {
      final m = (v * 60).round(), a = m ~/ 60, b = m % 60;
      final big = TextStyle(fontSize: 48, fontWeight: FontWeight.w600, height: 1.05, letterSpacing: -1, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]);
      final small = big.copyWith(fontSize: 24, color: pal.label2, letterSpacing: 0);
      return Text.rich(TextSpan(children: [
        TextSpan(text: '$a', style: big),
        TextSpan(text: ' ${l('h', '小时')}', style: small),
        if (b > 0) TextSpan(text: ' ${b.toString().padLeft(2, '0')}', style: big),
        if (b > 0) TextSpan(text: ' ${l('m', '分')}', style: small),
      ]));
    }

    const feels = ['easy', 'ok', 'hard'];
    final feelLbl = [l('Easy', '轻松'), l('Okay', '还行'), l('Hard', '有点难')];
    final env = widget.envelope, wish = widget.wish;
    // on the new Today the sheet is in ink as the page's other sheets are (0.315.0): the mark by the goal and the main
    // button, where the yellow was. Not in the envelope, which has its own red
    final ink = newToday && !env;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // the envelope's flap and seal stand above: the words begin under them
      if (env) const SizedBox(height: SpringEnvelope.under),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(done ? l('Fast saved', '断食已保存') : l('Ended early', '提前结束'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: pal.label2))),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: reduce ? hrs : 0, end: hrs),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (c, v, _) => hoursText(v),
        ),
      ),
      // the goal's line reads as it does in "Your last fast" (0.315.0): the same words in the same weight, with the
      // ink mark once the goal was reached. The season's envelope keeps its own quiet line: its flap and seal say it
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Row(children: [
          if (done && ink) ...[
            Container(
              key: const ValueKey('endMark'),
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: pal.label, shape: BoxShape.circle),
              child: LineIcon(LineIcon.check, size: 14, stroke: 3, color: pal.bg),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(done ? l('Your $goal goal, reached', '你的 ${goal.replaceAll(' 小时', '小时')}目标，达成了') : l('of your $goal goal', '目标是 ${goal.replaceAll(' 小时', '小时')}'),
                style: ink ? TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.w600, color: pal.label) : TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: pal.label2)),
          ),
        ]),
      ),
      if (wish != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: SpringWish(wish, dark: pal.dark),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Row(children: [
          Expanded(child: _fact(pal, cm ? '${totals(everyday(s.fasts)).n}' : '$st', cm ? l('Fasts', '次断食') : l('Day streak', '天连续'))),
          const SizedBox(width: 10),
          Expanded(child: _fact(pal, clockMs(f.end!), l('Ended', '结束时间'))),
        ]),
      ),
      // after a fast of 24 hours or more: how to start eating again (Tengbo picked "甲", 2026-12-12)
      if (eat) EatAgainCard(h: hours(f)),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(left: 2, bottom: 6), child: Text(l('How did it feel?', '感觉怎么样？'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: pal.label2))),
          Seg(
            labels: feelLbl,
            selected: feel == null ? null : feels.indexOf(feel!),
            onTap: (i) {
              Haptics.play('select');
              setState(() => feel = feel == feels[i] ? null : feels[i]);
              s.setFeel(f.id!, feel);
            },
          ),
        ]),
      ),
      // the card above has said how to eat: the note keeps the water and says nothing twice
      Note(done
          ? (widget.cheatBack
              ? (eat ? l('You reached your goal, so today’s cheat day is back. Drink some water.', '你达成了目标，今天的弹性日已退回。先喝点水。') : l('You reached your goal, so today’s cheat day is back. Eat gently and drink some water.', '你达成了目标，今天的弹性日已退回。慢慢吃，先喝点水。'))
              : (eat ? l('You reached your goal. Drink some water.', '你达成了目标。先喝点水。') : l('You reached your goal. Eat gently and drink some water.', '你达成了目标。慢慢吃，先喝点水。')))
          : cm
              ? l('That still counts as a fast. Listening to your body is the point.', '这也算一次断食。倾听身体才是重点。')
              : l('That still counts as a fast. Listening to your body is the point, and your streak is yours to keep going.', '这也算一次断食。倾听身体才是重点，你的连续记录还可以继续。')),
      if (widget.news.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Text.rich(TextSpan(children: [
            TextSpan(text: l('${widget.news.join(' and ')} is now open. ', '${widget.news.join('、')} 现已开放。'), style: const TextStyle(fontWeight: FontWeight.w600)),
            TextSpan(text: l('Choose it from the plan button on Today.', '在「今天」页的计划按钮里选。')),
          ]), style: TextStyle(fontSize: 15, height: 1.4, color: pal.label)),
        ),
      if (ask) SaveCard(s: s, again: again),
      // in the envelope the button is the envelope's red: the everyday yellow fights it
      Btn(l('Start eating window', '开始进食窗口'),
          key: const ValueKey('endGo'),
          fill: env ? SpringEnvelope.ink(pal.dark) : (ink ? pal.label : null),
          ink: env ? (pal.dark ? const Color(0xFF2A1410) : SpringCard.paper) : (ink ? pal.bg : null),
          onTap: () => Navigator.of(context).pop()),
      // one quiet line, as in "Your last fast": it is the step used least
      Btn(l('Edit times', '修改时间'), key: const ValueKey('endEdit'), quiet: true, onTap: () {
        final ctx = Navigator.of(context).context;
        Navigator.of(context).pop();
        final latest = s.fasts.firstWhere((x) => x.id == f.id, orElse: () => f);
        editFastSheet(ctx, s, latest);
      }),
    ]);
  }

  Widget _fact(Palette pal, String b, String sp) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(b, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()])),
          Text(sp, style: TextStyle(fontSize: 13, color: pal.label2)),
        ]),
      );
}
