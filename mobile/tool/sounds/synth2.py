# Bluemoon sounds, round 2: shorter and crisper, with more physical instruments.
# Plucked strings are Karplus-Strong, mallets are modal (real bar partial ratios plus a strike),
# the piano is inharmonic partials on three detuned strings with a felt hammer. Stereo, 48 kHz.
# Everything is made from numbers here: no samples, no AI, no notes from any song.
import numpy as np, wave, os, sys

SR = 48000
OUT = sys.argv[1] if len(sys.argv) > 1 else 'out2'
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(23)
TAU = 2 * np.pi

def hz(n):
    names = {'C':0,'C#':1,'Db':1,'D':2,'Eb':3,'E':4,'F':5,'F#':6,'Gb':6,'G':7,'Ab':8,'A':9,'Bb':10,'B':11}
    return 440.0 * 2 ** ((names[n[:-1]] + 12 * (int(n[-1]) + 1) - 69) / 12)

def tt(sec): return np.arange(int(SR * sec)) / SR

def fftfilt(x, lo=None, hi=None, k=2):
    """Zero-phase smooth band filter (Butterworth-like magnitude)."""
    N = 1 << (len(x) - 1).bit_length()
    X = np.fft.rfft(x, N); f = np.fft.rfftfreq(N, 1 / SR) + 1e-9
    H = np.ones_like(f)
    if hi: H /= np.sqrt(1 + (f / hi) ** (2 * k))
    if lo: H /= np.sqrt(1 + (lo / f) ** (2 * k))
    return np.fft.irfft(X * H, N)[:len(x)]

def ramp_in(s, ms=1.5):
    n = max(1, int(ms / 1000 * SR)); s[:n] *= 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, n)); return s

# ---------- instruments ----------
def pluck(f, dur, g=0.997, bright=4000, pos=0.18, vel=1.0, drive=0.0):
    """Karplus-Strong string with a fractional-delay allpass so the pitch is exact."""
    n = int(SR * dur)
    P = SR / f - 0.5
    N = int(P); fr = P - N
    if fr < 0.1: N -= 1; fr += 1
    C = (1 - fr) / (1 + fr)
    e = rng.uniform(-1, 1, N)
    e = fftfilt(e, hi=bright * (0.6 + 0.4 * vel))
    k = max(1, int(pos * N)); e = e - np.roll(e, k)          # pluck position
    e = e / (np.abs(e).max() + 1e-9)
    line = list(e); y = [0.0] * n
    x1 = 0.0; y1 = 0.0; prev = 0.0; i = 0
    for t in range(n):
        cur = line[i]
        v = g * 0.5 * (cur + prev); prev = cur
        ap = C * v + x1 - C * y1; x1 = v; y1 = ap
        line[i] = ap; y[t] = cur
        i += 1
        if i == N: i = 0
    s = np.array(y) * vel
    if drive: s = np.tanh(s * (1 + drive)) / np.tanh(1 + drive)
    tail = int(0.03 * SR); s[-tail:] *= np.linspace(1, 0, tail)
    return s

def guitar(f, dur=1.6, vel=1.0):
    s = pluck(f, dur, g=0.9975, bright=3500, pos=0.16, vel=vel, drive=0.6)
    return fftfilt(s, lo=90, hi=5200)

def upright(f, dur=1.2, vel=1.0):
    s = pluck(f, dur, g=0.994, bright=900, pos=0.3, vel=vel)
    thump = rng.standard_normal(int(.02 * SR)); thump = fftfilt(thump, hi=250) * np.exp(-tt(.02) * 160)
    s[:len(thump)] += .5 * vel * thump / (np.abs(thump).max() + 1e-9)
    return fftfilt(s, lo=40, hi=2500)

