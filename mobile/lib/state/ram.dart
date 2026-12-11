// Ramadan mode on the phone (0.186.0, step 2 of 7): the web app's ramadanAuto, ramadanKeep, ramadanFill, ramOffGo,
// ramBack, ramBreak and the Eid answer (js/app.js, design B), on the prayer engine's dawn and iftar.
//
// The rules (Tengbo, 2026-11-10 to 2026-11-21): Ramadan is a mode of its own, only in season, never in Care mode or the
// China edition. There is no Start: dawn starts the day's fast by itself and sunset (iftar) keeps it. A day marked "not
// fasting" stores only its date, never a reason. Days that pass while the app is closed mark themselves kept. Ramadan
// days hold the regular streak; they never count toward it. A running everyday fast never carries over.
import '../core/core.dart';
import '../core/prayer.dart';
import '../core/friends.dart' show cleanName;
import '../core/ramadan.dart';
import 'store.dart';

extension RamStore on Store {
  /// The prayer method in use: the one picked, or the official one of the person's country.
  String get prayM => prayPick ?? defaultPrayerMethod(placeCountry(place));

  /// This Ramadan on date [k], or the test page's preview (30 days from its day 1).
  RamSeason? ramSeasonOf(String k) {
    final r = ramadanSeason(k, ramAdj);
    if (r != null) return r;
    final p = ramPreview;
    if (p == null || keyLT(k, p)) return null;
    final n = ((keyToMs(k) - keyToMs(p)) / D).round() + 1;
    final len = ramAdj.eid[p] == 'eid' ? 29 : 30;
    return n <= len ? RamSeason(p, len, n, p) : null;
  }

  /// The calendar's day 1 when the person begins a day later: still Ramadan mode, nothing to fast yet.
  bool ramWait(int now) {
    final t = dayKey(now), s = ramSeasonOf(addDays(t, 1));
    return s != null && s.n == 1 && ramadanCal(t) != null;
  }

  /// Ramadan mode is on now: chosen, not Care mode, and in season (or the day before a moved first day).
  bool ramMode(int now) => ramOn && !care && (ramSeasonOf(dayKey(now)) != null || ramWait(now));

  /// The day's six times at [at], with the person's Asr choice and their mosque's minutes added (0.188.0).
  PrayerDay prayDayAt(int at) {
    final p = prayerDay(placeInfo(place, at), prayM, at: at, hanafi: prayAsr == null ? null : prayAsr == 2, ramadan: true);
    if (prayAdj.isEmpty) return p;
    int m(String k, int ms) => ms + prayAdjOf(k) * 60000;
    return PrayerDay(m('fajr', p.fajr), p.sunrise, m('dhuhr', p.dhuhr), m('asr', p.asr), m('maghrib', p.maghrib), m('isha', p.isha), p.off);
  }

  /// The minutes added to prayer [k], kept inside [prayAdjRange]: suhoor never ends later and iftar never comes sooner than
  /// the method's own time (CLAUDE.md: iftar is never early).
  int prayAdjOf(String k) {
    final r = prayAdjRange(k);
    return (prayAdj[k] ?? 0).clamp(r.$1, r.$2);
  }

  /// Dawn and iftar of the place's day at [at].
  RamDay ramTimesAt(int at) {
    final a = prayDayAt(at), b = prayDayAt(at + D);
    return RamDay(a.fajr, a.maghrib, b.fajr);
  }

  /// Dawn and iftar of date [k].
  RamDay ramTimesOf(String k) => ramTimesAt(keyToMs(k) + 12 * H);

  /// Where the day stands now: the phase, and the night's start and end as moments ([a0] the sunset it began with,
  /// [a1] the dawn it ends at; for the day, dawn and iftar).
  ({RamPhase ph, int a0, int a1, RamDay d}) ramPhaseAt(int now) {
    final d = ramTimesAt(now), pi = placeInfo(place, now);
    final today = prayDayAt(now);
    final ph = ramadanPhase(placeHour(pi, now), today.hour(d.dawn), today.hour(d.iftar), today.hour(d.dawnNext));
    if (now < d.dawn) return (ph: ph, a0: ramTimesAt(now - D).iftar, a1: d.dawn, d: d);
    if (now < d.iftar) return (ph: ph, a0: d.dawn, a1: d.iftar, d: d);
    return (ph: ph, a0: d.iftar, a1: d.dawnNext, d: d);
  }

