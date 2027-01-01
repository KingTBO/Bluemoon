// Writes test/goldens/core.json: many made-up situations run through the web app's rules (js/core.js),
// with the answers the web app gives. test/core_parity_test.dart runs the same situations through the Flutter port
// and must get the same answers, so both apps follow exactly the same rules.
// Run from mobile/:  TZ=Europe/Oslo node tool/goldens.js   (the Dart test must run in the same time zone)
'use strict';
const path = require('path'), fs = require('fs');
const C = require(path.join(__dirname, '..', '..', 'js', 'core.js'));
const H = C.H, D = C.D;
if (process.env.TZ !== 'Europe/Oslo') { console.error('Run with TZ=Europe/Oslo'); process.exit(1); }

let seed = 20261126;
const rnd = () => { seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648; };
const pick = a => a[Math.floor(rnd() * a.length)];
const int = (a, b) => a + Math.floor(rnd() * (b - a + 1));

// moments spread over 2025 to 2028, with extra ones around the clock changes in Oslo
const moments = [];
for (let i = 0; i < 300; i++) moments.push(Date.UTC(2025, 0, 1) + Math.floor(rnd() * 4 * 365 * D));
for (const t of [Date.UTC(2026, 2, 29, 0, 30), Date.UTC(2026, 2, 29, 1, 30), Date.UTC(2026, 9, 25, 0, 30), Date.UTC(2026, 9, 25, 1, 30), Date.UTC(2027, 2, 28, 22, 59)]) moments.push(t);
const dates = moments.map(ms => { const k = C.dayKey(ms), n = int(-400, 400); return { ms, key: k, monday: C.mondayOf(ms), n, plus: C.addDays(k, n) }; });

const planIds = ['13', '16', '18', '20', '23', '24', '36', 'custom', 'nope'];
const plans = [];
for (const id of planIds) for (const c of [undefined, 0, 9.5, 10.4, 12.5, 16, 22.6, 30]) { const p = C.planById(id, c); plans.push({ id, custom: c === undefined ? null : c, out: { id: p.id, fast: p.fast, eat: p.eat, label: C.planLabel(p) } }); }

const GOALS = [13, 13, 16, 16, 16, 18, 20, 23, 24, 36, 10, 12, 14, 15];
function regular(now) { // someone who fasts most days: long streaks, unlocks for first-timers, long fasts now and then
  const fasts = [], days = int(5, 70), goal = pick([13, 16, 16, 18]);
  for (let d = 0; d < days; d++) {
    if (rnd() < .12) continue;
    const g = rnd() < .06 ? pick([24, 36]) : goal, noon = new Date(now - d * D); noon.setHours(int(9, 13), int(0, 59), 0, 0);
    const end = noon.getTime(); if (end > now) continue;
    fasts.push({ id: 'r' + d, start: end - Math.round(g * pick([1, 1, 1, 1.02, .9]) * H), end, goalH: g, plan: String(g) });
  }
  return fasts;
}
function history(now) {
  if (rnd() < .35) return regular(now);
  const fasts = [], n = pick([0, 1, 2, 3, 4, 5, 6, 8, 10, 14, 20, 30]); let t = now - int(0, 30) * H;
  for (let i = 0; i < n; i++) {
    const goalH = pick(GOALS), len = goalH * pick([1, 1, 1, 1.05, 0.999, 0.98, 0.7, 0.5, 1.3]) * H;
    const end = t - int(0, 20) * H, start = Math.round(end - len);
    fasts.push({ id: 'f' + i, start, end, goalH, feel: pick([undefined, 'easy', 'ok', 'hard', 'bad']) });
    t = start - pick([2, 6, 8, 11, 20, 30, 50, 100, 200]) * H;
  }
  if (rnd() < .2) fasts.push({ id: 'cur', start: now - 3 * H, goalH: 16 }); // a fast still running
  return fasts.map(f => { const o = { ...f }; if (o.feel === undefined) delete o.feel; return o; });
}

const cases = [];
for (let i = 0; i < 260; i++) {
  const now = Date.UTC(2026, 0, 1) + Math.floor(rnd() * 2 * 365 * D);
  const fasts = history(now);
  const profile = { fastedBefore: rnd() < .45, safety: rnd() < .2 };
  const unwell = pick([null, null, null, now - 2 * D, now - 13 * D, now - 20 * D]);
  const unlocked = pick([{}, {}, { 24: now - 70 * D }, { 24: now - 10 * D, 36: now - 5 * D }]);
  const state = { fasts, unwell, unlocked };
  const today = C.dayKey(now), flexUsed = [];
  for (let d = 1; d < 20; d++) if (rnd() < .12) flexUsed.push(C.addDays(today, -d));
  const offs = [];
  if (rnd() < .4) offs.push({ id: 'o1', kind: pick(['travel', 'unwell']), start: now - int(0, 15) * D - int(0, 20) * H, days: int(1, 14) });
  if (rnd() < .2) offs.push({ id: 'o2', kind: 'unwell', start: now - int(5, 30) * D, days: 14, endedAt: now - int(0, 5) * D });
  const flexIn = pick([{ used: [] }, { bank: 0, mon: C.mondayOf(now - 30 * D), used: [] }, { bank: 2, mon: C.mondayOf(now - 3 * D), used: flexUsed.slice(0, 2) }, { bank: 1, used: flexUsed.slice() }]);
  const startMs = pick([undefined, now - 40 * D, now - 3 * D]);
  const refilled = C.flexRefill(JSON.parse(JSON.stringify(flexIn)), startMs, now);
  const d = new Date(now), y = d.getFullYear(), m = d.getMonth(), py = m ? y : y - 1, pm = m ? m - 1 : 11;
  const ok = C.offKeys(offs), act = C.offActive(offs, now);
  const cur = fasts.find(f => !f.end) || null;
  const blockState = { flex: { bank: refilled.bank, used: flexIn.used }, fasts, off: offs, cur };
  cases.push({
    now, fasts, profile, unwell, unlocked, flexUsed, offs, flexIn, startMs: startMs === undefined ? null : startMs,
    out: {
      isDone: fasts.filter(f => f.end).map(C.isDone),
      customMax: C.customMax(profile, state),
      planStatus: Object.fromEntries(['13', '16', '18', '20', '23', 'custom', '24', 'ramadan'].map(id => [id, C.planStatus(id, profile, state)])),
      long24: C.longStatus(24, profile, state, now),
      long36: C.longStatus(36, profile, state, now),
      streak: C.streak(fasts, flexUsed.concat(ok), now),
      days: Array.from({ length: 12 }, (_, j) => C.dayStatus(C.addDays(today, -j), fasts, flexUsed, ok)),
      totals: C.totals(fasts),
      weeks: C.weekAvgs(fasts, y, m),
      months: C.monthAvgs(fasts, y, m, 6),
      recap: C.monthRecap(fasts, py, pm, flexUsed, ok),
      offKeys: ok, offActive: act ? act.id : null, offDayNo: offs.length ? C.offDayNo(offs[0], now) : null,
      refill: { bank: refilled.bank, mon: refilled.mon },
      block: [0, 1, 2].map(j => C.flexBlock(C.addDays(today, -j), blockState, now)),
      feel: C.feelCount(fasts)
    }
  });
}

