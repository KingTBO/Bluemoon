#!/usr/bin/env node
// 小红书账号「日落停筷」的头像和主页背景图。
//   node marketing/xiaohongshu/profile/profile.mjs
// 写出 profile/avatar.png（1080 × 1080，小红书裁成圆形）和 profile/background.png（2000 × 1600，5:4）。
// 颜色来自 ../tokens.json，字体是 ../.fonts 里的思源宋体（没有就先跑一次 ../render.mjs，它会下载并核对）。
// Tengbo 2026-12-16 picked the avatar "A 落日与筷" and the background "乙 一句话" from a board of three each.
import { createRequire } from 'node:module';
import { execSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url)), ROOT = join(HERE, '..');
const stop = msg => { console.error('\n✗ ' + msg + '\n'); process.exit(1); };
const { chromium } = (() => {
  const req = createRequire(import.meta.url);
  try { return req('playwright'); } catch (_) {
    try { return createRequire(join(execSync('npm root -g').toString().trim(), 'x'))('playwright'); } catch (_) {
      stop('找不到 Playwright。装一次：npm i -g playwright && npx playwright install chromium');
    }
  }
})();
const fontFile = join(ROOT, '.fonts', 'NotoSerifSC-VF.ttf');
if (!existsSync(fontFile)) stop('还没有字体文件。先跑一次：node marketing/xiaohongshu/render.mjs');
const c = Object.fromEntries(Object.entries(JSON.parse(readFileSync(join(ROOT, 'tokens.json'), 'utf8')).colors).map(([k, v]) => [k, v.value]));
const font = pathToFileURL(fontFile).href;

// The same pale paper fibres as the cards (templates/card.js), same seed.
const grain = (w, h) => `<canvas id="g" width="${w}" height="${h}" style="position:absolute;inset:0"></canvas>
<script>(() => { const g = document.getElementById('g').getContext('2d'); let seed = 20270214;
const rnd = () => { seed = (seed + 0x6D2B79F5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
g.lineCap = 'round';
for (let i = 0, n = Math.round(${w} * ${h} / 8000); i < n; i++) { const x = rnd() * ${w}, y = rnd() * ${h}, a = rnd() * Math.PI, len = 14 + rnd() * 46, bend = (rnd() - .5) * 14;
const dx = Math.cos(a) * len, dy = Math.sin(a) * len; g.strokeStyle = '${c.ink}'; g.globalAlpha = .018 + rnd() * .024; g.lineWidth = .8 + rnd() * .5;
g.beginPath(); g.moveTo(x, y); g.quadraticCurveTo(x + dx / 2 - dy / len * bend, y + dy / 2 + dx / len * bend, x + dx, y + dy); g.stroke(); } })();</script>`;
const page = (w, h, svg) => `<!doctype html><meta charset="utf-8"><style>
@font-face { font-family: S; src: url("${font}"); font-weight: 200 900; }
html, body { margin: 0; } body { position: relative; width: ${w}px; height: ${h}px; overflow: hidden; background: ${c.paper}; font-family: S; font-synthesis: none; -webkit-font-smoothing: antialiased; }
svg { position: absolute; inset: 0; }
</style>${grain(w, h)}<svg viewBox="0 0 ${w} ${h}">${svg}</svg>`;

// One chopstick lying flat: a long bar, thin at the tip (left), thicker at the hand end (right).
const stick = (x0, x1, y, t0, t1) => `<path d="M${x0} ${y + (t1 - t0) / 2} L${x1 - t1 / 2} ${y} A${t1 / 2} ${t1 / 2} 0 0 1 ${x1 - t1 / 2} ${y + t1} L${x0} ${y + (t1 + t0) / 2} A${t0 / 2} ${t0 / 2} 0 0 1 ${x0} ${y + (t1 - t0) / 2} Z" fill="${c.ink}"/>`;

const pictures = {
  // 头像：一轮落日沉到一双平放的筷子后面。Everything sits well inside the round crop (radius 540).
  'avatar.png': [1080, 1080, `
    <clipPath id="h"><rect width="1080" height="640"/></clipPath>
    <circle cx="540" cy="592" r="214" fill="${c.seal}" clip-path="url(#h)"/>
    ${stick(206, 846, 630, 14, 27)}${stick(236, 876, 678, 14, 27)}`],
  // 背景：竖排的名字和一行「不催你」。位置是照 Tengbo 2026-12-16 的主页截图（440 pt 宽的 iPhone）量出来的：
  // 小红书把图按宽度铺满，再往上提一点（屏幕 y ≈ 0.22 × 图的 y − 21 pt）。顶部按钮到 93 pt，名字和小红书号在左边到 x ≈ 268 pt，
  // 关注数那一行从 230 pt 起，简介在它下面通栏。空着的只有右边这一块：图上 x 1480–1800，y 590–1075。字都放在里面。
  'background.png': [2000, 1600, `
    <circle cx="1697" cy="616" r="26" fill="${c.seal}"/>
    <g font-family="S" text-anchor="middle">
      <g fill="${c.ink}" font-weight="900" font-size="90"><text x="1697" y="749">日</text><text x="1697" y="853">落</text><text x="1697" y="957">停</text><text x="1697" y="1061">筷</text></g>
      <g fill="${c.ink2}" font-weight="600" font-size="54"><text x="1540" y="738">不</text><text x="1540" y="814">催</text><text x="1540" y="890">你</text></g>
    </g>`],
};

// PNG with the sRGB chunk, as render.mjs writes it.
const crcT = Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xEDB88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; });
const crc = b => { let x = ~0; for (const v of b) x = crcT[(x ^ v) & 255] ^ (x >>> 8); return ~x >>> 0; };
const srgb = png => { const k = Buffer.from([0, 0, 0, 1, 0x73, 0x52, 0x47, 0x42, 0, 0, 0, 0, 0]); k.writeUInt32BE(crc(k.subarray(4, 9)), 9); return Buffer.concat([png.subarray(0, 33), k, png.subarray(33)]); };

const browser = await chromium.launch({ args: ['--force-color-profile=srgb', '--font-render-hinting=none'] });
const tmp = mkdtempSync(join(tmpdir(), 'xhs-profile-')); // the page is opened from a file so that it may read the font file
for (const [name, [w, h, svg]] of Object.entries(pictures)) {
  const pg = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: 1 });
  writeFileSync(join(tmp, 'p.html'), page(w, h, svg));
  await pg.goto(pathToFileURL(join(tmp, 'p.html')).href);
  // the Song file must really be the one drawn: a missing face would fall back to a system font without a word
  const ok = await pg.evaluate(async () => (await document.fonts.load('900 100px S', '日落停筷不催你')).length > 0 && (await document.fonts.ready, true));
  if (!ok) stop('思源宋体没有加载成功，没有出图。');
  writeFileSync(join(HERE, name), srgb(await pg.screenshot({ type: 'png' })));
  await pg.close();
  console.log(`✓ profile/${name}  ${w} × ${h}`);
}
await browser.close();
rmSync(tmp, { recursive: true, force: true });
