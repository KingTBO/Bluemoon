import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../brand/brand.g.dart';
import '../cloud/cloud.dart';
import '../core/core.dart';
import '../core/edition.dart';
import '../native/takeout_shield.dart';
import '../native/wallpaper.dart';
import '../native/haptics.dart';
import '../native/sounds.dart';
import '../native/health.dart';
import '../native/notify.dart';
import '../native/push.dart';
import '../state/ram.dart';
import '../state/season.dart';
import '../state/store.dart';
import '../ui/icons.dart';
import '../ui/ph.dart';
import '../ui/l10n.dart';
import '../ui/orb.dart';
import '../ui/papercut.dart';
import '../ui/sheet.dart';
import '../ui/spring_look.dart';
import '../ui/svg_path.dart';
import '../ui/theme.dart';
import '../ui/wheel.dart';
import '../ui/version.dart';
import 'account.dart';
import 'avatar_sheets.dart';
import 'feedback_sheet.dart';
import 'health_sheet.dart';
import 'import_sheets.dart';
import 'me_sheets.dart';
import 'ram_eid.dart' show ramAfterSheet, ramAfterWord;
import 'moons.dart';
import 'prayer_sheet.dart';
import 'notify_sheet.dart';
import 'takeout_sheet.dart';
import 'phone_check.dart';
import 'phone_sign_in.dart';
import 'today.dart' show TodayScreen;
import 'today_sheets.dart';
import '../ui/platform_look.dart';
import '../core/now.dart';

// Me, built like the web app's renderMe (js/app.js): the account card, then grouped rows with a coloured icon tile each
// (gold for fasting and care, navy for the app, grey for data and about, red for erase).
// The account card and its sheets are in account.dart.
// Left for later, with the work they belong to: the profile picture, This Ramadan, Days to make up,
// Timeline, Sound, Reminders, Import and Export.

int _now() => TodayScreen.clock(); // the app's clock (tests set it)

/// The web app's MI icons (24 x 24 line drawings).
class MeIcon {
  static const sun = 'M3 17h18M7 17a5 5 0 0 1 10 0M12 5v3M5 9l1.6 1.6M19 9l-1.6 1.6';
  static const clock = 'M12 7v5l3 2M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18Z';
  static const cal = 'M4 6h16v14H4zM4 10h16M8 3v4M16 3v4';
  static const globe = 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18ZM3 12h18M12 3c2.5 2.5 3.5 5.5 3.5 9s-1 6.5-3.5 9c-2.5-2.5-3.5-5.5-3.5-9S9.5 5.5 12 3Z';
  static const half = 'M12 3a9 9 0 1 0 0 18V3Z';
  static const vib = 'M9 4h6v16H9zM5 8v8M19 8v8';
  static const moon = 'M20 14.5A8 8 0 1 1 9.5 4a6.5 6.5 0 0 0 10.5 10.5Z';
  static const heart = 'M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.5A4 4 0 0 1 19 10c0 5.6-7 10-7 10Z';
  static const shield = 'M12 3l7 3v6c0 4.5-3 7.5-7 9-4-1.5-7-4.5-7-9V6l7-3Z';
  static const trash = 'M5 7h14M9 7V4h6v3M7 7l1 13h8l1-13';
  static const lock = 'M7 11V8a5 5 0 0 1 10 0v3M5 11h14v9H5z';
  static const doc = 'M7 3h8l4 4v14H7zM15 3v4h4M10 12h6M10 16h6';
  static const scale = 'M6 4h12a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2ZM8.5 11a3.5 3.5 0 0 1 7 0M12 11l1.6-2.2';
  static const fork = 'M7 3v6a2 2 0 0 0 4 0V3M9 9v12M16 21V3c-2 1-3 4-3 8h3';
  static const person = 'c 12 9 3.6|M5 20a7 7 0 0 1 14 0';
  static const island = 'M6 8.5h12a3.5 3.5 0 0 1 0 7H6a3.5 3.5 0 0 1 0-7ZM8 12h.01';
  static const speaker = 'M4 9.5h3.5L12 6v12l-4.5-3.5H4ZM15.5 9.5a3.5 3.5 0 0 1 0 5M18 7a7 7 0 0 1 0 10';
  static const bag = 'M6 8.5h12l-1 11.5H7L6 8.5ZM9 8.5V7a3 3 0 0 1 6 0v1.5';
  static const bell = 'M6.5 16.5V11a5.5 5.5 0 0 1 11 0v5.5l1.5 1.8H5ZM10 20.3a2.2 2.2 0 0 0 4 0';
}