// the sun and the sky: places (listed cities, the phone's zone, a searched city, a shared location, the far north and south),
// sunrise and sunset, moon or sun, the sky stage and the next turn at many moments
const cityKeys = Object.keys(C.CITIES), zones = [...new Set(cityKeys.map(k => C.CITIES[k].zone))];
const sun = [];
for (let i = 0; i < 400; i++) {
  const at = Date.UTC(2025, 0, 1) + Math.floor(rnd() * 4 * 365 * D);
  const r = rnd();
  const place = r < .3 ? { key: pick(cityKeys) } : r < .45 ? { key: 'zone' } : r < .6 ? { key: 'pick', en: 'X', zh: 'X', lat: +(rnd() * 140 - 70).toFixed(2), lon: +(rnd() * 360 - 180).toFixed(2), zone: pick(zones) }
    : r < .75 ? { key: 'here', lat: +(rnd() * 120 - 60).toFixed(3), lon: +(rnd() * 60 - 10).toFixed(3), zone: pick(['Europe/Oslo', 'Europe/Oslo', 'Asia/Tokyo']) }
    : r < .85 ? { key: 'pick', en: 'Far', zh: 'Far', lat: pick([69.65, 78.22, -77.85, 64.13, -54.8]), lon: pick([18.96, 15.63, 166.67, -21.9, -68.3]), zone: pick(['Europe/Oslo', 'Arctic/Longyearbyen', 'Antarctica/McMurdo', 'America/Argentina/Ushuaia']) }
    : { key: pick(['nowhere', 'shanghai', 'auckland', 'buenosaires']) };
  const pi = C.placeInfo(place, at), st = C.sunTimes(pi, at), fj = C.solar(pi, at, 108);
  const hours = Array.from({ length: 8 }, () => at + Math.floor((rnd() * 48 - 24) * H)).map(t => {
    const h = C.placeHour(pi, t), tn = C.nextTurn(h, st);
    return { t, h, moon: C.moonAmt(h, st), sky: C.skyAt(h, st)[1], turn: [tn.k, tn.inH, tn.at] };
  });
  sun.push({ at, place, pi, sun: [st.rise, st.set, st.polar], fajr: [fj.rise, fj.set, fj.polar], hours });
}
const spots = ['Europe/Oslo', 'Asia/Calcutta', 'America/Argentina/Buenos_Aires', 'Africa/Asmera', 'Nowhere/City', '', 'UTC', 'Pacific/Auckland', 'Asia/Shanghai', 'America/Indianapolis'].map(z => ({ z, out: C.zoneSpot(z) }));
const bodies = [];
for (let i = 0; i < 80; i++) { const e = rnd() * 40 - 2, g = pick([13, 16, 18, 20, 23, 24, 36, 10.5]); bodies.push({ e, g, stage: C.bodyStage(e), shown: C.bodyShown(e, g), fill: C.discFill(e, g) }); }
// the city search ("Pick your city", "Another city") and the time zone's name, in both languages
const search = [];
for (const q of ['os', 'Oslo', 'norway', '挪威', '成都', 'sao', 'São', 'bogota', 'new', 'san fr', 'mecca', 'xi', 'london', 'zz', '', ' be ', 'Zürich', 'mun', 'ber', 'hong', '香', 'kat', 'Ho Chi'])
  for (const lang of ['en', 'zh']) search.push({ q, lang, out: C.searchCities(q, lang) });
const zoneNames = ['Europe/Oslo', 'Asia/Shanghai', 'America/Argentina/Buenos_Aires', 'Asia/Kathmandu', 'America/Lima', 'Asia/Calcutta', 'Pacific/Chatham', 'Etc/UTC', 'Nowhere/Here']
  .map(z => ({ z, en: C.zoneName(z, 'en'), zh: C.zoneName(z, 'zh') }));
const out = { tz: process.env.TZ, from: 'js/core.js', dates, plans, cases, sun, spots, bodies, search, zones: zoneNames };
fs.writeFileSync(path.join(__dirname, '..', 'test', 'goldens', 'core.json'), JSON.stringify(out));
console.log('wrote test/goldens/core.json:', dates.length, 'dates,', plans.length, 'plans,', cases.length, 'situations,', sun.length, 'skies');
