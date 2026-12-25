// Friends: the pure rules, a port of the web app's js/friends.js. What a phone publishes about the day, what the words and
// discs for a friend's row are, and how invite codes work. test/friends_test.dart checks them against the web app's own
// answers (test/fixtures/friends_cases.json, made by tool/friends_cases.js). The guardrails (AGENTS.md): solo fasting stays
// the main experience, nothing about the body is ever shared, and nothing pushes past a person's own plan.
import 'dart:convert';
import 'dart:math' as math;

import 'dates.dart';
import 'days.dart';
import 'fasts.dart';
import 'plans.dart';

// Friends is free: one group of up to 4 people (Tengbo, 2026-12-19: "for the free versions, the friends feature were
// limited to one group with 4 people only"; 6 from 0.272.0, Tengbo 2026-12-17). With the paid membership later: up to
// 3 groups of 10. Nothing in the app mentions a paid tier yet. People who were in more or bigger groups before 0.272.0 keep them, so skies still draw up to [frSkySeats].
const frMaxMembers = 4, frMaxGroups = 1, frSkySeats = 10, frNameMax = 24, frGroupNameMax = 32, frInviteDays = 7;
const frPollMs = 60000;

/// The sky pictures friends can pick (the Eclipse unlock and photos are never shared).
const frAvatars = ['crescent', 'full', 'sunrise', 'star', 'stars', 'lantern', 'tea', 'drop'];
final _codeRe = RegExp(r'^[2-9A-HJKMNP-Z]{8}$');

/// Care mode people can use Friends (no ranking, no streak), except anyone who answered the eating-disorder question.
bool frAvailable(List<String> careKeys) => !careKeys.contains('ed');

/// The last seven days, oldest first, today last.
List<String> weekDays(String today) => [for (var i = 6; i >= 0; i--) addDays(today, -i)];

const _words = {
  'fasting': ['Fasting', '断食中'],
  'reached': ['Reached goal', '达成目标'],
  'still': ['Still fasting', '仍在断食'],
  'finished': ['Finished', '已完成'],
  'fasted': ['Fasted', '已断食'],
  'resting': ['Resting', '休息中'],
  'none': ['Not fasting', '没有断食'],
};
String frWord(String? status, bool zh) => (_words[status] ?? _words['none']!)[zh ? 1 : 0];
String _hoursText(num h) {
  final n = (h * 10).round() / 10;
  return n % 1 == 0 ? '${n.toInt()}' : '$n';
}

/// "16h" / "16小时"; nothing for resting, not fasting, or a sacred fast whose length stays private.
String frPlanLabel(num? goalHours, bool zh) => goalHours == null || !(goalHours > 0) ? '' : '${_hoursText(goalHours)}${zh ? '小时' : 'h'}';

/// The row's second line: "Fasting · 16h"; a status that carries no plan is just the word.
/// Past the goal the board says whether the fast still runs (0.131.0; Tengbo, 2 Dec 2026: a friend who goes on looked
/// exactly like one who ended hours ago): "Still fasting · 18h" while it runs, "Finished · 16h" once they held to end.
/// How far past the goal is never shown. An answer without that field (an older database) keeps "Reached goal".
String frRowText(Map row, bool zh) {
  final s = row['status'], still = s == 'reached' ? row['still_fasting'] : null;
  final w = frWord(still == true ? 'still' : still == false ? 'finished' : s as String?, zh);
  final shows = s == 'fasting' || s == 'reached' || s == 'fasted';
  final p = shows ? frPlanLabel(row['goal_hours'] as num?, zh) : '';
  return p.isNotEmpty ? '$w · $p' : w;
}

/// The crown: this person is past their own goal and the fast still runs. It comes off when they end the fast and comes
/// back when they reach the goal again (0.132.0; Tengbo, 2 Dec 2026; before that it stayed for the rest of the day). A
/// past day wears none. An older database, which cannot say whether the fast still runs, keeps it for a reached goal.
bool frCrown(Map? row) => row != null && row['status'] == 'reached' && row['still_fasting'] != false;

/// Days in a row, as the board gives them (0.132.0; Tengbo, 2 Dec 2026): the person's own count by Today's rule, shown from
/// 2 on. The board sends 0 for a past day, with sharing off, for a count nobody refreshed since yesterday, and for anyone
/// in Care mode or Ramadan mode (their phone sends none). It is a mark by the name, never an order: rows stay as they joined.
int frStreak(Map? row) {
  final n = (row?['streak'] as num?)?.toInt() ?? 0;
  return n >= 2 ? n : 0;
}