/// A coloured rounded square with a line icon (the web app's .mi): 30 pt, 9 pt corners, an 18 pt icon.
class MiTile extends StatelessWidget {
  final String d, tone;
  const MiTile(this.d, this.tone, {super.key});
  @override
  Widget build(BuildContext context) {
    final pal = Palette.of(context), dark = pal.dark, sl = SpringLook.of(context);
    // 轻伴's 节后轻断季: every tile is a red line icon on pale red, as in the season's setup
    final (bg, fg) = sl != null ? (sl.tile, sl.red) : switch (tone) {
      'gold' => dark ? (const Color(0x38FFD60A), const Color(0xFFFFD60A)) : (const Color(0xFFFFE48A), const Color(0xFF4A3A00)),
      'navy' => (dark ? const Color(0xFF262B4D) : const Color(0xFF0E1430), const Color(0xFFF4EFE2)),
      'green' => dark ? (const Color(0x3330D158), const Color(0xFF30D158)) : (const Color(0x2934C759), const Color(0xFF1E8E3E)),
      'orange' => dark ? (const Color(0x33FF9F0A), const Color(0xFFFFB340)) : (const Color(0x29FF9500), const Color(0xFFB35C00)),
      'red' => (pal.red.withValues(alpha: .12), pal.red),
      _ => (pal.fill2, pal.label2),
    };
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(9)),
      child: LineIcon(d, size: 18, stroke: 1.9, color: fg),
    );
  }
}

/// The 8 x 14 chevron at the end of a row.
class Chev extends StatelessWidget {
  const Chev({super.key});
  @override
  Widget build(BuildContext context) => SizedBox(width: 8, height: 14, child: LineIcon(LineIcon.chev, size: 8, box: 8, stroke: 2, color: Palette.of(context).label3));
}

class MeScreen extends StatefulWidget {
  final Store store;
  const MeScreen({super.key, required this.store});
  @override
  State<MeScreen> createState() => _MeScreenState();
}

class _MeScreenState extends State<MeScreen> {
  Store get s => widget.store;
  bool _usualOpen = false;
  bool? _orbOk; // can this phone draw the 3D moon (the shader loaded)?
  SpringColors? _sl; // 轻伴's 节后轻断季 look, while it shows (set in build)

