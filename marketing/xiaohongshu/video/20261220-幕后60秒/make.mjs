// 12/20 置顶视频，幕后预告片（样片，49 秒；文件夹名里的 60 秒是最初的长度）：逐帧画 film.html，再用 ffmpeg 合成 MP4（1080×1440，30fps，H.264）。
// 默认出无声样片，字幕就是口播（Tengbo，2026-12-16：「先把背景音乐去掉吧」）。他自己录口播：加 --voice <录音文件>，
// 先清理（压气声、调音色），再按 film.html 里的 VOICE（录音里每一组的起止，和它落在片子的第几秒）切开、摆好、调到 -16 LUFS，合进 MP4。录音不进仓库。
// 要听铺底音乐时加 --music：music.py 把它算出来（numpy），再合进 MP4（AAC）。全片没有 App 界面，不需要录屏。
//   node marketing/xiaohongshu/video/20261220-幕后60秒/make.mjs            样片 out/20261220-幕后60秒.mp4
//   node marketing/xiaohongshu/video/20261220-幕后60秒/make.mjs --stills    只出定格，检查画面用
//   node marketing/xiaohongshu/video/20261220-幕后60秒/make.mjs --music     出完画面再合上铺底音乐
//   node marketing/xiaohongshu/video/20261220-幕后60秒/make.mjs --mux       画面不重画，只重做音乐再合一次
//   node marketing/xiaohongshu/video/20261220-幕后60秒/make.mjs --voice 录音.m4a   出完画面再合上口播（加 --keep 则画面不重画）
//   再加 --bed 音乐.wav：把一段现成的背景音乐垫在口播下面（Tengbo 给的 D-bed-49s.wav；他说话时音乐自己让开约 4 dB），整条 -16 LUFS。音乐文件不进仓库
//   --voice 可以写几次：第二条起是备用的录音，film.html 的 VOICE 里哪一组第四个数写 1，就用第二条（现在最后一句用的是上一条录音）
//   加 --scale 2 出两倍分辨率的母版（2160×2880，文件名带「-2倍」），画面是矢量重画的，不是放大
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
const stills = process.argv.includes('--stills'), keep = process.argv.includes('--keep'), muxOnly = process.argv.includes('--mux') || keep, music = process.argv.includes('--mux') || process.argv.includes('--music');
const sAt = process.argv.indexOf('--scale'), scale = sAt > 0 ? Number(process.argv[sAt + 1]) : 1, x2 = scale === 1 ? '' : `-${scale}倍`;
if (![1, 2].includes(scale)) { console.error('--scale 只能是 1 或 2'); process.exit(1); }
const bAt = process.argv.indexOf('--bed'), bedFile = bAt > 0 ? process.argv[bAt + 1] : null;
if (bAt > 0 && !(bedFile && existsSync(bedFile) && process.argv.includes('--voice'))) { console.error('--bed 后面要跟音乐文件，并且和 --voice 一起用'); process.exit(1); }
const voiceFiles = process.argv.flatMap((a, i) => a === '--voice' ? [process.argv[i + 1]] : []), voiceFile = voiceFiles[0] ?? null;   // 可以给几条录音：film.html 的 VOICE 每组第四个数是用第几条（从 0 数，不写就是第一条）
if (voiceFiles.some(f => !(f && existsSync(f)))) { console.error('--voice 后面要跟录音文件'); process.exit(1); }

rmSync(FRAMES, { recursive: true, force: true }); mkdirSync(FRAMES, { recursive: true });
const browser = await chromium.launch({ args: ['--force-color-profile=srgb', '--font-render-hinting=none', '--allow-file-access-from-files'] });
const page = await browser.newPage({ viewport: { width: 1080, height: 1440 }, deviceScaleFactor: scale });
await page.goto(pathToFileURL(join(HERE, 'film.html')).href);
if (!(await page.evaluate(d => window.setup(d), { code }))) { console.error('字体没有读到（宋体在 .fonts/，代码用系统里的 JetBrains Mono）'); process.exit(1); }
const { duration, fps, timeline, voice } = await page.evaluate(() => ({ duration: window.DURATION, fps: window.FPS, timeline: window.TIMELINE, voice: window.VOICE }));
const mp4 = join(OUT, `20261220-幕后60秒${x2}.mp4`), wav = join(OUT, 'music.wav'), withMusic = join(OUT, `20261220-幕后60秒${x2}-带音乐.mp4`), voiceWav = join(OUT, 'voice.wav'), withVoice = join(OUT, `20261220-幕后60秒${x2}-带口播.mp4`);
const run = (cmd, args) => { const r = spawnSync(cmd, args, { stdio: 'inherit' }); if (r.status) process.exit(r.status ?? 1); };

