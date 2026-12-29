import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cloud/cloud.dart';
import '../core/aurora.dart';
import '../core/core.dart';
import '../core/edition.dart';
import '../core/prayer.dart';
import '../core/ramadan.dart';
import '../native/device.dart';
import '../native/follow.dart';
import '../native/haptics.dart';
import '../native/sounds.dart';
import 'friends.dart';
import 'stats.dart';
import '../core/now.dart';

/// The running fast (the web app's S.cur).
class CurFast {
  int start;
  double goalH;
  String planId;
  bool reached, nudged;

  /// The flame on Today has lit for this fast (the 12-hour moment plays once per fast).
  bool lit;

  /// 轻伴's 节后轻断季 has had this goal's moment (the gold leaf from behind the sun, or nothing under the moon). Kept
  /// apart from [reached]: a goal passed in the everyday look leaves it open for the first time Today shows the season's.
  bool gold;
  CurFast({required this.start, required this.goalH, required this.planId, this.reached = false, this.nudged = false, this.lit = false, this.gold = false});
  factory CurFast.fromJson(Map<String, dynamic> j) => CurFast(
        start: (j['start'] as num).toInt(),
        goalH: (j['goalH'] as num?)?.toDouble() ?? 16,
        planId: j['planId'] as String? ?? '16',
        reached: j['reached'] == true,
        nudged: j['nudged'] == true,
        lit: j['lit'] == true,
        gold: j['gold'] == true,
      );
  Map<String, dynamic> toJson() => {'start': start, 'goalH': goalH, 'planId': planId, 'reached': reached, if (nudged) 'nudged': true, if (lit) 'lit': true, if (gold) 'gold': true};
}

/// Everything the app remembers, kept on the phone, in the same shape as the web app's localStorage key lightly:v1
/// (so the later import from the web app is a copy). A fast is just a start time, so it survives the app closing.
class Store extends ChangeNotifier {
  static const _key = 'lightly:v1';
  SharedPreferences? _prefs;
  SharedPreferences? get prefs => _prefs;

  /// Sign-in and backup (Supabase, the same accounts as the web app). Signed out, it does nothing.
  late final Cloud cloud = Cloud(this);

  /// Friends: groups and what this phone shares with them (signed in only), kept apart from this state.
  late final Friends friends = Friends(this);

  /// The whole saved state as it was last read or merged, so the keys only the web app uses (Sound, Timeline, prayer times,
  /// the profile picture...) go back into the backup unchanged when this phone writes it.
  Map<String, dynamic> _raw = {};
  int mod = 0; // when this copy last changed (the web app's S.mod): the newer copy's settings win a merge
  List<String> del = []; // ids of deleted fasts, so a merge never brings them back
  String? cloudUid; // the account this phone last backed up to
  String? name; // the name on Me, when the person chose one
  /// The profile picture chosen in Me, saved as the web app saves it: {t:'icon', id} | {t:'google'} | {t:'photo', d}; null = the default.
  Map<String, dynamic>? avatar;

  String? _lang; // 'en' or 'zh'; null follows the phone
  /// The app's language: 'en' or 'zh', null follows the phone. The China edition is 中文 only (Tengbo, 2026-12-06: "the
  /// Chinese one no need to include the English language"), whatever the phone or an old backup says.
  String? get lang => isChina ? 'zh' : _lang;
  set lang(String? v) => _lang = v;
  Profile profile = const Profile();
  String planId = '16';
  int customH = 16;
  Place place = Place.zoneOnly;
  CurFast? cur;
  List<Fast> fasts = [];
  Flex flex = Flex(bank: 1);
  List<TimeOff> off = [];

  /// Ramadan mode's days (the web app's keys of the same names, so a backup moves between them): [ramOff] the days marked
  /// "not fasting" (the date only, never a reason), [ramMade] when each of them was made up, [ramNext] the first day
  /// not yet looked at by the sunset that marks days kept, [ramAdj] the person's own first day and Eid.
  List<String> ramOff = [];
  Map<String, String> ramMade = {};
  String? ramNext;
  RamAdjust ramAdj = RamAdjust.none;

  /// Child seats for Ramadan's family table (0.190.0): a child with no phone or account, kept on this phone. Each is
  /// {id, n (nickname), w (today's word: full, half or none), d (the day that word is for)}. Groups see the nickname and
  /// today's word only, and only in Ramadan mode.
  List<Map<String, String>> ramKids = [];

  /// An everyday fast that was running when the Ramadan preview began: it keeps running behind the preview and comes
  /// back as it was when the preview or Ramadan mode ends (Tengbo, 2026-12-10).
  CurFast? ramParked;

  /// What comes after Ramadan (0.196.0, Tengbo picked "A · The moment", 2026-12-10), answered on Eid's sheet or in Me:
  /// 'six' (six days of Shawwal), 'mt' (Monday and Thursday) or 'plan' (back to the everyday plan); [ramAfterCal] is
  /// the season it answers (its calendar day 1). Null until answered.
  String? ramAfter;
  String? ramAfterCal;

  /// The prayer method the person picked (Prayer times sheet); null follows their country (prayer.dart).
  String? prayPick;

  /// The Prayer times sheet (0.188.0): Asr 1 standard or 2 Hanafi (null = the method's own, the web app's key `asr`), the
  /// prayers with a quiet reminder (`rem`, as the web app), minutes added to each time to match a mosque's timetable (`adj`),
  /// and the reminder half an hour before dawn (`suhoor`).
  int? prayAsr;
  List<String> prayRem = [];
  Map<String, int> prayAdj = {};
  bool suhoorRem = false;

  /// The test page's Ramadan preview: the day it pretends was day 1 (Ramadan 1448 is in February 2027, so testers can
  /// see the screens before then). Null outside a preview. Kept on this phone only.
  String? ramPreview;

  static const ramPreviewKey = 'bluemoon:ramPreview';

  /// The preview's demo month (0.221.0, Tengbo 2026-12-11): the days before the preview's own today read as kept, without
  /// a fast written, so Moons, the Eid numbers and Me look like a month under way. This phone only, never in a backup.
  String? ramDemoTo;
  static const ramDemoToKey = 'bluemoon:ramDemoTo';
  /// Ramadan mode as it was before the preview switched it on ('1' or '0'), this phone only.
  static const ramOnWasKey = 'bluemoon:ramOnWas';

  /// The Eid whose moment has played its chime on this phone (its calendar day 1), so it plays once.
  static const eidSeenKey = 'bluemoon:eidSeen';

  /// Set when sunset keeps the day's fast while Today is open: Today plays the chime once and clears it.
  bool ramChime = false;

