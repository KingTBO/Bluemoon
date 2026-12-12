# A friend's cheer (in the app when its star lands, and the cheer notification), two directions from Tengbo's
# descriptions (2026-12-07 17:58 Oslo), ~1.4 s, high register (friends are stars), made in code. Needs synth2.py beside it.
# A: warm harp plucks a rising D major triad (D5 F#5 A5), a soft marimba holds D4 and A4 under it, one tiny sparkle chime.
# B: a soft felt-mallet bell plays a major third (D5 then F#5), a very faint warm hum swells under it, a thin glass shimmer.
import numpy as np, sys
sys.argv = ['x', 'out14']
exec(open('synth2.py').read().split('T3 = 0.115')[0])
_put = put
def put(dst, src, at, pan=0.0, gain=1.0):
    src = src.copy(); n = int(len(src) * .35)
    src[-n:] *= .5 + .5 * np.cos(np.linspace(0, np.pi, n))
    _put(dst, src, at, pan, gain)

def harp(f, dur=1.3, vel=1.0):
    s = pluck(f, dur, g=0.9982, bright=3400, pos=0.5, vel=vel)
    return fftfilt(ramp_in(s, 2.5), lo=150, hi=6000, k=1)

def marimba(f, dur=1.2, vel=1.0):
    s = mallet(f, dur, [1, 3.93, 9.2], [1, .14, .025], [3.2, 8.5, 17], vel, strike=.05, strike_band=(300, 1500))
    return fftfilt(ramp_in(s, 5), lo=150, hi=3800, k=1)

def chime(f, dur=1.0, vel=1.0):
    t = tt(dur); s = np.zeros_like(t)
    for r, a, d in ((1, 1, 3.5), (2.76, .25, 7)):
        for side in (-1, 1):
            s += a / 2 * np.sin(TAU * f * r * (1 + side * .0012) * t + rng.uniform(0, TAU)) * np.exp(-t * d)
    return ramp_in(s, 1.2) * vel

def felt_bell(f, dur=1.2, vel=1.0):
    t = tt(dur); s = np.zeros_like(t)
    for r, a, d in ((1, 1, 3.0), (2.0, .3, 4.5), (3.0, .1, 7), (4.2, .04, 11)):    # round bell, felt: few upper partials
        s += a * np.sin(TAU * f * r * t + rng.uniform(0, TAU)) * np.exp(-t * d)
    return fftfilt(ramp_in(s, 4), lo=200, hi=5000, k=1) * vel

def hum(f, dur=1.4, vel=1.0):
    # a closed-mouth "mm": a soft voice-like source (harmonics with a gentle vibrato) through a nasal, dark filter
    t = tt(dur); vib = 1 + .004 * np.sin(TAU * 5.2 * t) * np.clip(t / .4, 0, 1)
    ph = TAU * f * np.cumsum(vib) / SR; s = np.zeros_like(t)
    for n in range(1, 14):
        s += (1 / n ** 1.3) * np.sin(n * ph + rng.uniform(0, TAU))
    s = fftfilt(s, lo=120, hi=700, k=2)                                            # murmur: mostly the low formant
    e = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.5                              # swells and fades
    return s / (np.abs(s).max() + 1e-9) * e * vel

# A · harp triad rising, marimba under it, one sparkle
x = track(1.9)
put(x, marimba(hz('D4'), 1.3, .32), 0, -.2); put(x, marimba(hz('A4'), 1.3, .26), .01, .2)
for i, (n, v, p) in enumerate((('D5', .55, -.3), ('F#5', .52, 0), ('A5', .58, .3))):
    put(x, harp(hz(n), 1.4, v), .07 * i, p)
put(x, chime(hz('E7'), .9, .06), .2, .45)
a = Space(rt=(.8, .8, .5), wet=.18)(x)

# B · felt bell major third, faint hum, glass shimmer
x = track(1.9)
put(x, hum(hz('D4'), 1.5, .09), 0, 0); put(x, hum(hz('A3'), 1.5, .05), 0, 0)
put(x, felt_bell(hz('D5'), 1.2, .6), .02, -.2)
put(x, felt_bell(hz('F#5'), 1.3, .62), .2, .2)
put(x, chime(hz('A6'), 1.0, .05), .24, .45); put(x, chime(hz('E7'), .9, .035), .32, -.4)
b = Space(rt=(.8, .8, .5), wet=.16)(x)

for k, y in (('ca', a), ('cb', b)):
    print(k, round(finish(f'{k}-cheer_get', y, -2), 2))
