#!/usr/bin/env node
// 轻伴's 小红书 cards: one command draws every card in content/posts.json from the templates in templates/.
//
//   node marketing/xiaohongshu/render.mjs                 every post, the stress test, the review sheet
//   node marketing/xiaohongshu/render.mjs --only he-shenme   one post (by id), no review sheet
//   node marketing/xiaohongshu/render.mjs --clean         empty out/ first
//
// Needs Node 18+ and Playwright with Chromium (as mobile/tool/spring_tab_icons.mjs does), and curl for the first run,
// which downloads the Song font into .fonts/ (fonts.json: pinned URL and SHA-256). Nothing is installed on the machine:
// the fonts are read from files, so a bare Linux box draws the same cards as a Mac and never shows boxes for 中文.
// The run stops with a plain message when a rule is broken: a colour that is no longer in the app, a title that is too
// long or does not fit, a word outside the safe margins, a banned word, a character the fonts do not have.
import { createRequire } from 'node:module';
import { execFileSync, execSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url)), REPO = join(HERE, '..', '..'), OUT = join(HERE, 'out');
const rel = p => relative(REPO, p).replaceAll('\\', '/');
const args = process.argv.slice(2), only = args.includes('--only') ? args[args.indexOf('--only') + 1] : null;
const json = p => JSON.parse(readFileSync(join(HERE, p), 'utf8'));
const stop = msg => { console.error('\n✗ ' + msg + '\n'); process.exit(1); };

// Playwright from this folder, or the machine's shared one, or the global one (npm root -g)
const { chromium } = (() => {
  const req = createRequire(import.meta.url);
  try { return req('playwright'); } catch (_) {
    try { return createRequire(join(execSync('npm root -g').toString().trim(), 'x'))('playwright'); } catch (_) {
      stop('找不到 Playwright。装一次：npm i -g playwright && npx playwright install chromium');
    }
  }
})();

// ── sizes and rules ──────────────────────────────────────────────────────────────────────────────────────────────────
const SIZES = { cover: { w: 1080, h: 1440 }, video: { w: 1080, h: 1920 } };
const sizeOf = t => (t === 'video' ? SIZES.video : SIZES.cover);
const safeOf = s => ({ l: s.w * .08, r: s.w * .08, t: s.h * .08, b: s.h * .10 }); // 左右 ≥8%，上 ≥8%，下 ≥10%
const COVERS = ['cover-question', 'cover-table', 'cover-photo', 'cover-journal'];
const BANNED = ['减肥', '燃脂', '瘦', '代谢', '排毒', '自噬', '卡路里', '体重', '体脂', '大卡', '千卡'];
const THUMB = 200, THUMB_MIN = 14; // a cover title must stay at least 14 px tall in a 200 px wide thumbnail
const han = s => (s.match(/\p{Script=Han}/gu) || []).length;
const ems = s => Array.from(s).reduce((n, c) => n + (c.charCodeAt(0) < 0x2000 ? .5 : 1), 0); // 汉字和全角标点 1，英文数字半个

// ── 1. colours: each one must still stand in the app file it was copied from ────────────────────────────────────────
const tokens = json('tokens.json'), colors = {}, colorRows = [];
for (const [name, c] of Object.entries(tokens.colors)) {
  const hex = c.value.replace('#', '').toUpperCase(), src = readFileSync(join(REPO, c.source), 'utf8').split('\n');
  const at = src.findIndex(l => l.toUpperCase().includes('#' + hex) || l.toUpperCase().includes('0XFF' + hex));
  if (at < 0) stop(`tokens.json 的 ${name} ${c.value} 在 ${c.source} 里找不到了。先看 App 里改成了什么，再改 tokens.json。`);
  colors[name] = c.value; colorRows.push({ name, value: c.value, source: `${c.source}:${at + 1}`, symbol: c.symbol, use: c.use });
}

