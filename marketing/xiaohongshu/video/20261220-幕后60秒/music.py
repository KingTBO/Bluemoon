# 12/20 幕后预告片的铺底音乐。全部用数字算出来（numpy），没有采样库，没有 AI，没有任何一首歌的旋律。
# 和轻伴 App 的声音是一家的（docs/sounds.md）：只用 D、A、E 三个音，没有三度；材料是轻敲的玻璃和一层很慢的长音。
# 两个地方直接用了 App 自己的声音：放下筷子时是「开始断食」的那一声（start.wav，像日落），
# 太阳亮满时是「达到目标」的那一声（goal.wav，像日出）。九个圆圈出来时是 App 滚轮的那一下 tick，很轻。
#   python3 music.py <timeline.json> <out.wav> <mobile/assets/sounds>     （make.mjs 会替你跑）
import json, sys, wave
import numpy as np

T = json.load(open(sys.argv[1])); OUT = sys.argv[2]; SOUNDS = sys.argv[3]
SR, TAU = 48000, 2 * np.pi
rng = np.random.default_rng(20261220)
END = T['end']; N = int(END * SR)
HZ = dict(D2=73.416, A2=110.0, D3=146.832, A3=220.0, D4=293.665, E4=329.628, A4=440.0, D5=587.330, E5=659.255, A5=880.0, D6=1174.659)
dry = np.zeros((2, N + 6 * SR)); wet = np.zeros_like(dry)            # wet = what goes through the room


def put(x, at, pan=0.0, gain=1.0, send=.5):
    i = int(at * SR); x = np.atleast_2d(x)
    if x.shape[0] == 1: x = np.vstack([x * np.cos((pan + 1) * np.pi / 4), x * np.sin((pan + 1) * np.pi / 4)]) * np.sqrt(2)
    n = min(x.shape[1], dry.shape[1] - i)
    dry[:, i:i + n] += x[:, :n] * gain; wet[:, i:i + n] += x[:, :n] * gain * send


def band(x, lo=None, hi=None, k=2):
    n = 1 << (x.shape[-1] - 1).bit_length(); X = np.fft.rfft(x, n); f = np.fft.rfftfreq(n, 1 / SR) + 1e-9
    if lo: X = X / np.sqrt(1 + (lo / f) ** (2 * k))
    if hi: X = X / np.sqrt(1 + (f / hi) ** (2 * k))
    return np.fft.irfft(X, n)[..., :x.shape[-1]]


def glass(f, dur=4.0, vel=1.0):
    # a felt mallet on glass: two close partials that beat slowly, two quiet overtones that die sooner, no click
    t = np.arange(int(dur * SR)) / SR; s = np.zeros_like(t)
    for r, a, tau, beat in ((1, 1, dur / 4.2, .9), (2.76, .16, dur / 9, 1.6), (5.4, .04, dur / 16, 2.3)):
        for side in (-1, 1):
            s += a / 2 * np.sin(TAU * (f * r + side * beat / 2) * t + rng.uniform(0, TAU)) * np.exp(-t / tau)
    at = int(.014 * SR); s[:at] *= .5 - .5 * np.cos(np.linspace(0, np.pi, at))
    out = int(.3 * dur * SR); s[-out:] *= .5 + .5 * np.cos(np.linspace(0, np.pi, out))
    return s * vel


def curve(points):
    # a level drawn through (seconds, level) points, with soft corners
    t = np.arange(dry.shape[1]) / SR; xs, ys = zip(*points)
    y = np.interp(t, xs, ys); w = int(.8 * SR); k = np.hanning(w); k /= k.sum()
    return np.convolve(np.pad(y, w, mode='edge'), k, mode='same')[w:-w]


def drone(f, level, pan=0.0, wob=.1):
    # one long note: three voices a fraction of a hertz apart (the middle one stronger, so it shimmers and never drops out),
    # with a few quiet overtones so that a phone's small speaker still carries the low ones
    t = np.arange(dry.shape[1]) / SR; s = np.zeros_like(t)
    for h, a in ((1, 1), (2, .28), (3, .12), (4, .05)):
        if f * h > 2400: break
        s += a * sum(g * np.sin(TAU * (f + d) * h * t + rng.uniform(0, TAU)) for d, g in ((-.17, .3), (0, .55), (.11, .3)))
    s *= 1 + .22 * np.sin(TAU * rng.uniform(.6, 1.4) * wob * t + rng.uniform(0, TAU))
    put(s * level, 0, pan, 1.0, send=.35)


def app_sound(name):
    with wave.open(f'{SOUNDS}/{name}.wav', 'rb') as w:
        ch, width, sr, n = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes(); raw = np.frombuffer(w.readframes(n), np.uint8)
    b = raw.reshape(-1, width).astype(np.int64); v = sum(b[:, i] << (8 * i) for i in range(width))
    v = np.where(v >= 1 << (8 * width - 1), v - (1 << (8 * width)), v) / float(1 << (8 * width - 1))
    x = v.reshape(-1, ch).T
    if sr != SR: x = np.stack([np.interp(np.arange(int(x.shape[1] * SR / sr)) * sr / SR, np.arange(x.shape[1]), c) for c in x])
    return x if ch == 2 else x[0]


