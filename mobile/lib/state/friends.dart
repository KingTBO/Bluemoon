// Friends: the groups, boards and what this phone shares, a port of the web app's js/friends-ui.js (its st, view, refresh,
// loadBoard, publish and actions). The rules are in lib/core/friends.dart, the database in supabase/friends.sql.
// Friends keeps its own small copy on the phone (lightly:friends), apart from the app's state: it stays out of the backup and
// the export file. Only Friends needs an account; nothing about it ever appears on Today, Days or Me.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../brand/brand.g.dart';
import '../cloud/cloud.dart';
import '../core/core.dart';
import '../core/friends.dart';
import '../core/edition.dart';
import '../core/solar_terms.dart';
import '../core/zodiac.dart';
import '../screens/friends_cheer.dart' show FrFx, FrFly;
import 'ram.dart';
import 'store.dart';
import 'stats.dart';
import '../core/now.dart';

typedef FrRow = Map<String, dynamic>;

/// A group's week: the seven days, oldest first, and each day's board (null until read).
class FrWeek {
  List<String> days;
  String today;
  List<List<FrRow>?> b;
  int day = 6;
  String err = '';

  /// Today's cheers in the group, oldest first ({from_user, to_user, at}); null until read, or when the database is older
  /// than 0.144.0 (then only the count in your own row shows). Not kept on the phone.
  List<FrRow>? ch;
  FrWeek(this.today, [List<List<FrRow>?>? b]) : days = weekDays(today), b = b ?? List.filled(7, null);
  Map<String, dynamic> toJson() => {'today': today, 'days': days, 'b': b};
  static FrWeek? fromJson(Object? j) {
    if (j is! Map || j['today'] is! String) return null;
    final raw = (j['b'] as List?) ?? const [];
    return FrWeek(j['today'] as String, [for (var i = 0; i < 7; i++) i < raw.length && raw[i] is List ? [for (final r in raw[i] as List) (r as Map).cast<String, dynamic>()] : null]);
  }
}

/// The open group.
class FrView {
  final String id;
  String name, role;
  int n;
  FrWeek wk;
  bool busy = false, invBusy = false;
  String? sel, sign;
  String look = 'auto'; // the sky: auto (the 14-second fade), art, lines
  final List<String> order = []; // the people in the order they joined, kept steady from day to day
  FrRow? inv;

  /// Today's ask to fast together (0.260.0), or null; [askOff] when the database cannot say yet (group_fasts.sql not run).
  FrRow? ask;
  bool askOff = false;

  /// 拍一拍 (0.262.0): who you may nudge now (can), who you nudged this week (done), who nudged you (to_me, names), and
  /// whether you turned nudges off; null when the database cannot say yet (group_pats.sql not run).
  FrRow? pats;
  FrView({required this.id, required this.name, required this.role, required this.n, required this.wk});
}

class Friends extends ChangeNotifier {
  final Store s;
  Friends(this.s);

  static const _k = 'lightly:friends';
  static int Function() clock = () => Now.ms();

  List<FrRow> groups = [];
  FrRow? profile; // {display_name, avatar}: the name for groups, never taken from the email address
  int at = 0; // when the groups were last read
  String err = '';
  String joinCode = '';
  String uid = '';
  Map<String, FrWeek> wk = {}; // today's board of each group, so the cards draw at once
  int tip = 0; // the one-time "More groups" tip was shown
  bool tipOn = false;

  /// The newest cheer to you that has flown in, per group (milliseconds), so a cheer flies to your star once.
  Map<String, int> seen = {};

  /// The day each group's lit sky was last shown with its moment (group id to day), so the moment comes once.
  Map<String, String> litSeen = {};

  /// The shooting stars waiting for the sky.
  final fx = FrFx();

  FrView? view;
  bool loading = false;
  ({Map<String, dynamic>? last, int at, bool busy}) _pub = (last: null, at: 0, busy: false);
  Timer? _changed;
  FrRow? previewRow;
  String previewCode = '';

  Cloud get cl => s.cloud;
  bool get signedIn => cl.signedIn;

  /// The tab exists for everyone, except anyone who answered the eating-disorder question.
  bool get enabled => frAvailable(s.careKeys);
  String today() => dayKey(clock());
  bool get single => signedIn && groups.length == 1;