def mallet(f, dur, ratios, amps, decays, vel=1.0, strike=0.25, trem=0.0, strike_band=(1500, 7000)):
    t = tt(dur); s = np.zeros_like(t)
    for r, a, d in zip(ratios, amps, decays):
        fr = f * r
        if fr > 16000: continue
        bright = vel ** (0.5 * (r - 1) / 3)                    # softer hit = fewer high partials
        s += a * bright * np.sin(TAU * fr * t) * np.exp(-t * d)
    if trem: s *= 1 + trem * np.sin(TAU * 5.6 * t)
    s = ramp_in(s, 0.8)
    nz = rng.standard_normal(int(.008 * SR))
    nz = fftfilt(nz, lo=strike_band[0], hi=strike_band[1]) * np.exp(-tt(.008) * 700)
    s[:len(nz)] += strike * vel * nz / (np.abs(nz).max() + 1e-9)
    return s * vel

def glock(f, dur=1.2, vel=1.0):
    return mallet(f, dur, [1, 2.76, 5.40, 8.93], [1, .32, .12, .04], [2.8, 6.5, 12, 20], vel, strike=.18)

def vibes(f, dur=1.4, vel=1.0):
    return mallet(f, dur, [1, 3.98, 9.85], [1, .22, .05], [1.9, 5.5, 11], vel, strike=.12, trem=.18,
                  strike_band=(800, 4000))

def piano(f, dur=1.6, vel=1.0, felt=1.0):
    t = tt(dur); s = np.zeros_like(t)
    B = 0.00025 * (f / 262) ** 0.6
    pitch_decay = (f / 262) ** 0.55
    for n in range(1, 18):
        fn = n * f * np.sqrt(1 + B * n * n)
        if fn > 9000: break
        a = n ** -1.15 * np.exp(-(n - 1) * 0.30 * felt) * vel ** (0.25 * (n - 1))
        d1 = (2.2 + 0.9 * n) * pitch_decay
        d2 = (0.45 + 0.22 * n) * pitch_decay
        envl = 0.62 * np.exp(-t * d1) + 0.38 * np.exp(-t * d2)
        for c in (-0.45, 0.0, 0.55):                            # three strings, cents apart
            s += a / 3 * np.sin(TAU * fn * 2 ** (c / 1200) * t + rng.uniform(0, TAU)) * envl
    s = ramp_in(s, 2.5)
    h = rng.standard_normal(int(.018 * SR)); h = fftfilt(h, hi=500) * np.exp(-tt(.018) * 180)
    s[:len(h)] += .08 * vel * h / (np.abs(h).max() + 1e-9)
    return s * vel

def brush(vel=1.0, dur=.28):
    t = tt(dur); nz = rng.standard_normal(len(t))
    nz = fftfilt(nz, lo=1800, hi=9000)
    e = np.clip(t / .025, 0, 1) * np.exp(-t * 11)
    return nz / (np.abs(nz).max() + 1e-9) * e * vel * .22

def c_tick():  # the wheel tick Tengbo picked (round 1, set C), unchanged
    r = np.random.default_rng(7)
    t = np.arange(int(44100 * .05)) / 44100
    s = np.sin(TAU * 1200 * t) * np.exp(-t * 260) + .4 * r.standard_normal(len(t)) * np.exp(-t * 900)
    return s * .5

# ---------- stereo mix and space ----------
def track(sec): return np.zeros((2, int(SR * sec)))

def put(dst, src, at, pan=0.0, gain=1.0):
    i = int(at * SR); j = min(dst.shape[1], i + len(src))
    th = (pan + 1) * np.pi / 4
    dst[0, i:j] += np.cos(th) * gain * src[:j - i]
    dst[1, i:j] += np.sin(th) * gain * src[:j - i]

