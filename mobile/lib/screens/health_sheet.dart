import 'package:flutter/cupertino.dart';

import '../core/edition.dart';
import '../native/haptics.dart';
import '../native/health.dart';
import '../state/store.dart';
import '../ui/l10n.dart';
import '../ui/platform_look.dart';
import '../ui/sheet.dart';
import '../ui/theme.dart';

/// The name of the phone's Health: Apple Health on iPhone, Health Connect on Android.
String healthName(bool zh) => androidLook ? 'Health Connect' : (zh ? '健康' : 'Apple Health');

/// Me, Apple Health / Health Connect: four switches, each off until the person turns it on (lib/native/health.dart).
void healthSheet(BuildContext context, Store s) => showSheet(context, (c) => _HealthSheet(s: s));

class _HealthSheet extends StatelessWidget {
  final Store s;
  const _HealthSheet({required this.s});

  void _flip(String k, bool v) {
    s.set(() => s.health = {...s.health, k: v});
    if (v) {
      HealthLink.i.ask();
    } else {
      HealthLink.i.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final zh = Lang.of(context);
    String l(String en, String z) => zh ? z : en;
    return ListenableBuilder(
      listenable: Listenable.merge([s, HealthLink.i]),
      builder: (c, _) {
        final link = HealthLink.i, care = s.care, name = healthName(zh);
        Widget sw(String k, String title, String sub, {bool off = false}) => SwitchRow(
              key: ValueKey('hl-$k'),
              title: title,
              sub: sub,
              on: !off && s.health[k] == true,
              onChanged: off || !link.ready ? null : (v) => _flip(k, v),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHead(
              name,
              lede: l(
                'Use what your scale, watch or ring already saves in $name. It stays on this phone and is never shared with friends.',
                dz('用体重秤、手表或戒指已经存进「$name」的数据。数据只留在这台手机上，绝不会分享给朋友。'),
              ),
            ),
            if (link.status == 'install') ...[
              Note(l('This phone needs the Health Connect app from Google Play first.', '这台手机需要先从 Google Play 安装 Health Connect 应用。')),
              Btn(l('Install Health Connect', '安装 Health Connect'), onTap: () => HealthLink.source.install()),
            ],
            Group(children: [
              sw('w', l('Weight from your scale', '读取体重秤的体重'), care ? l('Off in Care mode', '关怀模式下关闭') : l('Keeps About you up to date', '让「关于你」保持最新'), off: care),
              sw('ww', l('Save my weight to $name', '把体重存到「$name」'), care ? l('Off in Care mode', '关怀模式下关闭') : l('The weight you enter in Bluemoon', '你在轻伴里填写的体重'), off: care),
              sw('s', l('Sleep during fasts', '断食期间的睡眠'), l('Hours asleep, on each fast in Days', '显示在「日子」里的每次断食上。')),
              sw('h', l('Resting heart rate', '静息心率'), l('During each fast, in Days', '每次断食期间，显示在「日子」里')),
            ]),
            Note(
              androidLook
                  ? l('You can change what Bluemoon may read at any time in Health Connect. Bluemoon never saves a fast there.', '你可以随时在 Health Connect 里更改轻伴能读取的内容。轻伴不会在那里保存断食记录。')
                  : l('The Health app decides what Bluemoon may read: change it under Sharing, Apps. Bluemoon never saves a fast there.', '「健康」App 决定轻伴可以读取什么：在「共享」>「App」中更改。轻伴不会在那里保存断食记录。'),
              size: 13,
            ),
            Btn(l('Done', '完成'), sec: true, onTap: () => Navigator.of(context).pop()),
          ],
        );
      },
    );
  }
}

/// A row with a title, a grey line under it and a switch (the 51 x 31 iOS switch, also on Android: Apple's look everywhere).
class SwitchRow extends StatelessWidget {
  final String title, sub;
  final bool on;
  final ValueChanged<bool>? onChanged;
  const SwitchRow({super.key, required this.title, required this.sub, required this.on, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context);
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: TextStyle(fontSize: 17, height: 1.3, color: pal.label)),
                Text(sub, style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2)),
              ]),
            ),
            const SizedBox(width: 12),
            Opacity(
              opacity: onChanged == null ? .4 : 1,
              child: CupertinoSwitch(
                value: on,
                activeTrackColor: pal.tint,
                inactiveTrackColor: pal.fill2,
                onChanged: onChanged == null
                    ? null
                    : (v) {
                        Haptics.play('select');
                        onChanged!(v);
                      },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
