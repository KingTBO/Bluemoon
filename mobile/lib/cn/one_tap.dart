// 本机号码一键登录 (one-tap sign-in with the phone's own number), China edition only. Tengbo asked for it on
// 7 Dec 2026 ("本机号码直接读取 不需要用户自己再去填写了") and picked "A · 弹窗里一键登录" from pictures
// (/mnt/project-files/fasting-app/china/one-tap/one-tap-options.png): tapping 手机号登录 first shows the phone's own
// number, half hidden (139 **** 8762), in a sheet with 本机号码一键登录; 其他手机号登录, or a phone where the number
// can't be read, goes to the usual number + text code sheet.
//
// The number comes from the mobile carrier through Alibaba Cloud's 号码认证 SDK (only with cellular data on, a SIM
// from China Mobile, Unicom or Telecom, and not roaming abroad). The carriers require their own sheet, so the sheet is
// drawn by the SDK, styled like ours. The SDK hands the app a one-time token; our China server swaps it for the
// number with Alibaba (GetMobile) and signs in (supabase/china/install.sh, /functions/v1/one-tap).
//
// The SDK is a native iOS framework that only 轻伴 carries: this file and [oneTapImpl] are what every build compiles
// (Bluemoon and the tests get [OneTapNone]); the China build swaps `one_tap_impl.dart` for `one_tap_ali.dart` and adds
// the `ali_auth` package on the build machine only (tool/apply_brand.dart --edition cn).

import 'one_tap_impl.dart' as impl;

/// The SDK key for this app (Alibaba 号码认证 console → 认证方案 → iOS, Bundle ID app.bluemoon.fasting.cn). It ships
/// inside the app by design (it is tied to the bundle id), so it comes in as a build value, not a secret.
const oneTapIosKey = String.fromEnvironment('CN_ONETAP_IOS_KEY');

/// How the one-tap sheet ended.
enum OneTapEnd {
  /// The person tapped 本机号码一键登录: [OneTapResult.token] goes to the server.
  token,

  /// The person tapped 其他手机号登录.
  other,

  /// The person closed the sheet.
  cancel,

  /// No one-tap on this phone right now (no cellular data, no SIM, roaming, not set up): use the text code.
  unavailable,
}

class OneTapResult {
  final OneTapEnd end;
  final String token;

  /// For [OneTapEnd.unavailable]: the SDK's codes on the way (e.g. "600024 600008 蜂窝网络未开启"), shown on the code
  /// sheet only in test builds ([oneTapDiag]) so a tester in China can send a screenshot of why one-tap didn't come up.
  final String why;
  const OneTapResult(this.end, [this.token = '', this.why = '']);
}

/// Test builds (TestFlight, `--dart-define=CN_ONETAP_DIAG=true` in ios-cn.yml) show why one-tap was unavailable in
/// small grey letters under the code sheet's agreement line. Tengbo, 2026-12-08: a friend in China on 5G got the code
/// sheet instead of the number. Take the define out of the workflow before the store build.
const oneTapDiag = bool.fromEnvironment('CN_ONETAP_DIAG');

/// The words on the SDK's sheet and the links its agreement line opens.
class OneTapLook {
  final String title, button, other, agreeBefore, terms, termsUrl, privacy, privacyUrl, mustAgree, agreeGo;
  /// The screen's width, and the home indicator's height under the sheet.
  final double width, bottom;

  /// The line under the title (what an account is for), as on the app's own sign-in sheet.
  final String lede;

  /// The app's dark look (night) or its light one.
  final bool dark;

  /// Only for one_tap_preview.dart: 'plain' leaves the SDK's sheet as the plugin draws it ('' = the app's own look).
  final String style;
  const OneTapLook({
    required this.title,
    required this.button,
    required this.other,
    required this.agreeBefore,
    required this.terms,
    required this.termsUrl,
    required this.privacy,
    required this.privacyUrl,
    required this.mustAgree,
    required this.width,
    this.agreeGo = '同意并登录',
    this.bottom = 0,
    this.lede = '',
    this.dark = true,
    this.style = '',
  });
}

abstract class OneTap {
  /// Shows the carrier's sheet with the phone's number and waits for the person.
  Future<OneTapResult> run(OneTapLook look);

  /// Closes the sheet after the token was used (or failed).
  Future<void> close();
}

/// No one-tap: Bluemoon, tests, and 轻伴 builds without [oneTapIosKey].
class OneTapNone implements OneTap {
  const OneTapNone();
  @override
  Future<OneTapResult> run(OneTapLook look) async =>
      const OneTapResult(OneTapEnd.unavailable, '', oneTapIosKey == '' ? 'no key in this build' : 'not in this build');
  @override
  Future<void> close() async {}
}

/// The one-tap this build has. Tests may swap it.
OneTap oneTap = impl.makeOneTap();
