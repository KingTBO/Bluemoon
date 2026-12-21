// Draws 轻伴's everyday tab bar icons (Phosphor, lib/ui/ph.dart) into the template pictures Apple's tab bar needs on
// iOS 26: ios/Runner/Assets.xcassets/Ph{Moon,Sun,Days,Friends,Me}{,On}.imageset, each 29 x 29 points at @2x and @3x,
// black on transparent (UIKit tints a template picture like an SF Symbol). The drawings are read from the Dart file, so
// the bars Flutter draws and Apple's bar show the same picture: the regular drawing, and the filled one for the chosen
// tab. In 节后轻断季 the bar wears 吉祥四物 instead (tool/spring_tab_icons.mjs).
//
//   node tool/ph_tab_icons.mjs            (from mobile/; needs Playwright with Chromium)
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
const dart = readFileSync(join(root, 'lib/ui/ph.dart'), 'utf8');
const consts = {};
for (const m of dart.matchAll(/static const (\w+) = '@([^']+)';/g)) consts[m[1]] = m[2].split(';');
const tabs = {};
for (const m of dart.match(/static const tabs = \{([^}]+)\}/)[1].matchAll(/'(\w+)': (\w+)/g)) tabs[m[1]] = consts[m[2]];
if (Object.keys(tabs).length !== 5 || Object.values(tabs).some(t => !t || t.length !== 3)) throw new Error('expected five icons, each with a filled drawing');

// 26 points of Phosphor's 256 box, centred in the 29-point picture: the ink is about 21 points across, as 吉祥四物's is
const SIZE = 26, BOX = 29;
const svg = d => `<svg xmlns="http://www.w3.org/2000/svg" width="${BOX}" height="${BOX}" viewBox="0 0 ${BOX} ${BOX}">` +
  `<g transform="translate(${(BOX - SIZE) / 2} ${(BOX - SIZE) / 2}) scale(${SIZE / 256})"><path d="${d}" fill="#000"/></g></svg>`;

const b = await chromium.launch();
try {
  for (const [kind, t] of Object.entries(tabs)) {
    for (const on of [false, true]) {
      const name = `Ph${kind[0].toUpperCase()}${kind.slice(1)}${on ? 'On' : ''}`;
      const dir = join(root, 'ios/Runner/Assets.xcassets', `${name}.imageset`);
      mkdirSync(dir, { recursive: true });
      const images = [];
      for (const scale of [2, 3]) {
        const ctx = await b.newContext({ viewport: { width: BOX, height: BOX }, deviceScaleFactor: scale });
        const p = await ctx.newPage();
        await p.setContent(`<html><body style="margin:0;background:transparent">${svg(t[on ? 2 : 0])}</body></html>`);
        const file = `${name}@${scale}x.png`;
        await p.screenshot({ path: join(dir, file), omitBackground: true, clip: { x: 0, y: 0, width: BOX, height: BOX } });
        await ctx.close();
        images.push({ idiom: 'universal', filename: file, scale: `${scale}x` });
      }
      writeFileSync(join(dir, 'Contents.json'), JSON.stringify({
        images,
        info: { version: 1, author: 'tool/ph_tab_icons.mjs' },
        properties: { 'template-rendering-intent': 'template', 'preserves-vector-representation': false },
      }, null, 2) + '\n');
      console.log('drew', name);
    }
  }
} finally {
  await b.close();
}
