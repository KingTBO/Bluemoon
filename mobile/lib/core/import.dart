// Reading fasting history exported from other apps, a port of js/import.js. Everything runs on the phone; the file is never
// uploaded. test/import_test.dart checks it against the web app's own answers (test/fixtures/import_cases.json) and on
// Zero-style zips with ZipCrypto and AES passwords (tests/fixtures, password lightly-test).
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'dates.dart' show H;
import 'fasts.dart';

const _maxH = 72;

/// One fast found in a file, before the plan decides whether it goes in.
class ImpItem {
  final String? id;
  final int? start, end; // null: unusable time (the web app's NaN)
  final dynamic goalH;
  final String? feel;
  const ImpItem({this.id, this.start, this.end, this.goalH, this.feel});
}

/// What a file held: its source app, the finished fasts, and how many were still running. Or an error code:
/// empty, json, format, zip, encrypted (a password is needed), password (the password was wrong).
class ImpResult {
  final String source;
  final List<ImpItem> items;
  final int open;
  final String? error;
  const ImpResult(this.source, this.items, this.open) : error = null;
  const ImpResult.fail(String this.error) : source = '', items = const [], open = 0;
}

final _isoLocal = RegExp(r'^\d{4}-\d\d-\d\dT\d\d:\d\d(:\d\d(\.\d+)?)?$');

/// A time from a file, in ms (the web app's ts): seconds or ms since 1970, or a date text. Without a zone it is the phone's time.
int? ts(dynamic v) {
  if (v is num) return v > 1e12 ? v.round() : (v > 1e9 ? (v * 1000).round() : null);
  if (v is! String) return null;
  var s = v.trim();
  if (s.isEmpty) return null;
  if (RegExp(r'^\d{10,13}$').hasMatch(s)) return ts(int.parse(s));
  s = s.replaceFirstMapped(RegExp(r'^(\d{4}-\d\d-\d\d) (\d)'), (m) => '${m[1]}T${m[2]}').replaceFirstMapped(RegExp(r'(\.\d{3})\d+'), (m) => m[1]!);
  if (_isoLocal.hasMatch(s)) return DateTime.tryParse(s)?.millisecondsSinceEpoch;
  if (RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(s)) return DateTime.tryParse('${s}T00:00:00Z')?.millisecondsSinceEpoch; // a bare date is UTC, as in JavaScript
  return DateTime.tryParse(s)?.millisecondsSinceEpoch;
}

List _arr(dynamic a) => a is List ? a : const [];

/// Zero: firestore.json (fasts[].data) and biodata.json (fast_data[]) list the same fasts.
ImpResult? fromZero(dynamic j) {
  final items = <ImpItem>[];
  var open = 0;
  if (j is Map && j['fasts'] is List && (j['fasts'] as List).isNotEmpty && (j['fasts'] as List).first is Map && ((j['fasts'] as List).first as Map)['data'] != null) {
    for (final r in j['fasts'] as List) {
      final d = (r is Map && r['data'] is Map) ? r['data'] as Map : const {};
      final s = ts(d['start']), e = ts(_or(d['endWithSeconds'], d['end']));
      if (d['isEnded'] == false || e == null) {
        open++;
        continue;
      }
      items.add(ImpItem(id: 'zero:${_jsStr(_or(d['id'], r is Map ? r['id'] : null))}', start: s, end: e, goalH: d['goal'] is Map ? (d['goal'] as Map)['hours'] : null));
    }
    return ImpResult('Zero', items, open);
  }
  if (j is Map && j['fast_data'] is List) {
    for (final r in j['fast_data'] as List) {
      if (r is! Map) continue;
      final s = ts(r['StartDTM']), e = ts(r['EndDTM']);
      if (r['IsEnded'] == false) {
        open++;
        continue;
      }
      items.add(ImpItem(id: 'zero:${_jsStr(r['FastID'])}', start: s, end: e, goalH: r['GoalHours']));
    }
    return ImpResult('Zero', items, open);
  }
  return null;
}

dynamic _or(dynamic a, dynamic b) => (a == null || a == false || a == 0 || a == '') ? b : a;
String _jsStr(dynamic x) => x == null ? 'undefined' : (x is double && x == x.roundToDouble() ? '${x.toInt()}' : '$x');

/// The app's own backup file (made by Lightly, now Bluemoon; the source stays 'Lightly' to match the web app), so the fasts can come back on another phone.
ImpResult? fromLightly(dynamic j) {
  if (j is! Map || j['fasts'] is! List || (j['fasts'] as List).isEmpty) return null;
  final l = j['fasts'] as List;
  if (l.first is! Map || (l.first as Map)['start'] is! num) return null;
  return ImpResult('Lightly', [
    for (final f in l)
      if (f is Map) ImpItem(id: f['id']?.toString(), start: ts(f['start']), end: ts(f['end']), goalH: f['goalH'], feel: f['feel'] is String ? f['feel'] as String : null),
  ], 0);
}

