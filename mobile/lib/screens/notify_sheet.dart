import 'package:flutter/cupertino.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/edition.dart';

import '../native/notify.dart';
import '../native/push.dart';
import '../state/store.dart';
import '../ui/l10n.dart';
import '../ui/platform_look.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';
import 'health_sheet.dart' show SwitchRow;

/// Me, Notifications (0.154.0): one switch per kind, for this phone. Your fast: Goal reached, Long fast check-in, Time to
/// start, Breaks (0.163.0; lib/native/notify.dart); Friends: Cheers (lib/native/push.dart). Plan: https://claude.ai/artifact/Xui4Zap624745izRNPgV2M
void notifySheet(BuildContext context, Store s) => showSheet(context, (c) => _NotifySheet(s: s));

/// The value Me shows beside "Notifications".
String notifyValue(Store s, bool zh) {
  if (Push.i.perm == 'denied') return zh ? '关闭' : 'Off';
  final n = Notify.i, friends = Push.i.ready && s.cloud.signedIn && s.friends.enabled;
  final any = (n.ready && (n.isOn('goal') || n.isOn('check') || n.isOn('start') || n.isOn('breaks'))) || (friends && Push.i.on);
  return any ? (zh ? '已开启' : 'On') : (zh ? '关闭' : 'Off');
}

class _NotifySheet extends StatelessWidget {
  final Store s;
  const _NotifySheet({required this.s});

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context);
    String l(String en, String z) => zh ? z : en;
    final pal = Palette.of(context);
    Widget head(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 6),
          child: Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, letterSpacing: .07, color: pal.label2)),
        );
    return ListenableBuilder(
      listenable: Listenable.merge([s, Notify.i]),
      builder: (c, _) {
        final n = Notify.i, denied = Push.i.perm == 'denied';
        final friends = Push.i.ready && s.cloud.signedIn && s.friends.enabled;
        final us = s.usualStart;
        Widget sw(String k, String title, String sub, {bool off = false}) => SwitchRow(
              key: ValueKey('nt-$k'),
              title: title,
              sub: sub,
              on: !denied && !off && n.isOn(k),
              onChanged: denied || off || !n.ready ? null : (v) => n.setOn(k, v),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHead(l('Notifications', '通知'), lede: l('Only about your own fast and your friends. Quiet from 22:00 to 07:00.', dz('只关于你自己的断食和你的朋友。22:00 至 07:00 保持安静。'))),
            if (denied) ...[
              Note(l('Notifications are off for Bluemoon in the phone\'s Settings.', '轻伴的通知已在手机设置中关闭。')),
              if (!androidLook) Btn(l('Open Settings', '打开设置'), onTap: () => launchUrl(Uri.parse('app-settings:'))),
            ],
            if (n.ready) ...[
              head(l('Your fast', '你的断食')),
              Group(children: [
                sw('goal', l('Goal reached', '达成目标'), l('When your fast reaches its goal', '断食达到目标时')),
                sw('check', l('Long fast check-in', '长时间断食提醒'), l('4 hours past your goal, and every 12 hours in a fast over 36 hours', '超过目标 4 小时时提醒，以及超过 36 小时的断食里每 12 小时提醒一次。')),
                sw('start', l('Time to start', '开始提醒'), us == null ? l('Set your usual start time in Me first', '请先在“我的”里设置通常开始时间') : l('Every day at $us', '每天 $us'), off: us == null),
                sw('breaks', l('Breaks', '休息'), l('When you\'re unwell, and when a break ends', '身体不适时，以及休息结束时')),
              ]),
            ],
            if (friends) ...[
              head(l('Friends', dz('朋友'))),
              Group(children: [
                SwitchRow(
                  key: const ValueKey('nt-cheer'),
                  title: l('Cheers', '加油'),
                  sub: l('When a friend cheers you', dz('朋友为你加油时')),
                  on: !denied && Push.i.on,
                  onChanged: denied ? null : (v) => Push.i.setOn(v),
                ),
                // 拍一拍 (0.262.0): off, nobody sees the button on your row; Care mode has it off and shows no switch
                if (!s.care)
                  SwitchRow(
                    key: const ValueKey('nt-pat'),
                    title: l('Pokes', '拍一拍'),
                    sub: l('A friend can poke you to fast together when you haven’t fasted for 3 days', dz('3 天没断食时，朋友可以拍一拍你，邀你一起断食')),
                    on: s.friends.patsOn,
                    onChanged: (v) => s.friends.setPats(v),
                  ),
                // Ramadan (0.200.0): a friend can wake the group before dawn; only phones that turned this on hear it
                if (s.ramOn && !s.care)
                  SwitchRow(
                    key: const ValueKey('nt-suhoor'),
                    title: l('Wake me for suhoor', '封斋叫醒我'),
                    sub: l('When someone in your group wakes the table before dawn', '小组里有人在黎明前叫醒大家时'),
                    on: !denied && Push.i.suhoor,
                    onChanged: denied ? null : (v) => Push.i.setSuhoor(v),
                  ),
              ]),
            ],
            Btn(l('Done', '完成'), sec: true, onTap: () => Navigator.of(context).pop()),
          ],
        );
      },
    );
  }
}
