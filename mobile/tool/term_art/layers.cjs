// Renders every SVG of a folder to a PNG with a clear ground, 393 x 490 at the given scale.
// node layers.cjs <svg dir> <png dir> <scale>
// A browser draws them because the painted edges are an SVG displacement filter, which Flutter does not have.
const { chromium } = require('playwright');
const fs = require('node:fs');
const path = require('node:path');

(async () => {
  const [dir, out, scale] = process.argv.slice(2);
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 393, height: 490 }, deviceScaleFactor: +scale });
  for (const f of fs.readdirSync(dir).filter((x) => x.endsWith('.svg')).sort()) {
    await p.goto('file://' + path.resolve(dir, f));
    await p.screenshot({ path: path.join(out, f.replace('.svg', '.png')), omitBackground: true });
  }
  await b.close();
})();