final _ks = RegExp(r'^(start|started|startedat|starttime|startdate|starttimestamp|begin|from|faststart|startdtm)$');
final _ke = RegExp(r'^(end|ended|endedat|endtime|enddate|endtimestamp|stop|stopped|finish|finished|to|fastend|enddtm)$');
final _kg = RegExp(r'^(goal|goalhours|goalh|target|targethours|hours|plan|durationgoal)$');
final _kid = RegExp(r'^(id|fastid|uuid)$');
final _kf = RegExp(r'^(felt|feel|feeling)$');

String? feelIn(dynamic v) {
  final s = (v == null ? '' : '$v').trim().toLowerCase();
  return s == 'easy' ? 'easy' : (s == 'ok' || s == 'okay') ? 'ok' : s == 'hard' ? 'hard' : null;
}

String _norm(String k) => k.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
dynamic _pick(Map o, RegExp re) {
  for (final k in o.keys) {
    if (re.hasMatch(_norm('$k'))) return o[k];
  }
  return null;
}

/// JavaScript's parseFloat: the number at the start of a text ("16h" is 16).
double _parseFloat(String s) {
  final m = RegExp(r'^\s*[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?').firstMatch(s);
  return m == null ? double.nan : double.parse(m[0]!.trim());
}

/// Any other app: a JSON list or CSV with start and end columns.
ImpResult? fromRows(List rows, String source) {
  final items = <ImpItem>[];
  var open = 0, seen = 0;
  for (final o in rows) {
    if (o is! Map) continue;
    final sv = _pick(o, _ks), ev = _pick(o, _ke);
    if (sv == null) continue;
    seen++;
    final s = ts(sv), e = ts(ev);
    if (e == null) {
      open++;
      continue;
    }
    var g = _pick(o, _kg);
    if (g is String) g = _parseFloat(g);
    final id = _pick(o, _kid);
    items.add(ImpItem(id: id != null && id != '' ? '$source:${_jsStr(id)}' : null, start: s, end: e, goalH: g, feel: feelIn(_pick(o, _kf))));
  }
  return seen > 0 ? ImpResult(source, items, open) : null;
}

/// A CSV (or ; or tab separated) text to rows keyed by the header.
List<Map<String, String>> csv(String text) {
  final rows = <List<String>>[];
  var row = <String>[], f = StringBuffer(), q = false;
  if (text.isNotEmpty && text.codeUnitAt(0) == 0xFEFF) text = text.substring(1);
  final first = text.split(RegExp(r'\r?\n')).first;
  int cnt(String c) => c.allMatches(first).length;
  final d = cnt(';') > cnt(',') ? ';' : (cnt('\t') > cnt(',') ? '\t' : ',');
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (q) {
      if (c == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          f.write('"');
          i++;
        } else {
          q = false;
        }
      } else {
        f.write(c);
      }
    } else if (c == '"') {
      q = true;
    } else if (c == d) {
      row.add('$f');
      f = StringBuffer();
    } else if (c == '\n' || c == '\r') {
      if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add('$f');
      f = StringBuffer();
      if (row.length > 1 || row[0] != '') rows.add(row);
      row = [];
    } else {
      f.write(c);
    }
  }
  if (f.isNotEmpty || row.isNotEmpty) {
    row.add('$f');
    rows.add(row);
  }
  if (rows.length < 2) return [];
  final head = rows.first;
  return [
    for (final r in rows.skip(1)) {for (var k = 0; k < head.length; k++) head[k]: k < r.length ? r[k] : ''},
  ];
}

/// A file's text to what it holds (the web app's parse).
ImpResult parse(String text) {
  final t = text.trim();
  if (t.isEmpty) return const ImpResult.fail('empty');
  ImpResult? r;
  if (t[0] == '{' || t[0] == '[') {
    dynamic j;
    try {
      j = jsonDecode(t);
    } catch (_) {
      return const ImpResult.fail('json');
    }
    r = fromZero(j) ?? fromLightly(j);
    if (r == null) {
      final list = j is List ? j : (j is Map ? (j['fasts'] ?? j['fast_data'] ?? j['data'] ?? j['records'] ?? j['items']) : null);
      r = fromRows(_arr(list), 'import');
    }
  } else {
    r = fromRows(csv(t), 'import');
  }
  return r ?? const ImpResult.fail('format');
}

/// A zip (Zero's export arrives as one, with a password in its email): Zero's firestore.json first, then biodata.json, then any
/// other file that holds fasts. Both Zero files list the same fasts, so they are never merged. The password is only used here.
ImpResult fromZip(Uint8List bytes, [String? pw]) {
  Archive a;
  try {
    a = ZipDecoder().decodeBytes(bytes, password: pw);
  } on ArchivePasswordException {
    return ImpResult.fail(pw == null ? 'encrypted' : 'password');
  } catch (_) {
    return const ImpResult.fail('zip');
  }
  final files = [
    for (final f in a.files)
      if (f.isFile && RegExp(r'\.(json|csv|txt)$', caseSensitive: false).hasMatch(f.name) && !RegExp(r'(^|/)(__MACOSX/|\._)').hasMatch(f.name)) f,
  ];
  if (files.isEmpty) return const ImpResult.fail('zip');
  int rank(ArchiveFile f) {
    final m = f.name.toLowerCase().split('/').last;
    return m == 'firestore.json' ? 0 : (m == 'biodata.json' ? 1 : 2);
  }

  files.sort((x, y) => rank(x) != rank(y) ? rank(x) - rank(y) : y.size - x.size);
  var locked = false;
  for (final f in files) {
    List<int> raw;
    try {
      raw = f.readBytes() ?? const [];
    } on ArchivePasswordException {
      locked = true;
      continue;
    } catch (_) {
      continue;
    }
    final r = parse(utf8.decode(raw, allowMalformed: true));
    if (r.error == null && r.items.isNotEmpty) return r;
  }
  if (locked) return ImpResult.fail(pw == null ? 'encrypted' : 'password');
  return const ImpResult.fail('format');
}

