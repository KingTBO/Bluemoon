// 轻伴's agreement to the Terms and the Privacy Policy, asked once on the first welcome (0.271.0).
//
// Until 0.271.0 轻伴 opened only signed in, and the tick on the phone sign-in was the agreement. Tengbo, 2026-12-15, after
// WorkBuddy flagged that a required sign-in may break China's rules: picked "先用后登" (the timer works without an account,
// the phone number only for Friends and the backup), then "甲 第一次打开时弹窗" for the agreement, the way apps in China ask
// for it on their first start. "不同意" still lets the person in: a fasting timer needs no personal information (rules on
// necessary personal information, 2021, art. 4), so only the anonymous counting (lib/state/stats.dart) stays off, and
// the phone sign-in asks for its own tick as before. Asked once per phone (Store.consent), never again either way.
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../state/store.dart';
import '../ui/sheet.dart' show Pressable;
import '../ui/spring_look.dart';
import '../ui/theme.dart';
import 'me.dart' show openPage;

class CnConsent extends StatefulWidget {
  final Store store;

  /// 节后轻断季: the button in seal red, as on the season's welcome.
  final bool spring;

  /// After the answer is kept: the welcome rebuilds without the card.
  final VoidCallback onDone;
  const CnConsent({super.key, required this.store, required this.onDone, this.spring = false});

  @override
  State<CnConsent> createState() => _CnConsentState();
}

class _CnConsentState extends State<CnConsent> with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 320))..forward();
  bool _going = false;

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  Future<void> _answer(bool yes) async {
    if (_going) return;
    _going = true;
    await _in.reverse();
    widget.store.setConsent(yes);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) _in.value = _going ? 0 : 1;
    final paper = widget.spring && !pal.dark;
    final btn = paper ? SpringColors.seal : pal.tint, onBtn = paper ? const Color(0xFFFFFFFF) : pal.onTint;
    final link = TextStyle(color: paper ? SpringColors.seal : pal.link, fontWeight: FontWeight.w500);
    return AnimatedBuilder(
      animation: _in,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(_in.value);
        return Stack(fit: StackFit.expand, children: [
          // the welcome stays behind, dimmed; nothing on it can be tapped until the card is answered
          ColoredBox(key: const ValueKey('cnConsentVeil'), color: Color.fromRGBO(0, 0, 0, .42 * t)),
          Center(
            child: Opacity(
              opacity: t,
              child: Transform.scale(scale: reduce ? 1 : .96 + .04 * t, child: child),
            ),
          ),
        ]);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: DecoratedBox(
            key: const ValueKey('cnConsent'),
            decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(22)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 10),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('欢迎使用轻伴', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.3, color: pal.label)),
                const SizedBox(height: 10),
                Text(
                  '断食记录只存在这台手机上，不登录也能用；登录只用于朋友和备份。我们会匿名统计使用和崩溃情况，用来改进轻伴。',
                  style: TextStyle(fontSize: 15, height: 1.5, color: pal.label2),
                ),
                const SizedBox(height: 10),
                Text.rich(
                  TextSpan(children: [
                    const TextSpan(text: '请阅读'),
                    TextSpan(text: '《用户协议》', style: link, recognizer: TapGestureRecognizer()..onTap = () => openPage('terms', true)),
                    const TextSpan(text: '和'),
                    TextSpan(text: '《隐私政策》', style: link, recognizer: TapGestureRecognizer()..onTap = () => openPage('privacy', true)),
                    const TextSpan(text: '。'),
                  ]),
                  style: TextStyle(fontSize: 15, height: 1.5, color: pal.label2),
                ),
                const SizedBox(height: 20),
                Pressable(
                  key: const ValueKey('cnConsentYes'),
                  scale: .97,
                  haptic: 'light',
                  onTap: () => _answer(true),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 50),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: btn, borderRadius: BorderRadius.circular(999)),
                    child: Text('同意并继续', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: onBtn)),
                  ),
                ),
                Pressable(
                  key: const ValueKey('cnConsentNo'),
                  scale: .97,
                  onTap: () => _answer(false),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.center,
                    child: Text('不同意', style: TextStyle(fontSize: 15, color: pal.label2)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