  void load(SharedPreferences p) {
    try {
      final j = jsonDecode(p.getString(_k) ?? 'null');
      if (j is Map) {
        groups = [for (final g in (j['groups'] as List? ?? const [])) (g as Map).cast<String, dynamic>()];
        profile = (j['profile'] as Map?)?.cast<String, dynamic>();
        at = (j['at'] as num?)?.toInt() ?? 0;
        err = j['err'] as String? ?? '';
        joinCode = j['joinCode'] as String? ?? '';
        uid = j['uid'] as String? ?? '';
        tip = (j['tip'] as num?)?.toInt() ?? 0;
        seen = {for (final e in ((j['seen'] as Map?) ?? const {}).entries) e.key as String: (e.value as num).toInt()};
        litSeen = {for (final e in ((j['lit'] as Map?) ?? const {}).entries) e.key as String: '${e.value}'};
        joined = (j['joined'] as Map?)?.cast<String, dynamic>();
        patsOn = j['pats'] != false;
        wk = {for (final e in ((j['wk'] as Map?) ?? const {}).entries) e.key as String: ?FrWeek.fromJson(e.value)};
      }
    } catch (_) {}
  }

  void save() {
    s.prefs?.setString(_k, jsonEncode({'groups': groups, 'profile': profile, 'at': at, 'err': err, 'joinCode': joinCode, 'uid': uid, 'wk': wk, 'tip': tip, 'seen': seen, 'lit': litSeen, 'joined': ?joined, if (!patsOn) 'pats': false}));
  }

  void _say() => notifyListeners();

  /// Signed out: everything about the last account goes.
  void signedOut() {
    groups = [];
    profile = null;
    at = 0;
    err = '';
    uid = '';
    wk = {};
    seen = {};
    litSeen = {};
    joined = null;
    fx.clear();
    view = null;
    save();
    _say();
  }

  // ---------- reading ----------
  /// The groups (and whether this person already has a name for groups). The last good answer stays on screen if it fails.
  Future<void> refresh() async {
    if (!signedIn || loading) return _say();
    loading = true;
    final u = cl.auth?.uid ?? '';
    if (uid != u) {
      uid = u;
      groups = [];
      profile = null;
      at = 0;
      wk = {};
      view = null;
    }
    try {
      final r = await Future.wait([cl.rpc('my_groups', {'p_today': today()}), cl.call('/rest/v1/profiles?select=display_name,avatar', token: await cl.token())]);
      groups = [for (final g in (r[0] as List? ?? const [])) (g as Map).cast<String, dynamic>()];
      final p = r[1] as List?;
      profile = p != null && p.isNotEmpty ? (p.first as Map).cast<String, dynamic>() : null;
      at = clock();
      err = '';
      save();
      if (view != null && !groups.any((g) => g['group_id'] == view!.id)) view = null; // removed, or left on another phone
      if (view == null) await loadToday();
    } catch (e) {
      err = e is CloudError && e.status == 401 ? 'failed' : frErrorKey(e);
    }
    loading = false;
    _say();
    publish();
  }

  /// Today's board of every group, for the cards (a failed read keeps what was there).
  Future<void> loadToday() async {
    if (groups.length < 2) return;
    final t = today(), keep = <String, FrWeek>{};
    await Future.wait(groups.map((g) async {
      final id = g['group_id'] as String, old = wk[id];
      final w = old != null && old.today == t ? FrWeek(t, [...old.b]) : FrWeek(t);
      try {
        w.b[6] = _rows(await cl.rpc('group_board', {'p_gid': id, 'p_today': t, 'p_day': t}));
        keep[id] = w;
      } catch (_) {
        if (old != null) keep[id] = old;
      }
    }));
    wk = keep;
    save();
  }

  /// Today's board of the first group alone, for the group's Home Screen widget (lib/native/group_widget.dart); the
  /// open group and the cards read their own.
  Future<void> readFirst() async {
    if (!signedIn || groups.isEmpty) return;
    final id = groups.first['group_id'] as String, t = today(), old = wk[id];
    final w = old != null && old.today == t ? FrWeek(t, [...old.b]) : FrWeek(t);
    w.b[6] = _rows(await cl.rpc('group_board', {'p_gid': id, 'p_today': t, 'p_day': t}));
    wk[id] = w;
    save();
    _say();
  }

  static List<FrRow> _rows(Object? r) => [for (final x in (r as List? ?? const [])) (x as Map).cast<String, dynamic>()];

