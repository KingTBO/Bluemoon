// 12/20 置顶视频：逐帧画 film.html，再用 ffmpeg 合成 MP4（1080×1440，30fps，H.264，没有音轨）。
//   node marketing/xiaohongshu/video/20261220-手记01/make.mjs            成片 out/20261220-手记01.mp4
//   node marketing/xiaohongshu/video/20261220-手记01/make.mjs --stills    只出几张定格，检查画面用
import { execSync, spawnSync } from 'node:child_process';
import { mkdirSync, readFileSync, rmSync, existsSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url)), OUT = join(HERE, 'out'), FRAMES = join(OUT, 'frames');
const { chromium } = createRequire(join(execSync('npm root -g').toString().trim(), 'x'))('playwright');
const data = JSON.parse(readFileSync(join(HERE, 'commits.json'), 'utf8'));
if (!existsSync(join(HERE, '..', '..', '.fonts', 'NotoSerifSC-VF.ttf'))) { console.error('先跑一次 node marketing/xiaohongshu/render.mjs，把字体下载到 .fonts/'); process.exit(1); }
const stills = process.argv.includes('--stills');

rmSync(FRAMES, { recursive: true, force: true }); mkdirSync(FRAMES, { recursive: true });
const browser = await chromium.launch({ args: ['--force-color-profile=srgb', '--font-render-hinting=none', '--allow-file-access-from-files'] });
const page = await browser.newPage({ viewport: { width: 1080, height: 1440 }, deviceScaleFactor: 1 });
await page.goto(pathToFileURL(join(HERE, 'film.html')).href);
if (!(await page.evaluate(d => window.setup(d), data))) { console.error('字体没有读到'); process.exit(1); }
const { duration, fps } = await page.evaluate(() => ({ duration: window.DURATION, fps: window.FPS }));

if (stills) {
  for (const t of [1.2, 3, 4.9, 7, 10, 14, 19.9, 23.8, 26.2, 27.8, 30.5, 34, 40, 45, 51.5, 54.3]) {
    await page.evaluate(t => window.draw(t), t);
    await page.screenshot({ path: join(OUT, `still-${String(t).padStart(4, '0')}.png`) });
  }
  console.log('定格在', OUT);
} else {
  const n = Math.round(duration * fps);
  for (let f = 0; f < n; f++) {
    await page.evaluate(t => window.draw(t), f / fps);
    await page.screenshot({ path: join(FRAMES, `f${String(f).padStart(5, '0')}.png`) });
    if (f % 150 === 0) console.log(`${f}/${n}`);
  }
  const mp4 = join(OUT, '20261220-手记01.mp4');
  const r = spawnSync('ffmpeg', ['-y', '-loglevel', 'error', '-framerate', String(fps), '-i', join(FRAMES, 'f%05d.png'),
    '-c:v', 'libx264', '-profile:v', 'high', '-pix_fmt', 'yuv420p', '-crf', '14', '-preset', 'slow', '-movflags', '+faststart',
    '-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709', '-an', mp4], { stdio: 'inherit' });
  if (r.status) process.exit(r.status);
  rmSync(FRAMES, { recursive: true, force: true });
  console.log('成片', mp4, `${duration} 秒，${n} 帧`);
}
await browser.close();
