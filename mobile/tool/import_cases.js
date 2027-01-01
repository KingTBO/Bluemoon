// Writes test/fixtures/import_cases.json: files in the formats Lightly imports and what the web app's import (js/import.js)
// makes of them, so test/import_test.dart can check that the phone imports exactly the same fasts.
// Run with the phone tests' time zone: TZ=Europe/Oslo node tool/import_cases.js
const fs = require('fs'), path = require('path');
const I = require(path.join(__dirname, '../../js/import.js'));
// Times that can't be read are kept out of the start order here: JavaScript sorts them unpredictably, the phone puts them first.
const H = 3600000, now = Date.parse('2026-11-27T12:00:00Z');
const have = [{ id: 'h1', start: Date.parse('2026-11-20T18:00:00Z'), end: Date.parse('2026-11-21T10:00:00Z'), goalH: 16, plan: '16' }];
const iso = (ms) => new Date(ms).toISOString();
const zeroFs = { fasts: [
  { id: 'a', data: { id: 'a', start: '2026-11-01T19:00:00.000Z', endWithSeconds: '2026-11-02T11:05:31.123Z', goal: { hours: 16 }, isEnded: true } },
  { id: 'b', data: { id: 'b', start: '2026-11-02T19:00:00Z', end: 'soon', goal: { hours: 18 } } },
  { id: 'c', data: { id: 'c', start: 1762282800, end: 1762344000, goal: { hours: 13 } } },
  { id: 'd', data: { id: 'd', start: '2026-11-05T19:00:00Z', isEnded: false } },
  { id: 'e', data: { id: 'e', start: '2026-11-20T18:10:00Z', end: '2026-11-21T09:00:00Z', goal: { hours: 16 } } },
  { id: 'f', data: { id: 'f', start: '2026-11-21T20:00:00Z', end: '2026-11-22T13:00:00Z', goal: { hours: 16.6 } } },
  { id: 'g', data: { id: 'g', start: '2026-11-26T20:00:00Z', end: '2026-11-28T13:00:00Z', goal: { hours: 16 } } },
  { id: 'h', data: { id: 'h', start: '2026-11-10T20:00:00Z', end: '2026-11-10T20:05:00Z', goal: { hours: 16 } } },
] };
const zeroBio = { fast_data: [
  { FastID: 11, StartDTM: '2026-10-01 20:00:00', EndDTM: '2026-10-02 12:30:00', GoalHours: 16, IsEnded: true },
  { FastID: 12, StartDTM: '2026-10-03 20:00:00.123456', EndDTM: '2026-10-04 14:00:00', GoalHours: 18 },
  { FastID: 13, StartDTM: '2026-10-05 20:00:00', EndDTM: null, GoalHours: 16, IsEnded: false },
  { FastID: 14, StartDTM: '2026-10-06T20:00:00+02:00', EndDTM: '2026-10-07T21:00:00+02:00', GoalHours: 24 },
] };
const backup = { v: 1, fasts: [{ id: 'x1', start: now - 50 * H, end: now - 34 * H, goalH: 16, plan: '16', feel: 'easy' }, { id: 'h1', start: have[0].start, end: have[0].end, goalH: 16 }] };
const texts = [
  JSON.stringify(zeroFs), JSON.stringify(zeroBio), JSON.stringify(backup),
  'start,end,goal_hours,felt\n2026-09-01 20:00,2026-09-02 12:00,16,okay\n2026-09-03 20:00,2026-09-04 14:30,"18",Hard\n2026-09-05 20:00,,16,\n',
  '﻿Start Time;End Time;Target\n2026-08-01T20:00;2026-08-02T13:00;16h\n2026-08-03T20:00;2026-08-04T10:00;abc\n',
  'id\tbegin\tstop\n7\t1754000000000\t1754057600000\n8\t1754100000\t1754160000\n',
  JSON.stringify([{ started: iso(now - 30 * H), ended: iso(now - 14 * H), hours: 16, id: 'q' }, { started: iso(now - 80 * H), ended: iso(now - 60 * H) }]),
  JSON.stringify({ records: [{ from: '2026-07-01', to: '2026-07-02', feeling: 'easy' }] }),
  'not a csv', '{bad json', '   ', 'start,end\n',
];
const cases = texts.map((text) => { const r = I.parse(text); return { text, res: r.error ? { error: r.error } : { source: r.source, open: r.open, n: r.items.length }, plan: r.error ? null : I.plan(r, have, null, ['zero:f'], now) }; });
// Export my fasts, Spreadsheet: the same lines the web app writes (a running fast and a broken one are left out).
const exp = [
  { id: 'e2', start: now - 30 * H, end: now - 13.5 * H, goalH: 16.5, plan: 'custom', feel: 'ok' },
  { id: 'e1', start: now - 80 * H, end: now - 64 * H + 60000, goalH: 16, plan: '16', feel: 'hard' },
  { id: 'e3', start: now - 10 * H, end: now - 9 * H, goalH: 0, plan: 'a, "b"' },
  { id: 'e4', start: now - 5 * H, end: null, goalH: 16 },
  { id: 'e5', start: now - 3 * H, end: now - 4 * H, goalH: 16 },
];
fs.writeFileSync(path.join(__dirname, '../test/fixtures/import_cases.json'), JSON.stringify({ now, have, gone: ['zero:f'], cases, exp, csv: I.toCsv(exp) }, null, 1) + '\n');
console.log(cases.length + ' cases');