  /// Set up a group's screen: the week the cards already hold shows at once, then all seven days are read again.
  bool enter(String id) {
    final g = groups.where((x) => x['group_id'] == id).firstOrNull;
    if (g == null) return false;
    final t = today(), c = wk[id];
    view = FrView(id: id, name: g['name'] as String? ?? '', role: g['role'] as String? ?? 'member', n: (g['member_count'] as num?)?.toInt() ?? 1, wk: FrWeek(t, c != null && c.today == t ? [...c.b] : null));
    return true;
  }

  /// The group's week goes back into its card's copy when the group is left for the list.
  void keepWeek() {
    final v = view;
    if (v != null && v.wk.today == today() && v.wk.b[6] != null) {
      wk[v.id] = FrWeek(v.wk.today, [...v.wk.b]);
      save();
    }
  }

  /// The group's boards: all seven days when it opens, then today (and a day not read yet).
  Future<void> loadBoard(bool all) async {
    final v = view;
    if (v == null || !signedIn || v.busy) return;
    final w = v.wk, t = today();
    if (w.today != t) {
      w.today = t;
      w.days = weekDays(t);
      w.b = List.filled(7, null);
      all = true;
    }
    final idx = [for (var i = 0; i < 7; i++) if (all || i == 6 || (i == w.day && w.b[i] == null)) i];
    final before = jsonEncode([w.b, w.err]);
    v.busy = true;
    final chBefore = jsonEncode(w.ch);
    try {
      final cheers = idx.contains(6) ? _cheers(v.id, t) : null;
      final rs = await Future.wait(idx.map((i) async => (i, _rows(await cl.rpc('group_board', {'p_gid': v.id, 'p_today': t, 'p_day': w.days[i]})))));
      for (final (i, r) in rs) {
        w.b[i] = r;
      }
      if (cheers != null) w.ch = await cheers;
      if (idx.contains(6)) await _loadAsk(v, t);
      if (idx.contains(6)) await _loadPats(v, t);
      w.err = '';
    } catch (e) {
      w.err = frErrorKey(e);
    }
    v.busy = false;
    if (view != v) return;
    if (w.err == 'not_member') {
      view = null;
      loading = false;
      lost = true;
      refresh();
      return;
    }
    _arrivals(v);
    if (before != jsonEncode([w.b, w.err]) || chBefore != jsonEncode(w.ch)) _say();
    ensureInvite();
  }

  // ---------- fasting together (0.260.0, supabase/group_fasts.sql) ----------
  /// What you joined, kept on this phone: {gid, id, kind, at (ms) or hours, day}. Today uses it: the one notification at
  /// the start time, or the one fast on the group's plan. Never uploaded beyond the join itself, never in the backup.
  Map<String, dynamic>? joined;

  Future<void> _loadAsk(FrView v, String t) async {
    if (!frTogetherOn) {
      v.ask = null;
      v.askOff = true;
      _unjoin();
      return;
    }
    try {
      final r = _rows(await cl.rpc('group_fast', {'p_gid': v.id, 'p_today': t}));
      v.ask = r.isEmpty ? null : r.first;
      v.askOff = false;
      // left or ended on another phone, or the ask is gone: this phone forgets it too
      final j = joined;
      if (j != null && j['gid'] == v.id && (v.ask == null || v.ask!['id'] != j['id'] || v.ask!['mine'] != true)) _unjoin();
      if (v.ask != null && v.ask!['mine'] == true && (j == null || j['id'] != v.ask!['id'])) _keepJoin(v, v.ask!, t);
    } catch (e) {
      // a database from before 0.260.0 has no group_fast: nothing shows and asking answers "not ready"
      if (e is CloudError && (e.status == 404 || '$e'.contains('group_fast'))) {
        v.ask = null;
        v.askOff = true;
      }
    }
  }

  void _keepJoin(FrView v, FrRow a, String t) {
    joined = {'gid': v.id, 'group': v.name, 'id': a['id'], 'kind': a['kind'], 'day': t, if (a['kind'] == 'time') 'at': DateTime.tryParse('${a['start_at']}')?.millisecondsSinceEpoch, if (a['kind'] == 'plan') 'hours': (a['goal_hours'] as num?)?.round()};
    save();
    s.together();
  }

  void _unjoin() {
    if (joined == null) return;
    joined = null;
    save();
    s.together();
  }