  /// The Ramadan fast that ended (was kept) on date [k], if any.
  Fast? ramKeptFast(String k) {
    for (final f in fasts) {
      if (f.plan == 'ramadan' && f.end != null && dayKey(f.end!) == k && isDone(f)) return f;
    }
    return null;
  }

  bool ramKept(String k) => ramKeptFast(k) != null;

  /// A day's mark: 'made' (made up), 'rest' (not fasting), 'kept', or '' (not yet).
  /// In the preview, the demo month's days before its today read as kept (no fast is written for them).
  String ramMark(String k) =>
      ramMade.containsKey(k) ? 'made' : (ramOff.contains(k) ? 'rest' : (ramKept(k) || _ramDemo(k) ? 'kept' : ''));

  /// A day of the preview's demo month (0.220.0): a pretend day before the day the preview was set to.
  bool _ramDemo(String k) {
    final to = ramDemoTo;
    return to != null && keyLT(k, to) && _ramPretend(k);
  }

  /// The demo month's one day not fasted (day 6), so "to make up" shows too.
  static const ramDemoRest = 6;

  bool ramOffToday(int now) => ramOff.contains(dayKey(now));

  /// The days still to make up, oldest first.
  List<String> get ramOwed => [for (final k in ramOff) if (!ramMade.containsKey(k)) k]..sort();

  void _ramDrop(String k) {
    final gone = [for (final f in fasts) if (f.plan == 'ramadan' && f.end != null && dayKey(f.end!) == k && f.id != null) f.id!];
    if (gone.isEmpty) return;
    fasts = [for (final f in fasts) if (!(f.plan == 'ramadan' && f.end != null && dayKey(f.end!) == k)) f];
    del = [...del, ...gone];
  }

  void _ramPutKept(String k) {
    _ramDrop(k);
    final t = ramTimesOf(k);
    fasts = [...fasts, Fast(id: 'r${t.iftar}', start: t.dawn, end: t.iftar, goalH: t.goalH, plan: 'ramadan')];
  }

  /// Keeps up with the clock, as Today draws: sunset keeps the day's fast, days that passed while the app was closed
  /// mark themselves kept, and dawn starts the day's fast. Leaving the mode (the season over, Care mode, the switch in Me)
  /// drops a Ramadan fast that is running: it never carries over. True when something changed (already saved quietly).
  bool ramTick(int now) {
    var ch = _ramHeal(now);
    ch = (ramMode(now) ? _ramPark(now) : _ramUnpark()) || ch;
    final on = ramMode(now), c = cur;
    // a sunset fast after Ramadan (0.196.0) is kept at sunset by itself, as a Ramadan day is
    if (c != null && c.planId == 'sunna') {
      final end = c.start + (c.goalH * H).round();
      if (now >= end) {
        cur = null;
        fasts = [...fasts, Fast(id: 'f$end', start: c.start, end: end, goalH: c.goalH, plan: 'sunna')];
        if (now - end < 2 * 60000) ramChime = true;
        ch = true;
      }
    }
    if (c != null && c.planId == 'ramadan') {
      final end = c.start + (c.goalH * H).round();
      if (!on) {
        cur = null;
        ch = true;
      } else if (now >= end) {
        cur = null;
        if (!ramKept(dayKey(end))) fasts = [...fasts, Fast(id: 'r$end', start: c.start, end: end, goalH: c.goalH, plan: 'ramadan')];
        if (now - end < 2 * 60000) ramChime = true;
        ch = true;
      }
    }
    if (on) {
      ch = _ramFill(now) || ch;
      ch = _ramAuto(now) || ch;
    } else if (ramOn && !care && ramEidOf(now) != null) {
      // Eid morning: the last days that passed while the app was closed still mark themselves kept
      ch = _ramFill(now) || ch;
    }
    if (ch) save(quiet: true);
    return ch;
  }