  @override
  void initState() {
    super.initState();
    OrbAssets.load().then((a) {
      if (mounted) setState(() => _orbOk = a != null);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: Listenable.merge([s, s.cloud, HealthLink.i, Notify.i, Wallpaper.i, TakeoutShield.i]), builder: (context, _) => _build(context));
  }

  Widget _build(BuildContext context) {
    final zh = Lang.of(context), pal = Palette.of(context), mq = MediaQuery.of(context), now = _now();
    String l(String en, String z) => zh ? z : en;
    s.careTick(now);
    final care = s.care, offA = s.offNow(now), kitchen = s.why.contains('snack');
    // 轻伴's 节后轻断季 (Tengbo picked "甲 窗花纸页", 2026-12-10): the page turns to cream paper with the 月与梅 窗花
    // at the top right, while the season runs and its switch (the group under the name) is on
    final spring = s.springDay(now), sl = spring != null && s.festive ? SpringColors(pal.dark) : null;
    _sl = sl;
    final page = ColoredBox(
      key: ValueKey(sl == null ? 'mePage' : 'mePaper'),
      color: sl?.paper ?? pal.bg,
      child: SingleChildScrollView(
        key: const ValueKey('meScroll'),
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: EdgeInsets.fromLTRB(0, math.max(mq.padding.top + 10, 24), 0, 104 + mq.padding.bottom),
        child: DefaultTextStyle(
          style: TextStyle(fontFamily: kFont, fontSize: 17, color: pal.label, letterSpacing: -.2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _account(pal, zh, l),
              if (spring != null) ...[
                _gh(pal, l('After the holiday', '节后轻断季')),
                _group(pal, key: const ValueKey('grpSpring'), [
                  _sw(pal, 'festive', '', '', l('Festive look', '节日外观'), s.festive, s.setFestive, sub: _springSub(spring, now, zh), lead: PaperCut(CutArt.plum, key: const ValueKey('mi-festive'), color: (sl ?? SpringColors(pal.dark)).cut, size: 30)),
                ]),
              ],
              // the monthly weight check-in is a premium feature (Tengbo, 2026-11-29), so it is not in the free app; the
              // group stays for Ramadan mode
              // days to make up stay here after Ramadan (Moons shows them during it), until each is made up
              if (!care && (s.ramOn || s.ramOwed.isNotEmpty)) ...[
                _gh(pal, l('Why you fast', '你为什么断食')),
                _group(pal, key: const ValueKey('grpWhy'), [
                  if (s.ramOn) _sw(pal, 'ramon', MeIcon.moon, 'navy', l('Ramadan mode', '斋月模式'), s.ramOn, (v) => s.ramSetOn(v, Now.ms())),
                  // in season, the prayer times and their settings (0.188.0)
                  if (s.ramMode(now)) _row(pal, 'pray', MeIcon.clock, 'navy', l('Prayer times', '礼拜时间'), value: prayMethodShort(s.prayM, zh), onTap: () => prayerSheet(context, s)),
                  // after Ramadan (0.196.0): through Shawwal, and while Monday and Thursday carries on
                  if (s.ramOn && (s.ramShawwalOf(now) != null || s.ramAfter == 'mt'))
                    _row(pal, 'after', MeIcon.moon, 'navy', l('After Ramadan', '斋月之后'), value: ramAfterWord(s.ramShawwalOf(now) != null ? s.ramAfterFor(s.ramShawwalOf(now)!.cal) : s.ramAfter, zh), onTap: () => ramAfterSheet(context, s, s.ramShawwalOf(now))),
                  if (s.ramOwed.isNotEmpty)
                    _row(pal, 'owed', MeIcon.cal, 'navy', l('Days to make up', '待补的天数'), value: '${s.ramOwed.length}', onTap: () => ramMakeupSheet(context, s)),
                ]),
              ],
              _gh(pal, l('Fasting', '断食')),
              _group(pal, key: const ValueKey('grpFasting'), [
                _usual(pal, zh, l, kitchen),
                if (offA == null && !care)
                  _row(pal, 'cheat', Ph.cn(Ph.calendarStar, MeIcon.cal), 'gold', l('Cheat days', '弹性日'), value: l('${s.flex.bank ?? 0} left', '${s.flex.bank ?? 0} 个可用'), onTap: () => cheatSheet(context, s)),
                // 轻伴's 断食时挡外卖 (0.275.0, lib/native/takeout_shield.dart): iPhone only, never in Care mode
                if (TakeoutShield.i.ready && !care)
                  _row(pal, 'takeout', Ph.cn(Ph.moped, MeIcon.bag), 'gold', l('Block takeout while fasting', '断食时挡外卖'), value: TakeoutShield.i.value(), onTap: () => takeoutSheet(context)),
              ]),
              _gh(pal, l('App', '应用')),
              _group(pal, key: const ValueKey('grpApp'), [
                // the China edition is 中文 only, so it has no Language row
                if (!isChina) _row(pal, 'lang', MeIcon.globe, 'navy', l('Language', '语言'), value: s.lang == null ? l('Same as phone', '跟随手机') : (zh ? '中文' : 'English'), onTap: () => choiceSheet(context, s, 'lang')),
                _row(pal, 'theme', Ph.cn(Ph.palette, MeIcon.half), 'navy', l('Appearance', '外观'), value: themeLabel(s.theme, zh), onTap: () => choiceSheet(context, s, 'theme')),
                _sw(pal, 'haptics', Ph.cn(Ph.vibrate, MeIcon.vib), 'navy', l('Vibration', '振动'), s.haptics, (v) {
                  s.setHaptics(v);
                  Haptics.play('light');
                }),
                // the app's own sounds (0.165.0, docs/sounds.md); turned on, it plays its first note so you hear what it is
                _sw(pal, 'sounds', Ph.cn(Ph.speaker, MeIcon.speaker), 'navy', l('Sounds', '声音'), s.sounds, (v) {
                  s.setSounds(v);
                  if (v) Sounds.play('start');
                }),
                // the running fast on the Lock Screen and the Dynamic Island (iPhone) or in the status bar (Android)
                // named after what people see on their own phone (Tengbo, 2026-12-01): "Dynamic Island" on iPhones that
                // have one, Apple's "Live Activity" on the Lock Screen on those that don't, and Android 16's Live Updates
                _sw(
                  pal,
                  'live',
                  Ph.cn(Ph.island, MeIcon.island),
                  'navy',
                  androidLook
                      ? l('Live update', '实时通知')
                      : hasIsland(mq)
                      ? l('Dynamic Island', '灵动岛')
                      : l('Live Activity', '实时活动'),
                  s.liveOn,
                  (v) => s.set(() => s.liveOn = v),
                  // the name says it: Tengbo took the second line out on the Dynamic Island (2026-12-01) and on Android
                  // (2026-12-02, where the curved line also left the status bar); only an iPhone without an island says where
                  sub: androidLook || hasIsland(mq) ? null : l('On the Lock Screen', '显示在锁屏'),
                ),
                // the Moon wallpaper (Android, lib/native/wallpaper.dart; Tengbo picked "C · Android live wallpaper", 2026-12-11):
                // opens Android's own preview with its Set wallpaper button; "On" once it is the phone's wallpaper
                if (Wallpaper.i.ready)
                  _row(pal, 'wallpaper', MeIcon.moon, 'navy', l('Moon wallpaper', '月亮壁纸'), value: Wallpaper.i.on ? l('On', '已开启') : null, onTap: Wallpaper.i.open, sub: Wallpaper.samsungTip(zh: zh, samsung: Wallpaper.i.samsung, on: Wallpaper.i.on)),
                // Notifications (0.152.0): one row that opens a switch per kind (notify_sheet.dart); replaces the single
                // "Cheers from friends" switch. Only on phones where notifications can be set up
                if (Notify.i.ready || Push.i.ready)
                  _row(pal, 'notify', Ph.cn(Ph.bell, MeIcon.bell), 'navy', l('Notifications', '通知'), value: notifyValue(s, zh), onTap: () => notifySheet(context, s)),
                _sw(pal, 'd3', Ph.cn(Ph.sphere, MeIcon.moon), 'navy', l('3D moon and sun', '3D 月亮和太阳'), s.d3 && _orbOk != false, _orbOk == false ? null : (v) => s.set(() => s.d3 = v)),
                // Apple Health / Health Connect (lib/native/health.dart): hidden on phones without it (mainland China Android...)
                if (HealthLink.i.status != 'none')
                  _row(pal, 'health', Ph.cn(Ph.heartbeat, MeIcon.heart), 'red', healthName(zh), value: s.health.values.any((v) => v) ? l('On', '已开启') : l('Off', '关闭'), onTap: () => healthSheet(context, s)),
              ]),
              _gh(pal, l('Care', '关怀')),
              _group(pal, key: const ValueKey('grpCare'), [
                _row(
                  pal,
                  'timeoff',
                  Ph.cn(Ph.armchair, MeIcon.heart),
                  'gold',
                  l('Time off', '休息一下'),
                  value: offA == null ? null : (offA.kind == 'travel' ? l('Travelling', '旅行中') : l('Resting', '休养中')),
                  onTap: () => timeOffSheet(context, s),
                ),
                _row(pal, 'care', Ph.cn(Ph.clipboard, MeIcon.shield), 'gold', l('Health answers', '健康回答'), value: care ? l('Care mode on', '关怀模式已开启') : l('None', '无'), onTap: () => careSheet(context, s)),
              ], bottom: care ? 8 : 16),
              if (care) _gf(pal, l('Care mode keeps Bluemoon gentle: shorter fasts, no streaks, no long fasts.', '关怀模式让轻伴更温和：断食更短，没有连续天数，也没有长时间断食。')),
              _gh(pal, l('Your data', '你的数据')),
              _group(pal, key: const ValueKey('grpData'), [
                // Location (Tengbo, 2026-12-01): the place the sun and moon follow is about you, not about fasting
                _row(pal, 'place', Ph.cn(Ph.mapPin, MeIcon.sun), 'grey', l('Location', '位置'), value: placeName(s.place, zh), onTap: () => placeSheet(context, s)),
                // About you: the starting point, and the birthday for anyone who skipped it in setup (given once, then left alone).
                // Always shown (0.261.0): the weight step only comes with "Lose weight", so anyone else adds a weight here later
                _row(pal, 'bodyinfo', Ph.cn(Ph.person, MeIcon.lock), 'grey', l('About you', '关于你'), value: aboutYouValue(s, zh), onTap: () => bodySheet(context, s)),
                // no Import in the China edition: no app sold in mainland China exports its fasts
                if (!isChina) _row(pal, 'import', impD, 'grey', l('Import from another app', '从其他应用导入'), onTap: () => importSheet(context, s)),
                _row(pal, 'export', Ph.cn(Ph.export, expD), 'grey', l('Export my fasts', '导出我的记录'), onTap: () => exportSheet(context, s)),
                _row(pal, 'erase', Ph.cn(Ph.trash, MeIcon.trash), 'red', l('Erase everything', '清除所有数据'), red: true, chev: false, onTap: () => eraseSheet(context, s)),
                if (s.cloud.signedIn) _row(pal, 'delacct', Ph.cn(Ph.userMinus, userxD), 'red', l('Delete account', '删除账号'), red: true, chev: false, onTap: () => deleteAccountSheet(context, s)),
              ]),
              _gh(pal, l('About', '关于')),
              _group(pal, key: const ValueKey('grpAbout'), [
                // Send feedback (0.182.0): needs a server to send to, so it waits for the China server in 轻伴's test builds
                if (CloudCfg.ready) _row(pal, 'feedback', Ph.cn(Ph.chat, feedbackD), 'grey', l('Send feedback', '意见反馈'), onTap: () => feedbackSheet(context, s)),
                _row(pal, 'privacy', Ph.cn(Ph.lock, MeIcon.lock), 'grey', l('Privacy Policy', '隐私政策'), onTap: () => openPage('privacy', zh)),
                _row(pal, 'terms', Ph.cn(Ph.fileText, MeIcon.doc), 'grey', l('Terms of Use', '使用条款'), onTap: () => openPage('terms', zh)),
              ]),
              // signed in only: a plain button at the very end
              if (s.cloud.signedIn)
                _group(pal, key: const ValueKey('grpSignOut'), [
                  Semantics(
                    button: true,
                    child: _Tap(
                      key: const ValueKey('me-signout'),
                      onTap: () => signOutSheet(context, s),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 50),
                        child: Center(child: Text(l('Sign out', '退出登录'), style: TextStyle(fontSize: 17, height: 1.3, color: pal.red))),
                      ),
                    ),
                  ),
                ]),
              // the version line; a tap opens the test page (vibrations, trying the plan rules, setup again)
              GestureDetector(
                key: const ValueKey('meVersion'),
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => PhoneCheck(store: s))),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(32, 0, 32, 16),
                  child: Text(
                    '${zh ? Brand.nameZh : Brand.nameEn} · ${defaultTargetPlatform == TargetPlatform.iOS ? l('iPhone app', 'iPhone 版') : l('Android app', '安卓版')} · v$appVersion · ${l('saved on this device', '保存在本机')}\n'
                    // NASA asks for this credit for its maps of the Moon (svs.gsfc.nasa.gov/4720) and the Sun (svs.gsfc.nasa.gov/3851),
                    // which Today's moon and the close-up's sun are drawn from
                    '${l('Moon and Sun surfaces: NASA’s Scientific Visualization Studio', '月面与日面图：NASA 科学可视化工作室')}',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2, letterSpacing: .07),
                  ),
                ),
              ),
              // 轻伴's APP备案号 with the ministry's address under it, where anyone can look the number up
              if (isChina && cnFiling.isNotEmpty)
                Semantics(
                  link: true,
                  child: GestureDetector(
                    key: const ValueKey('meFiling'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => launchUrl(Uri.parse(cnFilingSite), mode: LaunchMode.externalApplication),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.fromLTRB(32, 0, 32, 16),
                      child: Text(
                        'APP备案号：$cnFiling\nbeian.miit.gov.cn',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, height: 1.35, color: pal.label2, letterSpacing: .07),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return sl == null ? page : SpringLook(colors: sl, child: page);
  }

  /// Under 节日外观: which day of the season it is and when it ends, "第 7 天 · 到 3 月 6 日惊蛰".
  String _springSub(int day, int now, bool zh) {
    final se = s.springSeason(now)!, end = keyToDate(se.last);
    const mon = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    return zh ? '第 $day 天 · 到 ${end.month} 月 ${end.day} 日${se.lastName ?? ''}' : 'Day $day · until ${end.day} ${mon[end.month - 1]}';
  }

  // ---------- the account card (the web app's accountHtml) ----------
  Widget _account(Palette pal, bool zh, String Function(String, String) l) {
    final cl = s.cloud, a = cl.auth;
    if (a != null) {
      final nm = dispName(s);
      final status = cl.busy
          ? Text(l('Backing up…', '正在备份…'), style: TextStyle(fontSize: 15, height: 1.35, color: pal.label2))
          : cl.err.isNotEmpty
              ? Text(l('Couldn’t back up. Bluemoon will try again soon.', '备份失败，轻伴稍后会再试。'), style: TextStyle(fontSize: 15, height: 1.35, color: pal.label2))
              : cl.at > 0
                  ? Row(
                      key: const ValueKey('meBacked'),
                      children: [
                        Container(width: 8, height: 8, decoration: BoxDecoration(color: pal.dark ? const Color(0xFF30D158) : const Color(0xFF34C759), shape: BoxShape.circle)),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            l('Backed up just now', '刚刚已备份'),
                            style: TextStyle(fontSize: 13, height: 1.35, fontWeight: FontWeight.w600, color: pal.dark ? const Color(0xFF30D158) : const Color(0xFF1D7A33)),
                          ),
                        ),
                      ],
                    )
                  : Text(l('Your fasts are backed up to your account.', '你的记录会备份到账号。'), style: TextStyle(fontSize: 15, height: 1.35, color: pal.label2));
      final sl = _sl;
      final row = Row(
            children: [
              AvatarButton(s: s),
              const SizedBox(width: 14),
              Expanded(
                child: Semantics(
                  button: true,
                  label: l('Edit your name', '修改名字'),
                  child: GestureDetector(
                    key: const ValueKey('meName'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => nameSheet(context, s),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            nm.isNotEmpty ? nm : l('Add your name', '添加你的名字'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 24,
                              height: 1.2,
                              fontWeight: nm.isNotEmpty ? FontWeight.w700 : FontWeight.w500,
                              letterSpacing: -.48,
                              color: nm.isNotEmpty ? pal.label : pal.label2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          status,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
      // the season's look: the name stands straight on the paper, and the 月与梅 窗花 is stuck at the page's top right
      // corner, cut off by the screen's edge like one on a window pane (it scrolls away with the page)
      if (sl != null) {
        const r = 88.0, box = r * 2 * 1.06;
        return Padding(
          key: const ValueKey('meCard'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: SizedBox(
            height: r * 2 + 4,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(right: 21 - 16 - box / 2, top: (r * 2 + 4 - box) / 2 - 2, child: PaperCut(CutArt.moonAndPlum, key: const ValueKey('meCut'), color: sl.window, size: box)),
                Positioned(left: 0, right: r + 21 - 16 + 8, top: 0, bottom: 0, child: Center(child: row)),
              ],
            ),
          ),
        );
      }
      return _group(pal, key: const ValueKey('meCard'), [Padding(padding: const EdgeInsets.all(16), child: row)]);
    }

    final google = SignInButton(
      key: const ValueKey('google'),
      label: l('Continue with Google', '用 Google 继续'),
      bg: pal.dark ? const Color(0xFF131314) : const Color(0xFFFFFFFF),
      fg: pal.dark ? const Color(0xFFE3E3E3) : const Color(0xFF1F1F1F),
      border: pal.dark ? const Color(0xFF8E918F) : const Color(0xFF747775),
      icon: const SizedBox(width: 20, height: 20, child: CustomPaint(painter: GoogleG())),
      onTap: () => googleSignIn(context, s),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // one block, like the web app's .me-card + .signin in one group: no row line between the card and its buttons
        _group(pal, key: const ValueKey('meCard'), bottom: 8, [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                AvatarButton(s: s),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l('Not signed in', '未登录'),
                        style: TextStyle(fontSize: 24, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.48, color: pal.label),
                      ),
                      const SizedBox(height: 2),
                      Text(l('Everything works. Fasts stay on this phone.', '所有功能都能用，断食记录保存在这台手机上。'), style: TextStyle(fontSize: 15, height: 1.35, color: pal.label2, letterSpacing: -.1)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Apple's own look: black on a light screen, white on a dark one
                if (appleHere) ...[
                  SignInButton(
                    key: const ValueKey('apple'),
                    label: l('Continue with Apple', '通过 Apple 继续'),
                    bg: pal.dark ? const Color(0xFFFFFFFF) : const Color(0xFF000000),
                    fg: pal.dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
                    icon: AppleLogo(color: pal.dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF)),
                    onTap: () => appleSignIn(context, s),
                  ),
                  const SizedBox(height: 10),
                ],
                // the China edition: a phone number instead of Google and email (lib/screens/phone_sign_in.dart)
                if (isChina)
                  SignInButton(
                    key: const ValueKey('phone'),
                    label: l('Continue with phone number', '用手机号继续'),
                    bg: pal.fill,
                    fg: pal.label,
                    weight: FontWeight.w500,
                    onTap: () {
                      Haptics.play('light');
                      phoneSignInSheet(context, s, lede: ('Signing in only backs up your fasts and opens Friends.', dz('登录只用来备份记录和使用朋友功能。')));
                    },
                  )
                else ...[
                  google,
                  const SizedBox(height: 10),
                  SignInButton(
                    key: const ValueKey('email'),
                    label: l('Continue with email', '用邮箱继续'),
                    bg: pal.fill,
                    fg: pal.label,
                    weight: FontWeight.w500,
                    onTap: () {
                      Haptics.play('light');
                      emailSheet(context, s);
                    },
                  ),
                ],
              ],
            ),
          ),
          ]),
        ]),
        _gf(pal, l('Signing in is optional and only backs up your fasts, so you can change phones.', '登录是可选的，只用来备份记录，换手机时不会丢。')),
      ],
    );
  }

  // ---------- Usual start time: a row with the time in a pill; a tap opens the wheel under it ----------
  Widget _usual(Palette pal, bool zh, String Function(String, String) l, bool kitchen) {
    final label = kitchen ? l('Stop eating at', '停止进食时间') : l('Usual start time', '通常开始时间');
    final icon = MiTile(kitchen ? Ph.cn(Ph.forkKnife, MeIcon.fork) : Ph.cn(Ph.clock, MeIcon.clock), kitchen ? 'orange' : 'gold', key: const ValueKey('mi-usual'));
    final v = s.usualStart;
    if (v == null) {
      return _row(
        pal,
        'usual',
        Ph.cn(Ph.clock, MeIcon.clock),
        'gold',
        l('Usual start time', '通常开始时间'),
        value: l('Not set', '未设置'),
        onTap: () {
          s.set(() => s.usualStart = '20:00');
          setState(() => _usualOpen = true);
        },
      );
    }
    final mq = MediaQuery.of(context);
    return RevealOnOpen(
      open: _usualOpen,
      bottomInset: tabBarRoom(mq) + 12, // above the tab bar, like Days' tapped day
      child: Column(
      key: const ValueKey('usual'),
      children: [
        Pressable(
          scale: 1,
          onTap: () => setState(() => _usualOpen = !_usualOpen),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Row(
                children: [
                  icon,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(label, style: TextStyle(fontSize: 17, height: 1.3, color: pal.label)),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: _usualOpen ? pal.fill2 : pal.fill, borderRadius: BorderRadius.circular(8)),
                    child: Text(
                      v,
                      key: const ValueKey('usualV'),
                      style: TextStyle(fontSize: 17, color: pal.label, fontFeatures: const [FontFeature.tabularFigures()]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // the wheel slides open under the row (the web app's .pk-w: 180 pt, .4 s spring)
        AnimatedSize(
          duration: const Duration(milliseconds: 400),
          curve: const Cubic(.2, 1, .3, 1),
          alignment: Alignment.topCenter,
          child: _usualOpen
              ? SizedBox(
                  height: 180,
                  child: HourMinuteWheel(key: const ValueKey('usualWheel'), value: v, onChanged: (t) => s.set(() => s.usualStart = t)),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    ),
    );
  }

  // ---------- parts ----------
  Widget _gh(Palette pal, String t) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 8, 32, 6),
    child: Text(
      t,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, letterSpacing: .07, color: _sl?.label2 ?? pal.label2),
    ),
  );

  Widget _gf(Palette pal, String t) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 0, 32, 16),
    child: Text(t, style: TextStyle(fontSize: 13, height: 1.35, letterSpacing: .07, color: pal.label2)),
  );

  /// A group: white card, 14 pt corners; the lines between rows start after the icon tile (58 pt in), as in the web app's Me.
  Widget _group(Palette pal, List<Widget> rows, {Key? key, double bottom = 16}) {
    final out = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) out.add(Padding(padding: const EdgeInsets.only(left: 58), child: Container(height: .5, color: _sl?.line ?? pal.separator)));
      out.add(rows[i]);
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottom),
      child: Container(
        key: key,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: _sl?.card ?? pal.card, borderRadius: BorderRadius.circular(14)),
        // on the season's paper a card has a hairline of red, as in its setup
        foregroundDecoration: _sl == null ? null : BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: _sl!.hair, width: .5)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: out),
      ),
    );
  }

  Widget _line(Palette pal, String k, String icon, String tone, String label, {String? value, String? sub, Widget? trailing, Widget? lead, bool red = false, bool chev = true}) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          lead ?? MiTile(icon, tone, key: ValueKey('mi-$k')),
          const SizedBox(width: 12),
          // the label takes what the value leaves (the value never wraps, as in the web app, but stops at 55 % of the row)
          Expanded(
            child: LayoutBuilder(
              builder: (c, b) => Row(
                children: [
                  Expanded(
                    child: sub == null
                        ? Text(label, style: TextStyle(fontSize: 17, height: 1.3, color: red ? pal.red : pal.label))
                        // a short line under the label says where it shows (Live Activity: Lock Screen and Dynamic Island)
                        : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Text(label, style: TextStyle(fontSize: 17, height: 1.3, color: red ? pal.red : pal.label)),
                            Text(sub, key: ValueKey('sub-$k'), style: TextStyle(fontSize: 13, height: 1.3, color: pal.label2)),
                          ]),
                  ),
                  if (value != null) ...[
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: b.maxWidth * .55),
                      child: Text(
                        value,
                        key: ValueKey('v-$k'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 17, height: 1.3, color: pal.label2),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          ?trailing,
          if (chev) ...[const SizedBox(width: 12), Chev(key: ValueKey('chev-$k'))],
        ],
      ),
    ),
  );

  Widget _row(Palette pal, String k, String icon, String tone, String label, {String? value, String? sub, bool red = false, bool chev = true, required VoidCallback onTap}) => Semantics(
    button: true,
    child: _Tap(
      key: ValueKey('me-$k'),
      onTap: onTap,
      child: _line(pal, k, icon, tone, label, value: value, sub: sub, red: red, chev: chev),
    ),
  );

  Widget _sw(Palette pal, String k, String icon, String tone, String label, bool on, ValueChanged<bool>? onChanged, {String? sub, Widget? lead}) => _line(
    pal,
    k,
    icon,
    tone,
    label,
    sub: sub,
    lead: lead,
    chev: false,
    trailing: Opacity(
      opacity: onChanged == null ? .4 : 1,
      // the switch lays out at its drawn 51 x 31, so a switch row is as tall as the others (48)
      child: SizedBox(
        width: 51,
        height: 31,
        child: OverflowBox(
          maxHeight: 48,
          child: CupertinoSwitch(
            key: ValueKey('sw-$k'),
            value: on,
            activeTrackColor: _sl?.cut ?? pal.tint, // seal red on the season's paper
            inactiveTrackColor: pal.fill2,
            onChanged: onChanged == null
                ? null
                : (v) {
                    Haptics.play('select');
                    onChanged(v);
                  },
          ),
        ),
      ),
    ),
  );
}

