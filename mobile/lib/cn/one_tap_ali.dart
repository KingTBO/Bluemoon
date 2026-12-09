// 轻伴's one-tap through Alibaba Cloud's 号码认证 SDK (package ali_auth). Copied over one_tap_impl.dart on the China
// build machine only (tool/apply_brand.dart --edition cn), so it is left out of `flutter analyze` and the tests.
import 'dart:async';

import 'package:ali_auth/ali_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'one_tap.dart';

OneTap makeOneTap() => (oneTapIosKey.isNotEmpty && defaultTargetPlatform == TargetPlatform.iOS) ? _Ali() : const OneTapNone();

// On iPhone the plugin never answers initSdk (when it goes ahead), quitPage or hideLoading: awaiting them waits for
// ever, so they are sent without waiting and their outcome comes through the events.
void _send(Future<dynamic> Function() f) {
  try {
    unawaited(f().catchError((_) => null));
  } catch (_) {}
}

class _Ali implements OneTap {
  Completer<OneTapResult>? _wait;
  Timer? _slow;
  bool _shown = false;
  bool _listening = false;
  final List<String> _trail = [];
  String _msg = '';

  OneTapResult _none() => OneTapResult(OneTapEnd.unavailable, '', [..._trail, if (_msg.isNotEmpty) _msg].join(' '));

  void _end(OneTapResult r) {
    _slow?.cancel();
    final w = _wait;
    _wait = null;
    if (w != null && !w.isCompleted) w.complete(r);
  }

  void _on(dynamic e) {
    if (e is! Map) return;
    final code = '${e['code'] ?? e['resultCode'] ?? ''}';
    if (code != '500004') {
      _trail.add(code);
      final m = '${e['msg'] ?? ''}';
      if (m.isNotEmpty) _msg = m;
    }
    if (kDebugMode) debugPrint('one-tap: $e');
    switch (code) {
      case '600000': // the token
        final t = '${e['data'] ?? e['token'] ?? ''}';
        _end(t.isEmpty ? _none() : OneTapResult(OneTapEnd.token, t));
      case '700000': // closed (back / ✕)
      case '600002': // could not show the sheet
        _shown = false;
        _end(code == '700000' ? const OneTapResult(OneTapEnd.cancel) : _none());
      case '700001': // 其他手机号登录 (the SDK's own text button, only without our look)
        _end(const OneTapResult(OneTapEnd.other));
      case '700005': // our own buttons on the sheet (ios/Runner/OneTapSkin.swift): 1 = ✕ or pulled down, 2 = 其他手机号登录
        _shown = false;
        _end(OneTapResult('${e['data']}' == '2' ? OneTapEnd.other : OneTapEnd.cancel));
      case '500004': // the plugin's hello (its SDK version) when we start listening
        break;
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
        if (!_shown) _end(_none());
    }
  }