  bool _ramFill(int now) {
    final t = dayKey(now), k0 = ramNext ?? t;
    var k = k0, ch = false;
    final offK = offKeys(off);
    for (var i = 0; i < 40 && keyLE(k, t); i++) {
      if (k == t && now < ramTimesAt(now).iftar) break;
      if (ramSeasonOf(k) != null && ramMark(k).isEmpty && !offK.contains(k) && !flex.used.contains(k) && !_ramCovered(k)) {
        _ramPutKept(k);
        ch = true;
      }
      k = addDays(k, 1);
    }
    if (k != ramNext) {
      ramNext = k;
      ch = true;
    }
    return ch;
  }

  /// A day the person already fasted their own way: an everyday fast covers more than an hour of its dawn to sunset.
  /// Such a day is never marked kept on its own (0.190.0: before, the fill put a second fast beside the real one).
  bool _ramCovered(String k) {
    final t = ramTimesOf(k);
    for (final f in fasts) {
      if (f.plan == 'ramadan' || f.end == null) continue;
      final a = f.start > t.dawn ? f.start : t.dawn, b = f.end! < t.iftar ? f.end! : t.iftar;
      if (b - a > H) return true;
    }
    return false;
  }

  /// Takes away kept Ramadan fasts that no Ramadan explains (0.190.0): pretend days a preview left behind once Ramadan
  /// mode or the preview is off, and pretend days that sit beside a real fast. A real season's days are never touched.
  /// Each one goes with a tombstone, so a backup never brings it back. True when something changed.
  bool _ramHeal(int now) {
    // Ramadan mode off with the preview still on: the preview ends too
    if (ramPreview != null && !ramOn) {
      setRamPreview(null, now, quiet: true);
      return true;
    }
    final p = ramPreview;
    final gone = <String>{};
    for (final f in fasts) {
      // only the days Ramadan mode marked itself (ids r<iftar>), never a fast that came in another way
      if (f.plan != 'ramadan' || f.end == null || f.id == null || !f.id!.startsWith('r')) continue;
      final k = dayKey(f.end!);
      // a real season's days, and a day either side of one (a moved first day, a day 30), are never touched
      if ([-1, 0, 1].any((d) => ramadanSeason(addDays(k, d), ramAdj) != null)) continue;
      final inPreview = p != null && !keyLT(k, p) && keyLT(k, addDays(p, 30));
      if (!inPreview || _ramCovered(k)) gone.add(f.id!);
    }
    if (gone.isEmpty) return false;
    fasts = [for (final f in fasts) if (!gone.contains(f.id)) f];
    del = [...del, for (final id in gone) if (!del.contains(id)) id];
    return true;
  }

  /// The preview, not a real Ramadan, begins while an everyday fast runs: the fast steps aside and keeps running behind
  /// it, so Today shows only Ramadan (Tengbo, 2026-12-10: "the fasting shall still continue, but running in the
  /// backend"). In a real season the fast is saved as it stands, as before (`_ramAuto`).
  bool _ramPark(int now) {
    final c = cur;
    if (c == null || c.planId == 'ramadan') return false;
    if (ramadanSeason(dayKey(now), ramAdj) != null || ramadanSeason(addDays(dayKey(now), 1), ramAdj) != null) return false;
    // an everyday fast showing up while one is parked (the backup brought it back) steps aside too, so it is never
    // saved as ended under the preview; the newest one is the real one
    ramParked = c;
    cur = null;
    return true;
  }

  /// Ramadan mode is over (the preview ended, the switch in Me, Care mode): the fast that stepped aside comes back as
  /// it was, still counting from its own start. A pretend Ramadan fast still running goes.
  bool _ramUnpark() {
    final p = ramParked;
    if (p == null) return false;
    cur = p;
    ramParked = null;
    return true;
  }