  /// The close-up's hint for the Moon wallpaper has been closed, used or is no longer needed (lib/native/wallpaper.dart).
  /// This phone only: the wallpaper is this phone's.
  static const wallHintKey = 'bluemoon:wallHint';

  /// 轻伴's 「节后轻断季」 (lib/core/season.dart, lib/state/season.dart). The test page's preview: the day that
  /// pretends to be the season's first. This phone only.
  String? springPreview;
  static const springPreviewKey = 'qingban:springPreview';

  /// The number that picks 轻伴's nights with an aurora (0.338.0, lib/core/aurora.dart), made up once on this phone and
  /// kept on it: every person's nights are their own, and nobody can say when.
  int? auroraSeed;
  static const auroraKey = 'qingban:auroraSeed';
  bool aurora(int now) => isChina && auroraSeed != null && auroraOn(now, auroraSeed!);

  /// Me, 节日外观: the season's look, on unless it was switched off. This phone only (a look, like the 3D moon).
  bool festive = true;
  static const festiveOffKey = 'qingban:festiveOff';

  /// 轻伴's agreement to the Terms and the Privacy Policy on this phone (0.271.0): 'yes', 'no', or null before it was
  /// asked. Until 0.271.0 the tick on the required phone sign-in was the agreement; since 轻伴 opens without an account
  /// (Tengbo, 2026-12-15, "先用后登"), a small card asks once on the first welcome (lib/screens/cn_consent.dart). 'no'
  /// still lets the person use 轻伴 (a fasting timer needs no personal information): only the anonymous counting stays off.
  /// This phone only, never in the backup, and kept when the data is erased.
  String? consent;
  static const consentKey = 'qingban:consent';

  /// Whether the welcome shows the agreement card: 轻伴 with its server, never asked on this phone, signed out.
  bool get consentDue => isChina && CloudCfg.ready && consent == null && !cloud.signedIn;

  void setConsent(bool yes) {
    consent = yes ? 'yes' : 'no';
    _prefs?.setString(consentKey, consent!);
    if (yes) Stats.agreed();
    notifyListeners();
  }
  /// 轻伴's answer to 性别 on setup's health step and in Me > Health answers (0.276.0; Tengbo, 2026-12-20: "轻伴 的onboarding上加一条
  /// 性别选项 因为现在有 经期这个东西了", picked "甲 放在健康那一步"): 'f', 'm', or null when never asked or left
  /// empty (everyone set up before 0.276.0, and Bluemoon; 不想说 was a third choice until 0.278.0, "去掉不想说", and an
  /// answer of it kept from then reads as empty). Only 'm' changes anything: no 怀孕或哺乳期 answer and no period row.
  /// This phone only, never in the backup, cleared when the data is erased.
  String? sex;
  static const sexKey = 'qingban:sex';

  void setSex(String? v) {
    sex = const ['f', 'm'].contains(v) ? v : null;
    final p = _prefs;
    if (p != null) sex == null ? p.remove(sexKey) : p.setString(sexKey, sex!);
    notifyListeners();
  }

  /// Whether the period row may show: never for someone who answered 男 (女 and no answer see it).
  bool get periodOk => isChina && sex != 'm';

  int? unwell;
  Map<int, int> unlocked = {};
  int? startedAt;
  bool haptics = true;

  /// Me's Sounds switch (0.165.0, docs/sounds.md): the app's own sounds. The phone's silent mode also silences them; no night rule (0.204.0).
  bool sounds = true;

  /// About you asks for Face ID, a fingerprint or the passcode before it opens (0.261.0; on unless turned off in About you).
  bool aboutLock = true;

  /// Whether About you has anything to lock: a weight or a birthday.
  bool get aboutLocks => aboutLock && (body != null || bday != null);

  /// First-time hints on Today (since 0.147.0; Tengbo picked them from pictures, 2026-12-04). [hintsOn] is decided once,
  /// on Today's first look after setup: on for someone with no fasts, off for everyone else (a restored backup, an
  /// update on a phone that already fasted). [hintsDone] are the hints done, in [hintOrder]; [hintsAt] when the last
  /// one was done, so the next waits for the next visit ([visitAt]: when the app last opened or came back, not saved).
  bool? hintsOn;
  List<String> hintsDone = [];
  int hintsAt = 0;
  int visitAt = 0;
  /// The Start fast ring has flashed (Tengbo, 2026-12-05: "flashing on it a couple times on the first time they open
  /// their app ... no need to make it again"): it flashes on the first open only, never again, Start tapped or not.
  bool glowSeen = false;
  static const hintOrder = ['start', 'body', 'pull', 'plan', 'sky'];

  /// Marks a hint done (shown or not: someone who finds the moon's pull on their own never needs its hint).
  void hintDo(String id) {
    if (hintsOn != true || hintsDone.contains(id)) return;
    hintsDone = [...hintsDone, id];
    hintsAt = Now.ms();
    save(quiet: true);
  }
  /// Me, "Dynamic Island" or "Live Activity" (iPhone) / "Live update" (Android): the running fast as a Live Activity or Live Update
  /// (lib/native/live.dart). On unless turned off.
  bool liveOn = true;
  /// Me, Apple Health (iPhone) / Health Connect (Android): what Bluemoon reads and writes there (lib/native/health.dart).
  /// w = read the newest weight into About you, ww = save the weight typed into Bluemoon, s = sleep during fasts,
  /// h = resting heart rate during fasts. All off until the person turns them on. Only these choices are backed up,
  /// never what is read.
  Map<String, bool> health = {};
  bool showElapsed = false; // the big number shows time left; a tap swaps to time elapsed
  String? usualStart; // 'HH:MM' from setup
  bool onboarded = false; // setup is done (the web app's S.onboarded); until then the app opens on setup
  List<String> why = []; // setup's "What brings you to fasting?": ramadan, lose, snack, balance
  bool _ramOn = false; // Ramadan mode, only for people who chose it in setup (Me can turn it on later)
  /// Never in the China edition (Tengbo, 2026-12-06): no Ramadan mode, prayer times or Qibla there (religious content
  /// online needs a licence in mainland China, and Apple took Quran apps off the China store in 2021).
  bool get ramOn => !isChina && ramadanOn && _ramOn;
  set ramOn(bool v) => _ramOn = v;
  List<String> careKeys = []; // the health answers behind Care mode: preg, diab, ed
  /// The birthday with its year ('YYYY-MM-DD'), asked in setup or added once in Me (Tengbo, 2026-11-30), and when it was
  /// given: birthdays from then on are free days. It is not body data, so it is kept for everyone, Care mode too.
  String? bday;
  int? bdayAt;
  Map<String, dynamic>? body; // optional starting point from setup: {age, kg, unit, at, goal?} (checkOff? from older versions)
  Map<String, dynamic>? careOff; // Me, Health answers: a 14-day wait before Care mode eases {keys, start}
  Map<String, dynamic>? careUndo; // a health answer added in the last 24 hours, with the plan from before {k, at, prev}
  String theme = 'auto'; // Me, Appearance: auto (follows the phone), light, dark
  bool d3 = !Device.lowRam; // Me, 3D moon and sun: off draws the flat disc (off at first on a low-RAM phone, 0.241.1)
  /// The offer to sign in and back up, for someone signed out (Tengbo, 2026-12-08, picked "B · after the first
  /// fast"): {n: times made (1 after the first finished fast, 2 a week later, then never), at: when it was first
  /// made (ms), fid: the fast it was last made on, off: true once its ✕ was tapped}. Null until it is first made.
  Map<String, dynamic>? saveAsk;
  Object? impTip; // the Days line "Used another app?": null (not shown yet), when it first showed (ms), or 'off'
  void Function(int tab)? goTab; // set by Home: an import's "See in Days" moves to that tab
  void Function()? showBody; // set by Today: the stage line on a widget or the Live Activity opens "Your body now" (0.247.0)
  void Function()? showOrb; // set by Today: 轻伴's Days before the first fast opens the close-up of the Moon or Sun (0.325.0)
  void Function()? showPass; // set by Today: 前往轻伴 on 轻伴's takeout shield asks about her minutes over Today (0.280.0)