  /// The plan to fast on today because you joined a group's "same plan" ('13', '16', '18', '20'), or null. One fast only:
  /// it ends when that fast starts, when another plan is picked or when the day is over. Never in Care mode or Ramadan mode.
  String? oncePlan(int now) {
    final j = joined;
    if (!frTogetherOn || j == null || j['kind'] != 'plan' || j['day'] != dayKey(now) || j['used'] == true || s.cur != null || s.care || s.ramMode(now)) return null;
    final h = j['hours'];
    return togetherHours.contains(h) ? '$h' : null;
  }

  /// The fast on the group's plan has started, or the person picked their own plan instead: Today is their own again.
  void onceDone() {
    final j = joined;
    if (j == null || j['kind'] != 'plan' || j['used'] == true) return;
    j['used'] = true;
    save();
  }

  /// When the group you joined starts together (ms), while that is still ahead; for the one notification.
  int? togetherAt(int now) {
    final j = joined, at = j?['at'];
    return frTogetherOn && j != null && j['kind'] == 'time' && at is int && at > now ? at : null;
  }

  /// Ask the open group to fast together: [start] (ms) for the same time, or [hours] for the same plan.
  /// Answers '' or an error key ('taken', 'not_ready', 'offline', ...).
  Future<String> askFast({int? start, int? hours}) async {
    final v = view;
    if (v == null || !signedIn) return 'failed';
    final t = today();
    try {
      final id = await cl.rpc('ask_fast', {'p_gid': v.id, 'p_today': t, 'p_kind': start != null ? 'time' : 'plan', 'p_start': start == null ? null : DateTime.fromMillisecondsSinceEpoch(start).toUtc().toIso8601String(), 'p_hours': hours});
      await _loadAsk(v, t);
      _say();
      // one notification to the group (supabase/functions/cheer-push, kind 'together'): once per ask, no reminders after it
      if (id is String) cl.token().then((k) => cl.call('/functions/v1/cheer-push', method: 'POST', token: k, body: {'kind': 'together', 'gid': v.id, 'id': id})).catchError((_) => null);
      return '';
    } catch (e) {
      return _askErr(e);
    }
  }

  Future<String> joinFast() => _askDo('join_fast');
  Future<String> leaveFast() => _askDo('leave_fast');

  Future<String> _askDo(String fn) async {
    final v = view, a = v?.ask;
    if (v == null || a == null) return 'gone';
    try {
      await cl.rpc(fn, {'p_id': a['id']});
      if (fn == 'leave_fast' && joined?['id'] == a['id']) _unjoin();
      await _loadAsk(v, today());
      _say();
      return '';
    } catch (e) {
      return _askErr(e);
    }
  }

  static String _askErr(Object e) {
    final m = '$e';
    for (final k in ['taken', 'gone', 'bad_time', 'bad_plan']) {
      if (m.contains(k)) return k == 'taken' || k == 'gone' ? k : 'failed';
    }
    if (e is CloudError && (e.status == 404 || m.contains('ask_fast') || m.contains('join_fast'))) return 'not_ready';
    return frErrorKey(e);
  }

  // ---------- 拍一拍 (0.262.0, supabase/group_pats.sql) ----------
  /// Me's switch "Nudges from friends", kept on this phone and told to the server; Care mode turns it off by itself.
  bool patsOn = true;

  Future<void> _loadPats(FrView v, String t) async {
    try {
      final r = _rows(await cl.rpc('group_pats', {'p_gid': v.id, 'p_today': t}));
      v.pats = r.isEmpty ? null : r.first;
      // the server follows this phone: off in Care mode or when the switch is off, on otherwise
      final want = patsOn && !s.care, off = v.pats?['off'] == true;
      if (v.pats != null && off == want) {
        cl.rpc('set_pats', {'p_on': want}).then((_) => v.pats?['off'] = !want).catchError((_) => null);
      }
    } catch (_) {
      v.pats = null; // a database from before 0.262.0: no button, no line
    }
  }

  static bool _in(Object? list, String uid) => list is List && list.contains(uid);

  /// A friend who has not fasted for three days may get one nudge from you (the server decides who; never in Ramadan mode).
  bool pattable(FrRow x) => view?.wk.day == 6 && x['is_me'] != true && x['status'] == 'none' && !s.ramMode(clock()) && _in(view?.pats?['can'], x['user_id'] as String? ?? '');