  @override
  Future<OneTapResult> run(OneTapLook look) async {
    if (_wait != null) return const OneTapResult(OneTapEnd.cancel);
    final w = _wait = Completer<OneTapResult>();
    _shown = false;
    _trail.clear();
    _msg = '';
    // the carrier answers within a few seconds or not at all: then the text code. The plugin goes through the SDK's
    // check, a pre-fetch and the token call one after another (each may take up to 5 s on a slow first try in China),
    // so allow 12 s; abroad or without a Chinese SIM the SDK says no at once, long before that.
    _slow = Timer(const Duration(seconds: 12), () {
      if (!_shown) {
        _trail.add('timeout 12s');
        _end(_none());
        _send(AliAuth.quitPage);
      }
    });
    try {
      // listen once: listening again drops the plugin's event line for a moment, and an initSdk sent then is lost
      if (!_listening) {
        _listening = true;
        AliAuth.loginListen(onEvent: _on, onError: (e) {
          _trail.add('listen error $e');
          _end(_none());
        });
      }
      // Tengbo picked "A · 弹窗里一键登录" (2026-12-07). The plugin's own settings (below) could not draw it: the
      // first phones in China showed a centred title bar, a text-only 其他手机号登录, and an "agree first" card with a
      // square orange button over its own text ("UI 实在太难看了 根本没有设计完整", 2026-12-09). So the look is now
      // set natively, straight on the SDK's page, by ios/Runner/OneTapSkin.swift, which reads "qbLook" below and is
      // checked with real pictures from the simulator (ios-cn.yml, job "preview"). The settings in the model are only
      // what shows if that file ever failed to hook in (the preview's "plain" look): plain, and its card still crowded.
      const sheet = '#1C1C1E', gold = '#FFD60A';
      final bw = (look.width - 32).floorToDouble();
      final aw = (look.width - 48).floorToDouble();
      const btn = 'assets/cn/onetap_btn@3x.png';
      final model = AliAuthModel(
        '',
        oneTapIosKey,
        isDebug: kDebugMode,
        isDelay: false,
        pageType: PageType.dialogBottom,
        dialogHeight: (318 + look.bottom).round(),
        dialogCornerRadiusArray: const [16, 0, 0, 16], // the SDK's order: top left, bottom left, bottom right, top right
        backgroundColor: sheet,
        lightColor: false,
        navHidden: true,
        alertBarIsHidden: false,
        alertTitleBarColor: sheet,
        navText: look.title,
        navTextColor: '#FFFFFF',
        navTextSize: 17,
        alertCloseItemIsHidden: false,
        alertCloseImagePath: 'assets/cn/onetap_close@3x.png',
        alertCloseImageX: (look.width - 46).floor(),
        alertCloseImageY: 5,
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
        // normal, unticked, pressed: unticked looks the same (the agreement card below asks), never a dim olive
        logBtnBackgroundPath: '$btn,$btn,assets/cn/onetap_btn_down@3x.png',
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
        protocolCustomColor: gold,
        protocolOwnColor: gold,
        protocolOwnOneColor: gold,
        protocolOwnTwoColor: gold,
        // not ticked yet: one dark card with the same agreement and 同意并登录, which ticks it and signs in
        privacyAlertIsNeedShow: true,
        privacyAlertIsNeedAutoLogin: true,
        privacyAlertBackgroundColor: sheet,
        privacyAlertTitleBackgroundColor: sheet,
        privacyAlertContentBackgroundColor: sheet,
        privacyAlertTitleColor: '#FFFFFF',
        privacyAlertContentBaseColor: '#EBEBF5',
        privacyAlertContentColor: '#EBEBF5',
        privacyAlertOwnOneColor: gold,
        privacyAlertOwnTwoColor: gold,
        privacyAlertOperatorColor: gold,
        privacyAlertCornerRadiusArray: const [14, 14, 14, 14],
        privacyAlertOffsetX: 24,
        privacyAlertWidth: aw.toInt(),
        privacyAlertHeight: 196,
        privacyAlertBefore: look.agreeBefore,
        privacyAlertEnd: '',
        privacyAlertBtnText: look.agreeGo,
        privacyAlertBtnBackgroundImgPath: btn, // one picture only: the plugin drops a comma list here
        privacyAlertBtnHeigth: 48,
        privacyAlertCloseBtnShow: false,
        tapPrivacyAlertMaskCloseAlert: true,
        privacyAlertMaskIsNeedShow: true,
        privacyAlertMaskAlpha: 0.5,
        webNavColor: sheet,
        webNavTextColor: '#FFFFFF',
        tapAuthPageMaskClosePage: true,
        alertBlurViewColor: '#000000',
        alertBlurViewAlpha: 0.5,
        isHiddenToast: false,
      );
      // AliAuth.initSdk(model) sends model.toJson() and nothing else, so the same call is made here with two more
      // entries: our look, and "isHideToast", which makes the plugin close the page itself when ✕ or 其他手机号登录 is
      // tapped (otherwise it only does so once the agreement is ticked).
      final args = <String, dynamic>{
        ...model.toJson(),
        'isHideToast': true,
        'qbLook': <String, dynamic>{
          'dark': look.dark,
          'title': look.title,
          'lede': look.lede,
          'button': look.button,
          'other': look.other,
          'agreeBefore': look.agreeBefore,
          'agreeTitle': look.mustAgree,
          'agreeLead': look.agreeLead,
          'agreeGo': look.agreeGo,
          'close': '关闭',
          'width': look.width,
          'bottom': look.bottom,
        },
      };
      _send(() => const MethodChannel('ali_auth').invokeMethod<dynamic>('initSdk', args));
    } catch (e) {
      _trail.add('start error $e');
      _end(_none());
    }
    return w.future;
  }

  @override
  Future<void> close() async {
    _shown = false;
    _send(AliAuth.hideLoading);
    _send(AliAuth.quitPage);
  }
}