def make_ir(rt_low, rt_mid, rt_high, pre=.012, sec=None):
    sec = sec or max(rt_low, rt_mid) * 1.1
    t = tt(sec); out = np.zeros(len(t))
    for lo, hi, rt in ((None, 700, rt_low), (700, 4500, rt_mid), (4500, None, rt_high)):
        nz = fftfilt(rng.standard_normal(len(t)), lo=lo, hi=hi)
        out += nz * np.exp(-t * 6.9 / rt)
    out *= np.clip(t / .02, 0, 1)
    d = int(pre * SR); out = np.concatenate([np.zeros(d), out])
    for ms, g in ((7, .5), (13, -.35), (21, .3), (29, -.22)):   # early reflections
        out[int(ms / 1000 * SR) + d] += g * 3
    return out / np.sqrt(np.sum(out ** 2))

def conv(x, h):
    L = len(x) + len(h) - 1; N = 1 << (L - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(x, N) * np.fft.rfft(h, N), N)[:L]

class Space:
    def __init__(self, rt=(1.2, 1.0, .5), wet=.22, slap=0.0, slap_t=.105):
        self.irs = [make_ir(*rt), make_ir(*rt)]
        self.wet, self.slap, self.slap_t = wet, slap, slap_t
    def __call__(self, x, wet_only=False):
        y = x.copy()
        if self.slap:                                               # tape slapback: one darker repeat
            d = int(self.slap_t * SR)
            y = np.concatenate([y, np.zeros((2, d))], axis=1)
            rep = np.stack([fftfilt(x[1], lo=150, hi=3500), fftfilt(x[0], lo=150, hi=3500)])
            y[:, d:d + x.shape[1]] += self.slap * rep
        L = y.shape[1] + len(self.irs[0]) - 1
        out = np.zeros((2, L))
        if not wet_only: out[:, :y.shape[1]] += y
        for c in (0, 1):
            out[c] += self.wet * conv(y.mean(axis=0) * .5 + y[c] * .5, self.irs[c])[:L]
        return out

def swell(dry, space, length=1.25):
    """Reverse swell for Hold to end: the end chord's own reverb, reversed, rising into it."""
    w = space(dry, wet_only=True)
    w = w[:, ::-1]
    peak = np.argmax(np.abs(w).sum(axis=0))
    w = w[:, max(0, peak - int(length * SR)):peak]
    if w.shape[1] < int(length * SR):
        w = np.concatenate([np.zeros((2, int(length * SR) - w.shape[1])), w], axis=1)
    t = np.linspace(0, 1, w.shape[1])
    return w * t ** 1.3

