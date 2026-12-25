// Draws the widgets' disc pictures into ios/LightlyLive/Assets.xcassets (Widget{Moon,Sun,InkMoon,InkSun}{,Dark}, 128 pt
// at 3x and 2x) with the app's own orb shader. Run from mobile/ after changing shaders/orb.frag or the maps:
//   node tool/widgets/discs/render.mjs
// Needs Playwright (Chromium) and Python with Pillow for the 2x copies.
import { createServer } from 'node:http';
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { extname, join, resolve } from 'node:path';
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';
const { chromium } = createRequire(import.meta.url)('playwright');
const root = resolve('.'), here = resolve('tool/widgets/discs');
const types = { '.html': 'text/html', '.js': 'text/javascript', '.jpg': 'image/jpeg', '.frag': 'text/plain' };
const server = createServer((q, r) => {
  const u = decodeURIComponent(q.url.split('?')[0]);
  const f = u.startsWith('/shaders/') || u.startsWith('/assets/') ? join(root, u) : join(here, u === '/' ? 'index.html' : u);
  try { r.writeHead(200, { 'content-type': types[extname(f)] || 'application/octet-stream' }); r.end(readFileSync(f)); } catch { r.writeHead(404); r.end(); }
}).listen(0);
const port = server.address().port;
const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const p = await b.newPage();
await p.goto(`http://localhost:${port}/`);
await p.waitForFunction(() => window.OUT, null, { timeout: 120000 });
const out = await p.evaluate(() => window.OUT);
await b.close(); server.close();
for (const [k, v] of Object.entries(out)) {
  const dir = `ios/LightlyLive/Assets.xcassets/${k}.imageset`, name = k.replace(/[A-Z]/g, (c, i) => (i ? '-' : '') + c.toLowerCase());
  mkdirSync(dir, { recursive: true });
  writeFileSync(`${dir}/${name}@3x.png`, Buffer.from(v.split(',')[1], 'base64'));
  execFileSync('python3', ['-c', `from PIL import Image; Image.open('${dir}/${name}@3x.png').resize((256, 256), Image.LANCZOS).save('${dir}/${name}@2x.png', optimize=True)`]);
  writeFileSync(`${dir}/Contents.json`, JSON.stringify({ images: [{ idiom: 'universal', scale: '1x' }, { idiom: 'universal', filename: `${name}@2x.png`, scale: '2x' }, { idiom: 'universal', filename: `${name}@3x.png`, scale: '3x' }], info: { author: 'xcode', version: 1 } }));
  console.log('drew', k);
}
