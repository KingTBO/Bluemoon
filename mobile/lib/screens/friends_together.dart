// Fasting together (0.260.0; Tengbo picked "A + B · 一起断食 + 星座点亮", 2026-12-14, then asked for two ways: "发起一起断食
// 可以是同一时间 也可以是同一计划"): someone asks their group to start at one time tonight, each on their own plan, or to do
// one plan today, each starting when it suits them. The ask is one pill at the top of the group's sky ("A2"); a tap opens
// what it means in full. One notification when it is made and one at the start time for those who joined, nothing after.
// Never a count beyond who is in, never who did not join, nothing about anyone's fast.
import 'package:flutter/cupertino.dart';

import '../core/core.dart';
import '../core/friends.dart';
import '../native/haptics.dart';
import '../state/friends.dart';
import '../state/ram.dart';
import '../state/store.dart';
import '../ui/avatars.dart';
import '../ui/fmt.dart';
import '../ui/icons.dart';
import '../ui/l10n.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import '../ui/toast.dart';
import '../ui/wheel.dart';
import 'friends_sky.dart';

int? _askAt(Map a) => DateTime.tryParse('${a['start_at']}')?.millisecondsSinceEpoch;

/// The pill at the top of a group's sky. With an ask: who asked, what, and Join (or Leave once you are in); the whole pill
/// opens the details. With none: one quiet line that opens the sheet to ask.
class TogetherPill extends StatelessWidget {
  final Store s;
  final FrView v;
  const TogetherPill({super.key, required this.s, required this.v});

  /// The band it takes at the top of the sky.
  static double height(FrRow? ask) => ask == null ? 58 : 76;

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context), ink = SkyInk.of(context), pal = Palette.of(context), a = v.ask;
    String l(String en, String z) => zh ? z : en;
    final bg = ink.paper ? (ink.dark ? const Color(0xF22A2824) : const Color(0xF2FFFDF8)) : (ink.dark ? const Color(0xE61C2450) : const Color(0xF2FFFFFF));
    if (a == null) {
      return Semantics(
        button: true,
        label: l('Fast together. Ask ${v.name} to fast with you', '一起断食。邀请「${v.name}」和你一起'),
        excludeSemantics: true,
        child: Pressable(
          key: const ValueKey('frTogether'),
          scale: .98,
          haptic: 'light',
          onTap: () => togetherAskSheet(context, s),
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: bg.withValues(alpha: bg.a * .8), borderRadius: BorderRadius.circular(22)),
            child: Row(children: [
              Expanded(child: Text(l('Fast together', '一起断食'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -.15, color: ink.plab))),
              Text(l('Ask the group', '邀请小组'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: ink.plab.withValues(alpha: .66))),
              const SizedBox(width: 6),
              SizedBox(width: 6, height: 10.5, child: LineIcon(LineIcon.chev, size: 6, box: 8, stroke: 2.2, color: ink.plab.withValues(alpha: .5))),
            ]),
          ),
        ),
      );
    }
    final at = _askAt(a), mine = a['mine'] == true, people = [for (final p in (a['people'] as List? ?? const [])) (p as Map)];
    final title = frAskTitle(a, zh, time: at == null ? '' : clockMs(at)), sub = frAskSub(a, zh);
    return Semantics(
      container: true,
      child: Container(
        key: const ValueKey('frAsk'),
        height: 62,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(31), boxShadow: [BoxShadow(color: const Color(0xFF1B2150).withValues(alpha: ink.dark ? 0 : .08), blurRadius: 14, offset: const Offset(0, 4))]),
        child: Row(children: [
          Expanded(
            child: Semantics(
              button: true,
              label: '$title. $sub',
              hint: l('Opens the details', '打开详情'),
              excludeSemantics: true,
              child: Pressable(
                key: const ValueKey('frAskOpen'),
                scale: .98,
                haptic: 'light',
                onTap: () => togetherSheet(context, s),
                child: Container(
                  color: const Color(0x00000000),
                  padding: const EdgeInsets.only(left: 12),
                  child: Row(children: [
                    _Faces(people, bg),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: zh ? 0 : -.2, color: ink.plab, fontFeatures: const [FontFeature.tabularFigures()])),
                        const SizedBox(height: 2),
                        Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.25, fontWeight: FontWeight.w500, color: ink.plab.withValues(alpha: .66))),
                      ]),
                    ),
                    const SizedBox(width: 8),
                  ]),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 9),
            child: Pressable(
              key: ValueKey(mine ? 'frAskLeave' : 'frAskJoin'),
              scale: .96,
              onTap: () => mine ? _leave(context, s) : _join(context, s),
              child: Container(
                height: 44,
                constraints: const BoxConstraints(minWidth: 64),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: mine ? pal.fill : pal.tint, borderRadius: BorderRadius.circular(22)),
                child: Text(mine ? l('Leave', '退出') : l('Join', '加入'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: mine ? pal.label : pal.onTint)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Up to three faces, overlapping, the asker first.
class _Faces extends StatelessWidget {
  final List<Map> people;
  final Color ring;
  const _Faces(this.people, this.ring);
  @override
  Widget build(BuildContext context) {
    final n = people.length.clamp(1, 3);
    return SizedBox(
      width: 26.0 + (n - 1) * 17,
      height: 30,
      child: Stack(children: [
        for (var i = 0; i < n && i < people.length; i++)
          Positioned(
            left: i * 17.0,
            top: 2,
            child: Container(
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ring, width: 1.5)),
              child: SkyAvatar(people[i]['avatar'] as String?, uid: people[i]['user_id'] as String? ?? '', size: 23),
            ),
          ),
      ]),
    );
  }
}