  /// Ramadan mode on or off from Me. Off also ends the test page's preview, with what its pretend days left behind.
  void ramSetOn(bool v, int now) {
    if (!v && ramPreview != null) setRamPreview(null, now, quiet: true);
    ramOn = v;
    if (v) ramNext ??= dayKey(now);
    save();
  }

  bool _ramAuto(int now) {
    final t = dayKey(now);
    if (ramWait(now) || offNow(now) != null || cheatToday(now) || ramOff.contains(t) || ramKept(t)) return false;
    final c = cur;
    if (c != null && c.planId == 'ramadan') return false;
    final d = ramTimesAt(now);
    if (now < d.dawn || now >= d.iftar) return false;
    // into Ramadan, an everyday fast still running is saved as it stands, and the day's fast starts from dawn
    if (c != null && (now - c.start) / H >= 1 / 6) {
      fasts = [...fasts, Fast(id: 'f$now', start: c.start, end: now, goalH: c.goalH, plan: c.planId)];
    }
    cur = CurFast(start: d.dawn, goalH: d.goalH, planId: 'ramadan');
    return true;
  }

  /// "I'm not fasting today": the date joins the days to make up, and today's fast stops.
  void ramOffGo(int now) {
    final k = dayKey(now);
    if (!ramOff.contains(k)) ramOff = [...ramOff, k];
    if (cur?.planId == 'ramadan') cur = null;
    save();
  }

  /// "I'm fasting after all": the day is a fasting day again, and its fast runs from dawn.
  void ramBack(int now) {
    final k = dayKey(now);
    ramOff = [for (final x in ramOff) if (x != k) x];
    ramMade = {...ramMade}..remove(k);
    _ramAuto(now);
    save();
  }

  /// "Break the fast" (optional, for two hours after sunset): marks the moment on today's kept fast.
  void ramBreak(int now) {
    final f = ramKeptFast(dayKey(now));
    if (f == null || f.more?['broke'] != null) return;
    fasts = [for (final x in fasts) identical(x, f) ? Fast(id: f.id, start: f.start, end: f.end, goalH: f.goalH, plan: f.plan, feel: f.feel, more: {...?f.more, 'broke': now}) : x];
    save();
  }

  /// The evening of day 29: Eid tomorrow ([eid] true, a 29-day month) or not yet (day 30 follows).
  void ramEid(String cal, bool eid) {
    ramAdj = RamAdjust(shift: ramAdj.shift, eid: {...ramAdj.eid, cal: eid ? 'eid' : 'no'});
    save();
  }

