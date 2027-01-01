// Writes test/fixtures/merge_cases.json: pairs of app states and what the web app's merge() (js/cloud.js) makes of them,
// so test/merge_test.dart can check that the phone merges a backup exactly like the web app. Run: node tool/merge_cases.js
const fs = require('fs'), path = require('path');
const CL = require(path.join(__dirname, '../../js/cloud.js'));
let seed = 7;
const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const pick = (xs) => xs[Math.floor(rnd() * xs.length)];
const T = 1763000000000, H = 3600000;
function fasts(ids) { return ids.filter(() => rnd() < .7).map((id) => ({ id, start: T + Math.floor(rnd() * 20) * H, end: T + 30 * H, goalH: pick([13, 16, 18]), plan: pick(['16', 'custom', 'ramadan']), ...(rnd() < .3 ? { feel: pick(['easy', 'ok', 'hard']) } : {}) })); }
function state() {
  const ids = ['a1', 'b2', 'c3', 'd4', 'e5', 'f6'];
  const s = {
    v: 1, lang: pick(['en', 'zh']), theme: pick(['auto', 'dark']), onboarded: rnd() < .8, planId: pick(['16', '18', 'custom']), customH: pick([14, 16]),
    profile: { fastedBefore: pick([true, false, null]), safety: false, care: [] }, prefs: { sound: rnd() < .5, haptics: true, tl: pick(['arc', 'strip']) },
    fasts: fasts(ids), del: ids.filter(() => rnd() < .15), flex: { bank: pick([0, 1, 2]), mon: '2026-11-16', used: ['2026-11-0' + pick([1, 2, 3]), '2026-11-1' + pick([1, 2])] },
    startedAt: pick([null, T - 9 * H, T - 3 * H]), place: pick([{ key: 'zone' }, { key: 'here', lat: 59.9, lon: 10.7 }, { key: 'here', lat: null, lon: null }, { key: 'oslo' }]),
    off: ['o1', 'o2'].filter(() => rnd() < .5).map((id) => ({ id, kind: 'rest', start: T - pick([2, 5]) * 24 * H, days: 3, ...(rnd() < .5 ? { endedAt: T } : {}) })),
    unwell: pick([null, 0, T - H, T - 5 * H]), unlocked: rnd() < .5 ? { 24: T - pick([1, 9]) * H } : {}, mod: pick([0, T, T + H, T + 2 * H]),
    cur: rnd() < .4 ? { start: T + 40 * H, goalH: 16, planId: '16', reached: false } : null, name: pick([null, 'Tengbo']), ramOff: [], pray: { m: 'mwl', asr: 1, rem: [] },
  };
  if (rnd() < .2) delete s.mod; if (rnd() < .2) delete s.del; if (rnd() < .2) delete s.off;
  return s;
}
const cases = [];
for (let i = 0; i < 60; i++) { const a = state(), b = state(); cases.push({ a, b, out: CL.merge(a, b) }); }
fs.writeFileSync(path.join(__dirname, '../test/fixtures/merge_cases.json'), JSON.stringify(cases) + '\n');
console.log(cases.length + ' cases written');
