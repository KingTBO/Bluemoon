// node shot.mjs：画 1080×1440 和 2160×2880 两张，版面相同（--song = 「冬至」也用宋体，作对照）
import { createRequire } from 'module'; import { writeFileSync, mkdirSync } from 'fs'; import { fileURLToPath } from 'url';
const { chromium } = createRequire('/usr/local/lib/node_modules_global/')('playwright');
process.chdir(fileURLToPath(new URL('.', import.meta.url))); mkdirSync('out', { recursive: true });
const song = process.argv.includes('--song'), name = `out/1222-今天的天01-冬至${song ? '-宋体对照' : ''}-第2版`;
const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1080, height: 1440 } });
await p.goto(new URL('poster.html', import.meta.url).href);
for (const s of [1, 2]) {
  const info = await p.evaluate(([s, song]) => window.draw(s, { brush: !song }), [s, song]);
  if (s === 1) console.log(JSON.stringify(info));
  const data = await p.evaluate(() => document.getElementById('c').toDataURL('image/png'));
  writeFileSync(`${name}-${s === 1 ? '1080x1440' : '2160x2880'}.png`, Buffer.from(data.split(',')[1], 'base64'));
}
await b.close();
