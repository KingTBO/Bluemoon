import { createRequire } from 'module'; const { chromium } = createRequire('/usr/local/lib/node_modules_global/')('playwright');
// node shot.mjs <印章顶边 y> <输出前缀>：画 1080×1440 和 2160×2880 两张，版面相同
const [sealY, out] = [Number(process.argv[2] ?? 136), process.argv[3] ?? 'out/1220-轻伴手记01-封面-v2'];
const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1080, height: 1440 } });
process.chdir((await import('url')).fileURLToPath(new URL('.', import.meta.url))); await p.goto(new URL('cover.html', import.meta.url).href);
for (const s of [1, 2]) {
  const info = await p.evaluate(([s, y]) => window.draw(s, { sealY: y, up: 50 }), [s, sealY]);
  if (s === 1) console.log(JSON.stringify(info));
  const data = await p.evaluate(() => document.getElementById('c').toDataURL('image/png'));
  (await import('fs')).writeFileSync(`${out}-${s === 1 ? '1080x1440' : '2160x2880'}.png`, Buffer.from(data.split(',')[1], 'base64'));
}
await b.close();
