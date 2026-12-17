// node shot.mjs [--body 72]：6 张，1080×1440 和 2160×2880 各一套，写进 out/
import { createRequire } from 'module'; import { writeFileSync, mkdirSync } from 'fs'; import { fileURLToPath } from 'url';
const { chromium } = createRequire('/usr/local/lib/node_modules_global/')('playwright');
process.chdir(fileURLToPath(new URL('.', import.meta.url)));
const label = '断食小抄・03';
const cards = [
  { name: '01_封面', kind: 'cover', lead: '16+8的窗口，定在几点', title: '别从12点算' }, // Tengbo 2026-12-17 15:31 换（原「按起床时间算」）
  { name: '02_要点1', kind: 'point', head: '先看起床时间', lines: ['起床后一到两小时吃第一口', '这一口往后数八小时'] },
  { name: '03_要点2', kind: 'point', head: '终点要反过来算', lines: ['睡前留三小时空着', '胃不用在你躺着时加班'] },
  { name: '04_要点3', kind: 'point', head: '换作息时只挪一头', lines: ['先动早饭，或者先动晚饭', '一周只挪一小时'] },
  { name: '05_反差', kind: 'flip', lines: ['网上都说12点到8点', '不是标准', '你的起点按起床算'] },
  { name: '06_提问', kind: 'ask', lines: ['你今天第一口是几点？', '往后八小时，到几点？'] },
];
// 标点只许全角；文案里不打空格（汉字和数字之间的空由模板加 1/4 字宽）
for (const c of cards) for (const t of [c.lead, c.title, c.head, ...(c.lines || [])].filter(Boolean)) {
  const bad = [...t].filter(ch => /[\x20-\x2F\x3A-\x40\x5B-\x60\x7B-\x7E]/.test(ch) && ch !== '+');
  if (bad.length) throw new Error(`半角字符 ${JSON.stringify(bad)} in ${t}`);
}
const i = process.argv.indexOf('--body'), body = i > 0 ? +process.argv[i + 1] : 72;
const j = process.argv.indexOf('--flip-wt'), flipWt = j > 0 ? +process.argv[j + 1] : 0; // 反差卡大字的字重，默认 900
const dir = `out/body${body}${flipWt ? '-flip' + flipWt : ''}`; mkdirSync(`${dir}/1080`, { recursive: true }); mkdirSync(`${dir}/2倍`, { recursive: true });
const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1080, height: 1440 } });
await p.goto(new URL('cards.html', import.meta.url).href);
const report = {};
for (const c of cards) for (const s of [1, 2]) {
  const info = await p.evaluate(([c, s, body, flipWt]) => window.draw({ ...c, label: '断食小抄・03' }, s, { body, flipWt }), [c, s, body, flipWt]);
  if (s === 1) report[c.name] = info;
  const data = await p.evaluate(() => document.getElementById('c').toDataURL('image/png'));
  writeFileSync(`${dir}/${s === 1 ? '1080' : '2倍'}/1224-断食小抄03-${c.name}${s === 2 ? '-2160x2880' : ''}.png`, Buffer.from(data.split(',')[1], 'base64'));
}
await b.close();
writeFileSync(`${dir}/report.json`, JSON.stringify(report, null, 1));
for (const [n, r] of Object.entries(report)) for (const l of r.lines) {
  const over = l.inkRight > 966 ? '  越界!' : '';
  console.log(n, l.key, l.px, `墨迹 ${l.inkLeft}-${l.inkRight}  顶 ${l.inkTop} 底 ${l.inkBottom}`, l.text + over);
}
