# Start fast, two new directions from Tengbo's descriptions (2026-12-07 13:08 Oslo), made in code from numbers.
# A: warm felt marimba, three notes falling (E4 D4 A3), a deep singing bowl blooming under it, a soft breath of air.
# B: soft felt piano, two low notes falling (A3 D3), a velvety analog pad swelling and fading.
# Same motif world as the set (D, A, E, no third). Needs synth2.py beside it.
import numpy as np, sys
sys.argv = ['x', 'out11']
exec(open('synth2.py').read().split('T3 = 0.115')[0])

_put = put
def put(dst, src, at, pan=0.0, gain=1.0):
    src = src.copy(); n = int(len(src) * .35)                                     # every layer fades out, never cut
    src[-n:] *= .5 + .5 * np.cos(np.linspace(0, np.pi, n))
    _put(dst, src, at, pan, gain)

def marimba(f, dur=1.6, vel=1.0):
    # felt mallet on a rosewood bar: partials 1, ~4, ~9.2 (tuned bar), lows ring longer, no click
    s = mallet(f, dur, [1, 3.93, 9.2], [1, .14, .025], [2.4, 7.5, 16], vel, strike=.05, strike_band=(250, 1400))
    t = tt(dur); body = .18 * np.sin(TAU * f * 2 * t) * np.exp(-t * 4)          # resonator tube octave, warm
    s = s + body * vel
    s = ramp_in(s, 6)                                                             # felt: soft attack
    return fftfilt(s, lo=90, hi=3800, k=1)

def bowl(f, dur=3.2, vel=1.0):
    t = tt(dur); s = np.zeros_like(t)
    for r, a, d, beat in ((1, 1, .9, 1.3), (2.76, .55, 1.3, 2.1), (5.12, .2, 2.2, 3.0), (8.1, .06, 3.5, 4.2)):
        for side in (-1, 1):                                                      # doublets: the bowl's slow wobble
            s += a / 2 * np.sin(TAU * f * r * (1 + side * beat / (2 * f * r)) * t + rng.uniform(0, TAU)) * np.exp(-t * d)
    bloom = 1 - np.exp(-t / .35)                                                  # blooms, not struck
    return s * bloom * vel

def breeze(dur=3.0, vel=1.0):
    t = tt(dur); nz = rng.standard_normal(len(t))
    nz = fftfilt(nz, lo=350, hi=1600, k=1)
    e = np.sin(np.pi * np.clip(t / 2.6, 0, 1)) ** 2 * (1 + .25 * np.sin(TAU * .7 * t))
    return nz / (np.abs(nz).max() + 1e-9) * e * vel

def pad(freqs, dur=3.0, vel=1.0, hi=1100):
    t = tt(dur); s = np.zeros_like(t)
    for f in freqs:
        for c in (-7, 0, 6):                                                      # three detuned voices, analog drift
            fc = f * 2 ** (c / 1200)
            for n in range(1, 24):
                if fc * n > 6000: break
                s += (1 / n) / 3 * np.sin(TAU * fc * n * t + rng.uniform(0, TAU))
    s = fftfilt(s, lo=110, hi=hi, k=2)                                            # velvety: low-passed saw
    e = (1 - np.exp(-t / .45)) * np.exp(-np.clip(t - .7, 0, None) * 1.6)          # swells, then fades to silence
    return s / (np.abs(s).max() + 1e-9) * e * vel

def fpiano(f, dur=2.4, vel=1.0):
    s = piano(f, dur, vel, felt=2.2)
    return fftfilt(ramp_in(s, 5), lo=80, hi=3200, k=1)

# A · Felt marimba + singing bowl + breath
x = track(3.6)
put(x, bowl(hz('D3'), 3.2, .34), 0.0, 0.0)
put(x, breeze(3.0, .05), 0.0, 0.0)
put(x, marimba(hz('E4'), 1.6, .6), .04, .28)
put(x, marimba(hz('D4'), 1.6, .62), .30, -.05)
put(x, marimba(hz('A3'), 2.0, .7), .58, -.28)
a = Space(rt=(1.3, 1.0, .5), wet=.2)(x)

# B · Felt piano, two low notes falling, over an analog pad
x = track(3.6)
put(x, pad([hz('D3'), hz('A3'), hz('E4')], 3.0, .3), 0.0, 0.0)
put(x, fpiano(hz('A3'), 2.0, .75), .02, .18)
put(x, fpiano(hz('D3'), 2.6, .8), .42, -.15)
b = Space(rt=(1.4, 1.1, .5), wet=.18)(x)

for k, y in (('sa', a), ('sb', b)):
    print(k, round(finish(f'{k}-start', y, -3), 2))