  /// You nudged them in the last seven days.
  bool patted(FrRow x) => view?.wk.day == 6 && x['is_me'] != true && x['status'] == 'none' && _in(view?.pats?['done'], x['user_id'] as String? ?? '');

  /// The names of the friends who nudged you today or yesterday.
  List<String> pattersOfMe() => [for (final n in (view?.pats?['to_me'] as List? ?? const [])) '$n'];

  /// Nudge a friend: '' or an error key.
  Future<String> pat(FrRow x) async {
    final v = view, to = x['user_id'] as String? ?? '';
    if (v == null || !signedIn || to.isEmpty) return 'failed';
    try {
      await cl.rpc('pat_friend', {'p_gid': v.id, 'p_to': to, 'p_today': today()});
      final p = v.pats;
      if (p != null) {
        p['can'] = [for (final u in (p['can'] as List? ?? const [])) if (u != to) u];
        p['done'] = [...(p['done'] as List? ?? const []), to];
      }
      _say();
      // one notification to the friend (supabase/functions/cheer-push, kind 'pat')
      cl.token().then((k) => cl.call('/functions/v1/cheer-push', method: 'POST', token: k, body: {'kind': 'pat', 'gid': v.id, 'to': to})).catchError((_) => null);
      return '';
    } catch (e) {
      final m = '$e';
      if (m.contains('not_pattable')) return 'not_pattable';
      if (m.contains('patted')) return 'patted';
      if (e is CloudError && (e.status == 404 || m.contains('pat_friend'))) return 'not_ready';
      return frErrorKey(e);
    }
  }

  /// Me > Notifications: nudges from friends on or off. Off, nobody sees the button on your row.
  Future<void> setPats(bool on) async {
    patsOn = on;
    save();
    _say();
    try {
      await cl.rpc('set_pats', {'p_on': on && !s.care});
      view?.pats?['off'] = !(on && !s.care);
    } catch (_) {}
  }

  /// Today's cheers in a group, or null when the database cannot say who sent them yet (older than 0.144.0).
  Future<List<FrRow>?> _cheers(String gid, String t) async {
    try {
      return _rows(await cl.rpc('group_cheers', {'p_gid': gid, 'p_today': t, 'p_day': t}));
    } catch (_) {
      return null;
    }
  }

  static int _ms(FrRow c) => DateTime.tryParse(c['at'] as String? ?? '')?.millisecondsSinceEpoch ?? 0;

  /// Cheers to you since you last looked fly from each friend's star to yours, oldest first.
  void _arrivals(FrView v) {
    final ch = v.wk.ch;
    if (ch == null || uid.isEmpty) return;
    final last = seen[v.id] ?? 0;
    final fresh = [for (final c in ch) if (c['to_user'] == uid && c['from_user'] != uid && _ms(c) > last) c];
    if (fresh.isEmpty) return;
    for (final c in fresh) {
      fx.send(FrFly(c['from_user'] as String?, uid));
    }
    seen[v.id] = fresh.map(_ms).reduce(math.max);
    save();
  }

  /// Today's cheers in the open group (none when the database cannot say who sent them).
  List<FrRow> get cheersToday => view?.wk.ch ?? const [];

  /// C: how many cheers each person got today (the sky shows a few tiny stars, never the number).
  Map<String, int> cheerGlints() {
    final n = <String, int>{};
    for (final c in cheersToday) {
      final b = c['to_user'] as String? ?? '';
      if (b.isNotEmpty) n[b] = (n[b] ?? 0) + 1;
    }
    return n;
  }

  /// D: they cheered you today.
  bool cheeredMe(String from) => cheersToday.any((c) => c['from_user'] == from && c['to_user'] == uid);

  /// The names of the friends who cheered you today, oldest first; null when the database cannot say.
  List<String>? cheerersOfMe() {
    final v = view, ch = v?.wk.ch;
    if (v == null || ch == null) return null;
    final names = <String>[];
    for (final c in ch) {
      if (c['to_user'] != uid) continue;
      final n = rowOf(c['from_user'] as String? ?? '', 6)?['display_name'] as String?;
      if (n != null && !names.contains(n)) names.add(n);
    }
    return names;
  }

  /// Set when the open group turned out to be gone ("You're not in this group any more."); the screen says so once.
  bool lost = false;