# ── the long notes: D and A all the way through; the upper ones come with the night and stay for the day ──────────────
low = curve([(0, 0), (.3, 0), (3.2, .8), (T['sunOut'][1], .8), (T['rings'][0] + 1, .55), (T['ringOut'][0], .55), (T['night'][1], 1), (T['wax'][1] + 1.2, 1),
             (T['say1'], .5), (T['sayOut'][1], .5), (T['name'][0] + 1, .7), (END - 3.4, .7), (END - .4, 0), (END + 6, 0)])
sky = curve([(0, 0), (T['night'][0], 0), (T['night'][1] + 1.5, .6), (T['dawn'][0], .7), (T['dawn'][1] + 1, 1), (T['wax'][1] + 1, 1), (T['skyOut'][1] + .6, 0), (END + 6, 0)])
drone(HZ['D3'], .15 * low, -.15); drone(HZ['A3'], .12 * low, .2); drone(HZ['D2'], .06 * low)      # warmth, for earphones
drone(HZ['D4'], .15 * low, .25, .14); drone(HZ['A4'], .13 * low, -.3, .17); drone(HZ['D5'], .07 * low, .05, .21)   # what a phone speaker plays
drone(HZ['E5'], .09 * sky, -.4, .23); drone(HZ['A5'], .06 * sky, .35, .2); drone(HZ['D6'], .025 * sky * np.clip((sky - .7) / .3, 0, 1), .1, .19)
air = band(rng.standard_normal((2, dry.shape[1])), lo=500, hi=1700, k=1)
put(air / np.abs(air).max() * .012 * low, 0, send=.2)

# ── 1 · the chopsticks are laid down: the app's own "start fast", three felt notes falling over a bowl, like a sunset ─────
put(app_sound('start'), T['lay'][0] + .1, gain=.42, send=.45)

# ── 2 · nine timers that look the same: the app's wheel tick, once for each, very quiet ───────────────────────────────────
tick = app_sound('tick')
for order, i in enumerate([4, 1, 3, 5, 7, 0, 2, 6, 8]):
    put(tick, T['rings'][0] + (T['rings'][1] - T['rings'][0]) * order / 8 + .12, pan=(i % 3 - 1) * .5, gain=.10, send=.9)

# ── 3-6 · one ring is left; night; a few glass notes like the first stars; day comes on a rising fifth ────────────────────
for at, note, vel, pan in ((T['one'][1] + .2, 'A4', 0.19, 0), (T['night'][0] + .6, 'D4', 0.27, -.1),
                           (T['wax'][0] + .8, 'A5', 0.12, .45), (T['wax'][0] + 2.5, 'E5', 0.14, -.4), (T['wax'][0] + 4.1, 'D5', 0.14, .2),
                           (T['dawn'][0] + .5, 'D5', 0.15, -.25), (T['dawn'][0] + 1.3, 'A5', 0.14, .3), (T['dawn'][1] + 1.4, 'E5', 0.12, -.1)):
    put(glass(HZ[note], 4.5, vel), at, pan, send=.9)

# ── the sun is whole: the app's own "goal reached", a piano and a celesta rising a fifth, like a sunrise ─────────────────
put(app_sound('goal'), T['wax'][1] - .35, gain=.40, send=.5)

# ── 7 · the two lines: one low note each, the second left open; 8 · the name comes home, and one note stays up ───────────
for at, note, vel, pan in ((T['say1'] + .1, 'D4', 0.22, -.1), (T['say2'] + .1, 'E4', 0.19, .1),
                           (T['name'][0] + .3, 'D4', 0.24, -.15), (T['name'][0] + .3, 'A4', 0.15, .15), (T['name'][0] + 1.6, 'E5', 0.12, 0)):
    put(glass(HZ[note], 5.0, vel), at, pan, send=.9)

# ── a small warm room, then the master: nothing under 55 Hz, a slow fade at the very end, 24-bit ──────────────────────────
n_ir = int(2.6 * SR); t = np.arange(n_ir) / SR
ir = band(rng.standard_normal((2, n_ir)) * np.exp(-t / .55), lo=180, hi=4200, k=1); ir[:, :int(.012 * SR)] = 0
ir /= np.sqrt((ir ** 2).sum(axis=1, keepdims=True))
size = 1 << (wet.shape[1] + n_ir).bit_length()
room = np.fft.irfft(np.fft.rfft(wet, size) * np.fft.rfft(ir, size), size)[:, :dry.shape[1]]
x = band(dry + .5 * room, lo=55, k=2)[:, :N]
tail = int(.5 * SR); x[:, -tail:] *= np.linspace(1, 0, tail) ** 2
x = x / np.abs(x).max() * 10 ** (float(sys.argv[4]) / 20 if len(sys.argv) > 4 else -6 / 20)
pcm = np.clip(np.round(x * (2 ** 23 - 1) + rng.random(x.shape) - rng.random(x.shape)), -2 ** 23, 2 ** 23 - 1).astype('<i4')
with wave.open(OUT, 'wb') as w:
    w.setnchannels(2); w.setsampwidth(3); w.setframerate(SR)
    w.writeframes(np.frombuffer(pcm.T.tobytes(), np.uint8).reshape(-1, 4)[:, :3].tobytes())
print('music', OUT, f'{N / SR:.2f} s')