String _errLine(BuildContext c, String key) => frErrorText(key, Lang.of(c));

Future<void> _join(BuildContext context, Store s) async {
  final zh = Lang.of(context);
  Haptics.play('medium');
  final e = await s.friends.joinFast();
  if (!context.mounted) return;
  if (e.isNotEmpty) return Toast.show(context, _errLine(context, e));
  final a = s.friends.view?.ask, at = a == null ? null : _askAt(a);
  Toast.show(
    context,
    a?['kind'] == 'plan'
        ? (s.friends.oncePlan(Friends.clock()) != null
            ? (zh ? '已加入。你今天的这一次断食是 ${togetherPlan(a?['goal_hours'] as num? ?? 16)}。' : 'You’re in. Your fast today is ${togetherPlan(a?['goal_hours'] as num? ?? 16)}.')
            : (zh ? '已加入。你的计划保持不变。' : 'You’re in. Your own plan stays as it is.'))
        : (zh ? '已加入。${at == null ? '' : clockMs(at)} 会提醒你一次。' : 'You’re in. One reminder at ${at == null ? '' : clockMs(at)}.'),
  );
}

Future<void> _leave(BuildContext context, Store s) async {
  Haptics.play('light');
  final e = await s.friends.leaveFast();
  if (context.mounted && e.isNotEmpty) Toast.show(context, _errLine(context, e));
}

/// What an ask means, in full ("需要说明得更详细一点"): when, who is in, what it does to your own fast, and three plain lines.
void togetherSheet(BuildContext context, Store s) {
  if (s.friends.view?.ask == null) return;
  showSheet(context, (c) => _Detail(s: s));
}

