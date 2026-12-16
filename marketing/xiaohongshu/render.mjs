#!/usr/bin/env node
// 轻伴's 小红书 cards: one command draws every card in content/posts.json from the templates in templates/.
//
//   node marketing/xiaohongshu/render.mjs                 every post, the stress test, the review sheet
//   node marketing/xiaohongshu/render.mjs --only 20261219-断食小抄-01   one post (its file name, or its id), no sheets
//   node marketing/xiaohongshu/render.mjs --scale 2                     the same cards at twice the pixels, into out-2x/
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

const args = process.argv.slice(2), only = args.includes('--only') ? args[args.indexOf('--only') + 1] : null;
// --scale 2：同样的版式按两倍像素导出（2160×2880），放在 out-2x/，不进仓库
const SCALE = args.includes('--scale') ? +args[args.indexOf('--scale') + 1] : 1;
const HERE = dirname(fileURLToPath(import.meta.url)), REPO = join(HERE, '..', '..'), OUT = join(HERE, SCALE === 1 ? 'out' : `out-${SCALE}x`);
const rel = p => relative(REPO, p).replaceAll('\\', '/');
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
const BANNED = ['减肥', '燃脂', '瘦', '代谢', '排毒', '自噬', '卡路里', '体脂', '大卡', '千卡'];
const THUMB = 200, THUMB_MIN = 14; // a cover title must stay at least 14 px tall in a 200 px wide thumbnail
const han = s => (s.match(/\p{Script=Han}/gu) || []).length;
const ems = s => Array.from(s).length; // 每个字符都算 1：汉字、数字、字母、标点、空格（2026-12-16 定）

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