// ── 2. fonts: from files, checked by SHA-256 ─────────────────────────────────────────────────────────────────────────
const fonts = [];
for (const f of json('fonts.json').fonts) {
  let file;
  if (f.repo) { file = join(REPO, f.repo); if (!existsSync(file)) stop(`仓库里少了字体 ${f.repo}`); }
  else {
    file = join(HERE, f.download.file);
    const sum = () => createHash('sha256').update(readFileSync(file)).digest('hex');
    if (!existsSync(file) || sum() !== f.download.sha256) {
      console.log(`下载字体 ${f.name} …`);
      mkdirSync(dirname(file), { recursive: true });
      try { execFileSync('curl', ['-fsSL', '--retry', '3', '-o', file, f.download.url], { stdio: 'inherit' }); } catch (_) { stop(`字体下载失败：${f.download.url}\n也可以手动下载后放到 ${rel(file)}`); }
      if (sum() !== f.download.sha256) stop(`字体 ${rel(file)} 的 SHA-256 对不上 fonts.json，不用它。`);
    }
  }
  fonts.push({ family: f.family, weight: f.weight, url: pathToFileURL(file).href });
}

// ── 3. the copy: rules that need no drawing ─────────────────────────────────────────────────────────────────────────
const posts = [...json('content/posts.json').posts, ...(only ? [] : json('content/stress.json').posts)].filter(p => !only || p.id === only);
if (!posts.length) stop(`content/posts.json 里没有 id 为 ${only} 的内容`);
const problems = [];
for (const post of posts) for (const card of post.cards) {
  const where = `${post.id}/${card.file}`, bad = m => problems.push(`${where}：${m}`);
  const texts = [...(card.title || []), ...(card.lines || []), card.subtitle, card.lead, card.head, card.label, card.term, ...(card.columns || []).flatMap(c => [c.head, ...c.items])].filter(Boolean);
  for (const t of texts) {
    for (const w of BANNED) if (t.includes(w)) bad(`出现了不用的词「${w}」`);
    if (/\p{Extended_Pictographic}/u.test(t)) bad(`「${t}」里有 emoji`);
  }
  const body = card.title || card.lines || [];
  for (const l of body) if (han(l) === 1 && ems(l) <= 2) bad(`孤字成行：「${l}」`);
  if (COVERS.includes(card.template)) {
    const n = han(card.title.join(''));
    if (n < 6 || n > 10) bad(`封面标题要 6–10 个汉字，现在 ${n} 个`);
    if (card.title.length > 2) bad(`封面标题最多两行，现在 ${card.title.length} 行`);
  } else {
    if (body.length > 3) bad(`每页最多 3 行，现在 ${body.length} 行`);
    for (const l of body) if (ems(l) > 12) bad(`每行最多 12 字：「${l}」`);
  }
  // the words on a cover, a calendar card or a statement are the post's title, to the letter
  if (!post.stress && (COVERS.includes(card.template) || ['calendar', 'statement'].includes(card.template))) {
    const shown = (card.lead || '') + body.join('') + (card.subtitle || '');
    if (shown !== post.title) bad(`画面上的字「${shown}」和标题「${post.title}」不一样`);
  }
}
if (problems.length) stop('文案没过规则，先改 content/*.json：\n  ' + problems.join('\n  '));

// ── 4. draw ─────────────────────────────────────────────────────────────────────────────────────────────────────────
// PNG without a colour chunk is read as sRGB by most tools; write the sRGB chunk so none has to guess.
const crcT = Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xEDB88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; });
const crc = b => { let c = ~0; for (const x of b) c = crcT[(c ^ x) & 255] ^ (c >>> 8); return ~c >>> 0; };
const srgb = png => {
  const chunk = Buffer.from([0, 0, 0, 1, 0x73, 0x52, 0x47, 0x42, 0, 0, 0, 0, 0]); // length 1, 'sRGB', intent 0 (perceptual), crc
  chunk.writeUInt32BE(crc(chunk.subarray(4, 9)), 9);
  return Buffer.concat([png.subarray(0, 33), chunk, png.subarray(33)]);
};

