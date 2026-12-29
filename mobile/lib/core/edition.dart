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

/// 轻伴's redone Today is Bluemoon's too since 0.311.0 (Tengbo, 2026-12-24, asked whether Bluemoon should get 轻伴's new
/// onboarding and Today: "yes both. Lets do it"): the moon dial with the stages round it, one card under it, the same
/// page with no fast running, the pill that names the place, the light and the stars down to the card. What stays
/// 轻伴's alone is behind [isChina]: 节后轻断季, the 农历 date, its own stage pages and its moon page's sentences.
/// [newTodayAll] off brings Bluemoon's Today of 0.310 back.
bool newTodayAll = true;
bool get newToday => isChina || newTodayAll;

/// And 轻伴's own setup (0.278.0 to 0.286.0, lib/screens/setup_cn.dart) is Bluemoon's too since 0.312.0, from the same
/// "yes both": one question a page, the centred title, the moon as the progress, one ink button 240 wide, the rulers
/// for the hours, the time and the weights, the compass on the location page, in English or 中文 by the app's
/// language. What stays 轻伴's alone is behind [isChina]: the season's paper and 窗花, 性别, the takeout page and 斤
/// first. Bluemoon keeps its own: the language switch, "Ramadan" among the reasons, and the page that brings fasts from
/// another app. [newSetupAll] off brings Bluemoon's setup of 0.311 back.
bool newSetupAll = true;
bool get newSetup => isChina || newSetupAll;

/// And 轻伴's page per stage (0.288.0, lib/screens/body_cn.dart) is Bluemoon's too since 0.314.0 (Tengbo, 2026-12-25,
/// of the Today and setup that had come over without it: "why the body stages are not updated tho?"): a tap on a sign
/// round the moon opens that stage's own page, with the hours it usually takes, this fast's own clock, what the body
/// does, what a person may notice and what they can do, in English or 中文 by the app's language; and each stage has
/// its own sign (the fire is "Fat burning speeds up" alone, "New fuel" a bolt of lightning, "Long fast" an hourglass).
/// What stays 轻伴's alone is behind the season: the paper, the seal red and the name in Song. [newStagesAll] off
/// brings Bluemoon's "Your body now" sheet of 0.313 and its three flames back.
bool newStagesAll = true;
bool get newStages => isChina || newStagesAll;

/// The public Privacy Policy ('privacy') or Terms of Use ('terms') page. 轻伴 has its own, in 中文 only, on its server in
/// Hangzhou (supabase/china/site/); Bluemoon's are on bluemoonfast.com, in the app's language.
String legalUrl(String page, bool zh) => isChina ? 'https://qingbanapp.com/$page/' : 'https://bluemoonfast.com/$page/?lang=${zh ? 'zh' : 'en'}';

/// 轻伴's APP备案号 (it ends in A). The app must show it in a visible place with the ministry's address under it (工信部,
/// 2023 notice on APP备案, item 8): Me, under the version line. Empty shows nothing. The website's number ends in -1.
const _cnFiling = '沪ICP备2026072439号-2A';
String get cnFiling => cnFilingForTests ?? _cnFiling;

/// Tests only.
String? cnFilingForTests;
const cnFilingSite = 'https://beian.miit.gov.cn/';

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

/// 轻伴's Days of 0.317.0 (Tengbo, 2026-12-26: "彻彻底底的大改日子这一页 … 一点也不热闹 一点不personal"; from three ways
/// drawn as a page that can be used he took "甲 组件墙" with "乙"'s large date over the calendar): her name, the total and
/// the count, four tiles that open where they stand (this week, fat burning, the average, her weight on a scale), and the
/// calendar as dots under the day she picked. [newDaysOn] off brings the page of 0.316 back in both.
///
/// Bluemoon's too since 0.340.0 (Tengbo, 2026-12-29: "let's update everything that we have done for 轻伴 with the today
/// page and days page and bring it to bluemoon"), as it stands since 0.332.0: on Today's sky, the totals large on the
/// page, two tiles and the weight, and before a first fast the things to look at. What stays 轻伴's alone is behind
/// [isChina]: the 农历, 节后轻断季 and 斤 first. Bluemoon keeps its import and its Ramadan lines. [newDaysAll] off brings
/// Bluemoon's Days of 0.339 back.
bool newDaysOn = true;
bool newDaysAll = true;
bool get newDays => newDaysOn && (isChina || newDaysAll);
