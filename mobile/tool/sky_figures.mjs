// Writes lib/core/sky_figures.g.dart: what makes Today's night sky readable as the real one (0.300.0; Tengbo,
// 2026-12-22: "我完全看不出这个是真实星空 … 它看起来 毫无关系 就很普通", and picked "转向星座 + 按住看连线" from a page
// that moves): the lines of the constellations people know, and the Milky Way as a faint light.
//
// Both come from d3-celestial (https://github.com/ofrohn/d3-celestial; BSD 3-Clause, © 2015 Olaf Frohn,
// assets/licenses/d3-celestial.txt), the project the star catalogue is from: data/constellations.lines.json (the
// figures' lines) and data/mw.json (the Milky Way's outline at five brightnesses).
//
//   curl -O https://raw.githubusercontent.com/ofrohn/d3-celestial/master/data/constellations.lines.json
//   curl -O https://raw.githubusercontent.com/ofrohn/d3-celestial/master/data/mw.json
//   node tool/sky_figures.mjs <constellations.lines.json> <mw.json>                             (from mobile/)
//
// The files are checked against the copies this was made from, so a changed source is noticed and not taken silently.
import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const [linesSrc, mwSrc] = process.argv.slice(2);
if (!linesSrc || !mwSrc) throw new Error('usage: node tool/sky_figures.mjs <constellations.lines.json> <mw.json>');
const read = (path, want, name) => {
  const raw = readFileSync(path);
  const sha = createHash('sha256').update(raw).digest('hex');
  if (sha !== want) throw new Error(`${name} is not the copy this was made from (sha256 ${sha}); look at what changed, then update its SHA`);
  return JSON.parse(raw.toString('utf8'));
};

// The figures people know by sight or by name: the twelve of the zodiac, the great ones of each season and the
// Southern Cross. The other sixty are left out: their lines would only make a net over the sky.
const KNOWN = 'Ori Tau Gem CMa CMi Leo Aur Per Cas UMa UMi Cyg Lyr Aql Sco Sgr Peg And Boo Vir Ari Cnc Psc Cap Aqr Lib CrB Her Cru'.split(' ');
const lines = read(linesSrc, '294f66bef5d5cf50b1e17f16d2efa1d97a15131612c68dd935adef6e7373e13c', 'constellations.lines.json');
const figs = KNOWN.map((id) => {
  const f = lines.features.find((x) => x.id === id);
  if (!f) throw new Error(`no lines for ${id}`);
  // each line: right ascension (0 to 360) and declination, in hundredths of a degree, one after the other
  return [id, f.geometry.coordinates.map((l) => l.flatMap(([ra, dec]) => [Math.round((((ra % 360) + 360) % 360) * 100), Math.round(dec * 100)]))];
});

