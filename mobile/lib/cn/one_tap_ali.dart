// 轻伴's one-tap through Alibaba Cloud's 号码认证 SDK (package ali_auth). Copied over one_tap_impl.dart on the China
// build machine only (tool/apply_brand.dart --edition cn), so it is left out of `flutter analyze` and the tests.
import 'dart:async';

import 'package:ali_auth/ali_auth.dart';
import 'package:flutter/foundation.dart';

import 'one_tap.dart';

OneTap makeOneTap() => (oneTapIosKey.isNotEmpty && defaultTargetPlatform == TargetPlatform.iOS) ? _Ali() : const OneTapNone();

class _Ali implements OneTap {
  Completer<OneTapResult>? _wait;
  Timer? _slow;
  bool _shown = false;

  void _end(OneTapResult r) {
    _slow?.cancel();
    final w = _wait;
    _wait = null;
    if (w != null && !w.isCompleted) w.complete(r);
  }

  void _on(dynamic e) {
    if (e is! Map) return;
    final code = '${e['code'] ?? e['resultCode'] ?? ''}';
    if (kDebugMode) debugPrint('one-tap: $e');
    switch (code) {
      case '600000': // the token
        final t = '${e['data'] ?? e['token'] ?? ''}';
        _end(t.isEmpty ? const OneTapResult(OneTapEnd.unavailable) : OneTapResult(OneTapEnd.token, t));
      case '700000': // closed (back / ✕)
      case '600002': // could not show the sheet
        _shown = false;
        _end(OneTapResult(code == '700000' ? OneTapEnd.cancel : OneTapEnd.unavailable));
      case '700001': // 其他手机号登录
        _end(const OneTapResult(OneTapEnd.other));
      case '600001': // the sheet is up
        _shown = true;
        _slow?.cancel();
      case '600024': // phone supports it
      case '600016': // number fetched ahead
      case '600015': // (interface timeout notice, a token still follows or a failure does)
      case '700002': // login button tapped
      case '700003': // check box
      case '700004': // agreement link
      case '700006': // (not ticked, the SDK says so itself)
      case '700007':
      case '700008':
      case '700009':
      case '700010':
      case '700020':
        break;
      default: // every other code is "no one-tap here": no cellular data, no SIM, roaming, carrier refused...
        if (!_shown) _end(const OneTapResult(OneTapEnd.unavailable));
    }
  }

  @override
  Future<OneTapResult> run(OneTapLook look) async {
    if (_wait != null) return const OneTapResult(OneTapEnd.cancel);
    final w = _wait = Completer<OneTapResult>();
    _shown = false;
    // the carrier answers within a few seconds or not at all: then the text code
    _slow = Timer(const Duration(seconds: 8), () {
      if (!_shown) {
        _end(const OneTapResult(OneTapEnd.unavailable));
        AliAuth.quitPage();
      }
    });
    try {
      AliAuth.loginListen(onEvent: _on, onError: (_) => _end(const OneTapResult(OneTapEnd.unavailable)));
      final bw = (look.width - 32).floorToDouble();
      await AliAuth.initSdk(AliAuthModel(
        '',
        oneTapIosKey,
        isDebug: kDebugMode,
        isDelay: false,
        pageType: PageType.dialogBottom,
        dialogHeight: 318,
        backgroundColor: '#1C1C1E',
        lightColor: false,
        navHidden: true,
        alertCloseItemIsHidden: false,
        alertCloseImagePath: 'assets/cn/onetap_close@3x.png',
        alertCloseImageX: (look.width - 46).floor(),
        alertCloseImageY: 14,
        alertCloseImageW: 30,
        alertCloseImageH: 30,
        logoHidden: true,
        numberColor: '#FFFFFF',
        numberSize: 30,
        numFieldOffsetY: 46,
        sloganTextColor: '#8E8E93',
        sloganTextSize: 12,
        sloganOffsetY: 92,
        logBtnText: look.button,
        logBtnTextColor: '#000000',
        logBtnTextSize: 16,
        logBtnTextBold: true,
        logBtnWidth: bw.toInt(),
        logBtnHeight: 48,
        logBtnOffsetY: 128,
        logBtnBackgroundPath: 'assets/cn/onetap_btn@3x.png,assets/cn/onetap_btn_off@3x.png,assets/cn/onetap_btn_down@3x.png',
        switchAccHidden: false,
        switchAccText: look.other,
        switchAccTextColor: '#FFFFFF',
        switchAccTextSize: 15,
        switchOffsetY: 190,
        privacyState: false,
        checkboxHidden: false,
        uncheckedImgPath: 'assets/cn/onetap_box@3x.png',
        checkedImgPath: 'assets/cn/onetap_box_on@3x.png',
        checkBoxWidth: 15,
        checkBoxHeight: 15,
        privacyOffsetY: 238,
        privacyTextSize: 11,
        privacyBefore: look.agreeBefore,
        privacyEnd: '',
        vendorPrivacyPrefix: '《',
        vendorPrivacySuffix: '》',
        protocolOneName: look.terms,
        protocolOneURL: look.termsUrl,
        protocolTwoName: look.privacy,
        protocolTwoURL: look.privacyUrl,
        protocolColor: '#8E8E93',
        protocolCustomColor: '#FFD60A',
        protocolOwnColor: '#FFD60A',
        protocolOwnOneColor: '#FFD60A',
        protocolOwnTwoColor: '#FFD60A',
        webNavColor: '#1C1C1E',
        webNavTextColor: '#FFFFFF',
        tapAuthPageMaskClosePage: true,
        alertBlurViewColor: '#000000',
        alertBlurViewAlpha: 0.5,
        isHiddenToast: false,
      ));
    } catch (_) {
      _end(const OneTapResult(OneTapEnd.unavailable));
    }
    return w.future;
  }

  @override
  Future<void> close() async {
    _shown = false;
    try {
      await AliAuth.hideLoading();
      await AliAuth.quitPage();
    } catch (_) {}
  }
}