  /// A group that is just you shows its invite on the page: read it once.
  Future<void> ensureInvite() async {
    final v = view, b = v?.wk.b[v.wk.day];
    if (v == null || v.inv != null || v.invBusy || b == null || b.length != 1) return;
    v.invBusy = true;
    try {
      final r = await cl.rpc('current_invite', {'p_gid': v.id}) as List?;
      v.invBusy = false;
      if (r == null || r.isEmpty) return;
      v.inv = (r.first as Map).cast<String, dynamic>();
      if (view == v) _say();
    } catch (_) {
      v.invBusy = false;
    }
  }

  FrRow? rowOf(String uid, int i) => view?.wk.b[i]?.where((r) => r['user_id'] == uid).firstOrNull;

  /// The people in the order they joined: you first, then by when they came (the order the server sends).
  List<FrRow> ordered(List<FrRow> rows, [FrView? on]) {
    final v = on ?? view!;
    for (final r in rows) {
      if (!v.order.contains(r['user_id'])) v.order.add(r['user_id'] as String);
    }
    final by = {for (final r in rows) r['user_id']: r};
    return [for (final u in v.order) if (by[u] != null) by[u]!];
  }

  bool cheerable(FrRow x) =>
      view?.wk.day == 6 &&
      x['is_me'] != true &&
      // in Ramadan a friend's Ramadan fast is cheered only in its last two hours, never after iftar (0.190.0)
      (frIsRam(x) ? frRamCheerable(x) : (x['status'] == 'fasting' || x['status'] == 'reached'));

  // ---------- sharing my own day ----------
  // What goes out is exactly frPayload (a state, a plan in hours and seven small day rows), when it changes, and as a heartbeat.
  bool get wantsPublish => enabled && signedIn && profile != null && groups.isNotEmpty;

  Map<String, dynamic> payload() => frPayload(
    fasts: s.fasts,
    curStart: s.cur?.start,
    curGoal: s.cur?.goalH,
    curPlan: s.cur?.planId,
    flexUsed: s.flex.used,
    off: s.off,
    now: clock(),
    // Today's own count; Care mode and Ramadan mode keep no streak, so none goes out
    streak: s.care || s.ramMode(clock()) ? 0 : s.curStreak(clock()),
    // child seats (0.190.0): their nicknames and today's words, only in Ramadan mode (an empty list clears them); outside
    // it nothing is sent, and the board drops seats a day old by itself
    kids: isChina || !s.ramMode(clock()) ? null : s.ramKidsOut(clock()),
  );

  Future<void> publish({bool force = false}) async {
    if (!wantsPublish || _pub.busy) return;
    final p = payload();
    if (!force && frSame(p, _pub.last) && clock() - _pub.at < 600000) return;
    _pub = (last: _pub.last, at: _pub.at, busy: true);
    try {
      try {
        await cl.rpc('publish_me', p);
      } on CloudError catch (e) {
        // a database from before 0.190.0 has no publish_me that takes the child seats, and one from before 0.132.0 none
        // that takes the count: the day still goes out, without them (the seats then stay on this phone)
        if (e.status != 404 || !(p.containsKey('p_streak') || p.containsKey('p_kids'))) rethrow;
        var ok = false;
        if (p.containsKey('p_kids')) {
          try {
            await cl.rpc('publish_me', {...p}..remove('p_kids'));
            ok = true;
          } on CloudError catch (e2) {
            if (e2.status != 404 || !p.containsKey('p_streak')) rethrow;
          }
        }
        if (!ok) await cl.rpc('publish_me', {...p}..remove('p_kids')..remove('p_streak'));
      }
      _pub = (last: p, at: clock(), busy: false);
    } catch (e) {
      if (frErrorKey(e) == 'no_profile') profile = null;
      _pub = (last: _pub.last, at: _pub.at, busy: false);
    }
  }

  /// The app's state changed (a fast started or ended, a cheat day...): share it a moment later.
  void changed() {
    if (!wantsPublish) return;
    _changed?.cancel();
    _changed = Timer(const Duration(milliseconds: 1500), publish);
  }

  /// Every minute while the app is open, and when it comes back: share, and read again when Friends is on screen.
  void tick({required bool shown, required bool sheet}) {
    if (!enabled || !signedIn) return;
    if (view != null && view!.sign != null && (isChina ? termOfDay(today()).term.k : signAt(today()).k) != view!.sign) _say();
    publish();
    if (shown && !sheet) view != null ? loadBoard(false) : refresh();
  }

