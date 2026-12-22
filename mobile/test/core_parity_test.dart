// The Flutter rules must give the same answers as the web app's rules (js/core.js).
// The situations and answers come from tool/goldens.js; run in the same time zone: TZ=Europe/Oslo flutter test
import 'dart:convert';
import 'dart:io';

import 'package:fasting_app/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Deep equality where numbers only need to match to 1e-9 (JavaScript has one number type, Dart two).
void same(dynamic got, dynamic want, String where) {
  if (want is num && got is num) {
    if (want.isNaN && got.isNaN) return;
    expect((got - want).abs() <= 1e-9 * (1 + want.abs()), isTrue, reason: '$where: got $got, want $want');
  } else if (want is Map) {
    expect(got, isA<Map>(), reason: '$where: got $got, want $want');
    final g = got as Map;
    expect(g.keys.map((k) => '$k').toSet(), want.keys.map((k) => '$k').toSet(), reason: '$where: keys differ: got $got, want $want');
    for (final k in want.keys) {
      same(g[k] ?? g[int.tryParse('$k')], want[k], '$where.$k');
    }
  } else if (want is List) {
    expect(got, isA<List>(), reason: '$where: got $got, want $want');
    expect((got as List).length, want.length, reason: '$where: length, got $got, want $want');
    for (var i = 0; i < want.length; i++) {
      same(got[i], want[i], '$where[$i]');
    }
  } else {
    expect(got, want, reason: where);
  }
}