/// A row press: the grey wash of the web app's .row:active, no shrink (rows reach the card's edges).
class _Tap extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  const _Tap({super.key, required this.child, required this.onTap});
  @override
  State<_Tap> createState() => _TapState();
}

class _TapState extends State<_Tap> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => setState(() => _down = true),
    onTapCancel: () => setState(() => _down = false),
    onTapUp: (_) => setState(() => _down = false),
    onTap: widget.onTap,
    child: AnimatedContainer(
      duration: Duration(milliseconds: _down ? 60 : 250),
      color: _down ? Palette.of(context).fill : Palette.of(context).fill.withValues(alpha: 0),
      child: widget.child,
    ),
  );
}

/// Opens the public Privacy Policy or Terms of Use page ([legalUrl]) in the browser.
Future<void> openPage(String page, bool zh) => launchUrl(Uri.parse(legalUrl(page, zh)), mode: LaunchMode.externalApplication);

/// The four-colour Google "G" (the web app's GICON), 24 x 24.
/// Google's "G", on every Continue with Google button.
class GoogleG extends CustomPainter {
  const GoogleG();
  static final _parts = [
    (0xFF4285F4, 'M22.6 12.2c0-.8-.1-1.5-.2-2.2H12v4.2h5.9c-.3 1.4-1 2.5-2.2 3.3v2.7h3.6c2.1-1.9 3.3-4.7 3.3-8z'),
    (0xFF34A853, 'M12 23c3 0 5.5-1 7.3-2.7l-3.6-2.7c-1 .7-2.2 1.1-3.7 1.1-2.9 0-5.3-1.9-6.2-4.5H2.1v2.8C3.9 20.6 7.7 23 12 23z'),
    (0xFFFBBC05, 'M5.8 14.2c-.2-.7-.4-1.4-.4-2.2s.1-1.5.4-2.2V7H2.1C1.4 8.5 1 10.2 1 12s.4 3.5 1.1 5l3.7-2.8z'),
    (0xFFEA4335, 'M12 5.4c1.6 0 3.1.6 4.2 1.7l3.2-3.2C17.5 2.1 15 1 12 1 7.7 1 3.9 3.4 2.1 7l3.7 2.8C6.7 7.3 9.1 5.4 12 5.4z'),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    for (final p in _parts) {
      canvas.drawPath(svgPathOf(p.$2), Paint()..color = Color(p.$1));
    }
  }

  @override
  bool shouldRepaint(GoogleG o) => false;
}