  // ---------- actions ----------
  Future<void> saveProfile(String name, String av) async {
    await cl.rpc('upsert_profile', {'p_name': name, 'p_avatar': av});
    profile = {'display_name': name, 'avatar': av};
    save();
  }

  Future<String> createGroup(String name) async {
    final r = await cl.rpc('create_group', {'p_name': name}) as List;
    Stats.log('group_make');
    return (r.first as Map)['group_id'] as String;
  }

  Future<FrRow?> invite(String gid) async {
    final r = await cl.rpc('current_invite', {'p_gid': gid}) as List?;
    return r == null || r.isEmpty ? null : (r.first as Map).cast<String, dynamic>();
  }

  Future<List<FrRow>> roster(String gid) async => _rows(await cl.rpc('group_roster', {'p_gid': gid}));

  // ---------- an invite link ----------
  /// Bumped when an invite link opens the app, so a Friends tab already on screen starts the join too.
  int linkAt = 0;

  /// A friend's invite link (`https://<the web app>/join/?join=CODE`, or the older `/?join=CODE`) opened the app: keep the
  /// code (it waits through setup and a sign-in, like the web app's st.joinCode), then Friends opens with the group.
  /// An invite: the web link (`https://<the web app>/join/?join=CODE`, opened by the phone's own camera or a message), or
  /// the invite page's Open in Bluemoon button (`<app id>://join?join=CODE`), for browsers that don't hand links to apps.
  void takeLink(Uri u) {
    if (!frHosts.contains(u.host) && !(u.scheme == Brand.appId && u.host == 'join')) return;
    final c = codeFromText(u.toString());
    if (c.isEmpty) return;
    if (!enabled) return; // Friends isn't there for this person (the web app's pending)
    joinCode = c;
    linkAt++;
    save();
    if (s.onboarded) s.goTab?.call(2);
    _say();
    if (!signedIn) lookUpInvite();
  }

  /// The waiting invite's group, for the signed-out page and setup's welcome; a code that no longer works is dropped.
  Future<FrRow?> lookUpInvite() async {
    final c = joinCode;
    if (c.isEmpty) return null;
    try {
      final r = await preview(c);
      if (r == null && joinCode == c) {
        joinCode = '';
        save();
        badLink = true;
      }
      _say();
      return r;
    } catch (_) {
      return null;
    }
  }

  /// Set when a waiting invite turned out not to work, so the screen on view can say so once.
  bool badLink = false;

  /// The waiting invite's group if it has been looked up.
  FrRow? get invited => joinCode.isNotEmpty && previewCode == joinCode ? previewRow : null;

  /// Look first (it works without an account), so a friend sees which group before joining.
  Future<FrRow?> preview(String code) async {
    if (previewCode == code && previewRow != null) return previewRow;
    final r = await cl.call('/rest/v1/rpc/invite_preview', method: 'POST', body: {'p_code': code}) as List?;
    previewCode = code;
    previewRow = r == null || r.isEmpty ? null : (r.first as Map).cast<String, dynamic>();
    return previewRow;
  }

  /// join_group's status: ok, already, no_profile, invalid, full, cap, too_many; and the group it joined.
  Future<(String, String?)> join(String code) async {
    final r = await cl.rpc('join_group', {'p_code': code}) as List?;
    final x = r == null || r.isEmpty ? const {'status': 'invalid'} : (r.first as Map);
    if (x['status'] == 'ok') Stats.log('group_join');
    return (x['status'] as String? ?? 'invalid', x['group_id'] as String?);
  }

  Future<void> leave(String gid) async {
    await cl.rpc('leave_group', {'p_gid': gid});
    view = null;
    groups.removeWhere((g) => g['group_id'] == gid);
    wk.remove(gid);
    save();
    _say();
  }

  Future<void> rename(String gid, String name) async {
    await cl.rpc('rename_group', {'p_gid': gid, 'p_name': name});
    if (view?.id == gid) view!.name = name;
    for (final g in groups) {
      if (g['group_id'] == gid) g['name'] = name;
    }
    save();
    _say();
  }

  Future<void> setSharing(String gid, bool on) => cl.rpc('set_sharing', {'p_gid': gid, 'p_on': on});
  Future<void> remove(String gid, String uid) => cl.rpc('remove_member', {'p_gid': gid, 'p_uid': uid});
  Future<void> report(String gid, String uid) => cl.rpc('report_member', {'p_gid': gid, 'p_uid': uid});