if (stills) {
  for (const t of [2.5, 5, 9, 11.6, 13.1, 14.4, 16.4, 17.7, 19.8, 22, 25.4, 29.4, 35, 38.2, 44]) {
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
    '-c:v', 'libx264', '-profile:v', 'high', '-pix_fmt', 'yuv420p', '-crf', scale === 1 ? '14' : '12', '-preset', 'slow', '-movflags', '+faststart',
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
  // 口播：先把整段录音清理一遍，再按组切开摆好，量过响度提到 -16 LUFS。
  // 清理（Tengbo，2026-12-16：「杂音很多，听得见呼吸冲击话筒的声音」。量过：原来那道压缩把呼吸声相对人声抬高了 9 dB，换掉了）：
  //   破风声先由 dewind.py 去掉（它出的是单声道：1.1 kHz 以上只用第一个话筒，两个话筒在高频差别很大，加在一起会发虚、像有两个声音叠着）；
  //   再调到 -20 LUFS，后面的门限才对得上；
  //   切掉 80 Hz 以下；低频收 3 dB（嘴离话筒近，低频偏多），1.8 kHz 提 2 dB；只压最响的峰。
  //   第三版录音很干净（停顿里 -65 dBFS 以下，没有气声），他要「原音最纯粹」，所以扩展器也拿掉了，除此之外不动。
  //   不用降噪：RNNoise 试过，他听到「重音」（它会动人声的细节，句尾最明显），而录音本身的底噪比人声低 39 dB，用不着。
 if (voiceFile) {
  const lufs = (args) => { const r = spawnSync('ffmpeg', ['-hide_banner', '-nostats', ...args, '-f', 'null', '-'], { encoding: 'utf8' }); return Number(/I:\s+(-?[\d.]+) LUFS/.exec(r.stderr.slice(r.stderr.lastIndexOf('Summary')))[1]); };
  // 每条录音先去破风（dewind.py，比较两个话筒），再各自调到 -20 LUFS、做同一套轻处理，然后按组切
  const takes = voiceFiles.map((f, k) => { const w = join(OUT, `voice-take${k}.wav`); run('python3', [join(HERE, 'dewind.py'), f, w]); return w; });
  if (voice.some(v => (v[3] ?? 0) >= takes.length)) { console.error(`film.html 的 VOICE 用到了第 ${Math.max(...voice.map(v => v[3] ?? 0)) + 1} 条录音，--voice 只给了 ${takes.length} 条`); process.exit(1); }
  const inputs = takes.flatMap(w => ['-i', w]);
  const clean = takes.map((w, k) => { const rows = voice.map((v, i) => [v, i]).filter(([v]) => (v[3] ?? 0) === k), pre = -20 - lufs(['-i', w, '-af', 'ebur128']);
    return rows.length ? `[${k}:a]aresample=48000,volume=${pre.toFixed(2)}dB,highpass=f=80:poles=2,highpass=f=80:poles=2,lowshelf=f=220:g=-3:t=q:w=0.7,equalizer=f=1800:t=q:w=0.8:g=2,acompressor=threshold=-18dB:ratio=2.5:attack=10:release=120:knee=4,asplit=${rows.length}${rows.map(([, i]) => `[c${i}]`).join('')}` : null; }).filter(Boolean).join(';');
  const PRE = .12, POST = .3, cuts = voice.map(([at, a, b], i) => `[c${i}]atrim=${(a - PRE).toFixed(3)}:${(b + POST).toFixed(3)},asetpts=PTS-STARTPTS,afade=t=in:d=0.04,afade=t=out:st=${(b - a + PRE + POST - .15).toFixed(3)}:d=0.15,adelay=${Math.round((at - PRE) * 1000)}:all=1[v${i}]`);
  const chain = g => `${clean};${cuts.join(';')};${voice.map((_, i) => `[v${i}]`).join('')}amix=inputs=${voice.length}:normalize=0,volume=${g.toFixed(2)}dB,alimiter=limit=0.84:level=false,apad=whole_dur=${duration},aformat=sample_rates=48000:channel_layouts=stereo`;
  const loud = g => lufs([...inputs, '-filter_complex', chain(g) + ',ebur128']);
  let gain = -16 - loud(0); gain += -16 - loud(gain);                  // 第二次把限幅吃掉的那一点补回来
  run('ffmpeg', ['-y', '-loglevel', 'error', ...inputs, '-filter_complex', chain(gain), '-c:a', 'pcm_s24le', voiceWav]);
  run('ffmpeg', ['-y', '-loglevel', 'error', '-i', mp4, '-i', voiceWav, '-c:v', 'copy', '-c:a', 'aac', '-b:a', '320k', '-ar', '48000', '-movflags', '+faststart', '-shortest', withVoice]);
  console.log('带口播', withVoice, `提了 ${gain.toFixed(1)} dB，现在 ${loud(gain)} LUFS`);
  if (bedFile) {
   // 音乐提 BED dB，人声一响就压下去一点（慢起慢落，听不出抽动），两条相加后再量一次，整条回到 -16 LUFS
   const BED = 5, mixWav = join(OUT, 'mix.wav'), withBoth = join(OUT, `20261220-幕后60秒${x2}-带口播和音乐.mp4`);
   const both = g => `[1:a]aformat=sample_rates=48000:channel_layouts=stereo,volume=${BED}dB,afade=t=out:st=${duration - 1.2}:d=1.2[b];[0:a]asplit[v][sc];[b][sc]sidechaincompress=threshold=0.05:ratio=2:attack=150:release=700[bd];[v][bd]amix=inputs=2:normalize=0,volume=${g.toFixed(2)}dB,alimiter=limit=0.84:level=false`;
   const l2 = g => { const r = spawnSync('ffmpeg', ['-hide_banner', '-nostats', '-i', voiceWav, '-i', bedFile, '-filter_complex', both(g) + ',ebur128', '-f', 'null', '-'], { encoding: 'utf8' }); return Number(/I:\s+(-?[\d.]+) LUFS/.exec(r.stderr.slice(r.stderr.lastIndexOf('Summary')))[1]); };
   const g2 = -16 - l2(0);
   run('ffmpeg', ['-y', '-loglevel', 'error', '-i', voiceWav, '-i', bedFile, '-filter_complex', both(g2), '-c:a', 'pcm_s24le', mixWav]);
   run('ffmpeg', ['-y', '-loglevel', 'error', '-i', mp4, '-i', mixWav, '-c:v', 'copy', '-c:a', 'aac', '-b:a', '320k', '-ar', '48000', '-movflags', '+faststart', '-shortest', withBoth]);
   console.log('带口播和音乐', withBoth, `整条 ${l2(g2)} LUFS`);
  }
 }
}
await browser.close();