  /// The test page's preview: today becomes day [day] of a pretend Ramadan (null ends it). This phone only. Ending it
  /// takes away what the pretend days left behind (their kept fasts, not-fasting marks and Eid answer), never a real
  /// season's.
  void setRamPreview(int? day, int now, {bool quiet = false}) {
    final old = ramPreview;
    if (old != null && (day == null || addDays(dayKey(now), 1 - day) != old)) {
      for (var i = 0; i < 30; i++) {
        final k = addDays(old, i);
        // a real season's days, and a day either side of one (a moved first day, a day 30), are never touched
      if ([-1, 0, 1].any((d) => ramadanSeason(addDays(k, d), ramAdj) != null)) continue;
        _ramDrop(k);
        ramOff = [for (final x in ramOff) if (x != k) x];
        ramMade = {...ramMade}..remove(k);
      }
      ramAdj = RamAdjust(shift: ramAdj.shift, eid: {...ramAdj.eid}..remove(old));
      if (ramAfterCal == old) {
        ramAfter = null;
        ramAfterCal = null;
      }
      if (cur?.planId == 'ramadan') cur = null;
      ramNext = null;
    }
    if (day == null) _ramUnpark();
    ramPreview = day == null ? null : addDays(dayKey(now), 1 - day);
    if (day == null) {
      ramDemoTo = null;
      prefs?.remove(Store.ramDemoToKey);
      prefs?.remove(Store.ramPreviewKey);
      // Ramadan mode goes back to how it was before the preview (Tengbo, 2026-12-10: it stayed on, on both phones)
      final was = prefs?.getString(Store.ramOnWasKey);
      if (was != null) ramOn = was == '1';
      prefs?.remove(Store.ramOnWasKey);
    } else {
      prefs?.setString(Store.ramPreviewKey, ramPreview!);
      if (old == null) prefs?.setString(Store.ramOnWasKey, ramOn ? '1' : '0');
      ramOn = true;
      // the pretend days before today stay unmarked: a ramNext left from earlier (the web app's) once filled them all
      // as kept, beside the real fasts of those days (0.190.0)
      if (old == null || ramNext == null || keyLT(ramNext!, dayKey(now))) ramNext = dayKey(now);
      // the demo month (Tengbo, 2026-12-11: "demo data when its day 13, day 29"): the days before today read as kept and
      // day 6 was not fasted, so it is one to make up. Nothing is written into the fasts: no totals, no backup.
      if (old != ramPreview) {
        ramDemoTo = dayKey(now);
        prefs?.setString(Store.ramDemoToKey, ramDemoTo!);
        final rest = addDays(ramPreview!, ramDemoRest - 1);
        if (day > ramDemoRest && _ramPretend(rest) && !ramOff.contains(rest)) ramOff = [...ramOff, rest];
      }
    }
    save(quiet: quiet);
  }
}

/// How far a mosque's timetable may move a prayer, in minutes: Fajr only earlier and Maghrib only later, so the fast
/// never ends sooner or begins later than the method says.
(int, int) prayAdjRange(String k) => k == 'fajr' ? (-15, 0) : (k == 'maghrib' ? (0, 15) : (-15, 15));

/// The five prayers in order.
const pray5 = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

/// The five daily prayers by key, in order, with their names (English, 中文).
const prayNames = {
  'fajr': ('Fajr', '晨礼'),
  'sunrise': ('Sunrise', '日出'),
  'dhuhr': ('Dhuhr', '晌礼'),
  'asr': ('Asr', '晡礼'),
  'maghrib': ('Maghrib', '昏礼'),
  'isha': ('Isha', '宵礼'),
};

extension RamPray on Store {
  /// The next of the five prayers from [now] (after Isha, tomorrow's Fajr).
  ({String k, int at}) prayNext(int now) {
    for (final at in [now, now + D]) {
      final t = prayDayAt(at);
      for (final (k, ms) in [('fajr', t.fajr), ('dhuhr', t.dhuhr), ('asr', t.asr), ('maghrib', t.maghrib), ('isha', t.isha)]) {
        if (ms > now) return (k: k, at: ms);
      }
    }
    return (k: 'fajr', at: now);
  }
}

/// Moons (0.187.0, step 3 of 7): the Days tab in Ramadan mode, the web app's moonsHtml, ramSet and the days to make up.
extension RamMoons on Store {
  /// The season Moons shows: this one, or (on the calendar's day 1 when the person begins a day later) the one about to
  /// begin, as day 0.
  RamSeason? ramSeasonNow(int now) {
    final t = dayKey(now), s = ramSeasonOf(t);
    if (s != null) return s;
    final w = ramSeasonOf(addDays(t, 1));
    return w != null && w.n == 1 ? RamSeason(w.start, w.days, 0, w.cal) : null;
  }

  // ---------- Eid and after (0.196.0, Tengbo picked "A · The moment", 2026-12-10) ----------

  /// The Ramadan that ended yesterday, on Eid day (1 Shawwal); the test page's preview counts too.
  RamSeason? ramEidOf(int now) {
    final s = ramSeasonOf(addDays(dayKey(now), -1));
    return s != null && s.n == s.days ? s : null;
  }

  /// Today shows the Eid moment: Eid day, Ramadan mode chosen (never Care mode, never the China edition), no fast running,
  /// until sunset. After sunset Today is the everyday one again ("Back to my plan: from tonight").
  bool ramEidNow(int now) => ramOn && !care && cur == null && ramEidOf(now) != null && now < prayDayAt(now).maghrib;

