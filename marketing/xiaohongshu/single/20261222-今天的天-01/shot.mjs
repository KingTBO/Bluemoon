// node shot.mjs [--big-kern N]：12/22「今天的天・01 冬至」第4版一张，出 1080×1440 和 2160×2880（RGB，无色彩配置），写进 out/，打印数值
import { createRequire } from 'module'; import { writeFileSync, mkdirSync } from 'fs'; import { fileURLToPath } from 'url'; import { execFileSync } from 'child_process';
const { chromium } = createRequire('/usr/local/lib/node_modules_global/')('playwright');
process.chdir(fileURLToPath(new URL('.', import.meta.url))); mkdirSync('out', { recursive: true });
const arg = (n, d) => { const i = process.argv.indexOf(n); return i > 0 ? +process.argv[i + 1] : d; };
const card = { label: '今天的天・01', lines: [
  { key: '节气', text: '冬至', px: 54, wt: 600, kern: 54 * .2, top: 500 },
  // 大字按常设规矩用 900（Tengbo 12/17「以后就记住」），说明写的 SemiBold 只管其余的字
  { key: '大字1', text: '今晚这顿', px: 150, wt: 900, kern: arg('--big-kern', 12), top: 616 },
  { key: '大字2', text: '别拖太晚', px: 150, wt: 900, kern: arg('--big-kern', 12), top: 806 },
  { key: '尾行', text: '吃完到睡觉，留点消化的时间', px: arg('--tail-px', 64), wt: 600, kern: arg('--tail-kern', 0), gray: true, top: 1024 } ] };
for (const t of [card.label, ...card.lines.map(l => l.text)]) { if (/[,.?!:;\sA-Za-z]/.test(t.replace(/\d/g, ''))) throw new Error('半角或英文：' + t); if (/减肥|瘦|燃脂|代谢|排毒|卡路里|自噬|帮助消化|养胃/.test(t)) throw new Error('禁词：' + t); }
const labelKern = arg('--label-kern', 2.8);
const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1080, height: 1440 } });
await p.goto(new URL('poster.html', import.meta.url).href);
let rep; const bk = arg('--big-kern', 12), name = 'out/1222-今天的天01-冬至-第4版' + (bk === 12 ? '' : '-对照-大字宽750');
for (const s of [1, 2]) {
  const info = await p.evaluate(([c, s, k]) => window.draw(c, s, { labelKern: k }), [card, s, labelKern]); if (s === 1) rep = info;
  const data = await p.evaluate(() => document.getElementById('c').toDataURL('image/png'));
  writeFileSync(`${name}-${s === 1 ? '1080x1440' : '2160x2880'}.png`, Buffer.from(data.split(',')[1], 'base64'));
}
await b.close();
execFileSync('python3', ['-c', "import glob;from PIL import Image\nfor f in glob.glob('out/*第4版*.png'):\n Image.open(f).convert('RGB').save(f)"]);
writeFileSync('out/report-第4版.json', JSON.stringify(rep, null, 1)); console.log(JSON.stringify(rep));
