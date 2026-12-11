// Draws 轻伴's 节后轻断季 tab bar icons (lib/ui/spring_icons.dart, "甲 吉祥四物") into the template pictures Apple's tab bar
// needs: ios/Runner/Assets.xcassets/Spring{Sun,Moon,Days,Friends,Me}{,On}.imageset, each 29 x 29 points at @2x and @3x,
// black on transparent (UIKit tints a template picture like an SF Symbol). The drawing steps are read from the Dart file,
// so the Android bar (drawn by Flutter) and the iPhone bar (these pictures) stay the same picture.
//
//   node tool/spring_tab_icons.mjs            (from mobile/; needs Playwright with Chromium)
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { createRequire } from 'node:module';
import { execSync } from 'node:child_process';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
// Playwright from this folder, or else the machine's global one (npm root -g)
const { chromium } = (() => {
  try { return createRequire(import.meta.url)('playwright'); } catch (_) {
    return createRequire(join(execSync('npm root -g').toString().trim(), 'x'))('playwright');
  }
})();
const dart = readFileSync(join(root, 'lib/ui/spring_icons.dart'), 'utf8');

// the Dart constants (_teeth, _fishBody, _fishTail) and the art map, read as text
const consts = {};
for (const m of dart.matchAll(/static const (_\w+) = ((?:'[^']*'\s*)+);/g)) consts[m[1]] = m[2].match(/'([^']*)'/g).map(s => s.slice(1, -1)).join('');
const fill = s => s.replace(/\$(_\w+)/g, (_, n) => consts[n]);
const artSrc = dart.slice(dart.indexOf('art = {'), dart.indexOf('};', dart.indexOf('art = {')));
const art = {};
for (const m of artSrc.matchAll(/'(\w+)': \(\s*((?:'[^']*'\s*)+),\s*((?:'[^']*'\s*)+),?\s*\)/g)) {
  const join = s => fill(s.match(/'([^']*)'/g).map(x => x.slice(1, -1)).join(''));
  art[m[1]] = [join(m[2]), join(m[3])];
}
if (Object.keys(art).length !== 5) throw new Error('expected five icons, read ' + Object.keys(art));

function parse(steps) {
  return steps.split('|').map(raw => {
    let s = raw.trim(), at = null;
    if (s.startsWith('@')) {
      const sp = s.indexOf(' ');
      at = s.slice(1, sp).split(',').map(Number);
      s = s.slice(sp + 1);
    }
    const colon = s.indexOf(':'), head = s.slice(0, colon);
    return { kind: head[0], width: head.length > 1 ? Number(head.slice(1)) : 1.7, data: s.slice(colon + 1), at };
  });
}

// the same steps as SVG: plain steps in black, cut-out steps as black on a white mask over the whole icon
function svg(steps) {
  let body = '', cut = '';
  for (const st of parse(steps)) {
    const stroke = 'skc'.includes(st.kind), isCut = 'kKx'.includes(st.kind), circle = 'cox'.includes(st.kind);
    const paint = stroke
      ? `fill="none" stroke="${isCut ? '#000' : '#000'}" stroke-width="${st.width}" stroke-linecap="round" stroke-linejoin="round"`
      : `fill="#000"`;
    let el;
    if (circle) {
      const [cx, cy, r] = st.data.split(' ').map(Number);
      el = `<circle cx="${cx}" cy="${cy}" r="${r}" ${paint}/>`;
    } else {
      el = `<path d="${st.data}" ${paint}/>`;
    }
    if (st.at) el = `<g transform="translate(${st.at[0]} ${st.at[1]}) rotate(${st.at[2]})">${el}</g>`;
    if (isCut) cut += el; else body += el;
  }
  return `<svg xmlns="http://www.w3.org/2000/svg" width="29" height="29" viewBox="-14.5 -14.5 29 29">` +
    `<defs><mask id="m"><rect x="-14.5" y="-14.5" width="29" height="29" fill="#fff"/>${cut}</mask></defs>` +
    `<g mask="url(#m)">${body}</g></svg>`;
}

const b = await chromium.launch();
try {
  for (const [kind, pair] of Object.entries(art)) {
    for (const on of [false, true]) {
      const name = `Spring${kind[0].toUpperCase()}${kind.slice(1)}${on ? 'On' : ''}`;
      const dir = join(root, 'ios/Runner/Assets.xcassets', `${name}.imageset`);
      mkdirSync(dir, { recursive: true });
      const images = [];
      for (const scale of [2, 3]) {
        const ctx = await b.newContext({ viewport: { width: 29, height: 29 }, deviceScaleFactor: scale });
        const p = await ctx.newPage();
        await p.setContent(`<html><body style="margin:0;background:transparent">${svg(pair[on ? 1 : 0])}</body></html>`);
        const file = `${name}@${scale}x.png`;
        await p.screenshot({ path: join(dir, file), omitBackground: true, clip: { x: 0, y: 0, width: 29, height: 29 } });
        await ctx.close();
        images.push({ idiom: 'universal', filename: file, scale: `${scale}x` });
      }
      writeFileSync(join(dir, 'Contents.json'), JSON.stringify({
        images,
        info: { version: 1, author: 'tool/spring_tab_icons.mjs' },
        properties: { 'template-rendering-intent': 'template', 'preserves-vector-representation': false },
      }, null, 2) + '\n');
      console.log('drew', name);
    }
  }
} finally {
  await b.close();
}
