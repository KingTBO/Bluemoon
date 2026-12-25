// Merging two copies of the app state, a port of merge() in js/cloud.js, so a backup made on the web app and one made on
// this phone combine the same way. test/merge_test.dart runs the web app's own answers (test/fixtures/merge_cases.json).
// Fasts are unioned by id; deleted ids (del) win; everything else comes from the copy changed most recently (mod).
import 'dart:convert';

dynamic _copy(dynamic x) => x == null ? null : jsonDecode(jsonEncode(x));
num _n(dynamic x) => x is num ? x : 0;
bool _truthy(dynamic x) => x != null && x != false && x != 0 && x != '';
Map<String, dynamic> _map(dynamic x) => x is Map ? x.cast<String, dynamic>() : <String, dynamic>{};
List _list(dynamic x) => x is List ? x : const [];

/// JavaScript's String(x) for an id, so a missing id joins like the web app's byId[undefined].
String _key(dynamic x) => x == null ? 'undefined' : (x is double && x == x.roundToDouble() ? '${x.toInt()}' : '$x');

/// A stable sort by start, like JavaScript's Array.prototype.sort (Dart's own sort is not stable).
List<dynamic> _byStart(Iterable<dynamic> xs) {
  final l = xs.toList(), ix = [for (var i = 0; i < l.length; i++) i];
  ix.sort((a, b) {
    final d = _n(_map(l[a])['start']).compareTo(_n(_map(l[b])['start']));
    return d != 0 ? d : a.compareTo(b);
  });
  return [for (final i in ix) l[i]];
}

Map<String, dynamic> merge(Map<String, dynamic> a, Map<String, dynamic> b) {
  final newer = _n(a['mod']) >= _n(b['mod']) ? a : b, older = identical(newer, a) ? b : a;
  final out = _map(_copy(older)), n = _map(_copy(newer));
  out.addAll(n);
  final del = <String>{for (final id in [..._list(a['del']), ..._list(b['del'])]) _key(id)};
  out['del'] = del.toList();
  final byId = <String, dynamic>{};
  for (final f in [..._list(_copy(older['fasts'])), ..._list(n['fasts'])]) {
    final id = _key(_map(f)['id']);
    if (!del.contains(id)) byId[id] = f;
  }
  out['fasts'] = _byStart(byId.values);
  // cheat days are joined, but a day taken back after it was last set stays taken back (Tengbo, 2026-12-18: one taken
  // back on Thursday came back on Friday from the backup); the times are only on copies made since 0.272.4
  final fa = _map(a['flex']), fb = _map(b['flex']);
  Map<String, int> latest(String f) {
    final m = <String, int>{};
    for (final x in [_map(fa[f]), _map(fb[f])]) {
      for (final e in x.entries) {
        if (_n(e.value) > (m[e.key] ?? 0)) m[e.key] = _n(e.value).toInt();
      }
    }
    return m;
  }
  final on = latest('on'), back = latest('back');
  final used = <String>{for (final d in [..._list(fa['used']), ..._list(fb['used'])]) '$d'}.where((d) => back[d] == null || back[d]! <= (on[d] ?? 0)).toList()..sort();
  out['flex'] = {..._map(n['flex']), 'used': used, if (on.isNotEmpty) 'on': on, if (back.isNotEmpty) 'back': back};
  final sa = [a['startedAt'], b['startedAt']].where(_truthy).map(_n).toList();
  out['startedAt'] = sa.isEmpty ? null : sa.reduce((x, y) => x < y ? x : y);
  // keep this device's own coordinates; with none here, the phone's own time zone
  final lp = [a['place'], b['place']].where((x) => x is Map && x['key'] == 'here' && x['lat'] != null).firstOrNull;
  final op = out['place'];
  if (op is Map && op['key'] == 'here' && op['lat'] == null) out['place'] = _copy(lp) ?? {'key': 'zone'};
  final os = <String, dynamic>{};
  for (final o in [..._list(_copy(a['off'])), ..._list(_copy(b['off']))]) {
    final id = _key(_map(o)['id']), x = os[id];
    if (x == null || (_truthy(_map(o)['endedAt']) && !_truthy(_map(x)['endedAt']))) os[id] = o;
  }
  out['off'] = _byStart(os.values);
  final uw = [_truthy(a['unwell']) ? _n(a['unwell']) : 0, _truthy(b['unwell']) ? _n(b['unwell']) : 0].reduce((x, y) => x > y ? x : y);
  out['unwell'] = uw == 0 ? null : uw;
  final un = <String, dynamic>{};
  for (final u in [_map(a['unlocked']), _map(b['unlocked'])]) {
    for (final e in u.entries) {
      final x = un[e.key];
      un[e.key] = _truthy(x) ? (_n(x) < _n(e.value) ? x : e.value) : e.value;
    }
  }
  out['unlocked'] = un;
  final ma = _n(a['mod']), mb = _n(b['mod']);
  out['mod'] = ma > mb ? ma : mb;
  return out;
}

/// A precise location never leaves the phone: a backup carries the place without its coordinates (js/cloud.js scrub).
Map<String, dynamic> scrub(Map<String, dynamic> s) {
  final c = _map(_copy(s));
  final p = c['place'];
  if (p is Map && p['key'] == 'here') c['place'] = {'key': 'here', 'lat': null, 'lon': null};
  return c;
}
