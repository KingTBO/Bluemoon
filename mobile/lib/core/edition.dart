// Which edition this build is (Tengbo picked a separate China edition, 5 Dec 2026; plan:
// https://claude.ai/artifact/57yTMdjy7K4HAcnK5CPahw).
//
// - global: Bluemoon, as on TestFlight and Google Play today. Sign in with Apple, Google or email.
// - china: 轻伴 for mainland China, built from the same code with `--dart-define=EDITION=cn`. Sign in with a phone
//   number and a 6-digit text code (Apple too on iPhone); no Google, no email; its own server in mainland China.
//
// A plain build is the global edition, so nothing changes for Bluemoon until a China build is made on purpose.

enum Edition { global, china }

const _edition = String.fromEnvironment('EDITION');

/// This build's edition. Tests that need the other one set [editionOverride].
Edition get edition => editionOverride ?? (_edition == 'cn' ? Edition.china : Edition.global);

/// Tests only.
Edition? editionOverride;

bool get isChina => edition == Edition.china;

/// 轻伴 calls Friends 搭子 (Tengbo picked "搭子" on 20 Dec 2026, after "断食搭子" was too long): every 朋友 that names
/// the feature or the people in a group becomes 搭子 in the China edition. Bluemoon's 中文 keeps 朋友. A WeChat friend
/// (到微信选朋友) is not a 搭子, so leave those strings unwrapped.
String dz(String zh) => isChina ? zh.replaceAll('朋友', '搭子') : zh;

/// A mainland China mobile number from whatever was typed: spaces, dashes and a +86 / 86 / 0086 prefix are fine.
/// Returns it as +86 and 11 digits (what the sign-in server wants), or null when it isn't one: 11 digits starting
/// 13 to 19. Alibaba's texts reach mainland numbers only, so other countries are not offered.
String? cnPhone(String typed) {
  var d = typed.replaceAll(RegExp(r'[\s\-().]'), '');
  if (d.startsWith('+86')) {
    d = d.substring(3);
  } else if (d.startsWith('0086')) {
    d = d.substring(4);
  } else if (d.length == 13 && d.startsWith('86')) {
    d = d.substring(2);
  }
  return RegExp(r'^1[3-9]\d{9}$').hasMatch(d) ? '+86$d' : null;
}

/// How a number shows on screen while it is typed and on the code step: 138 0013 8000 (3-4-4, as phones in China
/// show it). Only digits are kept; anything past 11 digits is dropped.
String cnPhoneGroups(String typed) {
  final d = typed.replaceAll(RegExp(r'\D'), '');
  final s = d.length > 11 ? d.substring(0, 11) : d;
  if (s.length <= 3) return s;
  if (s.length <= 7) return '${s.substring(0, 3)} ${s.substring(3)}';
  return '${s.substring(0, 3)} ${s.substring(3, 7)} ${s.substring(7)}';
}

/// The signed-in number on Me, with its middle hidden: +86 138 **** 8000. Takes the server's form (8613800138000)
/// or +8613800138000.
String cnPhoneMasked(String phone) {
  var d = phone.replaceAll(RegExp(r'\D'), '');
  if (d.length == 13 && d.startsWith('86')) d = d.substring(2);
  if (d.length != 11) return phone;
  return '+86 ${d.substring(0, 3)} **** ${d.substring(7)}';
}