  /// A Cheer, one per friend per day; the toast can take it back. Since 0.149.0 it also reaches the friend's phone.
  Future<void> cheer(FrRow x, {Offset? from}) async {
    final v = view!;
    x['cheered_by_me'] = true;
    final to = x['user_id'] as String? ?? '', mine = {'from_user': uid, 'to_user': to, 'at': DateTime.fromMillisecondsSinceEpoch(clock()).toUtc().toIso8601String()};
    v.wk.ch?.add(mine);
    fx.send(FrFly(uid, to, tap: from));
    _say();
    try {
      await cl.rpc('send_cheer', {'p_gid': v.id, 'p_to': x['user_id'], 'p_day': v.wk.days[6]});
      Stats.log('cheer_send');
      // the friend's lock screen (supabase/functions/cheer-push): it waits until Undo has passed, then sends once
      cl.token().then((t) => cl.call('/functions/v1/cheer-push', method: 'POST', token: t, body: {'gid': v.id, 'to': to, 'day': v.wk.days[6]})).catchError((_) => null);
    } catch (e) {
      x['cheered_by_me'] = false;
      v.wk.ch?.remove(mine);
      _say();
      rethrow;
    }
  }

  /// Ramadan's suhoor wake-up (0.200.0): before dawn, wake the group's friends who turned on "Wake me for suhoor"
  /// (supabase/functions/cheer-push, kind 'suhoor'). One per group per [night] (the date of the dawn). Answers 'sent',
  /// `already:NAME` ('already:me' when it was you), or a failure word ('not_ready', 'error').
  Future<String> wakeTable(String gid, String night) async {
    try {
      final r = await cl.call('/functions/v1/cheer-push', method: 'POST', token: await cl.token(), body: {'kind': 'suhoor', 'gid': gid, 'night': night});
      final st = r is Map ? r['status'] as String? ?? 'error' : 'error';
      if (st == 'sent') wokenBy[gid] = (night: night, by: 'me');
      if (st == 'already') wokenBy[gid] = (night: night, by: r['by'] as String? ?? '');
      _say();
      return st == 'already' ? 'already:${r['by'] ?? ''}' : st;
    } catch (_) {
      return 'error';
    }
  }

  /// Who woke a group for suhoor on a night, as the app last heard: 'me', a friend's name, or nothing.
  final wokenBy = <String, ({String night, String by})>{};

  /// Ask the server who woke [gid] on [night] (members only); quietly nothing until supabase/ramadan_push.sql has run.
  Future<void> loadWoken(String gid, String night) async {
    try {
      final r = await cl.rpc('suhoor_woken', {'p_gid': gid, 'p_night': night});
      if (r is String && r.isNotEmpty) {
        final me = (profile?['display_name'] as String? ?? '') == r;
        wokenBy[gid] = (night: night, by: me ? 'me' : r);
        _say();
      }
    } catch (_) {}
  }

  /// Eid Mubarak to every group the person is in (0.200.0, kind 'eid'): once per group and day. Answers the names of
  /// the groups it reached (already sent counts as reached), or null when none could be reached.
  Future<List<String>?> eidToGroups(String day) async {
    final names = <String>[];
    for (final g in groups) {
      final gid = g['group_id'] as String?;
      if (gid == null) continue;
      try {
        final r = await cl.call('/functions/v1/cheer-push', method: 'POST', token: await cl.token(), body: {'kind': 'eid', 'gid': gid, 'day': day});
        final st = r is Map ? r['status'] : null;
        if (st == 'sent' || st == 'already') names.add(g['name'] as String? ?? '');
      } catch (_) {}
    }
    return names.isEmpty ? null : names;
  }

  void unCheer(FrView v, FrRow x) {
    x['cheered_by_me'] = false;
    v.wk.ch?.removeWhere((c) => c['from_user'] == uid && c['to_user'] == x['user_id']);
    _say();
    cl.rpc('withdraw_cheer', {'p_gid': v.id, 'p_to': x['user_id'], 'p_day': v.wk.days[6]}).catchError((_) => null);
  }

  void poke() => _say();

  @override
  void dispose() {
    _changed?.cancel();
    super.dispose();
  }
}