  /// The month in three numbers: days kept, days to make up, and the odd nights of the last ten (✦). A preview pretends
  /// its unmarked days were kept, without writing any fast.
  ({int kept, int owe, int nights}) ramTally(RamSeason ss) {
    var kept = 0, owe = 0;
    final pretend = ramPreview == ss.cal && ramadanCal(ss.cal) == null;
    for (var i = 0; i < ss.days; i++) {
      final m = ramMark(addDays(ss.start, i));
      if (m == 'kept' || (pretend && m.isEmpty)) kept++;
      if (m == 'rest') owe++;
    }
    var nights = 0;
    for (var n = 21; n <= ss.days; n += 2) {
      nights++;
    }
    return (kept: kept, owe: owe, nights: nights);
  }

  /// The last day of the Shawwal after season [ss]: the calendar's length (shawwalTable), 30 days for a preview.
  String ramShawwalLast(RamSeason ss) {
    final i = ramadanTable.indexWhere((r) => r.$1 == ss.cal);
    final eid = addDays(ss.start, ss.days);
    return addDays(eid, (i >= 0 && i < shawwalTable.length ? shawwalTable[i] : 30) - 1);
  }

  /// The season whose Shawwal today is in (Eid day to its last day), or null.
  RamSeason? ramShawwalOf(int now) {
    final t = dayKey(now);
    for (var d = 1; d <= 31; d++) {
      final ss = ramSeasonOf(addDays(t, -d));
      if (ss == null) continue;
      if (ss.n != ss.days) return null; // yesterday or earlier was still Ramadan: no Shawwal yet
      return keyLE(t, ramShawwalLast(ss)) ? ss : null;
    }
    return null;
  }

  /// The answer to "After Ramadan" for season [cal] ('six', 'mt', 'plan'); null until answered. Monday and Thursday
  /// carries on into later seasons until the person changes it.
  String? ramAfterFor(String cal) => ramAfterCal == cal || ramAfter == 'mt' ? ramAfter : null;

  void ramAfterSet(String pick, String cal) {
    ramAfter = pick;
    ramAfterCal = cal;
    save();
  }

  /// The six days of Shawwal kept after season [ss]: distinct days from the day after Eid to Shawwal's last day with a
  /// sunset fast kept, or a Ramadan day made up on them.
  int ramSixCount(RamSeason ss) {
    final a = addDays(ss.start, ss.days + 1), b = ramShawwalLast(ss);
    final days = <String>{
      for (final f in fasts)
        if (f.plan == 'sunna' && f.end != null && isDone(f) && !keyLT(dayKey(f.end!), a) && keyLE(dayKey(f.end!), b)) dayKey(f.end!),
      for (final m in ramMade.values)
        if (!keyLT(m, a) && keyLE(m, b)) m,
    };
    return days.length;
  }

  /// Today offers "Fast until sunset" (0.196.0, Tengbo picked "A · A quiet second button", 2026-12-10): a day of Shawwal
  /// after Eid while fewer than six are kept, or a Monday or Thursday, as the person answered After Ramadan. From dawn
  /// until an hour before sunset, never on Eid, never in Ramadan mode, Care mode or the China edition, and never on a day
  /// that already has one. [six] is the count so far for Shawwal, null for Monday and Thursday.
  ({bool six, int n, RamDay d})? ramSunnaDay(int now) {
    if (!ramOn || care || ramMode(now) || ramEidOf(now) != null) return null;
    final t = dayKey(now);
    if (fasts.any((f) => f.plan == 'sunna' && f.end != null && dayKey(f.end!) == t)) return null;
    final d = ramTimesAt(now);
    if (now < d.dawn || now > d.iftar - H) return null;
    final ss = ramShawwalOf(now);
    if (ss != null && ramAfterFor(ss.cal) == 'six') {
      final n = ramSixCount(ss);
      if (n < 6 && !ramMade.values.contains(t)) return (six: true, n: n, d: d);
    }
    final wd = keyToDate(t).weekday;
    if (ramAfter == 'mt' && (wd == DateTime.monday || wd == DateTime.thursday)) return (six: false, n: 0, d: d);
    return null;
  }

