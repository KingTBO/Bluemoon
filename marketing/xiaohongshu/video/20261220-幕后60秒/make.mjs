// 12/20 置顶视频，60 秒幕后预告片（样片）：逐帧画 film.html，再用 ffmpeg 合成 MP4（1080×1440，30fps，H.264）。
// 这一版没有音轨：口播用字幕代替，三段真机录屏用占位。
//   node marketing/xiaohongshu/video/20261220-幕后60秒/make.mjs            样片 out/20261220-幕后60秒.mp4
//   node marketing/xiaohongshu/video/20261220-幕后60秒/make.mjs --stills    只出定格，检查画面用
import { execSync, spawnSync } from 'node:child_process';
import { mkdirSync, readFileSync, rmSync, existsSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url)), OUT = join(HERE, 'out'), FRAMES = join(OUT, 'frames'), REPO = join(HERE, '..', '..', '..', '..');
const { chromium } = createRequire(join(execSync('npm root -g').toString().trim(), 'x'))('playwright');
// 每天一笔：和第一版用同一份提交记录
const { days } = JSON.parse(readFileSync(join(HERE, '..', '20261220-手记01', 'commits.json'), 'utf8'));
// 代码镜头：直接从仓库读 moonAmt，一字不改；它变了行数就停下来，由人看过再说
const src = readFileSync(join(REPO, 'mobile', 'lib', 'core', 'sun.dart'), 'utf8').split('\n');
const at = src.findIndex(l => l.startsWith('/// 1 = moon, 0 = sun')), end = src.indexOf('}', at);
const code = src.slice(at, end + 1);
if (at < 0 || code.length !== 7 || !code[1].startsWith('double moonAmt(')) { console.error('sun.dart 里的 moonAmt 变了，先看一眼再出片'); process.exit(1); }
if (!existsSync(join(HERE, '..', '..', '.fonts', 'NotoSerifSC-VF.ttf'))) { console.error('先跑一次 node marketing/xiaohongshu/render.mjs，把字体下载到 .fonts/'); process.exit(1); }
const stills = process.argv.includes('--stills');

rmSync(FRAMES, { recursive: true, force: true }); mkdirSync(FRAMES, { recursive: true });
const browser = await chromium.launch({ args: ['--force-color-profile=srgb', '--font-render-hinting=none', '--allow-file-access-from-files'] });
const page = await browser.newPage({ viewport: { width: 1080, height: 1440 }, deviceScaleFactor: 1 });
await page.goto(pathToFileURL(join(HERE, 'film.html')).href);
if (!(await page.evaluate(d => window.setup(d), { days, code }))) { console.error('字体没有读到（宋体在 .fonts/，代码用系统里的 JetBrains Mono）'); process.exit(1); }
const { duration, fps } = await page.evaluate(() => ({ duration: window.DURATION, fps: window.FPS }));

if (stills) {
  for (const t of [0.8, 1.4, 2.0, 2.6, 3.1, 3.8, 4.4, 5.2, 6.0, 8.2, 10.5, 12.1, 13.0, 14.4, 16.0, 17.5, 19.5, 22, 24.4, 25.2, 25.8, 26.4, 27.2, 28.5, 30, 31.5, 33.8, 36]) {
    await page.evaluate(t => window.draw(t), t);
    await page.screenshot({ path: join(OUT, `still-${t.toFixed(1).padStart(4, '0')}.png`) });
  }
  console.log('定格在', OUT);
} else {
  const n = Math.round(duration * fps);
  for (let f = 0; f < n; f++) {
    await page.evaluate(t => window.draw(t), f / fps);
    await page.screenshot({ path: join(FRAMES, `f${String(f).padStart(5, '0')}.png`) });
    if (f % 300 === 0) console.log(`${f}/${n}`);
  }
  const mp4 = join(OUT, '20261220-幕后60秒.mp4');
  const r = spawnSync('ffmpeg', ['-y', '-loglevel', 'error', '-framerate', String(fps), '-i', join(FRAMES, 'f%05d.png'),
    '-c:v', 'libx264', '-profile:v', 'high', '-pix_fmt', 'yuv420p', '-crf', '14', '-preset', 'slow', '-movflags', '+faststart',
    '-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709', '-an', mp4], { stdio: 'inherit' });
  if (r.status) process.exit(r.status);
  rmSync(FRAMES, { recursive: true, force: true });
  console.log('样片', mp4, `${duration} 秒，${n} 帧`);
}
await browser.close();
