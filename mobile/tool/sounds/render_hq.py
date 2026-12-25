# Renders Tengbo's picks (2026-12-07 evening, Oslo) at a given sample rate as 24-bit lossless WAV:
# start = synth11 A (felt marimba + singing bowl), goal = synth12 B (piano + celesta), reminder = synth13 B (ceramic bowl + water drop; Tengbo changed A to B at 17:59 Oslo),
# cheer = synth14 B (felt bell rising a major third, a soft hum and a glass shimmer),
# end_early = synth15 A (felt piano E to D over a muted marimba; Tengbo 22:31 Oslo: "我觉得A挺好的 就选A吧").
# Usage: python3 render_hq.py <rate> <outdir>. Mastering: 60 Hz high-pass, tail cut at -66 dB with a 25 ms fade,
# peak kept as the sketch set it, TPDF dither at 24-bit.
import numpy as np, sys, os, wave
RATE, OUTD = int(sys.argv[1]), sys.argv[2]
os.makedirs(OUTD, exist_ok=True)
eng = open('synth2.py').read().split('T3 = 0.115')[0]
eng = eng.replace('SR = 48000', f'SR = {RATE}')
eng = eng.replace('def finish(name, x, peak_db=-1.0):', 'def finish(name, x, peak_db=-1.0):\n    RES[name] = (np.array(x, dtype=float), peak_db); return 0\ndef _old_finish(name, x, peak_db=-1.0):')
RES = {}
for script, keep in (('synth11.py', 'sa-start'), ('synth12.py', 'eb-goal'), ('synth13.py', 'ga-checkin'), ('synth14.py', 'cb-cheer_get'), ('synth15.py', 'ka-end_early')):
    src = open(script).read().replace("exec(open('synth2.py').read().split('T3 = 0.115')[0])", 'exec(ENG)')
    g = {'ENG': eng, 'RES': RES, '__name__': 'x'}
    exec(compile(src, script, 'exec'), g)
    print(script, 'rendered', sorted(RES))

def hp(x, lo, sr):
    N = 1 << (len(x) - 1).bit_length(); X = np.fft.rfft(x, N); f = np.fft.rfftfreq(N, 1 / sr) + 1e-9
    return np.fft.irfft(X / np.sqrt(1 + (lo / f) ** 4), N)[:len(x)]

rng = np.random.default_rng(1)
for key, out in (('sa-start', 'start'), ('eb-goal', 'goal'), ('gb-checkin', 'reminder'), ('cb-cheer_get', 'cheer'), ('ka-end_early', 'end_early')):
    x, peak_db = RES[key]
    a = np.abs(x).max(axis=0); first = np.nonzero(a > a.max() * 1e-4)[0][0]; x = x[:, first:]
    x = np.stack([hp(c, 60, RATE) for c in x])
    env = np.abs(x).max(0); last = np.nonzero(env > env.max() * 10 ** (-66 / 20))[0][-1]
    x = x[:, :last + 1]; f = int(.025 * RATE); x[:, -f:] *= np.linspace(1, 0, f)
    x = x / np.abs(x).max() * 10 ** (peak_db / 20)
    full = 2 ** 23 - 1
    d = (rng.random(x.shape) - rng.random(x.shape))
    pcm = np.clip(np.round(x * full + d), -full - 1, full).astype(np.int32)
    b = pcm.T.reshape(-1).astype('<i4').tobytes()
    b24 = b''.join([b[i:i + 3] for i in range(0, len(b), 4)]) if False else np.frombuffer(b, np.uint8).reshape(-1, 4)[:, :3].tobytes()
    with wave.open(os.path.join(OUTD, out + '.wav'), 'wb') as w:
        w.setnchannels(2); w.setsampwidth(3); w.setframerate(RATE); w.writeframes(b24)
    print(out, '%.2f s' % (x.shape[1] / RATE), 'peak %.1f dBFS' % peak_db)
