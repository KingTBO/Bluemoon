// node shot.mjs：7 张，各出 1080×1440 和 2160×2880（RGB，无色彩配置），写进 out/，并打印数值
import { createRequire } from 'module'; import { writeFileSync, mkdirSync } from 'fs'; import { fileURLToPath } from 'url'; import { execFileSync } from 'child_process';
const { chromium } = createRequire('/usr/local/lib/node_modules_global/')('playwright');
process.chdir(fileURLToPath(new URL('.', import.meta.url))); mkdirSync('out/1080', { recursive: true }); mkdirSync('out/2倍', { recursive: true });
const label = '断食小抄・04', labelTrack = .03; // 说明：栏目条墨迹到 444
const point = (name, head, l1, l2) => ({ name, rule: 606, lines: [
  { key: '小标题', text: head, px: 108, wt: 900, left: 98, top: 448 },
  { key: '正文1', text: l1, px: 74, wt: 600, left: 98, top: 672 },
  { key: '正文2', text: l2, px: 74, wt: 600, left: 98, top: 782 } ] });
const cards = [
  { name: '01_封面', lines: [
    { key: '小字', text: '断食16小时之后，身体在做什么', px: 59.5, wt: 600, left: 96, top: 502 }, // 60 号会到 968.8，出界 3 px
    { key: '大字', text: '我只说确定的', px: 144, wt: 900, track: .05, left: 96, top: 616, fitW: 864 } ] },
  point('02_卡1', '饿是一阵一阵的', '不是一直往上走的', '来一阵，过去了，还会来'),
  point('03_卡2', '口渴很像饿', '先喝杯水，等二十分钟', '还饿，那就吃'),
  point('04_卡3', '前三天最难', '第三四天起，会轻一点', '但不是所有人'),
  { name: '05_反差卡', dark: true, lines: [
    { key: '小字', text: '网上都在说第16小时', px: 66, wt: 600, left: 96, top: 500 },
    { key: '大字', text: '不是开关', px: 200, wt: 900, track: .05, left: 96, top: 626 },
    { key: '收尾', text: '你几点开始变，得自己看', px: 66, wt: 600, left: 96, top: 890 } ] },
  point('06_卡4', '一顿饭，管一天', '肝里存的糖，要用一整天', '16小时，还没用完'), // Tengbo 2026-12-18 13:49 换（原「我不确定的两件」）
  { name: '07_提问卡', lines: [
    { key: '第1行', text: '你那16小时里', px: 76, wt: 700, center: true, top: 588 },
    { key: '第2行', text: '最难的是哪一段？', px: 76, wt: 700, center: true, top: 710 } ] },
];
const BAN = /自噬|代谢|燃脂|排毒|卡路里/;
for (const c of cards) for (const l of c.lines) {
  if (/[,.?!:;\s]/.test(l.text)) throw new Error('半角标点或空格：' + l.text);
  if (BAN.test(l.text)) throw new Error('禁词：' + l.text);
}
const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1080, height: 1440 } });
await p.goto(new URL('cards.html', import.meta.url).href);
const rep = {};
for (const c of cards) for (const s of [1, 2]) {
  const info = await p.evaluate(([c, s]) => window.draw(c, s), [{ ...c, label, labelTrack }, s]);
  if (s === 1) rep[c.name] = info;
  const data = await p.evaluate(() => document.getElementById('c').toDataURL('image/png'));
  writeFileSync(`out/${s === 1 ? '1080' : '2倍'}/${c.name}.png`, Buffer.from(data.split(',')[1], 'base64'));
}
await b.close();
execFileSync('python3', ['-c', "import glob;from PIL import Image\nfor f in glob.glob('out/*/*.png'):\n im=Image.open(f); im.convert('RGB').save(f, optimize=True)"]);
writeFileSync('out/report.json', JSON.stringify(rep, null, 1)); console.log(JSON.stringify(rep));
