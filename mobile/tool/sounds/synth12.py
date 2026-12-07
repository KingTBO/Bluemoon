# End of a fast that reached its goal (= the goal sound since 0.167.0), two directions from Tengbo's descriptions
# (2026-12-07 13:15 Oslo, "sunrise / sun phase"), made in code from numbers. Needs synth2.py beside it.
# A: warm harp plays a rising D major chord (D F# A), crystal chimes shimmer above, a bright sunlit room.
# B: clean piano and soft celesta rise a fifth (D to A), small bell sparkles on top, warm middle.
import numpy as np, sys
sys.argv = ['x', 'out12']
exec(open('synth2.py').read().split('T3 = 0.115')[0])
_put = put
def put(dst, src, at, pan=0.0, gain=1.0):
    src = src.copy(); n = int(len(src) * .3)
    src[-n:] *= .5 + .5 * np.cos(np.linspace(0, np.pi, n))
    _put(dst, src, at, pan, gain)

def harp(f, dur=1.8, vel=1.0):
    s = pluck(f, dur, g=0.9985, bright=3000, pos=0.5, vel=vel)                    # plucked mid-string: round
    s = ramp_in(s, 2.5)
    return fftfilt(s, lo=120, hi=5000, k=1)

def chime(f, dur=1.6, vel=1.0):
    # small crystal chime: thin glass rod partials, quick onset, long shimmer with a slow beat
    t = tt(dur); s = np.zeros_like(t)
    for r, a, d in ((1, 1, 2.2), (2.76, .3, 4.5), (5.4, .08, 8)):
        for side in (-1, 1):
            s += a / 2 * np.sin(TAU * f * r * (1 + side * .0012) * t + rng.uniform(0, TAU)) * np.exp(-t * d)
    return ramp_in(s, 1.2) * vel

def celesta(f, dur=1.6, vel=1.0):
    # steel plate over a wooden resonator: fundamental strong, a soft 4th partial, gentle hammer
    s = mallet(f, dur, [1, 4.0, 10.1], [1, .12, .02], [2.6, 7, 15], vel, strike=.06, strike_band=(1500, 5000))
    t = tt(dur); s += .25 * vel * np.sin(TAU * f * t) * np.exp(-t * 1.2)           # resonator box: warm sustain
    return fftfilt(ramp_in(s, 1.5), lo=200, hi=7000, k=1)

def bell(f, dur=1.0, vel=1.0):
    t = tt(dur); s = np.zeros_like(t)
    for r, a, d in ((1, 1, 4), (2.0, .4, 6), (3.01, .15, 9)):
        s += a * np.sin(TAU * f * r * t) * np.exp(-t * d)
    return ramp_in(s, 1) * vel

# A · Harp rising through D major, crystal chimes above
x = track(2.8)
for i, (n, v, p) in enumerate((('D4', .7, -.3), ('F#4', .62, 0), ('A4', .66, .3), ('D5', .5, .1))):
    put(x, harp(hz(n), 2.0, v), .085 * i, p)
for at, n, v, p in ((.30, 'A6', .10, .55), (.42, 'D7', .07, -.45), (.55, 'F#6', .09, .35), (.72, 'E7', .05, -.2), (.95, 'A6', .05, .5)):
    put(x, chime(hz(n), 1.4, v), at, p)
a = Space(rt=(1.1, 1.4, .9), wet=.25)(x)

# B · Piano and celesta rise a fifth, D to A, bells sparkle on top
x = track(2.8)
put(x, piano(hz('D4'), 2.2, .62), 0, -.2); put(x, celesta(hz('D5'), 1.8, .5), .003, .25)
put(x, piano(hz('A4'), 2.2, .7), .19, .15); put(x, celesta(hz('A5'), 1.9, .55), .193, -.2)
put(x, piano(hz('D3'), 2.4, .28), 0, 0)                                           # warm middle under it
for at, n, v, p in ((.36, 'E7', .06, .5), (.5, 'A7', .04, -.4), (.66, 'D7', .045, .3)):
    put(x, bell(hz(n), .9, v), at, p)
b = Space(rt=(1.2, 1.2, .7), wet=.2)(x)

for k, y in (('ea', a), ('eb', b)):
    print(k, round(finish(f'{k}-goal', y, -1), 2))