class _Detail extends StatelessWidget {
  final Store s;
  const _Detail({required this.s});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s.friends,
      builder: (context, _) {
        final pal = Palette.of(context), zh = Lang.of(context), v = s.friends.view, a = v?.ask;
        String l(String en, String z) => zh ? z : en;
        if (v == null || a == null) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [SheetHead(l('Fast together', '一起断食')), Note(l('That one is over.', '这个邀请已经结束了。'))]);
        final plan = a['kind'] == 'plan', at = _askAt(a), mine = a['mine'] == true, now = Friends.clock();
        final people = [for (final p in (a['people'] as List? ?? const [])) (p as Map)];
        final hours = (a['goal_hours'] as num?)?.round() ?? 16, own = s.plan, keeps = plan && (s.care || s.ramMode(now));
        final who = a['from_me'] == true ? l('You asked ${v.name}.', '你向「${v.name}」发起。') : l('${a['from_name']} asked ${v.name}.', '${a['from_name']} 向「${v.name}」发起。');
        // what it does to your own fast, said with your own numbers
        final yours = plan
            ? (keeps ? l('${planLabel(own)} · your own plan', '${planLabel(own)} · 你自己的计划') : l('${togetherPlan(hours)} · this fast only', '${togetherPlan(hours)} · 只这一次'))
            : l('${planLabel(own)} · ends ${clockMs((at ?? now) + (own.fast * H).round())}', '${planLabel(own)} · ${clockMs((at ?? now) + (own.fast * H).round())} 结束');
        final pts = plan
            ? [
                l('Everyone does ${togetherPlan(hours)} today and starts when it suits them.', '今天大家都做 ${togetherPlan(hours)}，各自在方便的时候开始。'),
                keeps ? l('Your own plan stays as it is: you fast along on it.', '你的计划保持不变，按自己的计划一起断食。') : l('It changes this one fast only. Your usual plan stays as it is.', '只改这一次断食，你平常的计划不变。'),
                l('The group sees what it already sees. Nothing more.', '小组看到的内容和平时一样，不会更多。'),
              ]
            : [
                l('You all start at the same time. Your plan and your goal stay your own.', '大家同一时间开始。计划和目标还是各自的。'),
                l('At ${at == null ? '' : clockMs(at)} you get one notification, and Start waits on Today as always.', '${at == null ? '' : clockMs(at)} 会收到一条通知，像平时一样在「今天」点开始。'),
                l('The group sees what it already sees. Nothing more.', '小组看到的内容和平时一样，不会更多。'),
              ];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          SheetHead(plan ? l('${togetherPlan(hours)} together today', '今天一起 ${togetherPlan(hours)}') : l('Fast together tonight', '今晚一起断食'), lede: who),
          Group(children: [
            if (plan) ValueRow(l('Plan', '计划'), value: l('${togetherPlan(hours)} · $hours hours', '${togetherPlan(hours)} · $hours 小时')) else ValueRow(l('Start', '开始'), value: at == null ? '' : '${frDayWord(at, now, zh)}${zh ? ' ' : ', '}${clockMs(at)}'),
            ValueRow(l('Who is in', '谁加入了'), key: const ValueKey('frAskWho'), value: zh ? '${people.length} / ${v.n} 人' : '${people.length} of ${v.n}', trailing: Padding(padding: const EdgeInsets.only(left: 8), child: _Faces(people, pal.card))),
            ValueRow(l('Your fast', '你的断食'), key: const ValueKey('frAskYours'), value: yours),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final t in pts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(padding: const EdgeInsets.only(top: 8, right: 10), child: Container(width: 4, height: 4, decoration: BoxDecoration(color: pal.label2, shape: BoxShape.circle))),
                    Expanded(child: Text(t, style: TextStyle(fontSize: 15, height: 1.4, color: pal.label2))),
                  ]),
                ),
            ]),
          ),
          if (mine)
            Btn(l('Leave', '退出'), key: const ValueKey('frAskLeave2'), sec: true, onTap: () {
              Navigator.of(context).pop();
              _leave(context, s);
            })
          else ...[
            Btn(l('Join', '加入'), key: const ValueKey('frAskJoin2'), onTap: () {
              final root = Navigator.of(context, rootNavigator: true).context;
              Navigator.of(context).pop();
              _join(root, s);
            }),
            Btn(plan ? l('Not today', '今天不了') : l('Not tonight', '今晚不了'), quiet: true, onTap: () => Navigator.of(context).pop()),
          ],
        ]);
      },
    );
  }
}

/// "Tonight" / "Tomorrow" / "Today" for a start time.
String frDayWord(int at, int now, bool zh) {
  final a = DateTime.fromMillisecondsSinceEpoch(at), n = DateTime.fromMillisecondsSinceEpoch(now);
  final d = DateTime(a.year, a.month, a.day).difference(DateTime(n.year, n.month, n.day)).inDays;
  if (d >= 1) return zh ? '明天' : 'Tomorrow';
  return a.hour >= 17 || a.hour < 4 ? (zh ? '今晚' : 'Tonight') : (zh ? '今天' : 'Today');
}

/// Ask the group: the same time (a time wheel, your usual start to begin with) or the same plan (the four everyday plans).
void togetherAskSheet(BuildContext context, Store s) {
  if (s.friends.view == null) return;
  showSheet(context, (c) => _Ask(s: s));
}

class _Ask extends StatefulWidget {
  final Store s;
  const _Ask({required this.s});
  @override
  State<_Ask> createState() => _AskState();
}