/// "12 days in a row" / "连续 12 天".
String frStreakText(int n, bool zh) => zh ? '连续 $n 天' : '$n days in a row';

/// The row for a screen reader, which cannot see the crown or the spark: "Reached goal, Still fasting · 18h, 12 days in a row".
String frSaid(Map row, bool zh) {
  final t = frRowText(row, zh), r = frWord('reached', zh), n = frStreak(row), sep = zh ? '，' : ', ';
  return '${frCrown(row) && !t.startsWith(r) ? '$r$sep' : ''}$t${n > 0 ? '$sep${frStreakText(n, zh)}' : ''}';
}

/// How many fasts are running now: everyone before their goal, and those past it who have not ended.
int frFastingNow(List<Map> rows) => rows.where((r) => r['status'] == 'fasting' || (r['status'] == 'reached' && r['still_fasting'] != false)).length;

/// How many are fasting, reached, fasted, resting, none. Counts only, never a percentage or a ranking.
Map<String, int> frCounts(List<Map> rows) {
  final n = {'fasting': 0, 'reached': 0, 'fasted': 0, 'resting': 0, 'none': 0};
  for (final r in rows) {
    final s = r['status'];
    if (n.containsKey(s)) n[s as String] = n[s]! + 1;
  }
  return n;
}

/// "Today · 3 fasting · 1 reached goal · 1 resting".
/// In Ramadan mode ([ram], today) a Ramadan fast that reached sunset counts as "iftar done" (0.190.0).
String frSummary(List<Map> rows, String label, bool zh, {bool ram = false}) {
  final n = frCounts(rows), parts = [label];
  final iftar = ram ? rows.where((x) => x['status'] == 'reached' && frIsRam(x)).length : 0, reached = n['reached']! - iftar;
  if (n['fasting']! > 0) parts.add(zh ? '${n['fasting']} 人断食中' : '${n['fasting']} fasting');
  if (iftar > 0) parts.add(zh ? '$iftar 人已开斋' : '$iftar iftar done');
  if (reached > 0) parts.add(zh ? '$reached 人达成目标' : '$reached reached goal');
  if (n['fasted']! > 0) parts.add(zh ? '${n['fasted']} 人已断食' : '${n['fasted']} fasted');
  if (n['resting']! > 0) parts.add(zh ? '${n['resting']} 人休息' : '${n['resting']} resting');
  return parts.join(' · ');
}

/// The sky is lit (0.259.0, Tengbo picked "A + B", 2026-12-14): the whole group reached their own goals that day. Since
/// 0.266.1 that means everyone in the group who is not resting (time off, a cheat day, Ramadan's rest), and at least two
/// people: someone not fasting, or still on the way, keeps it as always (Tengbo, 2026-12-15: "Not everyone finished the
/// fast or started the fast. But the line still is on."). Nothing ever says who fell short: the sky is lit or it is as
/// always. Never a count of lit nights and never a ranking.
bool frSkyLit(List<Map>? rows) {
  if (rows == null) return false;
  final f = rows.where((r) => r['status'] != 'resting').toList();
  return f.length >= 2 && f.every((r) => r['status'] == 'reached' || (r['status'] == 'fasted' && r['goal_reached'] == true));
}

/// The words for a lit sky: Bluemoon "Sky lit tonight" / 今夜星空点亮, 轻伴 今夜同辉.
String frLitText(bool zh, {bool cn = false}) => cn ? '今夜同辉' : (zh ? '今夜星空点亮' : 'Sky lit tonight');

/// 轻伴's 「节后轻断季」: whether a person's 花灯 is lit (Tengbo, 2026-12-11: "如果已经断食完成并结束断食了 灯就要灭了").
/// Today it burns only while the fast runs, also past the goal (the crown's rule), and goes out once the fast is ended,
/// early or at the goal. A past day keeps a lamp lit for a fast that day, as Days does, since every fast there has ended.
bool frSpringLit(Map? row, {bool today = true}) {
  final s = row?['status'];
  return today ? s == 'fasting' || frCrown(row) : s == 'fasting' || s == 'reached' || s == 'fasted';
}

/// The day's line under the sky of 花灯, "今天 · 3 盏灯亮着 · 2 人休息", counting the lamps [frSpringLit] lights.
String frSpringSummary(List<Map> rows, String label, {bool today = true}) {
  final n = frCounts(rows), lit = rows.where((r) => frSpringLit(r, today: today)).length, parts = [label];
  if (lit > 0) parts.add('$lit 盏灯亮着');
  if (n['resting']! > 0) parts.add('${n['resting']} 人休息');
  return parts.join(' · ');
}

