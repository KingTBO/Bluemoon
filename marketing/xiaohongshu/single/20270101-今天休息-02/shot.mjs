// node shot.mjs：1/1「今天休息・02」一张，出 1080×1440 和 2160×2880（RGB，无色彩配置），写进 out/，打印数值
import { createRequire } from 'module'; import { writeFileSync, mkdirSync } from 'fs'; import { fileURLToPath } from 'url'; import { execFileSync } from 'child_process';
const { chromium } = createRequire('/usr/local/lib/node_modules_global/')('playwright');
process.chdir(fileURLToPath(new URL('.', import.meta.url))); mkdirSync('out', { recursive: true });
const card = { label: '今天休息・02', lines: [
  { key: '大字', text: '今天休息', px: 200, wt: 900, kern: 12, top: 584 },
  { key: '注脚1', text: '新年第一天，不立决心', px: 58, wt: 600, kern: 1.5, gray: true, top: 870 },
  { key: '注脚2', text: '想做的事，哪天开始都行', px: 58, wt: 600, kern: 1.5, gray: true, top: 952 } ] };
for (const t of [card.label, ...card.lines.map(l => l.text)]) { if (/[,.?!:;\sA-Za-z]/.test(t.replace(/\d/g, ''))) throw new Error('半角或英文：' + t); if (/减肥|瘦|燃脂|代谢|排毒|卡路里|自噬/.test(t)) throw new Error('禁词：' + t); }
const i = process.argv.indexOf('--label-kern'), labelKern = i > 0 ? +process.argv[i + 1] : 2.8; // 说明：栏目文字墨迹右端到 444
const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1080, height: 1440 } });
await p.goto(new URL('poster.html', import.meta.url).href);
let rep;
for (const s of [1, 2]) {
  const info = await p.evaluate(([c, s, k]) => window.draw(c, s, { labelKern: k }), [card, s, labelKern]); if (s === 1) rep = info;
  const data = await p.evaluate(() => document.getElementById('c').toDataURL('image/png'));
  writeFileSync(`out/0101-今天休息02-${s === 1 ? '1080x1440' : '2160x2880'}.png`, Buffer.from(data.split(',')[1], 'base64'));
}
await b.close();
execFileSync('python3', ['-c', "import glob;from PIL import Image\nfor f in glob.glob('out/*.png'):\n Image.open(f).convert('RGB').save(f, optimize=True)"]);
writeFileSync('out/report.json', JSON.stringify(rep, null, 1)); console.log(JSON.stringify(rep));