// The Milky Way. The source gives five outlines, each inside the one before. They are filled on a flat picture of the
// whole sky seen from over the galaxy's north pole (so the band is a ring and never meets the picture's edge), each
// outline's rings taken together odd-even (an island inside a hole is light again), added up, and read off as a map in
// the galaxy's own longitude and latitude: 1.5 degrees a cell, 45 degrees to either side of its plane.
const mw = read(mwSrc, 'aee221a7a0e879418e685de00c3e68fbdfac5667c0a8aab74929ef9cf4aab4fb', 'mw.json');
const R = Math.PI / 180, S = 3, C = 180 * S, N = 2 * C + 1;
const RAGP = 192.85948 * R, DEGP = 27.12825 * R, LCP = 122.93192 * R;
const toGal = (ra, dec) => {
  const sb = Math.sin(dec) * Math.sin(DEGP) + Math.cos(dec) * Math.cos(DEGP) * Math.cos(ra - RAGP);
  const l = LCP - Math.atan2(Math.cos(dec) * Math.sin(ra - RAGP), Math.sin(dec) * Math.cos(DEGP) - Math.cos(dec) * Math.sin(DEGP) * Math.cos(ra - RAGP));
  return [l, Math.asin(Math.max(-1, Math.min(1, sb)))];
};
const plane = (l, b) => {
  const r = (90 - b / R) * S;
  return [C + r * Math.cos(l), C + r * Math.sin(l)];
};
const WEIGHT = [0.16, 0.2, 0.22, 0.22, 0.2];
const sum = new Float32Array(N * N);
mw.features.forEach((f, level) => {
  const on = new Uint8Array(N * N);
  for (const poly of f.geometry.coordinates) {
    for (const ring of poly) {
      const pts = ring.map(([ra, dec]) => plane(...toGal(ra * R, dec * R)));
      // every row of the picture: where the ring crosses it, and the cells between each pair of crossings turn over
      const rows = Array.from({ length: N }, () => []);
      for (let i = 0; i < pts.length; i++) {
        const [x0, y0] = pts[i], [x1, y1] = pts[(i + 1) % pts.length];
        if (y0 === y1) continue;
        const lo = Math.min(y0, y1), hi = Math.max(y0, y1);
        for (let y = Math.max(0, Math.ceil(lo - 0.5)); y <= Math.min(N - 1, Math.ceil(hi - 0.5) - 1); y++) rows[y].push(x0 + ((y + 0.5 - y0) * (x1 - x0)) / (y1 - y0));
      }
      rows.forEach((xs, y) => {
        xs.sort((a, b) => a - b);
        for (let k = 0; k + 1 < xs.length; k += 2) for (let x = Math.max(0, Math.ceil(xs[k] - 0.5)); x <= Math.min(N - 1, Math.ceil(xs[k + 1] - 0.5) - 1); x++) on[y * N + x] ^= 1;
      });
    }
  }
  for (let i = 0; i < on.length; i++) sum[i] += on[i] * WEIGHT[level];
});
const COLS = 240, ROWS = 60, CELL = 1.5, HALF = 45;
let map = new Float32Array(COLS * ROWS);
for (let r = 0; r < ROWS; r++) {
  for (let c = 0; c < COLS; c++) {
    let v = 0;
    // nine readings a cell
    for (const dl of [-0.5, 0, 0.5]) for (const db of [-0.5, 0, 0.5]) {
      const [x, y] = plane((c * CELL + dl) * R, (-HALF + (r + 0.5) * CELL + db) * R);
      v += sum[Math.round(y) * N + Math.round(x)];
    }
    map[r * COLS + c] = v / 9;
  }
}
// softened, so it is a light and not a drawing of outlines (round the ring in longitude, to the edge in latitude)
const K = [1, 4, 6, 4, 1].map((v) => v / 16);
for (let pass = 0; pass < 2; pass++) {
  for (const along of [true, false]) {
    const out = new Float32Array(COLS * ROWS);
    for (let r = 0; r < ROWS; r++) for (let c = 0; c < COLS; c++) {
      let v = 0;
      for (let k = -2; k <= 2; k++) v += K[k + 2] * (along ? map[r * COLS + ((c + k + COLS) % COLS)] : map[Math.max(0, Math.min(ROWS - 1, r + k)) * COLS + c]);
      out[r * COLS + c] = v;
    }
    map = out;
  }
}
const bytes = Buffer.from(Array.from(map, (v) => Math.max(0, Math.min(255, Math.round(v * 255)))));
const b64 = bytes.toString('base64');
const b64Lines = [];
for (let i = 0; i < b64.length; i += 110) b64Lines.push(`    '${b64.slice(i, i + 110)}'`);

writeFileSync(
  join(root, 'lib/core/sky_figures.g.dart'),
  `// GENERATED by tool/sky_figures.mjs from d3-celestial's constellations.lines.json and mw.json. Do not edit by hand.
//
// The constellations' lines and the Milky Way's outline: d3-celestial (https://github.com/ofrohn/d3-celestial),
// BSD 3-Clause, Copyright (c) 2015, Olaf Frohn (assets/licenses/d3-celestial.txt).

/// The lines of the ${figs.length} constellations people know. Each line is right ascension (0 to 360) and declination
/// (J2000), in hundredths of a degree, one point after the other.
const skyLines = <String, List<List<int>>>{
${figs.map(([id, ls]) => `  '${id}': [\n${ls.map((l) => `    [${l.join(', ')}],`).join('\n')}\n  ],`).join('\n')}
};

/// The Milky Way as a map in the galaxy's own longitude (0 to 360 degrees, [milkyCols] cells, the first cell's middle
/// at 0) and latitude (${-HALF} to ${HALF} degrees, [milkyRows] cells): one byte a cell, row after row from the south,
/// 0 for dark sky and 255 for its brightest. In base64.
const milkyCols = ${COLS}, milkyRows = ${ROWS};
const milkyCell = ${CELL}, milkyHalf = ${HALF}.0;
const milkyMap =
${b64Lines.join('\n')};
`,
);
const peak = Math.max(...bytes), lit = bytes.filter((v) => v > 12).length;
console.log(`${figs.length} figures, ${figs.reduce((n, [, ls]) => n + ls.reduce((m, l) => m + l.length / 2, 0), 0)} points; Milky Way ${COLS}x${ROWS}, peak ${peak}, ${Math.round((100 * lit) / bytes.length)}% lit -> lib/core/sky_figures.g.dart`);