if (args.includes('--clean') || !only) rmSync(OUT, { recursive: true, force: true }); // a full run always starts from nothing
const browser = await chromium.launch({ args: ['--force-color-profile=srgb', '--font-render-hinting=none'] });
const report = [], failures = [];
for (const post of posts) for (const card of post.cards) {
  const size = sizeOf(card.template), file = join(OUT, post.id, card.file + '.png'), where = `${post.id}/${card.file}`;
  const photoFile = card.photo ? join(HERE, card.photo) : null, photo = photoFile && existsSync(photoFile) ? pathToFileURL(photoFile).href : null;
  const page = await browser.newPage({ viewport: { width: size.w, height: size.h }, deviceScaleFactor: 1 });
  await page.addInitScript(d => { window.CARD = d; }, { card, size, safe: safeOf(size), colors, fonts, photo });
  await page.goto(pathToFileURL(join(HERE, 'templates', 'card.html')).href);
  await page.waitForFunction(() => window.REPORT, null, { timeout: 30000 });
  const r = await page.evaluate(() => window.REPORT);
  // which fonts really drew the words: anything that is not one of our files means a missing character (a box, or a
  // stand-in from the machine's own fonts)
  const cdp = await page.context().newCDPSession(page);
  await cdp.send('DOM.enable'); await cdp.send('CSS.enable');
  const { root } = await cdp.send('DOM.getDocument', { depth: 0 });
  const { nodeId } = await cdp.send('DOM.querySelector', { nodeId: root.nodeId, selector: 'body' });
  const { nodeIds } = await cdp.send('DOM.querySelectorAll', { nodeId, selector: '*' });
  for (const id of nodeIds) for (const f of (await cdp.send('CSS.getPlatformFontsForNode', { nodeId: id })).fonts)
    if (!f.isCustomFont) { r.errors.push(`有 ${f.glyphCount} 个字不在我们的字体里，被系统字体「${f.familyName}」顶替了（毛笔字体只有节气名和「轻伴」，不带空格）`); break; }
  const title = r.sizes.title, thumb = title ? +(title * THUMB / size.w).toFixed(1) : null;
  if (COVERS.includes(card.template) && thumb < THUMB_MIN) r.errors.push(`标题在 ${THUMB}px 缩略图里只有 ${thumb}px，小于 ${THUMB_MIN}px`);
  if (card.photo && !photo) r.notes.push(`实拍占位：还没有 ${card.photo}`);
  if ((card.columns || []).some(c => c.todo)) r.notes.push('有一栏文案待补');
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(file, srgb(await page.screenshot({ type: 'png' })));
  await page.close();
  report.push({ post: post.id, file: rel(file), template: card.template, size: `${size.w}×${size.h}`, titlePx: title ?? null, thumbPx: thumb, stress: !!post.stress, notes: [...new Set(r.notes)], errors: [...new Set(r.errors)] });
  for (const e of new Set(r.errors)) failures.push(`${where}：${e}`);
  console.log(`${r.errors.length ? '✗' : '✓'} ${rel(file)}  ${size.w}×${size.h}${title ? `  标题 ${title}px（200px 缩略图里 ${thumb}px）` : ''}${r.notes.length ? '  · ' + [...new Set(r.notes)].join('；') : ''}`);
}

