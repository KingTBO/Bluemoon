# General notification / milestone reminder (the check-in and Time to start), two directions from Tengbo's
# descriptions (2026-12-07 13:19 Oslo), ~1.1 s, made in code from numbers. Needs synth2.py beside it.
# A: one soft wooden marimba note, then a muted glass tap a fifth above, a small stereo delay, dry room.
# B: felt mallet on a warm ceramic bowl, one gentle tone, a tiny clear water drop after it, fast clean decay.
import numpy as np, sys
sys.argv = ['x', 'out13']
exec(open('synth2.py').read().split('T3 = 0.115')[0])
_put = put
def put(dst, src, at, pan=0.0, gain=1.0):
    src = src.copy(); n = int(len(src) * .35)
    src[-n:] *= .5 + .5 * np.cos(np.linspace(0, np.pi, n))
    _put(dst, src, at, pan, gain)

def marimba(f, dur=1.0, vel=1.0):
    s = mallet(f, dur, [1, 3.93, 9.2], [1, .16, .03], [3.6, 9, 18], vel, strike=.06, strike_band=(300, 1600))
    t = tt(dur); s = s + .16 * vel * np.sin(TAU * f * 2 * t) * np.exp(-t * 6)
    return fftfilt(ramp_in(s, 4), lo=150, hi=3800, k=1)

def glass_tap(f, dur=.8, vel=1.0):
    t = tt(dur); s = np.zeros_like(t)
    for r, a, d in ((1, 1, 6), (2.32, .25, 11), (4.25, .06, 18)):                     # muted: short, few partials
        s += a * np.sin(TAU * f * r * t + rng.uniform(0, TAU)) * np.exp(-t * d)
    return fftfilt(ramp_in(s, 1.5), hi=4200, k=1) * vel

def ceramic(f, dur=1.1, vel=1.0):
    t = tt(dur); s = np.zeros_like(t)
    for r, a, d, beat in ((1, 1, 3.2, 1.1), (2.71, .35, 5.5, 1.8), (5.05, .08, 10, 2.6)):
        for side in (-1, 1):
            s += a / 2 * np.sin(TAU * f * r * (1 + side * beat / (2 * f * r)) * t + rng.uniform(0, TAU)) * np.exp(-t * d)
    nz = fftfilt(rng.standard_normal(int(.012 * SR)), lo=200, hi=1200) * np.exp(-tt(.012) * 300)   # felt thud
    s[:len(nz)] += .12 * nz / (np.abs(nz).max() + 1e-9)
    return fftfilt(ramp_in(s, 3), lo=150, hi=4000, k=1) * vel

def drop(f0=1400, dur=.18, vel=1.0):
    # a small water droplet: a sine that glides up quickly and dies, the "plip"
    t = tt(dur); f = f0 * (1 + 1.1 * (1 - np.exp(-t / .012)))
    ph = TAU * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t * 32) * ramp_in(np.ones_like(t), 1) * vel

# A · marimba D4, glass tap A5 (a fifth plus an octave), stereo delay tail
x = track(1.4)
put(x, marimba(hz('D4'), 1.0, .8), 0, -.15)
g = glass_tap(hz('A5'), .7, .32)
put(x, g, .13, .3)
put(x, g * .35, .13 + .19, -.55); put(x, g * .14, .13 + .38, .55)               # subtle ping-pong delay
a = Space(rt=(.45, .4, .25), wet=.12)(x)

# B · ceramic bowl on A4 (clear on a phone speaker), a water drop after it
x = track(1.4)
put(x, ceramic(hz('A4'), 1.1, .85), 0, 0)
put(x, drop(1800, .18, .2), .2, .35)
put(x, drop(1800, .18, .07), .2 + .16, -.4)
b = Space(rt=(.4, .35, .2), wet=.1)(x)

for k, y in (('ga', a), ('gb', b)):
    print(k, round(finish(f'{k}-checkin', y, -3), 2))
