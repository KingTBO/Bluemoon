# Ending a fast early, two directions from Tengbo's descriptions (2026-12-07 22:21 Oslo), ~1.8 s, made in code.
# Gentle, compassionate closure: never a fail sound, no sharp attack, lower and quieter than the goal. Needs synth2.py beside it.
# A: soft felt upright piano, two notes resolving (E4 to D4, the ninth settling onto the root), a muted marimba D3 + A3 under it.
# B: a nylon guitar natural harmonic (A4, the string's octave node: pure, round) and one soft muted glass chime (D5) after it.
import numpy as np, sys
sys.argv = ['x', 'out15']
exec(open('synth2.py').read().split('T3 = 0.115')[0])
_put = put
def put(dst, src, at, pan=0.0, gain=1.0):
    src = src.copy(); n = int(len(src) * .35)
    src[-n:] *= .5 + .5 * np.cos(np.linspace(0, np.pi, n))
    _put(dst, src, at, pan, gain)

def felt_piano(f, dur=1.8, vel=1.0):
    s = piano(f, dur, vel, felt=1.7)                      # heavy felt: upper partials fall away
    return fftfilt(ramp_in(s, 9), lo=90, hi=3300, k=1)     # soft attack, warm

def marimba(f, dur=1.6, vel=1.0):
    s = mallet(f, dur, [1, 3.93, 9.2], [1, .1, .015], [2.6, 8, 16], vel, strike=.03, strike_band=(250, 1200))
    return fftfilt(ramp_in(s, 10), lo=80, hi=2400, k=1)    # muted: a warm harmonic, not a note

def harmonic(f, dur=1.8, vel=1.0):
    # natural harmonic on a nylon string: the octave node kills the odd partials, so it is nearly a sine with a soft 2nd
    t = tt(dur); s = np.zeros_like(t)
    for r, a, d in ((1, 1, 2.0), (2, .16, 3.4), (3, .03, 6)):
        s += a * np.sin(TAU * f * r * t + rng.uniform(0, TAU)) * np.exp(-t * d)
    body = fftfilt(rng.standard_normal(len(t)), lo=180, hi=900) * np.exp(-t * 40) * .06   # the finger leaving the string
    return ramp_in(s + body, 12) * vel

def muted_chime(f, dur=1.4, vel=1.0):
    t = tt(dur); s = np.zeros_like(t)
    for r, a, d in ((1, 1, 3.2), (2.76, .12, 8)):
        for side in (-1, 1):
            s += a / 2 * np.sin(TAU * f * r * (1 + side * .0009) * t + rng.uniform(0, TAU)) * np.exp(-t * d)
    return fftfilt(ramp_in(s, 6), lo=250, hi=3200, k=1) * vel

# A · felt piano E4 -> D4, muted marimba under it
x = track(2.0)
put(x, marimba(hz('D3'), 1.6, .22), .02, -.15); put(x, marimba(hz('A3'), 1.6, .16), .03, .15)
put(x, felt_piano(hz('E4'), 1.4, .55), 0, -.1)
put(x, felt_piano(hz('D4'), 1.65, .6), .3, .1)
a = Space(rt=(.7, .6, .4), wet=.14)(x)                     # intimate warm room

# B · nylon harmonic A4, one muted glass chime D5
x = track(2.2)
put(x, harmonic(hz('A4'), 1.9, .7), 0, -.12)
put(x, harmonic(hz('A3'), 1.9, .18), 0, -.12)             # the open string's warmth under the node
put(x, muted_chime(hz('D5'), 1.5, .32), .26, .2)
b = Space(rt=(.8, .7, .45), wet=.15)(x)

for k, y in (('ka', a), ('kb', b)):
    print(k, round(finish(f'{k}-end_early', y, -4), 2))