// ── 3. the copy: names, and the rules that need no drawing ──────────────────────────────────────────────────────────
// A post with a date and a 栏目 names its pictures by itself. Its cover is out/posts/YYYYMMDD-栏目-序号.png, where 序号 is
// the post's number within its 栏目 (`no`, or its place by date), the same number the cover shows top left
// (「断食小抄 · 03」); inner pages add their page: …-03-2.png, …-03-3.png. A post without a date keeps out/<id>/<file>.png.
const INNER = ['page', 'point', 'safety', 'ask'];
const WORDS = ['title', 'lines', 'subtitle', 'lead', 'head', 'term'];
const empty = card => WORDS.every(k => !card[k] || (Array.isArray(card[k]) ? !card[k].join('').trim() : !String(card[k]).trim())) && !(card.columns || []).length;
const all = [...json('content/posts.json').posts, ...(only ? [] : json('content/stress.json').posts)];
const problems = [], waiting = [], drafts = [], titleDrafts = [], names = new Map(), pad = n => String(n).padStart(2, '0');
const rank = {}; // 栏目 → its dated posts in the order of their dates
for (const p of all.filter(p => p.date && p.column).sort((a, b) => a.date < b.date ? -1 : 1)) (rank[p.column] ??= []).push(p);
for (const post of all) {
  if (post.date || post.column) {
    const d = /^(\d{4})-(\d{2})-(\d{2})$/.exec(post.date || '');
    if (!d || new Date(post.date + 'T00:00:00Z').toISOString().slice(0, 10) !== post.date) { problems.push(`${post.id || post.title}：date 要写成 2026-12-19 这样的真实日期，现在是「${post.date}」`); continue; }
    if (!post.column || /[\\/:*?"<>|\s.]/.test(post.column)) { problems.push(`${post.date}：column（栏目）不能空，也不能带空格和 / \\ : * ? " < > | .`); continue; }
    post.no ??= rank[post.column].indexOf(post) + 1;
    post.slug = `${d[1]}${d[2]}${d[3]}-${post.column}-${pad(post.no)}`;
    post.tag = `${post.column}・${pad(post.no)}`;
    post.md = `${+d[2]}/${+d[3]}`;
    post.id ??= post.slug;
    const twin = all.find(p => p !== post && p.column === post.column && p.no === post.no && p.slug);
    if (twin) problems.push(`${post.slug}：${post.column} 里已经有一篇第 ${post.no} 号（${twin.slug}）`);
  }
  if (!post.id) { problems.push(`「${post.title}」：没有 date + column，就要有 id`); continue; }
  // a card whose words are still empty waits for its copy: it is skipped, and the numbers close up
  let n = 0, points = 0;
  post.draw = [];
  for (const card of post.cards) {
    if (empty(card)) { waiting.push(`${post.id}：${card.template} 的文案还空着，先跳过`); continue; }
    n++;
    card.name = post.slug ? (n === 1 ? post.slug : `${post.slug}-${n}`) : card.file;
    card.out = post.slug ? join('posts', card.name + '.png') : join(post.id, card.name + '.png');
    if (!card.name) { problems.push(`${post.id}：这张卡没有 file`); continue; }
    if (names.has(card.out)) problems.push(`${card.out} 重名了：${names.get(card.out)} 和 ${post.id}`);
    names.set(card.out, post.id);
    if (card.template === 'point' && card.no === true) card.no = ++points; // 要点卡：默认不画第几条（不加页码），"no": true 才画
    if (post.slug) {
      card.label ??= post.tag; // 左上角：栏目名・序号
      if (post.seal === true) card.seal ??= true; // 默认不盖「轻伴」印（图上不加 logo）；"seal": true 才盖
      if (card.template === 'calendar') card.date ??= post.md;
      if (post.draft && n > 1) card.draft ??= true;
      if (post.titleDraft && n === 1) card.draft ??= '标题待定'; // the title itself is still being written
    }
    if (card.draft === true) drafts.push(card.out);
    if (card.draft === '标题待定') titleDrafts.push(card.out);
    post.draw.push(card);
  }
}
const posts = all.filter(p => p.draw && (!only || p.id === only || p.slug === only));
if (!problems.length && !posts.length) stop(`content/posts.json 里没有 id 或「日期-栏目」为 ${only} 的内容`);
for (const post of posts) for (const card of post.draw) {
  const where = `${post.id}/${card.name}`, bad = m => problems.push(`${where}：${m}`);
  const texts = [...(card.title || []), ...(card.lines || []), card.subtitle, card.lead, card.head, card.label, card.term, ...(card.columns || []).flatMap(c => [c.head, ...c.items])].filter(Boolean);
  for (const t of texts) {
    for (const w of BANNED) if (t.includes(w)) bad(`出现了不用的词「${w}」`);
    if (/\p{Extended_Pictographic}/u.test(t)) bad(`「${t}」里有 emoji`);
  }
  const body = card.title || card.lines || [];
  if (card.template === 'flip') {
    if (!['ink', 'red', undefined].includes(card.ground)) bad(`反差卡的 ground 只能是 ink 或 red`);
    if (body.length !== 1 || ems(body[0]) > 6) bad(`反差卡的大字只放一行，最多 6 个字符`);
    if (post.draw.filter(c => c.template === 'flip').length > 1) bad(`一篇只能有一张反差卡`);
    for (const l of [card.lead, card.subtitle].filter(Boolean)) if (ems(l) > 12) bad(`每行最多 12 字：「${l}」`);
  }
  for (const l of body) if (han(l) === 1 && ems(l) <= 2) bad(`孤字成行：「${l}」`);
  if (COVERS.includes(card.template)) {
    const n = han(card.title.join(''));
    if (n < 6 || n > 10) bad(`封面标题要 6–10 个汉字，现在 ${n} 个`);
    if (card.title.length > 2) bad(`封面标题最多两行，现在 ${card.title.length} 行`);
  } else {
    // on an inner page the heading is a line too: heading + lines ≤ 3
    const rows = [...(INNER.includes(card.template) && card.head ? [card.head] : []), ...body];
    if (card.template === 'point' && card.head && ems(card.head) > 8) bad(`要点卡小标题最多 8 个字（108px 下第 9 个字就出右边距）：「${card.head}」`);
    if (rows.length > 3) bad(`每页最多 3 行${rows.length > body.length ? '（小标题也算一行）' : ''}，现在 ${rows.length} 行`);
    for (const l of rows) if (ems(l) > 12) bad(`每行最多 12 字：「${l}」`);
  }
  // the words on a cover, a calendar card or a statement are the post's title, to the letter
  if (!post.stress && (COVERS.includes(card.template) || ['calendar', 'statement'].includes(card.template))) {
    const shown = card.template === 'calendar' ? card.term + '：' + body.join('') : (card.lead || '') + body.join('') + (card.subtitle || '');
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
for (const post of posts) for (const card of post.draw) {
  const size = sizeOf(card.template), file = join(OUT, card.out), where = `${post.id}/${card.name}`;
  const photoFile = card.photo ? join(HERE, card.photo) : null, photo = photoFile && existsSync(photoFile) ? pathToFileURL(photoFile).href : null;
  const page = await browser.newPage({ viewport: { width: size.w, height: size.h }, deviceScaleFactor: SCALE });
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
  report.push({ post: post.id, date: post.date || null, column: post.column || null, tag: post.tag || null, draft: !!card.draft, cover: card === post.draw[0], file: rel(file), name: card.name, template: card.template, size: `${size.w}×${size.h}`, titlePx: title ?? null, thumbPx: thumb, stress: !!post.stress, notes: [...new Set(r.notes)], errors: [...new Set(r.errors)] });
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
for (const post of posts.filter(p => !p.stress && !p.slug)) { // only the undated samples that try several covers
  const covers = report.filter(r => r.post === post.id && COVERS.includes(r.template));
  if (covers.length < 2) continue;
  // the way a feed shows them: 200 px wide, side by side, nothing else
  const file = join(OUT, post.id, `cover-compare-${THUMB}.png`), pad = 12, w = covers.length * THUMB + (covers.length + 1) * pad;
  await shot(`<meta charset="utf-8"><style>${css}body{width:${w}px;background:#fff}.row{display:flex;gap:${pad}px;padding:${pad}px}img{width:${THUMB}px;height:${THUMB * 4 / 3}px}</style><div class="row">${covers.map(c => `<img src="${src(c.file)}">`).join('')}</div>`, file, w);
  compares.push({ post: post.id, file: rel(file), w });
}
if (!only) {
  const note = r => `${r.notes.length ? `<br>${r.notes.join('；')}` : ''}${r.errors.length ? `<br><span style="color:${colors.seal}">✗ ${r.errors.join('；')}</span>` : ''}`;
  const cell = (r, w) => `<figure style="width:${w}px"><img src="${src(r.file)}" style="width:${w}px"><figcaption><b>${r.file}</b><br>${r.size}${r.titlePx ? ` · 标题 ${r.titlePx}px，200px 缩略图里 ${r.thumbPx}px` : ''}${note(r)}</figcaption></figure>`;
  const sheet = (W, body) => `<meta charset="utf-8"><style>${css}
    body{width:${W}px;background:#EDEDED;padding:56px 60px 70px;box-sizing:border-box}
    h1{font-size:44px;font-weight:900;margin:0 0 8px}h2{font-size:26px;font-weight:700;margin:54px 0 20px}p{font-size:20px;margin:0;color:${colors.ink2}}
    .row{display:flex;flex-wrap:wrap;gap:30px;align-items:flex-start}figure{margin:0}figcaption{margin-top:10px;font-size:16px;line-height:1.5;color:${colors.ink2};word-break:break-all}figcaption b{color:${colors.ink};font-weight:700}
    .sw{display:flex;gap:26px;flex-wrap:wrap}.sw div{font-size:16px;line-height:1.5;color:${colors.ink2}}.sw i{display:block;width:150px;height:56px;border:1px solid #0002;margin-bottom:8px}</style>${body}`;
  const dated = report.filter(r => r.date), byDate = (a, b) => a.date < b.date ? -1 : a.date > b.date ? 1 : 0;

  // every cover of the calendar on one sheet, in the order of the dates: the first picture of each dated post
  const covers = dated.filter(r => r.cover).sort(byDate);
  if (covers.length) {
    const per = 7, w = 300, W = 120 + per * w + (per - 1) * 30;
    await shot(sheet(W, `<h1>轻伴 · 小红书封面 ${covers.length} 张</h1><p>选题日历里每一条的封面，按日期排。图下面是文件名，都在 ${rel(join(OUT, 'posts'))}/　·　重渲：node marketing/xiaohongshu/render.mjs</p>
      <h2></h2><div class="row">${covers.map(r => `<figure style="width:${w}px"><img src="${src(r.file)}" style="width:${w}px"><figcaption><b>${r.name}.png</b>${r.errors.length ? note(r) : ''}</figcaption></figure>`).join('')}</div>`), join(OUT, 'covers-contact-sheet.png'), W);
  }

  // everything, for a close look: posts with inner pages row by row, then the single cards by template, the stress test, the colours
  const sets = [...new Set(dated.map(r => r.post))].map(id => dated.filter(r => r.post === id)).filter(rs => rs.length > 1);
  const loose = report.filter(r => !r.date && !r.stress), stress = report.filter(r => r.stress);
  const W = 2360, wOf = r => (r.template === 'video' ? 255 : 340);
  const html = sheet(W, `<h1>轻伴 · 小红书 review 联系表</h1><p>重渲命令：node marketing/xiaohongshu/render.mjs　·　文案：marketing/xiaohongshu/content/posts.json　·　每张图下面是它的路径</p>
    ${sets.map(rs => `<h2>${rs[0].date} · ${rs[0].tag} · ${rs.length} 张${rs.some(r => r.draft) ? '　（右上角有「草稿」或「标题待定」的卡还没定稿）' : ''}</h2><div class="row">${rs.map(r => cell(r, 340)).join('')}</div>`).join('')}
    ${loose.length ? `<h2>没有日期的样张（方向 A / B / C、内页、日历卡、单图、手记、视频字卡）</h2><div class="row">${loose.map(r => cell(r, wOf(r))).join('')}${compares.map(c => `<figure><img src="${src(c.file)}" style="width:${c.w}px"><figcaption style="max-width:${c.w}px"><b>${c.file}</b><br>信息流里的大小：每张 200px 宽，1:1 没有放大</figcaption></figure>`).join('')}</div>` : ''}
    ${stress.length ? `<h2>最长文字测试（不是成品文案）：每个模板塞满规则允许的最长文字</h2><div class="row">${stress.map(r => cell(r, 200)).join('')}</div>` : ''}
    <h2>颜色出处（渲染前逐个核对过，色值还在这些文件里）</h2><div class="sw">${colorRows.map(c => `<div><i style="background:${c.value}"></i><b style="color:${colors.ink}">${c.value}</b> ${c.use}<br>${c.source}<br>${c.symbol}</div>`).join('')}</div>`);
  await shot(html, join(OUT, 'review-contact-sheet.png'), W);
}
await browser.close();
if (!only) writeFileSync(join(OUT, 'report.json'), JSON.stringify({ colors: colorRows, cards: report, compares, waiting, drafts: only ? [] : drafts, titleDrafts: only ? [] : titleDrafts }, null, 2) + '\n');
for (const w of waiting) console.log('· ' + w);
if (drafts.length && !only) console.log(`· ${drafts.length} 张内页的文案还是草稿（图上右上角写着「草稿」）；确认后删掉那一篇的 "draft": true 再跑一次`);
if (titleDrafts.length && !only) console.log(`· ${titleDrafts.length} 张封面的标题还没定（右上角写着「标题待定」）；定了以后改 title 和封面的字，删掉那一篇的 "titleDraft": true 再跑一次`);
if (failures.length) stop('有卡片没过检查：\n  ' + failures.join('\n  '));
console.log(`\n全部通过：${report.length} 张卡片，产物在 ${rel(OUT)}/`);