// ── 5. the review pictures: covers side by side at 200 px, and one sheet of everything ───────────────────────────────
const shot = async (html, file, width) => {
  const page = await browser.newPage({ viewport: { width, height: 100 }, deviceScaleFactor: 1 });
  writeFileSync(file + '.html', html);
  await page.goto(pathToFileURL(file + '.html').href);
  await page.evaluate(async fs => { for (const f of fs) { const ff = new FontFace(f.family, `url("${f.url}")`, { weight: f.weight }); document.fonts.add(ff); await ff.load(); } await Promise.all([...document.images].map(i => i.decode())); }, fonts);
  writeFileSync(file, srgb(await page.screenshot({ type: 'png', fullPage: true })));
  rmSync(file + '.html'); await page.close();
  console.log(`✓ ${rel(file)}`);
};
const css = `body{margin:0;font-family:'XHS Song';color:${colors.ink};font-weight:500}img{display:block}`;
const src = f => pathToFileURL(join(REPO, f)).href;
const compares = [];
for (const post of posts.filter(p => !p.stress)) {
  const covers = report.filter(r => r.post === post.id && COVERS.includes(r.template));
  if (covers.length < 2) continue;
  // the way a feed shows them: 200 px wide, side by side, nothing else
  const file = join(OUT, post.id, `cover-compare-${THUMB}.png`), pad = 12, w = covers.length * THUMB + (covers.length + 1) * pad;
  await shot(`<meta charset="utf-8"><style>${css}body{width:${w}px;background:#fff}.row{display:flex;gap:${pad}px;padding:${pad}px}img{width:${THUMB}px;height:${THUMB * 4 / 3}px}</style><div class="row">${covers.map(c => `<img src="${src(c.file)}">`).join('')}</div>`, file, w);
  compares.push({ post: post.id, file: rel(file), w });
}
if (!only) {
  const cell = (r, w) => `<figure><img src="${src(r.file)}" style="width:${w}px"><figcaption><b>${r.file}</b><br>${r.size}${r.titlePx ? ` · 标题 ${r.titlePx}px，200px 缩略图里 ${r.thumbPx}px` : ''}${r.notes.length ? `<br>${r.notes.join('；')}` : ''}${r.errors.length ? `<br><span style="color:${colors.seal}">✗ ${r.errors.join('；')}</span>` : ''}</figcaption></figure>`;
  const groups = [
    ['A · 三套封面方向，同一篇《断食时可以喝什么？一张表说清楚》', r => r.post === 'he-shenme' && COVERS.includes(r.template), 340],
    ['B · 内页卡', r => r.post === 'he-shenme' && r.template === 'page', 340],
    ['C · 「今天的天」日历卡', r => r.template === 'calendar' && !r.stress, 340],
    ['D · 「不催你」单图', r => r.template === 'statement' && !r.stress, 340],
    ['E · 手记封面', r => r.template === 'cover-journal' && !r.stress, 340],
    ['F · 视频字卡 1080×1920', r => r.template === 'video' && !r.stress, 255],
    ['最长标题测试（不是成品文案）：每个模板塞满规则允许的最长文字', r => r.stress, 200],
  ];
  const W = 2360;
  const html = `<meta charset="utf-8"><style>${css}
    body{width:${W}px;background:#EDEDED;padding:56px 60px 70px;box-sizing:border-box}
    h1{font-size:44px;font-weight:900;margin:0 0 8px}h2{font-size:26px;font-weight:700;margin:54px 0 20px}p{font-size:20px;margin:0;color:${colors.ink2}}
    .row{display:flex;flex-wrap:wrap;gap:30px;align-items:flex-start}figure{margin:0}figcaption{margin-top:10px;font-size:16px;line-height:1.5;color:${colors.ink2};max-width:340px;word-break:break-all}figcaption b{color:${colors.ink};font-weight:700}
    .sw{display:flex;gap:26px;flex-wrap:wrap}.sw div{font-size:16px;line-height:1.5;color:${colors.ink2}}.sw i{display:block;width:150px;height:56px;border:1px solid #0002;margin-bottom:8px}</style>
    <h1>轻伴 · 小红书模板样张</h1><p>重渲命令：node marketing/xiaohongshu/render.mjs　·　文案：marketing/xiaohongshu/content/posts.json　·　每张图下面是它的路径</p>
    ${groups.map(([name, pick, w], gi) => { const rs = report.filter(pick); return rs.length ? `<h2>${name}</h2><div class="row">${rs.map(r => cell(r, w)).join('')}${gi === 0 ? compares.filter(c => c.post === 'he-shenme').map(c => `<figure><img src="${src(c.file)}" style="width:${c.w}px"><figcaption style="max-width:${c.w}px"><b>${c.file}</b><br>信息流里的大小：每张 200px 宽，1:1 没有放大</figcaption></figure>`).join('') : ''}</div>` : ''; }).join('')}
    <h2>颜色出处（渲染前逐个核对过，色值还在这些文件里）</h2><div class="sw">${colorRows.map(c => `<div><i style="background:${c.value}"></i><b style="color:${colors.ink}">${c.value}</b> ${c.use}<br>${c.source}<br>${c.symbol}</div>`).join('')}</div>`;
  await shot(html, join(OUT, 'review-contact-sheet.png'), W);
}
await browser.close();
if (!only) writeFileSync(join(OUT, 'report.json'), JSON.stringify({ colors: colorRows, cards: report, compares }, null, 2) + '\n');
if (failures.length) stop('有卡片没过检查：\n  ' + failures.join('\n  '));
console.log(`\n全部通过：${report.length} 张卡片，产物在 ${rel(OUT)}/`);