  /// "Fast until sunset": the day's fast runs from dawn to sunset. An everyday fast already running since before dawn
  /// is kept as it stood at dawn, and the sunset fast starts there; one started after dawn carries on to sunset.
  void sunnaStart(int now) {
    final d = ramTimesAt(now), c = cur;
    if (c != null && c.start < d.dawn) {
      if (d.dawn - c.start >= 10 * 60000) fasts = [...fasts, Fast(id: 'f${d.dawn}', start: c.start, end: d.dawn, goalH: c.goalH, plan: c.planId)];
      cur = CurFast(start: d.dawn, goalH: d.goalH, planId: 'sunna');
    } else if (c != null) {
      cur = CurFast(start: c.start, goalH: (d.iftar - c.start) / H, planId: 'sunna');
    } else {
      cur = CurFast(start: d.dawn, goalH: d.goalH, planId: 'sunna');
    }
    save();
  }

  /// The Hijri year of a season (its calendar's day 1): Ramadan 1448 for 2027.
  int? ramYear(String cal) {
    for (var i = 0; i < ramadanTable.length; i++) {
      if (ramadanTable[i].$1 == cal) return 1446 + i;
    }
    return null;
  }

  /// A day can be changed once its sunset has passed, or once it has a mark.
  bool ramSettable(String k, int now) {
    final t = dayKey(now);
    return keyLT(k, t) || (k == t && (ramMark(k).isNotEmpty || now >= ramTimesOf(k).iftar));
  }

  /// Sets a day to 'kept', 'rest' (not fasting) or 'made' (made up today).
  void ramSet(String k, String m, int now) {
    if (!ramSettable(k, now) || m == ramMark(k)) return;
    if (m == 'kept') {
      ramOff = [for (final x in ramOff) if (x != k) x];
      ramMade = {...ramMade}..remove(k);
      if (!ramKept(k)) _ramPutKept(k);
    } else {
      if (!ramOff.contains(k)) ramOff = [...ramOff, k];
      ramMade = m == 'made' ? {...ramMade, k: dayKey(now)} : ({...ramMade}..remove(k));
      _ramDrop(k);
      if (k == dayKey(now) && cur?.planId == 'ramadan') cur = null;
    }
    save();
  }

  /// "Made up" from the list of days to make up: remembers the day it was made up.
  void ramMadeUp(String k, int now) {
    if (!ramOff.contains(k)) return;
    ramMade = {...ramMade, k: dayKey(now)};
    save();
  }
}

/// The Prayer times sheet's settings (0.188.0, step 4 of 7): the web app's prSet, prRemToggle and suhoorToggle.
extension RamPraySet on Store {
  /// Changes a setting, then today's Ramadan fast follows the new dawn and iftar (the web app's prSet).
  void praySet(void Function() fn, int now) {
    fn();
    final c = cur;
    if (c != null && c.planId == 'ramadan' && dayKey(c.start) == dayKey(now)) {
      final d = ramTimesAt(now);
      if (d.dawn <= now && now < d.iftar) {
        c.start = d.dawn;
        c.goalH = d.goalH;
      }
    }
    save();
  }

  void prayRemSet(String k, bool on, int now) => praySet(() => prayRem = on ? [for (final x in pray5) if (x == k || prayRem.contains(x)) x] : [for (final x in prayRem) if (x != k) x], now);

  void prayAdjSet(String k, int min, int now) {
    final r = prayAdjRange(k), v = min.clamp(r.$1, r.$2);
    praySet(() => prayAdj = {...prayAdj, k: v}..removeWhere((_, m) => m == 0), now);
  }
}

/// Child seats for Ramadan's family table (0.190.0, Tengbo, 2026-12-09: "no phone or account for the child; the parent
/// marks full day, half day or not today; the table shows nickname + word only"). Up to four, kept on this phone.
extension RamKids on Store {
  static const max = 4;