class _AskState extends State<_Ask> {
  Store get s => widget.s;
  int kind = 0; // 0 the same time, 1 the same plan
  late int at = _first();
  // Care mode stops at 16:8, so someone in it can ask for 13:11 or 16:8 only
  late final List<int> plans = s.care ? const [13, 16] : togetherHours;
  late int hours = plans.contains(s.plan.fast) ? s.plan.fast : 16;
  bool busy = false;

  /// The usual start today if it is still ahead (tomorrow's otherwise), or the next full half hour.
  int _first() {
    final now = Friends.clock(), n = DateTime.fromMillisecondsSinceEpoch(now), us = s.usualStart?.split(':');
    if (us != null && us.length == 2) {
      final h = int.tryParse(us[0]), m = int.tryParse(us[1]);
      if (h != null && m != null) {
        final t = DateTime(n.year, n.month, n.day, h, m).millisecondsSinceEpoch;
        return t > now + 5 * 60000 ? t : DateTime(n.year, n.month, n.day + 1, h, m).millisecondsSinceEpoch.clamp(now, now + 24 * 3600000 - 60000);
      }
    }
    return DateTime(n.year, n.month, n.day, n.hour, n.minute < 30 ? 30 : 60).millisecondsSinceEpoch;
  }

  Future<void> _send() async {
    if (busy) return;
    final now = Friends.clock(), root = Navigator.of(context, rootNavigator: true).context, zh = Lang.of(context);
    setState(() => busy = true);
    Haptics.play('medium');
    final e = await s.friends.askFast(start: kind == 0 ? at.clamp(now, now + 24 * 3600000 - 60000) : null, hours: kind == 1 ? hours : null);
    if (!mounted) return;
    setState(() => busy = false);
    if (e.isNotEmpty) return Toast.show(context, frErrorText(e, zh));
    Navigator.of(context).pop();
    if (root.mounted) Toast.show(root, zh ? '已发给「${s.friends.view?.name ?? ''}」。' : 'Sent to ${s.friends.view?.name ?? ''}.');
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), zh = Lang.of(context), v = s.friends.view, now = Friends.clock();
    String l(String en, String z) => zh ? z : en;
    final name = v?.name ?? '';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      SheetHead(l('Fast together', '一起断食'), lede: l('Ask $name to fast with you.', '邀请「$name」和你一起断食。')),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Seg(key: const ValueKey('frAskKind'), labels: [l('Same time', '同一时间'), l('Same plan', '同一计划')], selected: kind, onTap: (i) {
          Haptics.play('select');
          setState(() => kind = i);
        }),
      ),
      if (kind == 0) ...[
        Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(14)),
          child: DateTimeWheel(key: const ValueKey('frAskWheel'), value: at, min: now, max: now + 24 * 3600000 - 60000, zh: zh, now: Friends.clock, onChanged: (x) => setState(() => at = x)),
        ),
        Note(at < now ? l('Pick a time from now on.', '请选一个现在之后的时间。') : l('Everyone starts at ${clockMs(at)}, each on their own plan.', '大家 ${clockMs(at)} 一起开始，各自按自己的计划。'), key: const ValueKey('frAskNote')),
      ] else ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(children: [
            for (final h in plans) ...[
              if (h != plans.first) const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  button: true,
                  selected: h == hours,
                  label: l('$h hours', '$h 小时'),
                  excludeSemantics: true,
                  child: Pressable(
                    key: ValueKey('frAskPlan$h'),
                    scale: .96,
                    haptic: 'select',
                    onTap: () => setState(() => hours = h),
                    child: Container(
                      height: 60,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: h == hours ? pal.tint : pal.card, borderRadius: BorderRadius.circular(16)),
                      child: Text(togetherPlan(h), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: h == hours ? pal.onTint : pal.label, fontFeatures: const [FontFeature.tabularFigures()])),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        ),
        Note(l('Everyone does ${togetherPlan(hours)} today and starts when it suits them. It changes this one fast only, not anyone’s usual plan.', '今天大家都做 ${togetherPlan(hours)}，各自在方便的时候开始。只改这一次断食，不改任何人平常的计划。'), key: const ValueKey('frAskNote')),
      ],
      Btn(l('Ask $name', '邀请「$name」'), key: const ValueKey('frAskSend'), onTap: busy || (kind == 0 && at < now - 5 * 60000) ? null : _send),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
        child: Text(l('They get one notification. No reminders after it.', '他们会收到一条通知，之后不再提醒。'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2)),
      ),
    ]);
  }
}