  /// The person's plan. For one fast it is the plan of the group they joined to fast together (0.260.0, same plan):
  /// only the everyday plans, never in Care mode or Ramadan mode, and their own plan is not changed by it.
  Plan get plan => planById(friends.oncePlan(Now.ms()) ?? planId, customH);

  /// Something about fasting together changed (joined, left): the one notification is planned again and Today redrawn.
  void together() {
    notifyListeners();
  }
  int? get curStart => cur?.start;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_key);
    if (raw != null) {
      try {
        applyJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        // a damaged save: start fresh rather than crash
      }
    }
    startedAt ??= Now.ms();
    ramPreview = _prefs!.getString(ramPreviewKey);
    ramDemoTo = ramPreview == null ? null : _prefs!.getString(ramDemoToKey);
    springPreview = _prefs!.getString(springPreviewKey);
    festive = _prefs!.getBool(festiveOffKey) != true;
    if (isChina) {
      auroraSeed = _prefs!.getInt(auroraKey);
      if (auroraSeed == null) _prefs!.setInt(auroraKey, auroraSeed = math.Random().nextInt(1 << 30));
    }
    consent = _prefs!.getString(consentKey);
    sex = const ['f', 'm'].contains(_prefs!.getString(sexKey)) ? _prefs!.getString(sexKey) : null;
    visitAt = Now.ms();
    Haptics.enabled = haptics;
    Sounds.enabled = sounds;
    await cloud.load(_prefs!);
    friends.load(_prefs!);
    cloud.onLink = friends.takeLink;
    notifyListeners();
  }

  /// Takes a whole state (from this phone's save or from a merged backup) in the web app's lightly:v1 shape.
  void applyJson(Map<String, dynamic> given) {
    final j = _raw = jsonDecode(jsonEncode(given)) as Map<String, dynamic>; // plain JSON maps all the way down
    lang = j['lang'] as String?;
    profile = Profile.fromJson((j['profile'] as Map<String, dynamic>?) ?? const {});
    planId = (j['planId'] ?? j['plan']) as String? ?? '16';
    customH = (j['customH'] as num?)?.toInt() ?? 16;
    place = Place.fromJson(j['place'] as Map<String, dynamic>?);
    final c = j['cur'] as Map<String, dynamic>?;
    cur = c == null || c['start'] == null ? null : CurFast.fromJson({'planId': planId, ...c});
    final rp = j['ramParked'] as Map<String, dynamic>?;
    ramParked = rp == null || rp['start'] == null ? null : CurFast.fromJson(rp);
    final ra0 = j['ramAfter'] is Map ? j['ramAfter'] as Map : const {};
    ramAfter = const ['six', 'mt', 'plan'].contains(ra0['pick']) ? ra0['pick'] as String : null;
    ramAfterCal = ramAfter == null ? null : ra0['cal'] as String?;
    fasts = [for (final f in (j['fasts'] as List? ?? const [])) if (f is Map && f['start'] is num) Fast.fromJson(f.cast<String, dynamic>())];
    final fl = j['flex'] as Map<String, dynamic>?;
    if (fl != null) {
      flex = Flex(bank: (fl['bank'] as num?)?.toInt(), mon: fl['mon'] as String?, used: [for (final k in (fl['used'] as List? ?? const [])) k as String], on: _msMap(fl['on']), back: _msMap(fl['back']));
    }
    off = [for (final o in (j['off'] as List? ?? const [])) TimeOff.fromJson(o as Map<String, dynamic>)];
    ramOff = [for (final k in (j['ramOff'] as List? ?? const [])) if (k is String) k];
    ramMade = {for (final e in ((j['ramMade'] is Map ? j['ramMade'] as Map : const {})).entries) '${e.key}': '${e.value}'};
    ramNext = j['ramNext'] as String?;
    ramKids = [
      for (final k in (j['ramKids'] as List? ?? const []))
        if (k is Map && k['id'] is String && k['n'] is String) {for (final e in k.entries) if (e.value is String) '${e.key}': e.value as String},
    ];
    final ra = j['ramAdj'] is Map ? j['ramAdj'] as Map : const {};
    ramAdj = RamAdjust(
      shift: {for (final e in ((ra['shift'] is Map ? ra['shift'] as Map : const {})).entries) if (e.value == 1 || e.value == true) '${e.key}'},
      eid: {for (final e in ((ra['eid'] is Map ? ra['eid'] as Map : const {})).entries) '${e.key}': '${e.value}'},
    );
    final pr = j['pray'] is Map ? j['pray'] as Map : const {};
    prayPick = prayerMethods.any((m) => m.id == pr['pick']) ? pr['pick'] as String : null;
    prayAsr = pr['asr'] == 2 ? 2 : (pr['asr'] == 1 ? 1 : null);
    prayRem = [for (final k in (pr['rem'] is List ? pr['rem'] as List : const [])) if (const ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'].contains(k)) '$k'];
    prayAdj = {
      for (final e in (pr['adj'] is Map ? pr['adj'] as Map : const {}).entries)
        if (e.value is num && const ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'].contains(e.key)) '${e.key}': (e.value as num).toInt(),
    };
    suhoorRem = pr['suhoor'] == true;
    unwell = (j['unwell'] as num?)?.toInt();
    unlocked = {for (final e in ((j['unlocked'] as Map?) ?? const {}).entries) int.parse('${e.key}'): (e.value as num).toInt()};
    startedAt = (j['startedAt'] as num?)?.toInt();
    final hi = j['hints'] is Map ? (j['hints'] as Map) : null;
    hintsOn = hi?['on'] as bool?;
    hintsDone = [for (final h in (hi?['done'] as List? ?? const [])) '$h'];
    hintsAt = (hi?['at'] as num?)?.toInt() ?? 0;
    glowSeen = hi?['glow'] == true;
    final p = (j['prefs'] as Map<String, dynamic>?) ?? const {};
    haptics = p['haptics'] != false;
    sounds = p['sounds'] != false;
    aboutLock = p['aboutLock'] != false;
    Sounds.enabled = sounds;
    liveOn = p['live'] != false;
    health = {for (final e in ((p['health'] as Map?) ?? const {}).entries) '${e.key}': e.value == true};
    lang ??= p['lang'] as String?; // test builds before v0.129.0 kept it in prefs
    showElapsed = p['showElapsed'] == true;
    usualStart = p['usualStart'] as String?;
    onboarded = j['onboarded'] == true;
    why = [for (final w in (j['why'] as List? ?? const [])) w as String];
    ramOn = j['ramOn'] == true;
    careKeys = [for (final k in ((j['profile'] as Map?)?['care'] as List? ?? const [])) k as String];
    if (profile.safety && careKeys.isEmpty) careKeys = ['earlier']; // the web app's careMigrate
    careOff = ((j['profile'] as Map?)?['careOff'] as Map?)?.cast<String, dynamic>();
    careUndo = ((j['profile'] as Map?)?['careUndo'] as Map?)?.cast<String, dynamic>();
    theme = j['theme'] as String? ?? 'auto';
    d3 = p['d3'] is bool ? p['d3'] as bool : !Device.lowRam;
    saveAsk = (p['saveAsk'] is Map) ? (p['saveAsk'] as Map).cast<String, dynamic>() : null;
    // test builds up to 0.175.4 offered an email backup once, at the end of the first finished fast: that counts as
    // the first offer, so only the one a week later is left
    if (saveAsk == null && p['backupAsked'] == true) saveAsk = {'n': 1, 'at': 0};
    body = (j['body'] as Map?)?.cast<String, dynamic>();
    bday = j['bday'] as String?;
    bdayAt = (j['bdayAt'] as num?)?.toInt();
    // test builds of 30 Nov 2026 kept a birthday without its year in About you: give it the year its age points to
    final ob = body?['bday'];
    if (ob is String && ob.length == 5) {
      if (bday == null) {
        final now = Now.dt(), age = bodyAge(body!, now), m = int.parse(ob.substring(0, 2)), d = int.parse(ob.substring(3));
        final y = now.year - age - (now.isBefore(DateTime(now.year, m, math.min(d, DateTime(now.year, m + 1, 0).day))) ? 1 : 0);
        bday = '$y-$ob';
        bdayAt = (body!['bdayAt'] as num?)?.toInt() ?? now.millisecondsSinceEpoch;
      }
      body = {...body!}..remove('bday')..remove('bdayAt');
    }
    mod = (j['mod'] as num?)?.toInt() ?? 0;
    del = [for (final d in (j['del'] as List? ?? const [])) '$d'];
    cloudUid = j['cloudUid'] as String?;
    name = j['name'] as String?;
    avatar = (j['avatar'] is Map) ? (j['avatar'] as Map).cast<String, dynamic>() : null;
    impTip = j['impTip'] is num ? (j['impTip'] as num).toInt() : (j['impTip'] == 'off' ? 'off' : null);
  }

  /// Writes everything to the phone. [quiet] skips telling the screens (for small fixes made while a screen is drawn).
  void save({bool quiet = false}) {
    if (!quiet) mod = Now.ms();
    _prefs?.setString(_key, jsonEncode(toJson()));
    if (!quiet) {
      notifyListeners();
      cloud.soon();
      friends.changed();
    }
  }

  /// Tells the screens about a change that is already saved (a merged backup).
  void refresh() => notifyListeners();

  /// Everything, in the web app's lightly:v1 shape: what this phone knows, over what it was given and doesn't use.
  Map<String, dynamic> toJson() {
    final r = jsonDecode(jsonEncode(_raw)) as Map<String, dynamic>;
    Map<String, dynamic> sub(String k) => (r[k] is Map) ? (r[k] as Map).cast<String, dynamic>() : <String, dynamic>{};
    final p = sub('prefs')..remove('usualStart')..remove('d3')..remove('backupAsked')..remove('saveAsk')..remove('live')..remove('health')..remove('sounds')..remove('quietNight')..remove('aboutLock');
    return {
      ...r,
      ...{
        'v': 1,
        'lang': lang,
        'onboarded': onboarded,
        'profile': {...sub('profile'), 'fastedBefore': profile.fastedBefore, 'safety': profile.safety, 'care': careKeys, 'careOff': careOff, 'careUndo': careUndo},
        'theme': theme,
        'why': why,
        'ramOn': _ramOn, // the person's own choice, kept while Ramadan mode is switched off (ramadanOn)
        'body': body,
        'bday': bday,
        'bdayAt': bdayAt,
        'planId': planId,
        'customH': customH,
        'place': place.toJson(),
        'cur': cur?.toJson(),
        // written even when empty, so an older copy of the state (what was loaded) never brings them back
        'ramParked': ramParked?.toJson(),
        'fasts': [for (final f in fasts) f.toJson()],
        'flex': {...sub('flex'), ...flex.toJson()},
        'off': [for (final o in off) o.toJson()],
        'ramOff': ramOff,
        'ramMade': ramMade,
        'ramNext': ramNext,
        'ramKids': ramKids.isEmpty ? null : ramKids,
        'ramAfter': ramAfter == null ? null : {'pick': ramAfter, 'cal': ramAfterCal},
        'ramAdj': {'shift': {for (final k in ramAdj.shift) k: 1}, 'eid': ramAdj.eid},
        'pray': {
          ...sub('pray')..removeWhere((k, _) => const ['pick', 'asr', 'rem', 'adj', 'suhoor'].contains(k)),
          if (prayPick != null) 'pick': prayPick,
          if (prayAsr != null) 'asr': prayAsr,
          if (prayRem.isNotEmpty) 'rem': prayRem,
          if (prayAdj.isNotEmpty) 'adj': prayAdj,
          if (suhoorRem) 'suhoor': true,
        },
        'unwell': unwell,
        'unlocked': {for (final e in unlocked.entries) '${e.key}': e.value},
        'startedAt': startedAt,
        'hints': hintsOn == null ? null : {'on': hintsOn, 'done': hintsDone, 'at': hintsAt, if (glowSeen) 'glow': true},
        'prefs': {...p, 'haptics': haptics, if (!sounds) 'sounds': false, if (!aboutLock) 'aboutLock': false, if (!liveOn) 'live': false, if (health.values.any((v) => v)) 'health': {for (final e in health.entries) if (e.value) e.key: true}, 'showElapsed': showElapsed, if (usualStart != null) 'usualStart': usualStart, if (d3 == Device.lowRam) 'd3': d3, if (saveAsk != null) 'saveAsk': saveAsk},
        'mod': mod,
        'del': del,
        'cloudUid': cloudUid,
        'name': name,
        'avatar': avatar,
        'impTip': impTip,
      },
    };
  }

  // ---------- what Today reads (the web app's helpers of the same names) ----------
  bool get care => careOn(profile);
  List<Fast> get streakFasts => fasts.where((f) => f.plan != 'ramadan').toList();
  // ----- the offer to sign in and back up (0.176.0) -----
  /// Whether the end of fast [f] makes the offer: only signed out (轻伴 too since 0.271.0, when it stopped asking for a
  /// sign-in first), never once its ✕ was tapped; the first time on a fast that reached its goal, once more on any fast that
  /// ends a week or more after that, then never again (sign-in stays in Me).
  bool saveAskDue(Fast f, int t) {
    if (cloud.signedIn || f.plan == 'ramadan') return false;
    final a = saveAsk;
    if (a?['off'] == true) return false;
    final n = (a?['n'] as num?)?.toInt() ?? 0;
    if (n == 0) return isDone(f);
    return n == 1 && t - ((a?['at'] as num?)?.toInt() ?? 0) >= 7 * D;
  }

  /// How many times the offer has been made (0, 1 or 2).
  int get saveAskN => (saveAsk?['n'] as num?)?.toInt() ?? 0;

  /// The offer was made at the end of fast [f].
  void saveAskMade(Fast f, int t) {
    final a = saveAsk ?? const <String, dynamic>{}, n = (a['n'] as num?)?.toInt() ?? 0;
    saveAsk = {...a, 'n': n + 1, if (n == 0) 'at': t, 'fid': f.id};
    save(quiet: true);
  }

  /// Whether "Your last fast" still shows the offer for [f]: the fast it was last made on, while signed out and not
  /// closed.
  bool saveAskOn(Fast f) => !cloud.signedIn && saveAsk != null && saveAsk!['off'] != true && saveAsk!['fid'] == f.id;

  /// Its ✕: the offer goes for good.
  void saveAskOff() {
    saveAsk = {...?saveAsk, 'off': true};
    save(quiet: true);
  }

  Fast? get lastFast {
    Fast? b;
    for (final f in fasts) {
      if (b == null || (f.end ?? 0) > (b.end ?? 0)) b = f;
    }
    return b;
  }

  static double eatH(Fast f) => f.goalH >= 24 ? 12 : (24 - f.goalH).clamp(1, 24).toDouble();

  /// Hours from the end of [f] to the planned start of the next fast. With a usual start time from setup or Me
  /// (Tengbo, 2026-12-11: base it on "when they set up, when do they usually stop eating") it is the first such time at
  /// least [eatMin] hours after the fast ended; without one, or after a Ramadan or sunna fast, the plan's own window.
  double eatFor(Fast f) {
    final us = usualStart, end = f.end;
    if (us == null || end == null || f.plan == 'ramadan' || f.plan == 'sunna') return eatH(f);
    final parts = us.split(':'), hh = int.tryParse(parts[0]), mm = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    if (hh == null) return eatH(f);
    final e = DateTime.fromMillisecondsSinceEpoch(end);
    for (var d = 0; d < 3; d++) {
      final at = DateTime(e.year, e.month, e.day + d, hh, mm).millisecondsSinceEpoch;
      if (at >= end + (eatMin * H).round()) return (at - end) / H;
    }
    return eatH(f);
  }

  /// A fast that ends close to the usual start leaves at least this long to eat: the planned start moves to the next day.
  static const eatMin = 2.0;

  /// When the next fast is planned to start: the usual start time after the last fast (see [eatFor]), else the end of its eating window. Null with no fast yet or one running.
  int? nextPlanned() {
    final le = lastFast;
    if (cur != null || le == null || !le.ended) return null;
    return le.end! + (eatFor(le) * H).round();
  }

  /// The planned start when it has passed and nothing was started (Tengbo, 2026-12-11: testers "forgot to go back to
  /// the app and to start fasting"): Today then offers to count the fast from it. Only while the fast it would have been is
  /// still short of its goal, and only for an everyday plan (a 24 or 36 hour fast keeps its own checks).
  int? missedStart(int now) {
    final a = nextPlanned();
    final p = plan;
    if (a == null || p.longGoal || planId == 'ramadan') return null;
    if (now <= a || now >= a + (p.fast * H).round()) return null;
    return a;
  }

  /// Days that keep the streak without a fast or a cheat day: a break's days and birthdays.
  List<String> bdays(int now) => bdayKeys(bday, bdayAt, now);
  /// Ramadan's days hold the regular streak too (it pauses, never breaks: core/ramadan.dart ramadanHold).
  List<String> freeKeys(int now) => [...offKeys(off), ...bdays(now), ...ramadanHold([for (final f in fasts) if (f.plan == 'ramadan' && f.end != null) f.end!], now, ramAdj)];
  bool birthday(int now) => bdays(now).contains(dayKey(now));

  /// Age now: from the birthday when there is one, else from About you's age (it goes up once a year).
  /// A weight added later in Me carries no age (0.261.0), so then there is none until a birthday is given.
  int? ageNow(DateTime now) => bday != null ? ageOn(bday!, now) : (body?['age'] == null ? null : bodyAge(body!, now));

  /// Gives the birthday once (setup or Me); from then on it is not changed in the app.
  void setBirthday(DateTime d) => set(() {
    bday = '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
    bdayAt ??= Now.ms();
  });
  int curStreak(int now) => streak(streakFasts, [...flex.used, ...freeKeys(now)], now);
  PlanState pst(String id) => planStatus(id, profile, fasts);
  bool planOk(String id) => pst(id).st == 'ok' || pst(id).st == 'soft';
  bool planEarned(String id) => pst(id).st == 'ok';
  /// How far Custom goes now (to 72 hours once earned, shorter while resting: customRange in core/fasts.dart).
  int cMax([int? now]) => customMaxNow(profile, fasts, now ?? Now.ms(), unwell: unwell);
  ({int max, int until}) cRange([int? now]) => customRange(profile, fasts, now ?? Now.ms(), unwell: unwell);
  /// The Custom wheel's top (72 but in Care mode) and why an hour above cMax is greyed (customLock, 0.273.0).
  int cTop() => customWheelTop(profile, fasts);
  ({String k, int until})? cLock(int h, [int? now]) => customLock(profile, fasts, now ?? Now.ms(), h, unwell: unwell);

  /// A running fast whose custom goal has been raised past its check (24 hours, or over 36) waits for that check before
  /// the new goal counts (setCustom); the plan sheet then offers it.
  bool customWaits() {
    final c = cur;
    return c != null && planId == 'custom' && longTier(customH) > longTier(c.goalH);
  }
  LongResult longSt(int k, int now) {
    checkUnlocks(now);
    return longStatus(k, profile, LongState(fasts: fasts, unwell: unwell, unlocked: unlocked), now);
  }

  TimeOff? offNow(int now) => offActive(off, now);
  bool cheatToday(int now) => flex.used.contains(dayKey(now));

  /// A cheat day is on now, so no fast may start (Tengbo, 2026-12-17: "我刚才用了弹性日 怎么还能断食呢 … 用了就不应该再断食了"):
  /// today's cheat day until its end ([cheatSpan]'s b, when fasting starts again; the whole day without one), and
  /// one set for tomorrow from the moment it is used (Tengbo, 2026-12-17: "我用了之后 开始断食的这个键 就应该不能被按了"),
  /// not only from tonight's planned start. To fast anyway, the cheat day is taken back first.
  bool cheatNow(int now) {
    if (cur != null) return false;
    final k = dayKey(now);
    if (flex.used.contains(k)) {
      final sp = cheatSpan(k);
      return sp == null || now < sp.b;
    }
    return flex.used.contains(addDays(k, 1));
  }

  /// A cheat day set ahead for tomorrow (the app's own rule, see [flexAheadBlock]).
  bool cheatTomorrow(int now) => flex.used.contains(addDays(dayKey(now), 1));
  /// The cheat day on [k] the way people think of it (Tengbo, 2026-12-01: "from 8 tonight to 8 tomorrow night"): the
  /// 24 hours from [a], the planned start of the fast it skips (the end of the last eating window), to [b], the same
  /// clock time a day later, when fasting starts again. Null when no planned fast leads into that day (no fast
  /// yet, an older last fast, or a fast running), and the cheat day is then just that calendar day.
  ({int a, int b})? cheatSpan(String k) {
    final le = lastFast;
    if (le?.end == null || cur != null) return null;
    final a = le!.end! + (eatFor(le) * H).round();
    if (dayKey(a + (plan.fast * H).round()) != k) return null;
    final d = DateTime.fromMillisecondsSinceEpoch(a);
    return (a: a, b: DateTime(d.year, d.month, d.day + 1, d.hour, d.minute).millisecondsSinceEpoch);
  }

  String cheatAheadBlock(int now) => flexAheadBlock(flex: flex, fasts: fasts, off: off, free: bdays(now + D), now: now);

  void checkUnlocks(int now) {
    for (final k in [24, 36]) {
      final r = longStatus(k, profile, LongState(fasts: fasts, unwell: unwell, unlocked: unlocked), now);
      if ((r.st == 'ok' || r.st == 'wait' || r.st == 'paused') && unlocked[k] == null) {
        unlocked[k] = now;
        save(quiet: true);
      }
    }
  }

  void flexTick(int now) {
    final f = flexRefill(flex, startedAt ?? now, now);
    flex = Flex(bank: f.bank, mon: f.mon, used: flex.used, on: flex.on, back: flex.back);
  }

  /// The day the next cheat day arrives (a Monday), for the cheat day sheets.
  String flexNextKey(int now) {
    flexTick(now);
    return flexNext(flex, startedAt ?? now, now);
  }

  /// If the chosen plan isn't open (any more), fall back to the longest earned everyday plan (the web app's normalisePlan).
  void normalisePlan() {
    if (planId == 'ramadan') return;
    if (customH > cMax()) {
      final was = customH;
      customH = cMax();
      final c = cur;
      if (c != null && c.planId == 'custom' && c.goalH > customH) c.goalH = customH.toDouble();
      // a long custom goal that must rest goes back to the everyday plan, as a 24 h or 36 h one keeps its own rest
      if (c == null && planId == 'custom' && was >= 24) {
        planId = ['20', '18', '16', '13'].firstWhere(planEarned, orElse: () => '13');
        return;
      }
    }
    if (planOk(planId)) return;
    planId = ['20', '18', '16', '13'].firstWhere(planEarned, orElse: () => '13');
  }

  // ---------- changes ----------
  void start(Plan p, int now) {
    cur = CurFast(start: now, goalH: p.fast.toDouble(), planId: p.id);
    friends.onceDone();
    // 轻伴's anonymous counts (state/stats.dart): only the first and second fast, never hours
    if (fasts.isEmpty) Stats.log('fast_start_first', plan: p.id);
    if (fasts.length == 1) Stats.log('fast_start_second', plan: p.id);
    if (liveOn) Stats.daily('live_on');
    save();
  }

  /// Ends the running fast. Under 10 minutes it is not kept and null comes back.
  Fast? end(int now) {
    final c = cur;
    if (c == null) return null;
    cur = null;
    if ((now - c.start) / H < 1 / 6) {
      save();
      return null;
    }
    final f = Fast(id: 'f$now', start: c.start, end: now, goalH: c.goalH, plan: c.planId);
    fasts = [...fasts, f];
    final how = isDone(f) ? 'goal' : 'early';
    if (fasts.length == 1) Stats.log('fast_end_first', plan: c.planId, d: how);
    Stats.log('fast_end', plan: c.planId, d: how);
    // a cheat day on a day that reached its goal after all was not needed, so it goes back to the bank
    final k = dayKey(now);
    if (isDone(f) && flex.used.contains(k)) {
      flex.used = flex.used.where((x) => x != k).toList();
      flex.back[k] = Now.ms();
      flex.bank = ((flex.bank ?? 0) + 1).clamp(0, flexCap);
    }
    save();
    checkUnlocks(now);
    return f;
  }

  void choosePlan(String id, int now) {
    final p = planById(id, customH);
    planId = id;
    friends.onceDone();
    final c = cur;
    if (c != null) {
      c.planId = id;
      c.goalH = p.fast.toDouble();
      c.reached = (now - c.start) / H >= p.fast;
    }
    save();
  }

  void setCustom(int h, int now) {
    customH = h.clamp(customMin, cMax(now));
    // raised past its check during a fast: the new goal waits for the check (customWaits)
    if (customWaits()) {
      planId = 'custom';
      save();
      return;
    }
    choosePlan('custom', now);
  }

  /// "When did you start?" Returns an error message key, or null when saved.
  String? editStart(int s, int now) {
    final c = cur;
    if (c == null) return null;
    s = s > now ? now : s;
    if (now - s > 72 * H) return 'old';
    if (fasts.any((f) => f.ended && s < f.end! && now > f.start)) return 'clash';
    c.start = s;
    c.reached = (now - s) / H >= c.goalH;
    save();
    return null;
  }

  /// Save a fast from Days' Edit fast or Add a fast (the web app's fastSave). [id] null adds a new one.
  /// Returns an error key ('order', 'long', 'goal', 'clash') or null when saved.
  String? saveFast(String? id, int s, int e, int goal, String? feel, int now, {bool keepFeel = false}) {
    s = math.min(s, now);
    e = math.min(e, now); // the wheels never offer a later time; a save tapped mid-glide keeps now
    if (e <= s) return 'order';
    if (e - s > 72 * H) return 'long';
    if (goal < 1 || goal > 36) return 'goal';
    if (fasts.any((f) => f.id != id && f.ended && s < f.end! && e > f.start)) return 'clash';
    if (cur != null && e > cur!.start) return 'clash';
    if (id != null) {
      fasts = [
        for (final f in fasts)
          f.id == id ? Fast(id: f.id, start: s, end: e, goalH: goal.toDouble(), plan: f.plan, feel: keepFeel ? f.feel : feel, more: f.more) : f,
      ];
    } else {
      fasts = [...fasts, Fast(id: 'f$now', start: s, end: e, goalH: goal.toDouble(), plan: goal >= 24 ? '$goal' : (goal == 16 ? '16' : 'custom'), feel: feel)];
    }
    save();
    return null;
  }

  /// Fasts brought in from another app (lib/core/import.dart decided which). The Days line about importing goes for good.
  void addImported(List<Fast> add, int now) {
    fasts = [...fasts, ...add];
    impTip = 'off';
    save();
    checkUnlocks(now);
  }

  /// Days' "Used another app? Bring your past fasts." line (the web app's impTipOn): until an import, a close, 14 days after it
  /// first showed, or more than 5 finished fasts.
  bool impTipOn(int now) {
    // the China edition has no Import: no app sold in mainland China exports its fasts (checked 2026-12-06)
    if (isChina || impTip == 'off' || finished(fasts).length > 5) return false;
    if (impTip == null) {
      impTip = now;
      save(quiet: true);
    }
    if (now - (impTip as int) > 14 * D) {
      impTip = 'off';
      save(quiet: true);
      return false;
    }
    return true;
  }

  void deleteFast(String id) {
    fasts = fasts.where((f) => f.id != id).toList();
    if (id.isNotEmpty && !del.contains(id)) del = [...del, id];
    save();
  }

  void setFeel(String id, String? feel) {
    fasts = [for (final f in fasts) f.id == id ? f.withFeel(feel) : f];
    save();
  }

  void useCheat(String k) {
    Stats.log('cheat_day');
    flex.used = [...flex.used, k];
    flex.on[k] = Now.ms();
    flex.bank = (flex.bank ?? 0) - 1;
    save();
  }

  void undoCheat(String k) {
    flex.used = flex.used.where((x) => x != k).toList();
    // remembered with its time, so the backup's older copy (which still lists the day) cannot bring it back
    flex.back[k] = Now.ms();
    flex.bank = ((flex.bank ?? 0) + 1).clamp(0, flexCap);
    save();
  }

  void toggleElapsed() {
    showElapsed = !showElapsed;
    save();
  }

  void setHaptics(bool on) {
    haptics = on;
    Haptics.enabled = on;
    save();
  }

  void setSounds(bool on) {
    sounds = on;
    Sounds.enabled = on;
    save();
  }

  void setLang(String? l) {
    lang = l;
    save();
  }

  void setPlace(Place p) {
    place = p;
    save();
  }

  /// Setup's Open Bluemoon (the web app's obFinish): keeps the answers and opens Today.
  void finishSetup({
    required List<String> why,
    required bool fastedBefore,
    required List<String> safe,
    required String? plan,
    required int customH,
    required String? start,
    Map<String, dynamic>? body,
    String? bday,
  }) {
    final keys = safe.where((x) => x != 'none').toList(), risky = keys.isNotEmpty;
    this.why = [...why];
    ramOn = why.contains('ramadan');
    careKeys = keys;
    profile = Profile(fastedBefore: fastedBefore, safety: risky);
    if (risky) this.customH = math.min(this.customH, 16);
    // Care mode lowers the plan to 13:11, but a Custom plan stays (capped at 16 h): never push past the person's own choice
    planId = risky && plan != 'custom' ? '13' : (plan ?? (fastedBefore ? '16' : '13'));
    if (start != null) usualStart = start;
    if (planId == 'custom') this.customH = risky ? math.min(customH, 16) : customH;
    this.body = risky ? null : body;
    onboarded = true;
    Stats.log('setup_done', plan: planId);
    if (risky) Stats.log('care_on');
    final now = Now.ms();
    if (bday != null) {
      this.bday = bday;
      bdayAt = now;
    }
    startedAt ??= now;
    flex = Flex(bank: flex.bank, mon: flex.mon ?? mondayOf(startedAt!), used: flex.used, on: flex.on, back: flex.back);
    save();
  }

  /// For testers: open setup again (the answers are asked again; fasts stay).
  void redoSetup() {
    onboarded = false;
    save();
  }

  void setFastedBefore(bool on) {
    profile = Profile(fastedBefore: on, safety: profile.safety);
    normalisePlan();
    save();
  }

  // ---------- Me ----------
  void set(void Function() f) {
    f();
    save();
  }

  // ---------- her weight on Days (轻伴, 0.317.0) ----------
  /// The weights she has kept, oldest first: the starting point, every one she recorded on Days (one a day, the day's
  /// last), and the weight of About you when that is newer. Kept with About you ([body]), so it is backed up and removed
  /// with it, and like every weight it is never shared. The card on Days is not behind About you's lock (Tengbo,
  /// 2026-12-26: "那算了 还是不锁了").
  List<({int t, double kg, bool first})> get weights {
    final b = body, kg = (b?['kg'] as num?)?.toDouble();
    if (b == null || kg == null) return const [];
    final at = (b['at'] as num?)?.toInt() ?? 0, out = <({int t, double kg, bool first})>[(t: at, kg: (b['start'] as num?)?.toDouble() ?? kg, first: true)];
    for (final e in (b['log'] as List? ?? const [])) {
      if (e is Map && e['t'] is num && e['kg'] is num) out.add((t: (e['t'] as num).toInt(), kg: (e['kg'] as num).toDouble(), first: false));
    }
    final kgAt = (b['kgAt'] as num?)?.toInt() ?? at;
    if (kgAt > out.last.t && (out.last.kg - kg).abs() > .004) out.add((t: kgAt, kg: kg, first: false));
    return out;
  }

  /// Keeps today's weight (Days' scale): it becomes the weight of About you, and the day's entry in the list. Never in
  /// Care mode, which keeps no weight, and only for someone who gave a weight before.
  void logWeight(double kg, int now) {
    if (body == null || body!['kg'] == null || care) return;
    final b = {...body!}..remove('src');
    final v = (kg * 100).round() / 100, day = dayKey(now);
    final log = [
      for (final e in (b['log'] as List? ?? const []))
        if (e is Map && e['t'] is num && dayKey((e['t'] as num).toInt()) != day) {'t': e['t'], 'kg': e['kg']},
      {'t': now, 'kg': v},
    ];
    set(() => body = {...b, 'start': b['start'] ?? b['kg'], 'kg': v, 'kgAt': now, 'log': log.length > 400 ? log.sublist(log.length - 400) : log});
  }

  /// Time off: travel (1 to 14 days) or unwell (two weeks, and long fasts pause).
  void startOff(String kind, int days, int now) {
    if (offNow(now) != null) return;
    off = [...off, TimeOff(id: 'o$now', kind: kind, start: now, days: days.clamp(1, offMax))];
    if (kind == 'unwell') {
      unwell = now;
      if (planId == '24' || planId == '36') planId = profile.safety || !profile.fastedBefore ? '13' : '16';
    }
    save();
  }

  void endOff(int now) {
    final o = offNow(now);
    if (o == null) return;
    off = [for (final x in off) x.id == o.id ? TimeOff(id: x.id, kind: x.kind, start: x.start, days: x.days, endedAt: now) : x];
    save();
  }

  // Care mode (the web app's careApply, careAdd, careDrop, careUndoGo, careTick)
  void careApply() {
    if (!profile.safety) return;
    if (customH > 16) customH = 16;
    if (planId == '24' || planId == '36' || planId == 'ramadan') planId = '13';
    normalisePlan();
  }

  /// The 14-day wait is over: the answers it was for go.
  void careTick(int now) {
    final w = careOff;
    if (w == null || w['keys'] == null || now < (w['start'] as num) + careWait) return;
    careOff = null;
    careDrop([for (final k in w['keys'] as List) k as String], now);
  }

  Map<String, dynamic>? careUndoOpen(int now) {
    final u = careUndo;
    return u != null && careKeys.contains(u['k']) && now < (u['at'] as num) + careUndoMs ? u : null;
  }

  void careAdd(String k, int now) {
    if (careKeys.contains(k)) return;
    careUndo = {'k': k, 'at': now, 'prev': {'planId': planId, 'customH': customH}};
    if (careKeys.isEmpty) Stats.log('care_on');
    careKeys = [...careKeys, k];
    profile = Profile(fastedBefore: profile.fastedBefore, safety: true);
    careApply();
    save();
  }

  void careDrop(List<String> keys, int now) {
    careKeys = careKeys.where((k) => !keys.contains(k)).toList();
    careOff = null;
    if (careUndo != null && keys.contains(careUndo!['k'])) careUndo = null;
    if (careKeys.isNotEmpty) {
      careApply();
    } else {
      // Care mode ends: long fasts start again from zero (the first-timer ladder)
      profile = const Profile(fastedBefore: false, safety: false);
      unlocked = {};
      flex = Flex(bank: flex.bank, mon: mondayOf(now), used: flex.used, on: flex.on, back: flex.back);
    }
    save();
  }

  void careUndoGo(int now) {
    final u = careUndoOpen(now);
    if (u == null) return;
    final k = u['k'] as String;
    careKeys = careKeys.where((x) => x != k).toList();
    careUndo = null;
    final w = careOff;
    if (w != null) {
      final ks = [for (final x in (w['keys'] as List? ?? const [])) if (x != k) x as String];
      careOff = ks.isEmpty ? null : {...w, 'keys': ks};
    }
    profile = Profile(fastedBefore: profile.fastedBefore, safety: careKeys.isNotEmpty);
    final prev = (u['prev'] as Map?) ?? const {};
    if (prev['planId'] is String) planId = prev['planId'] as String;
    if (prev['customH'] is num) customH = (prev['customH'] as num).toInt();
    if (profile.safety) careApply();
    normalisePlan();
    save();
  }

  void careWaitStart(String k, int now) {
    final keys = [for (final x in (careOff?['keys'] as List? ?? const [])) if (x != k) x as String, k];
    careOff = {'keys': keys, 'start': now};
    save();
  }

  /// Erase everything: back to a fresh phone, and setup opens again.
  Future<void> erase() async {
    await _prefs?.remove(_key);
    _raw = {};
    mod = 0;
    del = [];
    cloudUid = null;
    name = null;
    avatar = null;
    lang = null;
    profile = const Profile();
    planId = '16';
    customH = 16;
    place = Place.zoneOnly;
    cur = null;
    fasts = [];
    flex = Flex(bank: 1);
    off = [];
    ramOff = [];
    ramMade = {};
    ramNext = null;
    ramKids = [];
    ramParked = null;
    ramAfter = null;
    ramAfterCal = null;
    ramAdj = RamAdjust.none;
    prayPick = null;
    prayAsr = null;
    prayRem = [];
    prayAdj = {};
    suhoorRem = false;
    ramPreview = null;
    ramDemoTo = null;
    _prefs?.remove(ramDemoToKey);
    springPreview = null;
    festive = true;
    _prefs?.remove(springPreviewKey);
    _prefs?.remove(festiveOffKey);
    _prefs?.remove(wallHintKey);
    for (final k in FollowCn.keys) {
      _prefs?.remove(k);
    }
    _prefs?.remove(sexKey);
    sex = null;
    unwell = null;
    unlocked = {};
    startedAt = Now.ms();
    haptics = true;
    Haptics.enabled = true;
    sounds = true;
    Sounds.enabled = true;
    showElapsed = false;
    usualStart = null;
    onboarded = false;
    why = [];
    ramOn = false;
    careKeys = [];
    body = null;
    bday = null;
    bdayAt = null;
    health = {};
    careOff = null;
    careUndo = null;
    theme = 'auto';
    d3 = !Device.lowRam;
    saveAsk = null;
    impTip = null;
    notifyListeners();
  }
}

/// A {day: ms} map from saved JSON (cheat days set and taken back).
Map<String, int> _msMap(dynamic x) => x is Map ? {for (final e in x.entries) if (e.value is num) '${e.key}': (e.value as num).toInt()} : {};
