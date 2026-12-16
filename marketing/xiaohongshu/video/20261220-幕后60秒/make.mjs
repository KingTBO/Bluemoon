// 12/20 置顶视频，幕后预告片（样片，49 秒；文件夹名里的 60 秒是最初的长度）：逐帧画 film.html，再用 ffmpeg 合成 MP4（1080×1440，30fps，H.264）。
// 口播还没录，用字幕代替。默认出无声样片（Tengbo，2026-12-16：「先把背景音乐去掉吧」，等他的录音）。
// 要听铺底音乐时加 --music：music.py 把它算出来（numpy），再合进 MP4（AAC）。全片没有 App 界面，不需要录屏。
//   node marketing/xiaohongshu/video/20261220-幕后60秒/make.mjs            样片 out/20261220-幕后60秒.mp4
//   node marketing/xiaohongshu/video/20261220-幕后60秒/make.mjs --stills    只出定格，检查画面用
//   node marketing/xiaohongshu/video/20261220-幕后60秒/make.mjs --music     出完画面再合上铺底音乐
//   node marketing/xiaohongshu/video/20261220-幕后60秒/make.mjs --mux       画面不重画，只重做音乐再合一次
import { execSync, spawnSync } from 'node:child_process';
import { mkdirSync, readFileSync, rmSync, existsSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url)), OUT = join(HERE, 'out'), FRAMES = join(OUT, 'frames'), REPO = join(HERE, '..', '..', '..', '..');
const { chromium } = createRequire(join(execSync('npm root -g').toString().trim(), 'x'))('playwright');
// 代码镜头：直接从仓库读 moonAmt，一字不改；它变了行数就停下来，由人看过再说
const src = readFileSync(join(REPO, 'mobile', 'lib', 'core', 'sun.dart'), 'utf8').split('\n');
const at = src.findIndex(l => l.startsWith('/// 1 = moon, 0 = sun')), end = src.indexOf('}', at);
const code = src.slice(at, end + 1);
if (at < 0 || code.length !== 7 || !code[1].startsWith('double moonAmt(')) { console.error('sun.dart 里的 moonAmt 变了，先看一眼再出片'); process.exit(1); }
if (!existsSync(join(HERE, '..', '..', '.fonts', 'NotoSerifSC-VF.ttf'))) { console.error('先跑一次 node marketing/xiaohongshu/render.mjs，把字体下载到 .fonts/'); process.exit(1); }
const stills = process.argv.includes('--stills'), muxOnly = process.argv.includes('--mux'), music = muxOnly || process.argv.includes('--music');

rmSync(FRAMES, { recursive: true, force: true }); mkdirSync(FRAMES, { recursive: true });
const browser = await chromium.launch({ args: ['--force-color-profile=srgb', '--font-render-hinting=none', '--allow-file-access-from-files'] });
const page = await browser.newPage({ viewport: { width: 1080, height: 1440 }, deviceScaleFactor: 1 });
await page.goto(pathToFileURL(join(HERE, 'film.html')).href);
if (!(await page.evaluate(d => window.setup(d), { code }))) { console.error('字体没有读到（宋体在 .fonts/，代码用系统里的 JetBrains Mono）'); process.exit(1); }
const { duration, fps, timeline } = await page.evaluate(() => ({ duration: window.DURATION, fps: window.FPS, timeline: window.TIMELINE }));
const mp4 = join(OUT, '20261220-幕后60秒.mp4'), wav = join(OUT, 'music.wav'), withMusic = join(OUT, '20261220-幕后60秒-带音乐.mp4');
const run = (cmd, args) => { const r = spawnSync(cmd, args, { stdio: 'inherit' }); if (r.status) process.exit(r.status ?? 1); };

if (stills) {
  for (const t of [8, 10.5, 16, 19.5, 22, 25.6, 27, 29.8, 31.6, 33, 34.8, 37, 41, 44.4, 47, 51.5]) {
    await page.evaluate(t => window.draw(t), t);
    await page.screenshot({ path: join(OUT, `still-${t.toFixed(1).padStart(4, '0')}.png`) });
  }
  console.log('定格在', OUT);
} else {
 if (!muxOnly) {
  const n = Math.round(duration * fps);
  for (let f = 0; f < n; f++) {
    await page.evaluate(t => window.draw(t), f / fps);
    await page.screenshot({ path: join(FRAMES, `f${String(f).padStart(5, '0')}.png`) });
    if (f % 300 === 0) console.log(`${f}/${n}`);
  }
  const r = spawnSync('ffmpeg', ['-y', '-loglevel', 'error', '-framerate', String(fps), '-i', join(FRAMES, 'f%05d.png'),
    '-c:v', 'libx264', '-profile:v', 'high', '-pix_fmt', 'yuv420p', '-crf', '14', '-preset', 'slow', '-movflags', '+faststart',
    '-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709', '-an', mp4], { stdio: 'inherit' });
  if (r.status) process.exit(r.status);
  rmSync(FRAMES, { recursive: true, force: true });
  console.log('样片', mp4, `${duration} 秒，${n} 帧`);
 }
  // 音乐：按片子自己的时间线落音，用到 App 里的 start / goal / tick 三个声音
 if (music) {
  writeFileSync(join(OUT, 'timeline.json'), JSON.stringify(timeline));
  run('python3', [join(HERE, 'music.py'), join(OUT, 'timeline.json'), wav, join(REPO, 'mobile', 'assets', 'sounds'), '-6']);
  run('ffmpeg', ['-y', '-loglevel', 'error', '-i', mp4, '-i', wav, '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k', '-ar', '48000', '-movflags', '+faststart', '-shortest', withMusic]);
  console.log('带音乐', withMusic);
 }
}
await browser.close();
