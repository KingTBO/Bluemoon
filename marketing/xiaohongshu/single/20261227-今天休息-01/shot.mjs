// node shot.mjs：两张，各出 1080×1440 和 2160×2880，写进 out/，并打印自检数值
import { createRequire } from 'module'; import { writeFileSync, mkdirSync } from 'fs'; import { fileURLToPath } from 'url';
const { chromium } = createRequire('/usr/local/lib/node_modules_global/')('playwright');
process.chdir(fileURLToPath(new URL('.', import.meta.url))); mkdirSync('out', { recursive: true });
const label = '今天休息・01';
// 主句两张都按同一规矩算字号：在说明给的字号 ±6 里找，让墨迹宽度落在说明给的范围中间
const cards = [
  { name: '01', label, lines: [
    { key: '引子', text: '总有那么一天，吃了就吃了', px: 56, wt: 600, kern: 2, gray: true, top: 556 },
    { key: '主句1', text: '别用第二天', px: 165, wt: 900, kern: 6, top: 672, fit: [830, 845] },
    { key: '主句2', text: '少吃补回来', px: 165, wt: 900, kern: 6, top: 861, fit: [830, 845] } ] },
  { name: '02', label, lines: [
    { key: '主句', text: '今天休息', px: 200, wt: 900, kern: 6, top: 584, fitKern: [815, 830] },
    { key: '注脚1', text: '明天按原来的时间吃', px: 58, wt: 600, kern: 1.5, gray: true, top: 870 },
    { key: '注脚2', text: '不补，也不推', px: 58, wt: 600, kern: 1.5, gray: true, top: 952 } ] },
];
for (const c of cards) for (const t of [c.label, ...c.lines.map(l => l.text)]) if (/[,.?!:;]/.test(t)) throw new Error('半角标点：' + t);
const i = process.argv.indexOf('--label-kern'), labelKern = i > 0 ? +process.argv[i + 1] : 1.5; // 说明要栏目字墨迹右端在 436
const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1080, height: 1440 } });
await p.goto(new URL('poster.html', import.meta.url).href);
const rep = {};
for (const c of cards) for (const s of [1, 2]) {
  const info = await p.evaluate(([c, s, k]) => window.draw(c, s, { labelKern: k }), [c, s, labelKern]);
  if (s === 1) rep[c.name] = info;
  const data = await p.evaluate(() => document.getElementById('c').toDataURL('image/png'));
  writeFileSync(`out/1227-今天休息01-${c.name === '01' ? '01_别用第二天' : '02_今天休息'}-${s === 1 ? '1080x1440' : '2160x2880'}.png`, Buffer.from(data.split(',')[1], 'base64'));
}
await b.close(); writeFileSync('out/report.json', JSON.stringify(rep, null, 1)); console.log(JSON.stringify(rep));