/// How a disc is drawn: wedge (counter-clockwise from 12, fill 0..1), full, rest (dashed ring) or empty.
/// Always measured against that person's own plan, always a sun, and it stops at full.
typedef FrDisc = ({String kind, double fill});
FrDisc frDisc(Map? row) {
  final s = row?['status'];
  if (s == 'reached') return (kind: 'full', fill: 1);
  if (s == 'fasting' || s == 'fasted') return (kind: 'wedge', fill: ((row!['progress'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0));
  if (s == 'resting') return (kind: 'rest', fill: 0);
  return (kind: 'empty', fill: 0);
}

// ---------- invite codes and links ----------
/// Spaces, dashes and case are ignored: "k7qm-4xd9" is "K7QM4XD9".
String normalizeCode(String? s) => (s ?? '').toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
bool validCode(String? s) => _codeRe.hasMatch(normalizeCode(s));
String formatCode(String? s) {
  final c = normalizeCode(s);
  return c.length == 8 ? '${c.substring(0, 4)} ${c.substring(4)}' : c;
}

/// The web app's own address (bluemoonfast.com since 0.130.5; the older workers.dev address still serves the same site):
/// an invite link opens it, or this app when it is installed.
const frBase = 'https://bluemoonfast.com/';
/// Where invite links point: a page that hands the invite on to the web app. A phone with the Bluemoon app opens the app
/// for it instead (Android App Links and iPhone Universal Links; the site's .well-known/ files say this app may).
const frJoinBase = '${frBase}join/';
const frHost = 'bluemoonfast.com';
/// Every address an invite link may come from: the site's own, its www, and the old workers.dev address that links shared
/// before 0.130.5 carry (AndroidManifest.xml and Runner.entitlements list the same hosts).
const frHosts = {frHost, 'www.bluemoonfast.com', 'lightly-fasting-app.tengbo-zhuang.workers.dev'};
String joinLink(String base, String code) => '${base.replaceAll(RegExp(r'[?#].*$'), '')}?join=${normalizeCode(code)}';
String codeFromSearch(String? search) {
  final m = RegExp(r'[?&]join=([^&#]*)').firstMatch(search ?? '');
  if (m == null) return '';
  String c;
  try {
    c = Uri.decodeComponent(m[1]!);
  } catch (_) {
    c = m[1]!;
  }
  c = normalizeCode(c);
  return validCode(c) ? c : '';
}

/// An invite link or a bare code, whatever a QR code or a paste holds.
String codeFromText(String? text) {
  final t = (text ?? '').trim(), i = t.indexOf('?');
  final c = i >= 0 ? codeFromSearch(t.substring(i)) : '';
  if (c.isNotEmpty) return c;
  return validCode(t) ? normalizeCode(t) : '';
}

// ---------- names ----------
String cleanName(String? s, [int max = frNameMax]) {
  final n = (s ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
  return n.length > max ? n.substring(0, max) : n;
}

bool validName(String? s, [int max = frNameMax]) {
  final n = cleanName(s, 9999);
  return n.isNotEmpty && n.length <= max;
}

// ---------- what this phone publishes ----------
/// state: 'fasting' while a fast runs, 'resting' during Time off or on a used cheat day, otherwise 'idle'.
/// Hours elapsed, start and end times and the reason for resting never leave the phone: the database keeps a start time only to
/// work out the disc, and the board never returns it.
Map<String, dynamic> liveState({required int? curStart, double? curGoal, String? curPlan, required List<String> flexUsed, required List<TimeOff> off, required int now}) {
  final today = dayKey(now);
  if (offActive(off, now) != null) return {'state': 'resting', 'startedAt': null, 'goalH': null, 'sacred': false};
  if (curStart != null) {
    return {'state': 'fasting', 'startedAt': DateTime.fromMillisecondsSinceEpoch(curStart, isUtc: true).toIso8601String(), 'goalH': curGoal, 'sacred': curPlan == 'ramadan'};
  }
  if (flexUsed.contains(today)) return {'state': 'resting', 'startedAt': null, 'goalH': null, 'sacred': false};
  return {'state': 'idle', 'startedAt': null, 'goalH': null, 'sacred': false};
}

/// The last seven local days, by the day a fast ENDED (like Days). A done fast is 'fast' with progress 1; a cheat day or Time off
/// is 'rest'; a fast that fell short is 'fast' with the share it reached; nothing is 'none'.
List<Map<String, dynamic>> dayRows({required List<Fast> fasts, required List<String> flexUsed, required List<TimeOff> off, required int now}) {
  final today = dayKey(now), fm = fastDays(fasts), offK = offKeys(off);
  return [
    for (final k in weekDays(today))
      () {
        final list = fm[k] ?? const <Fast>[];
        ({double p, Fast f})? best;
        for (final f in list) {
          var p = math.min(1.0, hours(f) / f.goalH);
          if (isDone(f)) p = 1;
          if (best == null || p > best.p) best = (p: p, f: f);
        }
        final done = list.any(isDone);
        final r = <String, dynamic>{'day': k, 'outcome': 'none', 'progress': 0, 'goal_hours': null, 'sacred': false};
        if (done) {
          r['outcome'] = 'fast';
          r['progress'] = 1;
          r['goal_hours'] = best!.f.goalH;
          r['sacred'] = best.f.plan == 'ramadan';
        } else if (flexUsed.contains(k) || offK.contains(k)) {
          r['outcome'] = 'rest';
        } else if (best != null) {
          r['outcome'] = 'fast';
          r['progress'] = (best.p * 1000).round() / 1000;
          r['goal_hours'] = best.f.goalH;
          r['sacred'] = best.f.plan == 'ramadan';
        }
        return r;
      }(),
  ];
}

/// The arguments of the publish_me function, exactly. [streak] is the person's own days in a row (Today's count), or 0
/// where the app keeps no streak (Care mode, Ramadan mode); left out, the database keeps what it has.
/// [kids] (0.190.0, Ramadan mode only): each child seat's nickname and today's word; left out, the database keeps what it has.
Map<String, dynamic> frPayload({required List<Fast> fasts, int? curStart, double? curGoal, String? curPlan, required List<String> flexUsed, required List<TimeOff> off, required int now, int? streak, List<Map<String, String>>? kids}) {
  final l = liveState(curStart: curStart, curGoal: curGoal, curPlan: curPlan, flexUsed: flexUsed, off: off, now: now);
  return {
    'p_state': l['state'],
    'p_started_at': l['startedAt'],
    'p_goal_hours': l['goalH'],
    'p_days': dayRows(fasts: fasts, flexUsed: flexUsed, off: off, now: now),
    'p_sacred': l['sacred'],
    'p_streak': ?streak?.clamp(0, 9999),
    'p_kids': ?kids,
  };
}

// ---------- Ramadan's family table (0.190.0; Tengbo picked "A · Lanterns", 2026-12-09) ----------
// In Ramadan mode a group's sky becomes a night of lanterns, one for each person, lit at that person's own iftar. Each
// person shows one word: Fasting, Iftar done or Resting today. Never a reason, never hours, never their iftar time (it
// would tell where they live): the board only says yes or no to "in the last two hours", which is when Cheer shows.

/// A Ramadan fast today on this row. An older database has no such field: a fast without hours is a Ramadan one.
bool frIsRam(Map row) {
  final r = row['ramadan'];
  if (r is bool) return r;
  final s = row['status'];
  return (s == 'fasting' || s == 'reached') && row['goal_hours'] == null;
}

/// The lantern is lit: their Ramadan fast reached iftar today (or an everyday fast its goal).
bool frLit(Map row) => row['status'] == 'reached';

/// The row's word in Ramadan mode.
String frRamWord(Map row, bool zh) {
  final s = row['status'];
  if (s == 'resting') return zh ? '今天休息' : 'Resting today';
  if (frIsRam(row)) return s == 'reached' ? (zh ? '已开斋' : 'Iftar done') : (zh ? '斋戒中' : 'Fasting');
  return frRowText(row, zh);
}

/// Cheer in Ramadan: only in a friend's last two hours before iftar (Varun's research, Tengbo's yes, 2026-12-09); an older
/// database that cannot say lets it through while they fast.
bool frRamCheerable(Map row) => row['status'] == 'fasting' && row['near_iftar'] != false;

/// A child's seat, as the board gives it: the nickname and today's word.
typedef FrKid = ({String name, String word});

List<FrKid> frKids(Map row) => [
  for (final k in (row['kids'] is List ? row['kids'] as List : const []))
    if (k is Map && k['n'] is String && const ['full', 'half', 'none'].contains(k['w'])) (name: k['n'] as String, word: k['w'] as String),
];

String frKidWord(String w, bool zh) => switch (w) {
  'full' => zh ? '整天' : 'Full day',
  'half' => zh ? '半天' : 'Half day',
  'none' => zh ? '今天不斋' : 'Not today',
  _ => zh ? '今天还没标记' : 'Not marked today',
};

bool frSame(Map? a, Map? b) => a != null && b != null && jsonEncode(a) == jsonEncode(b);

// ---------- fasting together (0.260.0) ----------
/// Fasting together is OFF (Tengbo, 2026-12-15: "let's drop the fast together right now, and don't include it in the
/// current version"). Off, no group loads or shows an ask, the pill and its sheets never open, a join kept on the phone is
/// forgotten and its notification is never planned. The code stays for later; tests turn it on to keep it working.
bool frTogetherOn = false;

/// The plans a group can be asked to do together: the everyday ones only, never 24 or 36 hours or a custom goal.
const togetherHours = [13, 16, 18, 20];

/// "16:8" for 16 hours (轻伴 writes 16+8, as everywhere).
String togetherPlan(num h) => ratio(h.round(), 24 - h.round());

/// The ask's first line on the sky: "Start together at 20:00" / "16:8 together today"; once you are in, "You're in · 20:00".
/// [time] is the start as this phone's own clock time.
String frAskTitle(Map ask, bool zh, {String time = ''}) {
  final plan = ask['kind'] == 'plan', what = plan ? togetherPlan(ask['goal_hours'] as num? ?? 16) : time;
  if (ask['mine'] == true) return zh ? '你已加入 · $what' : 'You’re in · $what';
  if (plan) return zh ? '今天一起 $what' : '$what together today';
  return zh ? '$what 一起开始' : 'Start together at $what';
}

/// Its second line: who asked and how many are in. Names of people, never anything about their fasts.
String frAskSub(Map ask, bool zh) {
  final n = (ask['people'] as List?)?.length ?? 0, from = ask['from_me'] == true ? (zh ? '你' : 'You') : '${ask['from_name'] ?? ''}';
  return zh ? '$from发起 · $n 人已加入' : '$from asked · $n ${n == 1 ? 'is' : 'are'} in';
}

/// Whether an ask still shows: a plan through its day, a start time until two hours after it.
bool frAskLive(Map? ask, int now) {
  if (ask == null) return false;
  if (ask['kind'] != 'time') return true;
  final at = DateTime.tryParse('${ask['start_at']}')?.millisecondsSinceEpoch;
  return at != null && now < at + 2 * 3600000;
}

// ---------- errors from the database ----------
const _errors = {
  'no_profile': ['Choose a name first.', '先起个名字。'],
  'no_invite': ['Ask the owner for a new invite.', '请向群主要一个新的邀请。'],
  'group_cap': ['You’re in a group already. Leave it to join another.', '你已经在一个小组里了。退出后才能加入新的。'],
  'not_member': ['You’re not in this group any more.', '你已经不在这个小组里了。'],
  'not_owner': ['Only the owner can do that.', '只有群主可以这样做。'],
  'not_cheerable': ['Cheer someone who is fasting.', '给正在断食的人加油。'],
  'invalid': ['This invite isn’t valid any more. Ask for a new one.', '这个邀请已失效，请向对方要一个新的。'],
  'full': ['This group is full. A group has up to 4 people.', '这个小组已满员。每个小组最多 4 人。'],
  'cap': ['You’re in a group already. Leave it to join another.', '你已经在一个小组里了。退出后才能加入新的。'],
  'too_many': ['Too many tries. Try again in an hour.', '尝试次数太多，请一小时后再试。'],
  'patted': ['You poked them this week already.', '这周已经拍过了。'],
  'not_pattable': ['They’re fasting or resting now.', '对方现在在断食或休息。'],
  'taken': ['Your group already has one for today.', '今天小组已经发起过一起断食了。'],
  'gone': ['That one is over.', '这个邀请已经结束了。'],
  'not_ready': ['Not ready yet. Try again later.', '暂时还不能用，稍后再试。'],
  'offline': ['Offline. Showing the last update.', '已离线，显示的是上次更新。'],
  'failed': ['Couldn’t load. Try again in a moment.', '加载失败，请稍后再试。'],
};

/// A database error message is one of these keys; anything else is "failed" (the cloud layer says "offline" for no answer).
String frErrorKey(Object? e) {
  if (e == null) return 'failed';
  final m = '$e';
  return _errors.containsKey(m) ? m : 'failed';
}

String frErrorText(String key, bool zh) => (_errors[key] ?? _errors['failed']!)[zh ? 1 : 0];

// ---------- 拍一拍 (0.262.0) ----------
/// "Maya nudged you 👋" on your own row; two names "Maya and Arjun", more "Maya and 2 others".
String frPattedBy(List<String> who, bool zh) {
  if (who.isEmpty) return '';
  final n = who.length == 1 ? who.first : who.length == 2 ? (zh ? '${who[0]}和${who[1]}' : '${who[0]} and ${who[1]}') : (zh ? '${who[0]}等 ${who.length} 人' : '${who[0]} and ${who.length - 1} others');
  return zh ? '$n 拍了拍你 👋' : '$n poked you 👋';
}
