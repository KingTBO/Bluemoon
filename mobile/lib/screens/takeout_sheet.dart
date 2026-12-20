import 'package:flutter/cupertino.dart';
import 'package:url_launcher/url_launcher.dart';

import '../native/takeout_shield.dart';
import '../ui/sheet.dart';
import 'health_sheet.dart' show SwitchRow;
import 'me.dart' show Chev;

/// Me › 断食时挡外卖 (轻伴 only, 0.275.0; lib/native/takeout_shield.dart): the switch, the pick, and what it does. The
/// words are the board Tengbo saw (takeout-shield/qingban-takeout-shield-v1-free.png). 轻伴 is 中文 only.
void takeoutSheet(BuildContext context) {
  TakeoutShield.i.refresh();
  showSheet(context, (c) => const TakeoutSheet());
}

class TakeoutSheet extends StatelessWidget {
  const TakeoutSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final t = TakeoutShield.i;
    return ListenableBuilder(
      listenable: t,
      builder: (c, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHead('断食时挡外卖', lede: '断食一开始就挡住，结束就放开。想打开，就先在轻伴里结束这次断食。'),
          Group(children: [
            // Apple's permission sheet can take seconds to come up: the switch moves at once and the line says what is happening
            SwitchRow(key: const ValueKey('to-switch'), title: '断食时挡外卖', sub: t.busy ? '正在请求屏幕使用时间权限…' : '进食窗口不挡', on: t.shown, onChanged: (v) => t.setOn(v)),
            ValueRow('要挡的 App', key: const ValueKey('to-pick'), value: t.count == 0 ? '还没选' : '已选 ${t.count} 个', trailing: const Padding(padding: EdgeInsets.only(left: 8), child: Chev()), onTap: t.pick),
          ]),
          if (t.auth == 'denied') ...[
            const Note('屏幕使用时间的权限没有打开，所以现在挡不住。可以在 iOS 设置里打开。', key: ValueKey('to-denied')),
            Btn('打开设置', sec: true, onTap: () => launchUrl(Uri.parse('app-settings:'))),
          ],
          const Note('不限个数。轻伴看不到你选了哪些 App，也不知道你用了多久。', size: 13, key: ValueKey('to-privacy')),
          const Note('关怀模式里没有这个功能。随时可以在这里关掉。', size: 13),
          Btn('完成', sec: true, onTap: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }
}
