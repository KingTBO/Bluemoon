import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/takeout_pass.dart';
import '../native/takeout_shield.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import 'health_sheet.dart' show SwitchRow;
import 'me.dart' show Chev;
import 'me_sheets.dart' show PickRow;

/// Me › 断食时挡外卖 (轻伴 only, 0.275.0; lib/native/takeout_shield.dart): the switch, the pick, and what it does. The
/// words are the board Tengbo saw (takeout-shield/qingban-takeout-shield-v1-free.png), and since 0.280.0 the row of her
/// 15 minutes a week (takeout-shield/pass/takeout-pass-15-minutes-a-week.png). 轻伴 is 中文 only.
void takeoutSheet(BuildContext context) {
  TakeoutShield.i.refresh();
  showSheet(context, (c) => const TakeoutSheet());
}

class TakeoutSheet extends StatefulWidget {
  const TakeoutSheet({super.key});

  @override
  State<TakeoutSheet> createState() => _TakeoutSheetState();
}

class _TakeoutSheetState extends State<TakeoutSheet> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // "还剩 6 分钟" counts down while the sheet is open, and the row turns back by itself when the pass is over
    _tick = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted) return;
      TakeoutShield.i.settle();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = TakeoutShield.i, pal = Palette.of(context);
    return ListenableBuilder(
      listenable: t,
      builder: (c, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHead('断食时挡外卖', lede: '断食一开始就挡住，到目标就放开。真有需要，每周可以放开 $passWeekMin 分钟。'),
          Group(children: [
            // Apple's permission sheet can take seconds to come up: the switch moves at once and the line says what is happening
            SwitchRow(key: const ValueKey('to-switch'), title: '断食时挡外卖', sub: t.busy ? '正在请求屏幕使用时间权限…' : '进食窗口不挡', on: t.shown, onChanged: (v) => t.setOn(v)),
            ValueRow('要挡的 App', key: const ValueKey('to-pick'), value: t.count == 0 ? '还没选' : '已选 ${t.count} 个', trailing: const Padding(padding: EdgeInsets.only(left: 8), child: Chev()), onTap: t.pick),
            // her 15 minutes a week: what is left (a tap asks, while a fast runs), or, with the apps open, how long still
            // and the way to put the shield back early
            // at the goal the shield has let go, although the fast runs on (0.282.0): say so, and offer nothing
            if (t.shown && t.reached)
              const _TwoLine(key: ValueKey('to-reached'), title: '已到目标', sub: '外卖 App 已经放开', end: SizedBox.shrink())
            else if (t.shown && t.open)
              _TwoLine(
                key: const ValueKey('to-open'),
                title: '外卖 App 开着',
                sub: '还剩 ${t.openMin} 分钟',
                end: Pressable(
                  key: const ValueKey('to-shut'),
                  scale: .97,
                  onTap: t.shut,
                  // 34 pt to look at, 44 pt to touch
                  child: SizedBox(
                    height: 44,
                    child: Center(
                      child: Container(
                        height: 34,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(17)),
                        child: Text('现在挡上', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: pal.label)),
                      ),
                    ),
                  ),
                ),
              )
            else if (t.shown)
              _TwoLine(
                key: const ValueKey('to-left'),
                title: '这周还能放开',
                sub: '周一重新算',
                onTap: t.canAsk ? () => takeoutPassSheet(context) : null,
                end: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('${t.left} 分钟', style: TextStyle(fontSize: 17, color: pal.label2, fontFeatures: const [FontFeature.tabularFigures()])),
                  if (t.canAsk) const Padding(padding: EdgeInsets.only(left: 8), child: Chev()),
                ]),
              ),
          ]),
          if (t.shown && t.open && !t.reached) const Note('提前挡上，没用完的分钟留着这周再用。', size: 13, key: ValueKey('to-early')),
          if (t.auth == 'denied') ...[
            const Note('屏幕使用时间的权限没有打开，所以现在挡不住。可以在 iOS 设置里打开。', key: ValueKey('to-denied')),
            Btn('打开设置', sec: true, onTap: () => launchUrl(Uri.parse('app-settings:'))),
          ],
          const Note('不限个数。轻伴看不到你选了哪些 App，也看不到你在里面做什么。放开了几分钟，只记在这部手机上。', size: 13, key: ValueKey('to-privacy')),
          const Note('关怀模式里没有这个功能。随时可以在这里关掉。', size: 13),
          Btn('完成', sec: true, onTap: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }
}

/// A row with a title over a grey line and something at its end (the minutes left, or 现在挡上).
class _TwoLine extends StatelessWidget {
  final String title, sub;
  final Widget end;
  final VoidCallback? onTap;
  const _TwoLine({super.key, required this.title, required this.sub, required this.end, this.onTap});

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: TextStyle(fontSize: 17, height: 1.3, color: pal.label)),
              Text(sub, style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2, fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
          ),
          const SizedBox(width: 12),
          end,
        ]),
      ),
    );
    return onTap == null ? row : Pressable(onTap: onTap!, child: row);
  }
}

/// "要我放开一会儿吗？" (0.280.0; Tengbo, 2026-12-21, picked "Build it as drawn"): opened by 前往轻伴 on the shield (its
/// notification brings her to Today) or from the row in Me, never by itself. 10 minutes or all that is left; the fast,
/// the moon and the timer do not change. Nothing here counts against her and nothing is red.
void takeoutPassSheet(BuildContext context) {
  if (!TakeoutShield.i.canAsk) return;
  showSheet(context, (c) => const TakeoutPassSheet());
}

class TakeoutPassSheet extends StatefulWidget {
  const TakeoutPassSheet({super.key});

  @override
  State<TakeoutPassSheet> createState() => _TakeoutPassSheetState();
}

class _TakeoutPassSheetState extends State<TakeoutPassSheet> {
  int _pick = 0;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final t = TakeoutShield.i, left = t.left, choices = passChoices(left);
    if (_pick >= choices.length) _pick = 0;
    final m = choices.isEmpty ? 0 : choices[_pick];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetHead('要我放开一会儿吗？', lede: '真有需要的时候用。\n断食照常计时，到点我再帮你挡上。'),
        if (choices.length > 1)
          Group(children: [
            for (var i = 0; i < choices.length; i++)
              PickRow(
                key: ValueKey('tp-$i'),
                title: i == 0 ? '${choices[i]} 分钟' : '剩下的 ${choices[i]} 分钟',
                sel: _pick == i,
                onTap: () => setState(() => _pick = i),
              ),
          ]),
        Note('这周还剩 $left 分钟，周一重新算。', size: 13, key: const ValueKey('tp-left')),
        Btn(
          '放开 $m 分钟',
          key: const ValueKey('tp-go'),
          onTap: m <= 0 || _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  final nav = Navigator.of(context);
                  await t.grant(m);
                  if (nav.mounted) nav.pop();
                },
        ),
        Btn('还是算了', sec: true, key: const ValueKey('tp-no'), onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}
