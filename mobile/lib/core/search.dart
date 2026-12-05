// Port of js/core.js's city search (searchCities, cityIndex, fold), the time zone's name (zoneName) and guessCity.
// Same answers as the web app (test/core_parity_test.dart, goldens "search" and "zones").
import 'dart:math' as math;

import 'places.g.dart';
import 'sun.dart';

/// Accented Latin letters and the plain letter they fold to (what NFD plus dropping the marks gives in the web app).
const _accents = 'ÀÁÂÃÄÅÇÈÉÊËÌÍÎÏÑÒÓÔÕÖÙÚÛÜÝàáâãäåçèéêëìíîïñòóôõöùúûüýÿĀāĂăĄąĆćĈĉĊċČčĎďĒēĔĕĖėĘęĚěĜĝĞğĠġĢģĤĥĨĩĪīĬĭĮįİĴĵĶķĹĺĻļĽľŃńŅņŇňŌōŎŏŐőŔŕŖŗŘřŚśŜŝŞşŠšŢţŤťŨũŪūŬŭŮůŰűŲųŴŵŶŷŸŹźŻżŽž';
const _plain = 'AAAAAACEEEEIIIINOOOOOUUUUYaaaaaaceeeeiiiinooooouuuuyyAaAaAaCcCcCcCcDdEeEeEeEeEeGgGgGgGgHhIiIiIiIiIJjKkLlLlLlNnNnNnOoOoOoRrRrRrSsSsSsSsTtTtUuUuUuUuUuUuWwYyYZzZzZz';

/// The web app's fold(): no accents, lower case, no apostrophes, so "Sao" finds São Paulo and "xian" finds Xi’an.
String fold(String t) {
  final b = StringBuffer();
  for (final r in t.runes) {
    final ch = String.fromCharCode(r), i = _accents.indexOf(ch);
    if (ch == '\u2019' || ch == "'") continue;
    b.write(i >= 0 ? _plain[i] : ch);
  }
  return b.toString().toLowerCase();
}

/// The time zone in words: the city it is named after ("Oslo", 奥斯陆).
String zoneName(String? zone, bool zh) {
  zone = (zone == null || zone.isEmpty) ? deviceZone() : zone;
  final en = zone.split('/').last.replaceAll('_', ' ');
  return zh ? (ZONE_ZH[zone] ?? en) : en;
}

String country(String? cc, bool zh) => cc == null ? '' : (COUNTRIES[cc]?[zh ? 1 : 0] ?? '');

class _Entry {
  final String id, en, zh, zone;
  final String? cc;
  final double lat, lon;
  const _Entry(this.id, this.en, this.zh, this.lat, this.lon, this.zone, this.cc);
}

List<_Entry>? _idx;
List<_Entry> _cityIndex() {
  if (_idx != null) return _idx!;
  final out = <_Entry>[], seen = <String>{};
  void add(_Entry o) {
    if (seen.add(fold(o.en))) out.add(o);
  }

  for (final e in CITIES.entries) {
    final c = e.value;
    add(_Entry(e.key, c.en, c.zh, c.lat, c.lon, c.zone, zoneSpot(c.zone)?.cc));
  }
  for (final e in XT.split(';')) {
    final x = e.split('|');
    add(_Entry('x:${x[0]}', x[0], x[1], double.parse(x[2]), double.parse(x[3]), x[4], x[5]));
  }
  for (final g in ZT.split('|')) {
    final i = g.indexOf(':'), r = g.substring(0, i);
    for (final e in g.substring(i + 1).split(';')) {
      final x = e.split(','), zn = '$r/${x[0]}';
      add(_Entry('z:$zn', zoneName(zn, false), zoneName(zn, true), double.parse(x[1]), double.parse(x[2]), zn, x[3]));
    }
  }
  return _idx = out;
}

/// A city found by search: its name and country in the app's language, and the place to keep.
class CityHit {
  final String id, name, sub;
  final Place place;
  const CityHit(this.id, this.name, this.sub, this.place);
}

final _nonAscii = RegExp(r'[^\x00-\x7f]');

/// "os" finds Oslo, Osaka, Osh; "norway" or 挪威 finds Oslo and Bergen; 成都 finds Chengdu. Best matches first, up to 8.
List<CityHit> searchCities(String q, bool zh) {
  q = fold(q).trim();
  if (q.isEmpty) return const [];
  final wide = _nonAscii.hasMatch(q), hits = <(int, int, _Entry)>[];
  final idx = _cityIndex();
  for (var i = 0; i < idx.length; i++) {
    final c = idx[i], en = fold(c.en), z = wide ? c.zh : '', cn = '${fold(country(c.cc, false))} ${country(c.cc, true)}';
    var r = -1;
    if (en.startsWith(q) || z.isNotEmpty && z.startsWith(q)) {
      r = 0;
    } else if (' $en'.contains(' $q')) {
      r = 1;
    } else if (q.length > 2 && en.contains(q) || z.isNotEmpty && z.contains(q)) {
      r = 2;
    } else if (' $cn'.contains(' $q') || cn.contains(q) && wide) {
      r = 3;
    }
    if (r >= 0) hits.add((r, i, c));
  }
  hits.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
  return [
    for (final h in hits.take(8))
      CityHit(
        h.$3.id,
        zh ? (h.$3.zh.isEmpty ? h.$3.en : h.$3.zh) : h.$3.en,
        country(h.$3.cc, zh),
        CITIES.containsKey(h.$3.id)
            ? Place(h.$3.id)
            : Place('pick', en: h.$3.en, zh: h.$3.zh.isEmpty ? h.$3.en : h.$3.zh, lat: h.$3.lat, lon: h.$3.lon, zone: h.$3.zone),
      ),
  ];
}

/// The listed city a spot is in or next to (within [within] km), the way a weather app names where you are; null when
/// none is that near. App only (the web app says "your location"). Nothing is looked up online: these are the
/// cities bundled for the search, so the location still never leaves the phone.
({String en, String zh, double km})? nearCity(double lat, double lon, {double within = 50}) {
  const rad = math.pi / 180;
  _Entry? best;
  var bd = double.infinity;
  final cl = math.cos(lat * rad);
  for (final c in _cityIndex()) {
    // flat-earth distance is plenty at this range; the longitude difference wraps at the date line
    var dl = (c.lon - lon).abs();
    if (dl > 180) dl = 360 - dl;
    final dy = (c.lat - lat) * 111.19, dx = dl * 111.19 * cl, d = dx * dx + dy * dy;
    if (d < bd) {
      bd = d;
      best = c;
    }
  }
  final km = math.sqrt(bd);
  if (best == null || km > within) return null;
  return (en: best.en, zh: best.zh.isEmpty ? best.en : best.zh, km: km);
}

/// The city a shared location is in, or null when it is not shared, is from before a trip, or no listed city is near.
String? hereCity(Place p, bool zh) {
  if (p.key != 'here' || hereStale(p) || p.lat == null || p.lon == null) return null;
  final n = nearCity(p.lat!, p.lon!);
  return n == null ? null : (zh ? n.zh : n.en);
}

/// The name of where the sky comes from: the city you are in (Tengbo, 2026-12-02: "just give the city, like the
/// weather app", not "your location"), a picked city, a listed city, or the phone's time zone.
String placeName(Place p, bool zh) {
  final c = CITIES[p.key];
  if (p.key == 'here' && !hereStale(p)) return hereCity(p, zh) ?? (zh ? '当前位置' : 'Your location');
  if (p.key == 'pick') return (zh ? p.zh : p.en) ?? '';
  if (c != null) return zh ? c.zh : c.en;
  return zoneName(deviceZone(), zh);
}
