import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../native/haptics.dart';
import '../state/store.dart';
import '../ui/l10n.dart';
import '../ui/theme.dart';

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
              ],
            ),
          ),
        ),
      ),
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