  /// Today's word for a seat: full, half, none, or '' when nothing is marked yet today.
  String ramKidWord(Map<String, String> k, int now) => k['d'] == dayKey(now) ? (k['w'] ?? '') : '';

  void ramKidAdd(String name, String word, int now) {
    final n = cleanName(name, 20);
    if (n.isEmpty || ramKids.length >= max) return;
    ramKids = [...ramKids, {'id': 'k$now', 'n': n, 'w': word, 'd': dayKey(now)}];
    save();
  }

  void ramKidSet(String id, int now, {String? name, String? word}) {
    ramKids = [
      for (final k in ramKids)
        if (k['id'] == id)
          {...k, if (name != null && cleanName(name, 20).isNotEmpty) 'n': cleanName(name, 20), 'w': ?word, if (word != null) 'd': dayKey(now)}
        else
          k,
    ];
    save();
  }

  void ramKidDrop(String id) {
    ramKids = [for (final k in ramKids) if (k['id'] != id) k];
    save();
  }

  /// What the groups see: only in Ramadan mode, only seats marked today. Outside it the list goes out empty, so the
  /// seats leave every board.
  List<Map<String, String>> ramKidsOut(int now) => !ramMode(now)
      ? const []
      : [
          for (final k in ramKids)
            if (ramKidWord(k, now).isNotEmpty) {'n': k['n']!, 'w': ramKidWord(k, now)},
        ];

  /// A kept Ramadan day that only the preview explains (ids r + iftar, inside its 30 days, no real season near).
  bool _ramPretend(String k) {
    final p = ramPreview;
    if (p == null || keyLT(k, p) || !keyLT(k, addDays(p, 30))) return false;
    return ![-1, 0, 1].any((d) => ramadanSeason(addDays(k, d), ramAdj) != null);
  }

  /// What the backup gets (0.190.2). The preview is this phone only: the other phone sees the real fast, Ramadan mode as
  /// the person set it, and none of the pretend days. Tengbo, 2026-12-10: "my ramadan mode is on on both devices".
  Map<String, dynamic> cloudJson() {
    final j = toJson()..remove('ramParked');
    if (ramPreview == null) return j;
    final c = cur;
    j['cur'] = ramParked?.toJson() ?? (c == null || c.planId == 'ramadan' ? null : c.toJson());
    final was = prefs?.getString(Store.ramOnWasKey);
    if (was != null) j['ramOn'] = was == '1';
    j['fasts'] = [
      for (final f in fasts)
        if (!(f.plan == 'ramadan' && f.end != null && (f.id ?? '').startsWith('r') && _ramPretend(dayKey(f.end!)))) f.toJson(),
    ];
    j['ramOff'] = [for (final k in ramOff) if (!_ramPretend(k)) k];
    j['ramMade'] = {for (final e in ramMade.entries) if (!_ramPretend(e.key)) e.key: e.value};
    return j;
  }

  /// Takes in the backup merged with this phone. During the preview Today keeps showing it: the real fast from the
  /// backup steps aside behind it (or none, when the other phone ended it), and Ramadan mode stays on here while the
  /// person's own setting is kept for when the preview ends.
  void applyCloud(Map<String, dynamic> m) {
    final p = ramPreview, pc = cur?.planId == 'ramadan' ? cur : null;
    final off = [for (final k in ramOff) if (_ramPretend(k)) k];
    final made = {for (final e in ramMade.entries) if (_ramPretend(e.key)) e.key: e.value};
    applyJson(m);
    ramParked = null;
    if (p == null) return;
    final c = cur;
    ramParked = c == null || c.planId == 'ramadan' ? null : c;
    cur = pc;
    prefs?.setString(Store.ramOnWasKey, ramOn ? '1' : '0');
    ramOn = true;
    ramOff = {...ramOff, ...off}.toList();
    ramMade = {...ramMade, ...made};
  }
}
