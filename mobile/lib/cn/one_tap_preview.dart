// A second way to start the app, only for looking at 轻伴's one-tap sheet without a phone in China:
//   flutter build ios --simulator --debug -t lib/cn/one_tap_preview.dart   (.github/workflows/ios-cn.yml, "preview")
// The carrier's sheet is drawn by Alibaba's SDK, so pictures of it can only come from the SDK itself. On the preview
// machine tool/onetap_preview_patch.py makes the plugin open the SDK's own "debug the sign-in page" call, which shows
// the sheet with a made-up number and needs no SIM. The app itself never starts from this file.
import 'dart:io';

import 'package:flutter/cupertino.dart';

import 'one_tap.dart';

void main() {
  runApp(const CupertinoApp(debugShowCheckedModeBanner: false, home: _Preview()));
}

class _Preview extends StatefulWidget {
  const _Preview();
  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  String said = '';

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1500), _go);
  }

  Future<void> _go() async {
    if (!mounted) return;
    final r = await oneTap.run(OneTapLook(
      title: '登录',
      button: '本机号码一键登录',
      other: '其他手机号登录',
      agreeBefore: '我已阅读并同意',
      terms: '《用户协议》',
      termsUrl: 'https://bluemoonfast.com/terms/?lang=zh',
      privacy: '《隐私政策》',
      privacyUrl: 'https://bluemoonfast.com/privacy/?lang=zh',
      mustAgree: '请先阅读并同意以下协议',
      agreeGo: '同意并登录',
      width: MediaQuery.sizeOf(context).width,
      bottom: MediaQuery.viewPaddingOf(context).bottom,
      lede: '新用户登录后回答几个小问题；老用户直接回到你的记录。',
      dark: !(Platform.environment['ONETAP_STYLE'] ?? '').contains('light'),
      style: Platform.environment['ONETAP_STYLE'] ?? '',
    ));
    if (mounted) setState(() => said = '${r.end.name} ${r.why}');
  }

  @override
  Widget build(BuildContext context) {
    // the welcome's night sky, roughly: what the sheet's dimming lies over
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF070B1E), Color(0xFF0B1230)]),
      ),
      alignment: Alignment.center,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 170,
          height: 170,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF141B3A)),
        ),
        const SizedBox(height: 24),
        Text(said, style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 12, decoration: TextDecoration.none)),
      ]),
    );
  }
}