def finish(name, x, peak_db=-1.0):
    x = np.array(x, dtype=float)
    a = np.abs(x).max(axis=0); thr = a.max() * 10 ** (-60 / 20)
    idx = np.nonzero(a > thr)[0]; x = x[:, :idx[-1] + 1]
    first = np.nonzero(a > a.max() * 1e-4)[0][0]; x = x[:, first:]
    f = min(x.shape[1], int(.03 * SR)); x[:, -f:] *= np.linspace(1, 0, f)
    x = x / (np.abs(x).max() + 1e-12) * 10 ** (peak_db / 20)
    pcm = (x.T * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    return x.shape[1] / SR

T3 = 0.115  # a quick triplet step, so phrases stay short

# ---------- D · Glass moon: glockenspiel over a felt piano, small bright room ----------
def set_d():
    sp = Space(rt=(.9, .8, .4), wet=.2); S = {}
    x = track(1.2); put(x, glock(hz('Bb5'), vel=.8), 0, .15); put(x, piano(hz('Eb4'), 1.2, .45), 0, -.1)
    S['start'] = sp(x)
    x = track(2.0)
    for i, n in enumerate(['Bb5', 'Eb6', 'G6']): put(x, glock(hz(n), 1.4, .75 + .05 * i), i * T3, -.2 + .2 * i)
    for n, p in (('Eb3', -.2), ('Bb3', -.1), ('G4', .1), ('C5', .2)): put(x, piano(hz(n), 1.8, .5), 2 * T3, p, .7)
    S['goal'] = sp(x)
    end = track(1.8)
    put(end, glock(hz('G6'), 1.5, .7), 0, .2); put(end, glock(hz('Eb6'), 1.5, .6), .008, -.1)
    for n, p in (('Eb3', -.2), ('Bb3', -.1), ('G4', .1), ('C5', .2)): put(end, piano(hz(n), 1.8, .55), 0, p, .75)
    S['end'] = sp(end); S['hold'] = swell(end, sp)
    x = track(1.3); put(x, glock(hz('G5'), 1.2, .5), 0, .1); put(x, piano(hz('Eb4'), 1.3, .35), 0, -.1)
    S['end_early'] = sp(x)
    x = track(.9)
    for i, n in enumerate(['G6', 'Bb6', 'C7', 'Eb7']): put(x, glock(hz(n), .7, .7 - .1 * i), i * .035, -.4 + .27 * i)
    S['cheer_send'] = sp(x)
    x = track(1.1); put(x, glock(hz('G6'), .9, .7), 0, -.15); put(x, glock(hz('C7'), 1.0, .75), .095, .15)
    S['cheer_get'] = sp(x)
    x = track(1.4); put(x, glock(hz('Bb5'), 1.0, .6), 0, .1); put(x, glock(hz('F5'), 1.2, .55), .16, -.1)
    put(x, piano(hz('Bb3'), 1.3, .35), 0, 0, .7)
    S['checkin'] = sp(x)
    x = track(1.5)
    for i, n in enumerate(['Eb6', 'F6', 'G6']): put(x, glock(hz(n), 1.0, .55 + .05 * i), i * .14, -.15 + .15 * i)
    put(x, piano(hz('Eb4'), 1.4, .35), .28, 0, .7)
    S['time_to_start'] = sp(x)
    return S

# ---------- E · Slapback guitar: clean 1950s electric guitar, upright bass, tape slapback ----------
def set_e():
    sp = Space(rt=(1.1, .9, .45), wet=.16, slap=.33, slap_t=.11); S = {}
    def strum(x, notes, at, vel=.8, gap=.016, pan=.15, dur=1.6):
        for i, n in enumerate(notes): put(x, guitar(hz(n), dur, vel * (0.85 + .03 * i)), at + i * gap, pan)
    x = track(1.2); put(x, upright(hz('Eb2'), 1.0, .8), 0, -.1); put(x, guitar(hz('Bb3'), 1.1, .8), .01, .2)
    S['start'] = sp(x)
    x = track(2.0); put(x, upright(hz('Eb2'), 1.6, .85), 2 * T3, -.1)
    for i, n in enumerate(['G3', 'Bb3', 'Eb4']): put(x, guitar(hz(n), .9, .85), i * T3, .2)
    strum(x, ['Eb3', 'G3', 'Bb3', 'C4', 'G4'], 2 * T3 + .01, .75)
    S['goal'] = sp(x)
    end = track(1.8); put(end, upright(hz('Eb2'), 1.6, .85), 0, -.1)
    strum(end, ['Eb3', 'Bb3', 'Eb4', 'G4', 'C5'], 0, .7, gap=.02)
    S['end'] = sp(end); S['hold'] = swell(end, sp)
    x = track(1.2); put(x, upright(hz('Eb2'), 1.0, .5), 0, -.1); put(x, guitar(hz('G3'), 1.0, .55), .01, .2)
    S['end_early'] = sp(x)
    x = track(.8)
    for i, n in enumerate(['G4', 'Bb4', 'Eb5']): put(x, guitar(hz(n), .6, .8 - .1 * i), i * .045, .1 + .15 * i)
    S['cheer_send'] = sp(x)
    x = track(1.0); put(x, guitar(hz('C5'), .5, .75), 0, -.1); put(x, guitar(hz('Eb5'), .9, .8), .1, .2)
    S['cheer_get'] = sp(x)
    x = track(1.4); put(x, upright(hz('Bb1'), 1.2, .6), 0, -.1)
    put(x, guitar(hz('Bb3'), .9, .7), 0, .2); put(x, guitar(hz('F3'), 1.1, .65), .17, .2)
    S['checkin'] = sp(x)
    x = track(1.5); put(x, upright(hz('Eb2'), 1.2, .6), .28, -.1)
    for i, n in enumerate(['Eb4', 'F4', 'G4']): put(x, guitar(hz(n), 1.0, .7), i * .14, .2)
    S['time_to_start'] = sp(x)
    return S

# ---------- F · Triplet piano: 1950s ballad triplet chords on a soft piano, upright bass, brushes ----------
def set_f():
    sp = Space(rt=(1.5, 1.2, .55), wet=.24); S = {}
    def chord(x, notes, at, vel=.6, roll=.006):
        for i, n in enumerate(notes): put(x, piano(hz(n), 1.8, vel), at + i * roll, -.3 + .6 * i / max(1, len(notes) - 1))
    x = track(1.4); put(x, upright(hz('Eb2'), 1.0, .6), 0, 0); chord(x, ['Eb4', 'Bb4'], 0, .5)
    S['start'] = sp(x)
    x = track(2.2)
    put(x, upright(hz('Eb2'), 1.8, .7), 0, 0); put(x, brush(.8), 0, .3)
    chord(x, ['Eb4', 'G4', 'Bb4'], 0, .45); chord(x, ['Eb4', 'G4', 'Bb4'], .16, .4); chord(x, ['Eb4', 'G4', 'C5'], .32, .45)
    chord(x, ['G4', 'Bb4', 'Eb5'], .48, .6); put(x, brush(.6), .48, .3)
    S['goal'] = sp(x)
    end = track(2.0)
    chord(end, ['Ab3', 'C4', 'Eb4'], 0, .45); put(end, upright(hz('Ab2'), .5, .55), 0, 0)
    chord(end, ['Eb4', 'G4', 'Bb4', 'C5'], .19, .55); put(end, upright(hz('Eb2'), 1.6, .7), .19, 0); put(end, brush(.6), .19, .3)
    S['end'] = sp(end)
    hit = track(1.8); chord(hit, ['Eb4', 'G4', 'Bb4', 'C5'], 0, .55); put(hit, upright(hz('Eb2'), 1.6, .7), 0, 0)
    S['hold'] = swell(hit, sp)
    x = track(1.4); chord(x, ['Eb3', 'G3', 'Bb3'], 0, .35); put(x, upright(hz('Eb2'), 1.0, .4), 0, 0)
    S['end_early'] = sp(x)
    x = track(.9)
    for i, n in enumerate(['Bb5', 'C6', 'Eb6', 'G6']): put(x, piano(hz(n), .8, .55 - .06 * i), i * .04, -.2 + .15 * i)
    S['cheer_send'] = sp(x)
    x = track(1.2); put(x, piano(hz('G5'), .9, .6), 0, -.1); put(x, piano(hz('C6'), 1.1, .65), .1, .15)
    S['cheer_get'] = sp(x)
    x = track(1.6); chord(x, ['Bb3', 'Bb4'], 0, .5, 0); chord(x, ['F3', 'F4'], .2, .45, 0)
    S['checkin'] = sp(x)
    x = track(1.6)
    for i, n in enumerate(['Eb5', 'F5', 'G5']): put(x, piano(hz(n), 1.2, .5), i * .15, -.1 + .1 * i)
    put(x, upright(hz('Eb2'), 1.0, .45), .3, 0)
    S['time_to_start'] = sp(x)
    return S

# a quiet sound sits lower so the family feels even
LEVEL = {'end_early': -5, 'checkin': -3, 'time_to_start': -3, 'hold': -3, 'start': -2}
for key, fn in (('d', set_d), ('e', set_e), ('f', set_f)):
    for name, x in fn().items():
        d = finish(f'{key}-{name}', x, LEVEL.get(name, -1.0))
        print(key, name, round(d, 2))
