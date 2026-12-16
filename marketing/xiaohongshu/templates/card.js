// Builds one card from window.CARD (set by render.mjs), then checks it and leaves the result in window.REPORT.
// CARD = { card, size: {w, h}, safe: {l, r, t, b}, colors: {name: '#hex'}, fonts: [{family, url, weight}], photo: url | null }
(async () => {
  const C = window.CARD, card = C.card, R = { errors: [], notes: [], sizes: {} };
  const root = document.documentElement, body = document.body;
  root.style.setProperty('--w', C.size.w + 'px');
  root.style.setProperty('--h', C.size.h + 'px');
  for (const [k, v] of Object.entries(C.colors)) root.style.setProperty('--' + k, v);
  body.classList.add('t-' + card.template);
  if (card.ground) body.classList.add('ground-' + card.ground); // 反差卡：ink 深底，red 朱红底

  // Fonts come from files, never from the machine: a card looks the same on a Mac and on a bare Linux box.
  const faces = C.fonts.map(f => new FontFace(f.family, `url("${f.url}")`, { weight: f.weight }));
  for (const f of faces) document.fonts.add(f);
  await Promise.all(faces.map(f => f.load()));

  // ── words ──────────────────────────────────────────────────────────────────────────────────────────────────────────
  const esc = s => s.replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  // One line of the copy, exactly as typed; `accent` words turn 朱红, `strike` words get a red line through them.
  const rich = s => {
    const cls = Array.from(s, () => '');
    const mark = (words, c) => {
      for (const w of words || []) for (let i = s.indexOf(w); i >= 0; i = s.indexOf(w, i + w.length)) for (let j = i; j < i + w.length; j++) cls[j] += ' ' + c;
    };
    mark(card.accent, 'red'); mark(card.strike, 'strike');
    // 汉字和数字、字母挨着的地方，模板加 1/4 字宽的字距（class as）；文案里不打空格
    const H = /\p{Script=Han}/u, A = /[A-Za-z0-9]/;
    for (let k = 0; k + 1 < s.length; k++) if ((H.test(s[k]) && A.test(s[k + 1])) || (A.test(s[k]) && H.test(s[k + 1]))) cls[k] += ' as';
    // 全角标点后面紧跟数字、字母时，标点只占半个字宽（halt），不留一大段空白；字还是全角的那个字
    for (let k = 0; k + 1 < s.length; k++) if (/[，、。：；！？]/.test(s[k]) && A.test(s[k + 1])) cls[k] += ' ht';
    let out = '', i = 0;
    while (i < s.length) {
      let j = i;
      while (j < s.length && cls[j] === cls[i]) j++;
      const t = esc(s.slice(i, j));
      out += cls[i] ? `<span class="${cls[i].trim()}">${t}</span>` : t;
      i = j;
    }
    return out;
  };
  const lines = (arr, cls) => (arr || []).map(l => `<span class="line safe ${cls || ''}">${rich(l)}</span>`).join('');
  const seal = card.seal !== true ? '' : '<div class="seal safe"><span>轻</span><span>伴</span></div>';
  const gap = n => `<div style="flex:${n}"></div>`;
  const label = t => `<div class="label safe"><div class="rule"></div>${t ? `<span>${esc(t)}</span>` : ''}</div>`;

  // ── the templates ──────────────────────────────────────────────────────────────────────────────────────────────────
  const T = {
    'cover-question': () => `<div class="frame">
      ${label(card.label)}${gap(.85)}
      ${card.lead ? `<p class="lead fit">${lines([card.lead])}</p>` : ''}
      <h1 class="title fit">${lines(card.title)}</h1>
      ${card.subtitle ? `<p class="sub fit">${lines([card.subtitle])}</p>` : ''}
      ${gap(1.35)}${seal}</div>`,

    'cover-table': () => `<div class="frame">
      ${label(card.label)}
      <h1 class="title fit">${lines(card.title)}</h1>
      ${card.subtitle ? `<p class="sub fit">${lines([card.subtitle])}</p>` : ''}
      <div class="table">${card.columns.map(col => `<div class="col ${col.mark}">
        <div class="head fit" data-max="col"><span class="line safe"><i class="mark ${col.mark}"></i>${esc(col.head)}</span></div>
        <div class="bar"></div>
        <div class="items fit" data-max="col">${lines(col.items)}${Array.from({ length: col.todo || 0 }, (_, i) => `<span class="todo" style="--len:${[2, 3, 3, 2][i % 4]}em"></span>`).join('')}</div>
        ${col.todo ? '<p class="todo-note">（这一栏的文案待补）</p>' : ''}
      </div>`).join('')}</div>
      ${gap(1)}${seal}</div>`,

    'cover-photo': () => `<div class="photo">${C.photo ? `<img src="${C.photo}">` : `
        <svg viewBox="0 0 ${C.size.w} ${C.size.h}" preserveAspectRatio="none"><path d="M0 0L${C.size.w} ${C.size.h}M${C.size.w} 0L0 ${C.size.h}" stroke="${C.colors.ink}" stroke-opacity=".12" stroke-width="2"/></svg>
        <div class="hold"><b>实拍占位 · ${esc(card.photo_note || '')}</b><span>把照片放进 ${esc(card.photo || 'photos/')} 再重渲</span></div>`}</div>
      <div class="plate">
        <div class="rule safe"></div>
        <h1 class="title fit" data-max="760">${lines(card.title)}</h1>
        ${card.subtitle ? `<p class="sub fit" data-max="760">${lines([card.subtitle])}</p>` : ''}
      </div>${seal}`,

    'page': () => `<div class="frame">
      <div class="rule safe"></div>${gap(.8)}
      ${card.mark ? `<i class="mark ${card.mark} safe"></i>` : ''}
      <h1 class="title fit">${lines([card.head])}</h1>
      <div class="hair"></div>
      <div class="lines fit">${lines(card.lines)}</div>
      ${gap(1.2)}${seal}</div>`,

    // 要点卡：栏目名、第几条、一句小标题、一两行说明
    'point': () => `<div class="frame">
      ${label(card.label)}${gap(.7)}
      ${card.no ? `<div class="no"><span class="line safe">${esc(String(card.no))}</span></div>` : ''}
      <h1 class="title fit"${card.size ? ` style="font-size:${+card.size}px"` : ''}>${lines([card.head])}</h1>
      <div class="hair"></div>
      <div class="lines fit">${lines(card.lines)}</div>
      ${gap(1.2)}${seal}</div>`,

    // 安全提示卡：上下两道细线夹住的一段话，左边一道朱红短竖线
    'safety': () => `<div class="frame">
      ${label(card.label)}${gap(.9)}
      <div class="hair"></div>
      <div class="note"><div class="bar"></div><div class="body">
        ${card.head ? `<h1 class="title fit" data-max="832">${lines([card.head])}</h1>` : ''}
        <div class="lines fit" data-max="832">${lines(card.lines)}</div></div></div>
      <div class="hair"></div>
      ${gap(1.25)}${seal}</div>`,

    // 结尾提问卡：一个问题，下面一道朱红短线，留白给评论
    'ask': () => `<div class="frame">
      ${label(card.label)}${gap(1)}
      <h1 class="title fit">${lines(card.lines)}</h1>
      ${gap(1.2)}${seal}</div>`,

    'calendar': () => `<div class="frame">
      ${label(card.label)}${gap(.55)}
      <div class="date"><span class="line safe">${esc(card.date)}</span></div>
      <div class="term"><span class="line safe">${esc(card.term)}</span></div>
      ${gap(1)}
      <div class="hair"></div>
      <div class="foot"><div class="lines fit" data-max="760">${lines(card.lines)}</div>${seal}</div></div>`,

    // 反差卡：深底（或整块朱红底）反白，只放这一篇最让人意外的一句；每篇最多一张
    'flip': () => `<div class="frame">
      ${label(card.label)}${gap(1)}
      ${card.lead ? `<p class="lead fit">${lines([card.lead])}</p>` : ''}
      <h1 class="title fit">${lines(card.title)}</h1>
      ${card.subtitle ? `<p class="sub fit">${lines([card.subtitle])}</p>` : ''}
      ${gap(1.2)}${seal}</div>`,

    'statement': () => `<div class="frame">
      ${label(card.label)}${gap(1.15)}
      <h1 class="title fit">${lines(card.lines)}</h1>
      ${gap(1)}${seal}</div>`,

    'cover-journal': () => `<div class="frame">
      ${label(card.label)}${gap(.9)}
      ${card.lead ? `<p class="lead fit">${lines([card.lead])}</p>` : ''}
      <h1 class="title fit">${lines(card.title)}</h1>
      ${card.subtitle ? `<p class="sub fit">${lines([card.subtitle])}</p>` : ''}
      ${gap(1.3)}${seal}</div>`,

    'video': () => `<div class="frame">
      ${gap(1)}<div class="rule safe"></div>
      <h1 class="title fit">${lines(card.lines)}</h1>
      ${seal}${gap(1.15)}</div>`,
  };
  if (!T[card.template]) { R.errors.push(`没有这个模板：${card.template}`); window.REPORT = R; return; }
  body.insertAdjacentHTML('beforeend', T[card.template]());
  // a card whose words are not confirmed yet says so, small, top right: 「草稿」 on an inner page, 「标题待定」 on a cover
  // whose title is still being written; it goes when "draft" / "titleDraft" is taken out
  if (card.draft) body.insertAdjacentHTML('beforeend', `<div class="draft safe">${card.draft === true ? '草稿' : esc(String(card.draft))}</div>`);
  if (C.photo) await Promise.all([...document.images].map(im => im.decode().catch(() => R.errors.push('照片打不开：' + card.photo))));

  // ── fit: a block whose widest line is wider than its room gets a smaller size, all its lines together ──────────────
  const frameW = C.size.w - 96 * 2;
  for (const el of document.querySelectorAll('.fit')) {
    const max = el.dataset.max === 'col' ? el.closest('.col').clientWidth - parseFloat(getComputedStyle(el.closest('.col')).paddingLeft) - parseFloat(getComputedStyle(el.closest('.col')).paddingRight)
      : el.dataset.max ? +el.dataset.max : frameW;
    const widest = () => Math.max(0, ...[...el.querySelectorAll('.line')].map(l => l.getBoundingClientRect().width));
    const start = parseFloat(getComputedStyle(el).fontSize);
    let fs = start;
    for (let i = 0; i < 4 && widest() > max + .5; i++) { fs = Math.floor(fs * max / widest()); el.style.fontSize = fs + 'px'; }
    if (widest() > max + .5) R.errors.push(`放不下：「${el.textContent.trim().slice(0, 14)}」`);
    const key = el.classList.contains('title') ? 'title' : el.className.split(' ')[0];
    if (!(key in R.sizes) || fs < R.sizes[key]) R.sizes[key] = fs;
    if (fs < start) R.notes.push(`${key} 从 ${start}px 缩到 ${fs}px`);
  }

  // ── paper: a few pale fibres, the same on every card (a fixed seed), nothing else ──────────────────────────────────
  const cv = document.getElementById('grain'), g = cv.getContext('2d');
  const dpr = window.devicePixelRatio || 1; // --scale 2：纤维也按两倍像素画，不是放大
  cv.width = C.size.w * dpr; cv.height = C.size.h * dpr; g.scale(dpr, dpr);
  let seed = 20270214;
  const rnd = () => { seed = (seed + 0x6D2B79F5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
  g.lineCap = 'round';
  for (let i = 0, n = Math.round(C.size.w * C.size.h / 8000); i < n; i++) {
    const x = rnd() * C.size.w, y = rnd() * C.size.h, a = rnd() * Math.PI, len = 14 + rnd() * 46, bend = (rnd() - .5) * 14;
    const dx = Math.cos(a) * len, dy = Math.sin(a) * len;
    g.strokeStyle = card.template === 'flip' ? C.colors.paper : C.colors.ink; g.globalAlpha = .018 + rnd() * .024; g.lineWidth = .8 + rnd() * .5;
    g.beginPath(); g.moveTo(x, y); g.quadraticCurveTo(x + dx / 2 - dy / len * bend, y + dy / 2 + dx / len * bend, x + dx, y + dy); g.stroke();
  }

  // ── checks: every word, the rule and the seal inside the safe margins ──────────────────────────────────────────────
  const S = C.safe, box = { l: S.l, t: S.t, r: C.size.w - S.r, b: C.size.h - S.b };
  for (const el of document.querySelectorAll('.safe')) {
    const r = el.getBoundingClientRect();
    if (r.left < box.l - .5 || r.right > box.r + .5 || r.top < box.t - .5 || r.bottom > box.b + .5)
      R.errors.push(`出了安全边距：「${(el.textContent || el.className).trim().slice(0, 14)}」 ${Math.round(r.left)},${Math.round(r.top)} – ${Math.round(r.right)},${Math.round(r.bottom)}`);
  }
  const fr = document.querySelector('.frame');
  if (fr && fr.scrollHeight > fr.clientHeight + 1) R.errors.push(`内容比画面高：${fr.scrollHeight} > ${fr.clientHeight}`);
  window.REPORT = R;
})().catch(e => { window.REPORT = { errors: ['模板出错：' + e.message], notes: [], sizes: {} }; });
