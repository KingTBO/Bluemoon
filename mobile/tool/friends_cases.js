// Writes test/fixtures/friends_cases.json: what the web app's Friends rules (js/friends.js), star signs (js/zodiac.js) and QR
// codes (js/qr.js) answer for a set of inputs, so test/friends_test.dart can check the phone gives exactly the same answers.
// Run with the phone tests' time zone: TZ=Europe/Oslo node tool/friends_cases.js
const fs = require('fs'), path = require('path');
const F = require(path.join(__dirname, '../../js/friends.js'));
const Z = require(path.join(__dirname, '../../js/zodiac.js'));
const Q = require(path.join(__dirname, '../../js/qr.js'));
const H = 3600000, now = Date.parse('2026-11-27T12:00:00Z');
const rows = [
  { status: 'fasting', goal_hours: 16, progress: 0.42 }, { status: 'reached', goal_hours: 18 }, { status: 'fasted', goal_hours: 16.5, progress: 0.8 },
  { status: 'fasted', goal_hours: null, progress: 2 }, { status: 'resting', goal_hours: 16 }, { status: 'none' }, { status: 'odd' }, { status: 'fasting', goal_hours: 0, progress: -1 },
];
const text = [];
for (const lang of ['en', 'zh']) {
  for (const r of rows) text.push({ row: r, lang, rowText: F.rowText(r, lang), disc: F.disc(r) });
}
const summaries = [];
for (const lang of ['en', 'zh']) for (const n of [0, 1, 3, rows.length]) summaries.push({ n, lang, label: lang === 'zh' ? '今天' : 'Today', out: F.summary(rows.slice(0, n), lang === 'zh' ? '今天' : 'Today', lang) });
const codeIn = ['k7qm-4xd9', 'K7QM 4XD9', 'k7qm4xd1', 'ABCDEFGH', 'abc', '', '22222222', 'IOL00000', 'https://x.dev/?join=k7qm4xd9', 'https://x.dev/a?b=1&join=K7QM-4XD9#z', 'https://x.dev/?join=%4B7QM4XD9', 'https://x.dev/?join=%E0%A4%A', 'see ?join=bad'];
const codes = codeIn.map((s) => ({ s, norm: F.normalizeCode(s), valid: F.validCode(s), fmt: F.formatCode(s), search: F.codeFromSearch(s.slice(Math.max(0, s.indexOf('?')))), link: F.joinLink('https://lightly.app/x?y=1#z', s) }));
const names = ['  Tengbo  ', 'a   b\tc', '', '   ', 'x'.repeat(30), '名字名字'].map((s) => ({ s, clean: F.cleanName(s), valid: F.validName(s), clean32: F.cleanName(s, 32), valid32: F.validName(s, 32) }));
// states: a phone in a few situations
const fasts = [
  { id: 'a', start: now - 6 * 24 * H - 20 * H, end: now - 6 * 24 * H - 3 * H, goalH: 16, plan: '16' },
  { id: 'b', start: now - 4 * 24 * H - 18 * H, end: now - 4 * 24 * H - 8 * H, goalH: 16, plan: '16' },
  { id: 'c', start: now - 3 * 24 * H - 18 * H, end: now - 3 * 24 * H - 2 * H, goalH: 14, plan: 'ramadan' },
  { id: 'd', start: now - 3 * 24 * H - 40 * H, end: now - 3 * 24 * H - 30 * H, goalH: 18, plan: '18' },
  { id: 'e', start: now - 2 * 24 * H - 18 * H, end: now - 2 * 24 * H - 1 * H, goalH: 16.5, plan: 'custom' },
];
const today = F.weekDays(require(path.join(__dirname, '../../js/core.js')).dayKey(now));
const states = [
  { fasts, cur: null, flex: { used: [] }, off: [] },
  { fasts, cur: { start: now - 5 * H, goalH: 16, planId: '16' }, flex: { used: [today[5]] }, off: [] },
  { fasts, cur: { start: now - 5 * H, goalH: 14, planId: 'ramadan' }, flex: { used: [] }, off: [] },
  { fasts, cur: null, flex: { used: [today[6]] }, off: [] },
  { fasts, cur: { start: now - 5 * H, goalH: 16, planId: '16' }, flex: { used: [] }, off: [{ id: 'o', kind: 'trip', start: now - 2 * 24 * H, days: 3 }] },
  { fasts, cur: null, flex: { used: [] }, off: [{ id: 'o', kind: 'sick', start: now - 5 * 24 * H, days: 2 }, { id: 'p', kind: 'trip', start: now - 24 * H, days: 4, endedAt: now - 2 * H }] },
].map((S) => ({ S, out: F.payload(S, now) }));
// star signs, every month's edges
const days = [];
for (let m = 1; m <= 12; m++) for (const d of [1, 18, 19, 20, 21, 22, 23, 28]) days.push(`2026-${String(m).padStart(2, '0')}-${String(d).padStart(2, '0')}`);
const zodiac = days.map((d) => { const s = Z.signAt(d); return { d, k: s.k, en: Z.caption(s, 'en'), zh: Z.caption(s, 'zh'), name: Z.name(s, 'zh') }; });
const layouts = Z.SIGNS.map((s) => ({ k: s.k, l: Z.layout(s, 0), up: Z.layout(s, 40) }));
const qrIn = ['K7QM4XD9', 'https://lightly-fasting-app.tengbo-zhuang.workers.dev/?join=K7QM4XD9', 'hello', 'x'.repeat(60), 'é'.repeat(70), 'y'.repeat(150), 'z'.repeat(213)];
const qr = qrIn.map((t) => ({ t, m: Q.matrix(t).map((r) => r.map((b) => (b ? '1' : '0')).join('')) }));
fs.writeFileSync(path.join(__dirname, '../test/fixtures/friends_cases.json'), JSON.stringify({ now, text, summaries, codes, names, states, zodiac, layouts, qr }, null, 0) + '\n');
console.log('friends cases:', text.length, summaries.length, codes.length, states.length, zodiac.length, qr.length);