/// What goes in (the web app's plan). [have] is the phone's fasts, [curStart] a running fast, [gone] ids the person deleted.
class ImpPlan {
  final String source;
  final List<Fast> add = [];
  int dup = 0, overlap = 0, bad = 0, open = 0, future = 0;
  int? first, last;
  ImpPlan(this.source, this.open);
  int get skipped => dup + overlap + open + bad + future;
  Map<String, dynamic> toJson() => {
    'source': source,
    'add': [for (final f in add) f.toJson()],
    'dup': dup,
    'overlap': overlap,
    'bad': bad,
    'open': open,
    'future': future,
    'first': first,
    'last': last,
  };
}

ImpPlan plan(ImpResult res, List<Fast> have, int? curStart, List<String> gone, int now) {
  final out = ImpPlan(res.source, res.open);
  final ids = {for (final f in have) f.id}, del = gone.toSet();
  final taken = <List<num>>[for (final f in have) [f.start, f.end ?? double.nan]];
  if (curStart != null) taken.add([curStart, double.infinity]);
  final items = [...res.items]..sort((a, b) => (a.start ?? 0).compareTo(b.start ?? 0)); // Dart's sort isn't stable, but ties never matter here
  for (final it in items) {
    final s = it.start, e = it.end;
    if (s == null || e == null || e - s < 10 * 60000 || (e - s) / H > _maxH) {
      out.bad++;
      continue;
    }
    if (e > now + 60000) {
      out.future++;
      continue;
    }
    if (it.id != null && it.id!.isNotEmpty && (ids.contains(it.id) || del.contains(it.id))) {
      out.dup++;
      continue;
    }
    var hit = false;
    for (final t in taken) {
      // the same fast already logged by hand or by an earlier import: a start within 30 minutes counts as the same fast
      if (s < t[1] && e > t[0]) {
        if ((s - t[0]).abs() < 30 * 60000) {
          out.dup++;
        } else {
          out.overlap++;
        }
        hit = true;
        break;
      }
    }
    if (hit) continue;
    taken.add([s, e]);
    final gv = it.goalH is num ? (it.goalH as num).toDouble() : (it.goalH is String ? double.tryParse((it.goalH as String).trim()) ?? double.nan : double.nan);
    var g = gv.isNaN ? 0 : (gv + .5).floor();
    if (!(g >= 1 && g <= 36)) g = ((e - s) / H + .5).floor().clamp(1, 36);
    final fl = feelIn(it.feel);
    out.add.add(Fast(id: (it.id != null && it.id!.isNotEmpty) ? it.id : 'imp:$s', start: s, end: e, goalH: g.toDouble(), plan: g >= 24 ? '$g' : (g == 16 ? '16' : 'custom'), feel: fl));
    if (out.first == null || s < out.first!) out.first = s;
    if (out.last == null || e > out.last!) out.last = e;
  }
  return out;
}

String _two(int n) => n.toString().padLeft(2, '0');
String _stamp(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${d.year}-${_two(d.month)}-${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';
}

String _cell(String v) => RegExp('[",\r\n;]').hasMatch(v) ? '"${v.replaceAll('"', '""')}"' : v;
String _num(double g) => g == g.roundToDouble() ? '${g.toInt()}' : '$g';

/// Me, Export my fasts, Spreadsheet (the web app's toCsv): one line per finished fast, in the phone's time, oldest first.
String toCsv(List<Fast> fasts) {
  final rows = ['start,end,duration_hours,goal_hours,reached_goal,plan_name,felt'];
  final done = [for (final f in fasts) if (f.end != null && f.end! > f.start) f]..sort((a, b) => a.start.compareTo(b.start));
  for (final f in done) {
    final h = (f.end! - f.start) / H, g = f.goalH;
    rows.add(
      [
        _stamp(f.start),
        _stamp(f.end!),
        ((h * 100).round() / 100).toStringAsFixed(2),
        g > 0 ? _num(g) : '',
        g > 0 ? (h + 1e-6 >= g - 0.0167 ? 'yes' : 'no') : '',
        f.plan ?? '',
        const {'easy': 'easy', 'ok': 'okay', 'hard': 'hard'}[f.feel] ?? '',
      ].map(_cell).join(','),
    );
  }
  return '﻿${rows.join('\r\n')}\r\n';
}