void main() {
  final g = jsonDecode(File('test/goldens/core.json').readAsStringSync()) as Map<String, dynamic>;

  test('runs in the time zone the answers were made in', () {
    // Europe/Oslo: winter UTC+1, summer UTC+2
    expect(DateTime(2026, 1, 15).timeZoneOffset.inHours, 1, reason: 'run with TZ=${g['tz']}');
    expect(DateTime(2026, 7, 15).timeZoneOffset.inHours, 2, reason: 'run with TZ=${g['tz']}');
  });

  test('dates: day keys, Mondays, adding days (${(g['dates'] as List).length} moments, clock changes included)', () {
    for (final d in g['dates'] as List) {
      final ms = (d['ms'] as num).toInt();
      expect(dayKey(ms), d['key'], reason: 'dayKey $ms');
      expect(mondayOf(ms), d['monday'], reason: 'mondayOf $ms');
      expect(addDays(d['key'] as String, d['n'] as int), d['plus'], reason: 'addDays ${d['key']} ${d['n']}');
    }
  });

  test('plans: ids, custom hours, labels', () {
    for (final p in g['plans'] as List) {
      // the frozen web app stops Custom at 23 hours; the app goes to 72 since 0.252.0 (Tengbo picked "乙", 2026-12-13)
      final plan = planById(p['id'] as String, p['custom'] as num?, 23);
      same({'id': plan.id, 'fast': plan.fast, 'eat': plan.eat, 'label': planLabel(plan)}, p['out'], 'plan ${p['id']} ${p['custom']}');
    }
  });

  final cases = g['cases'] as List;
  for (var i = 0; i < cases.length; i++) {
    final c = cases[i] as Map<String, dynamic>;
    test('situation $i', () {
      final now = (c['now'] as num).toInt();
      final fasts = [for (final f in c['fasts'] as List) Fast.fromJson(f as Map<String, dynamic>)];
      final profile = Profile.fromJson(c['profile'] as Map<String, dynamic>);
      final unlocked = {for (final e in (c['unlocked'] as Map).entries) int.parse(e.key as String): (e.value as num).toInt()};
      final state = LongState(fasts: fasts, unwell: (c['unwell'] as num?)?.toInt(), unlocked: unlocked);
      final flexUsed = [for (final k in c['flexUsed'] as List) k as String];
      final offs = [for (final o in c['offs'] as List) TimeOff.fromJson(o as Map<String, dynamic>)];
      final fi = c['flexIn'] as Map<String, dynamic>;
      final o = c['out'] as Map<String, dynamic>;
      final today = dayKey(now);
      final dt = DateTime.fromMillisecondsSinceEpoch(now);
      final y = dt.year, m = dt.month - 1, py = m > 0 ? y : y - 1, pm = m > 0 ? m - 1 : 11;
      final ok = offKeys(offs);

      same([for (final f in fasts.where((f) => f.ended)) isDone(f)], o['isDone'], 'isDone');
      same(customMax(profile, fasts), o['customMax'], 'customMax');
      for (final id in (o['planStatus'] as Map).keys) {
        same(planStatus(id as String, profile, fasts, stepUp: 3).toJson(), o['planStatus'][id], 'planStatus $id');
      }
      same(longStatus(24, profile, state, now).toJson(), o['long24'], 'longStatus 24');
      same(longStatus(36, profile, state, now).toJson(), o['long36'], 'longStatus 36');
      same(streak(fasts, [...flexUsed, ...ok], now), o['streak'], 'streak');
      same([for (var j = 0; j < 12; j++) dayStatus(addDays(today, -j), fasts, flexUsed, ok)], o['days'], 'dayStatus');
      same(totals(fasts).toJson(), o['totals'], 'totals');
      same(weekAvgs(fasts, y, m), o['weeks'], 'weekAvgs');
      same(monthAvgs(fasts, y, m, 6), o['months'], 'monthAvgs');
      same(monthRecap(fasts, py, pm, flexUsed, ok), o['recap'], 'monthRecap');
      same(ok, o['offKeys'], 'offKeys');
      same(offActive(offs, now)?.id, o['offActive'], 'offActive');
      same(offs.isEmpty ? null : offDayNo(offs.first, now), o['offDayNo'], 'offDayNo');
      final flex = flexRefill(
        Flex(bank: (fi['bank'] as num?)?.toInt(), mon: fi['mon'] as String?, used: [for (final k in fi['used'] as List) k as String]),
        (c['startMs'] as num?)?.toInt(),
        now,
        // the frozen web app keeps two; the app holds one at a time since 0.179.0 (Tengbo, 2026-12-09)
        cap: 2,
      );
      same({'bank': flex.bank, 'mon': flex.mon}, o['refill'], 'flexRefill');
      Fast? cur;
      for (final f in fasts) {
        if (!f.ended) cur = f;
      }
      final blockFlex = Flex(bank: flex.bank, used: [for (final k in fi['used'] as List) k as String]);
      same(
        [for (var j = 0; j < 3; j++) flexBlock(addDays(today, -j), flex: blockFlex, fasts: fasts, off: offs, cur: cur, now: now)],
        o['block'],
        'flexBlock',
      );
      same(feelCount(fasts), o['feel'], 'feelCount');
    });
  }

  test('sun and sky: places, sunrise and sunset, moon or sun, sky stage, next turn (${(g['sun'] as List).length} places)', () {
    deviceZoneName = 'Europe/Oslo';
    for (final c in g['sun'] as List) {
      final at = (c['at'] as num).toInt();
      final place = Place.fromJson(c['place'] as Map<String, dynamic>);
      final w = '${c['place']} at $at';
      final pi = placeInfo(place, at);
      same({'lat': pi.lat, 'lon': pi.lon, 'off': pi.off}, c['pi'], 'placeInfo $w');
      final st = sunTimes(pi, at), fj = solar(pi, at, 108);
      same([st.rise, st.set, st.polar], c['sun'], 'sunTimes $w');
      same([fj.rise, fj.set, fj.polar], c['fajr'], 'solar 108 $w');
      for (final h in c['hours'] as List) {
        final t = (h['t'] as num).toInt(), hd = placeHour(pi, t), tn = nextTurn(hd, st);
        same({'t': t, 'h': hd, 'moon': moonAmt(hd, st), 'sky': skyAt(hd, st).id, 'turn': [tn.k, tn.inH, tn.at]}, h, 'hour $w $t');
      }
    }
  });

  test('time zone cities', () {
    for (final s in g['spots'] as List) {
      final z = zoneSpot(s['z'] as String);
      same(z == null ? null : {'lat': z.lat, 'lon': z.lon, 'cc': z.cc}, s['out'], 'zoneSpot ${s['z']}');
    }
  });

  test('city search and time zone names (${(g['search'] as List).length} searches)', () {
    for (final c in g['search'] as List) {
      final got = [
        for (final h in searchCities(c['q'] as String, c['lang'] == 'zh', web: true)) {'id': h.id, 'name': h.name, 'sub': h.sub, 'place': h.place.toJson()},
      ];
      same(got, c['out'], 'searchCities "${c['q']}" ${c['lang']}');
    }
    deviceZoneName = 'Europe/Oslo';
    for (final z in g['zones'] as List) {
      expect(zoneName(z['z'] as String, false), z['en'], reason: 'zoneName ${z['z']} en');
      expect(zoneName(z['z'] as String, true), z['zh'], reason: 'zoneName ${z['z']} zh');
    }
  });

  test('body stages and the disc fill', () {
    for (final b in g['bodies'] as List) {
      final e = (b['e'] as num).toDouble(), gh = (b['g'] as num).toDouble();
      same({'e': e, 'g': gh, 'stage': bodyStage(e), 'shown': bodyShown(e, gh), 'fill': discFill(e, gh)}, b, 'body $e $gh');
    }
  });
}
