import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../core/core.dart';
import '../core/edition.dart';
import '../core/ramadan.dart' show ramadanOn;
import '../native/follow.dart';
import '../native/haptics.dart';
import '../state/ram.dart';
import '../state/season.dart';
import '../state/store.dart';
import '../ui/l10n.dart';
import '../ui/theme.dart';
import '../core/now.dart';

/// A test page for this early build: try every vibration with the phone on ring, vibrate, silent and Do Not Disturb.
/// Also holds the two switches the real Me tab will have (Vibration, language) and "fasted before" for trying the plan rules.
class PhoneCheck extends StatelessWidget {
  final Store store;
  final bool embedded; // shown as the Me tab for now, with room for the tab bar
  const PhoneCheck({super.key, required this.store, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => AnnotatedRegion<SystemUiOverlayStyle>(
        // the page colour runs under the status and navigation bars, with icons that read on it
        value: SystemUiOverlayStyle(
          statusBarColor: const Color(0x00000000),
          systemNavigationBarColor: const Color(0x00000000),
          systemNavigationBarContrastEnforced: false,
          systemStatusBarContrastEnforced: false,
          statusBarIconBrightness: p.dark ? Brightness.light : Brightness.dark,
          statusBarBrightness: p.dark ? Brightness.dark : Brightness.light,
          systemNavigationBarIconBrightness: p.dark ? Brightness.light : Brightness.dark,
        ),
        child: CupertinoPageScaffold(
          backgroundColor: p.bg,
          navigationBar: CupertinoNavigationBar(middle: Text(L(context, embedded ? 'Me (test page)' : 'Test page', embedded ? '我的（测试页）' : '测试页'))),
          child: SafeArea(
            bottom: false,
            child: ListView(
              padding: EdgeInsets.only(bottom: embedded ? 96 + MediaQuery.of(context).padding.bottom : 16),
              children: [
                CupertinoListSection.insetGrouped(
                  header: Text(L(context, 'VIBRATION', '振动')),
                  footer: Text(
                    L(
                      context,
                      'Put the phone on silent, then on vibrate, then Do Not Disturb, and tap each row. All of them should buzz unless the switch is off. Your phone\'s own "touch feedback" setting must be on.',
                      '把手机调成静音、振动、勿扰模式，分别点一下每一行。除非关掉开关，每一行都应该振动。手机自己的"触摸反馈"需要开着。',
                    ),
                  ),
                  children: [
                    CupertinoListTile(
                      title: Text(L(context, 'Vibration', '振动')),
                      trailing: CupertinoSwitch(
                        value: store.haptics,
                        activeTrackColor: p.tint,
                        onChanged: (v) {
                          store.setHaptics(v);
                          Haptics.play('light');
                        },
                      ),
                    ),
                    for (final k in Haptics.fx.keys)
                      CupertinoListTile(
                        title: Text(_name(context, k)),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () => Haptics.play(k),
                      ),
                  ],
                ),
                CupertinoListSection.insetGrouped(
                  header: Text(L(context, 'FOR TRYING THE RULES', '试用规则')),
                  children: [
                    CupertinoListTile(
                      title: Text(L(context, 'I\'ve fasted before', '我以前断食过')),
                      trailing: CupertinoSwitch(
                        value: store.profile.fastedBefore,
                        activeTrackColor: p.tint,
                        onChanged: (v) => store.setFastedBefore(v),
                      ),
                    ),
                    CupertinoListTile(
                      title: Text(L(context, 'Language', '语言')),
                      additionalInfo: Text(
                        store.lang == null
                            ? L(context, 'Phone', '跟随手机')
                            : store.lang == 'zh'
                            ? '中文'
                            : 'English',
                      ),
                      onTap: () => store.setLang(
                        store.lang == null
                            ? 'zh'
                            : store.lang == 'zh'
                            ? 'en'
                            : null,
                      ),
                    ),
                    // setup again, to try it on the phone: the answers are asked again, the fasts stay
                    CupertinoListTile(
                      key: const ValueKey('redoSetup'),
                      title: Text(L(context, 'Run setup again', '重新设置')),
                      trailing: const CupertinoListTileChevron(),
                      onTap: () {
                        if (!embedded) Navigator.of(context).maybePop(); // opened from Me's version line: setup shows over the app
                        store.redoSetup();
                      },
                    ),
                  ],
                ),
                // Ramadan 1448 begins about 8 February 2027: until then testers pretend today is a day of Ramadan
                if (!isChina && ramadanOn) _ramPreview(context, p),
                // 轻伴's 节后轻断季 runs 14 February to 6 March 2027: until then testers pretend today is one of its days
                if (isChina) _springPreview(context, p),
                if (!isChina) _FollowRow(store: store),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _springPreview(BuildContext context, Palette p) {
    final now = Now.ms(), on = store.springPreview != null;
    final n = on ? store.springDay(now) : null;
    return CupertinoListSection.insetGrouped(
      header: Text(L(context, 'AFTER-HOLIDAY SEASON PREVIEW', '节后轻断季预览')),
      footer: Text(
        L(
          context,
          'The season runs from 14 February to 6 March 2027. This pretends today is one of its days, so its look can be seen now. Only on this phone; it changes no fast.',
          '节后轻断季是 2027 年 2 月 14 日到 3 月 6 日。这里假装今天是其中一天，现在就能看到节日的样子。只在这台手机上，不会改动任何断食记录。',
        ),
      ),
      children: [
        CupertinoListTile(
          key: const ValueKey('springPreview'),
          title: Text(L(context, 'Preview the season', '预览节后轻断季')),
          trailing: CupertinoSwitch(value: on, activeTrackColor: p.tint, onChanged: (v) => store.setSpringPreview(v ? 7 : null, now)),
        ),
        if (on)
          CupertinoListTile(
            key: const ValueKey('springPreviewDay'),
            title: Text(L(context, 'Today is', '今天是')),
            additionalInfo: Text(L(context, 'Day ${n ?? '-'}', '第 ${n ?? '-'} 天')),
            trailing: const CupertinoListTileChevron(),
            // the first day, 元宵 (day 7) and the last day
            onTap: () => store.setSpringPreview(n == 1 ? 7 : (n == 7 ? 21 : 1), now),
          ),
      ],
    );
  }

  Widget _ramPreview(BuildContext context, Palette p) {
    final now = Now.ms(), on = store.ramPreview != null;
    final n = on ? store.ramSeasonOf(dayKey(now))?.n : null, eid = on && n == null && store.ramEidOf(now) != null;
    return CupertinoListSection.insetGrouped(
      header: Text(L(context, 'RAMADAN PREVIEW', '斋月预览')),
      footer: Text(
        L(
          context,
          'Ramadan begins about 8 February. This pretends today is a day of Ramadan, so you can see Today in Ramadan mode now. Only on this phone; turning it off takes the pretend days away.',
          '斋月大约 2 月 8 日开始。这里假装今天是斋月里的一天，现在就能看到斋月模式下的“今天”。只在这台手机上；关掉后，假装的日子会被清除。',
        ),
      ),
      children: [
        CupertinoListTile(
          key: const ValueKey('ramPreview'),
          title: Text(L(context, 'Preview Ramadan mode', '预览斋月模式')),
          trailing: CupertinoSwitch(value: on, activeTrackColor: p.tint, onChanged: (v) => store.setRamPreview(v ? 13 : null, now)),
        ),
        if (on)
          CupertinoListTile(
            key: const ValueKey('ramPreviewDay'),
            title: Text(L(context, 'Today is', '今天是')),
            additionalInfo: Text(eid ? L(context, 'Eid', '开斋节') : L(context, 'Day ${n ?? '-'}', '第 ${n ?? '-'} 天')),
            trailing: const CupertinoListTileChevron(),
            // day 1, a day in the middle, day 29 (the Eid question), and Eid itself (the day after a 30-day preview)
            onTap: () => store.setRamPreview(eid ? 1 : (n == 1 ? 13 : (n == 13 ? 29 : (n == 29 ? 31 : 1))), now),
          ),
      ],
    );
  }

  static String _name(BuildContext c, String k) => switch (k) {
    'select' => L(c, 'Wheel tick', '滚轮刻度'),
    'light' => L(c, 'Light tap', '轻触'),
    'hour' => L(c, 'The hour turns', '整点'),
    'medium' => L(c, 'A fast starts', '开始断食'),
    'success' => L(c, 'Goal reached', '目标达成'),
    'nope' => L(c, 'Not now', '暂时不行'),
    'warn' => L(c, 'Check this change', '确认更改'),
    _ => k,
  };
}

/// "Follow 轻伴's fast" (native/follow.dart): only on an iPhone that has both apps.
class _FollowRow extends StatefulWidget {
  final Store store;
  const _FollowRow({required this.store});
  @override
  State<_FollowRow> createState() => _FollowRowState();
}

class _FollowRowState extends State<_FollowRow> {
  @override
  void initState() {
    super.initState();
    FollowCn.look(widget.store, peek: true);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: FollowCn.there,
    builder: (context, there, _) {
      final on = FollowCn.on(widget.store);
      if (!there && !on) return const SizedBox.shrink();
      return CupertinoListSection.insetGrouped(
        header: Text(L(context, 'BOTH APPS ON THIS IPHONE', '这台手机上有两个 App')),
        footer: Text(
          L(
            context,
            'A fast you start, change or end in 轻伴 does the same here the next time you open Bluemoon. Nothing goes back to 轻伴.',
            '你在轻伴里开始、修改或结束断食，下次打开 Bluemoon 时，这里也会一样。不会反过来改动轻伴。',
          ),
        ),
        children: [
          CupertinoListTile(
            key: const ValueKey('followCn'),
            title: Text(L(context, 'Follow 轻伴’s fast', '跟随轻伴的断食')),
            trailing: CupertinoSwitch(value: on, activeTrackColor: Palette.of(context).tint, onChanged: (v) => FollowCn.set(widget.store, v)),
          ),
        ],
      );
    },
  );
}
