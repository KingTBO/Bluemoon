# Bluemoon / 轻伴 sound system "Light": one material (struck glass with a slow shimmer, a breath of air),
# one motif (D, A, E: root, fifth, ninth; open, no third), three registers by whose moment it is:
#   low   = your own fast (start, end, check-in, time to start)
#   middle= the goal (the one peak)
#   high  = friends (cheers are stars)
# Original, made from numbers: no samples, no AI, no song.
import numpy as np, sys
sys.argv = ['x', 'out4']
exec(open('synth2.py').read().split('# ---------- D · Glass moon')[0])

def glass(f, dur=1.6, vel=1.0, ring=1.0, soft=1.0):
    """Struck glass: bowl-like modes, each a doublet a little apart, so the tone shimmers like light."""
    t = tt(dur); s = np.zeros_like(t)
    modes = [(1.0, 1.0, 1.6), (2.32, .30, 3.8), (4.25, .10, 7.5), (6.63, .035, 12)]
    for r, a, d in modes:
        fr = f * r
        if fr > 15000: continue
        beat = 0.6 + 0.25 * r                                       # doublet split in Hz
        hard = vel ** (0.6 * (r - 1))                                # soft hit: fewer high modes
        dd = d / ring
        s += a * hard * .5 * (np.sin(TAU * (fr - beat / 2) * t) + np.sin(TAU * (fr + beat / 2) * t + .7)) * np.exp(-t * dd)
    s = ramp_in(s, 1.2 * soft)
    nz = rng.standard_normal(int(.006 * SR))                         # felt mallet: a tiny soft tick
    nz = fftfilt(nz, lo=1200, hi=5000) * np.exp(-tt(.006) * 900)
    s[:len(nz)] += .05 * vel * nz / (np.abs(nz).max() + 1e-9)
    return s * vel

def body(f, dur=.9, vel=1.0):
    """A warm sine an octave down, gone fast: weight on headphones, harmless on a phone speaker."""
    t = tt(dur)
    return ramp_in(np.sin(TAU * f * t) * np.exp(-t * 5.5), 4) * vel

def air(dur, up=True, vel=1.0, lo=2500, hi=9000, att=None):
    """A breath of sky: soft filtered noise. Swells in, or puffs out."""
    t = tt(dur); nz = fftfilt(rng.standard_normal(len(t)), lo=lo, hi=hi)
    nz /= (np.abs(nz).max() + 1e-9)
    e = (t / dur) ** 2 if up else np.clip(t / (att or .02), 0, 1) * np.exp(-t * 9)
    return nz * e * vel * .12

D4, A4, D5, A5, E6, D6, A6, D7, E7 = (hz(n) for n in ('D4', 'A4', 'D5', 'A5', 'E6', 'D6', 'A6', 'D7', 'E7'))

def set_h():
    sp = Space(rt=(1.3, 1.1, .6), wet=.2); S = {}
    # Start fast: one note, the motif's root. A beginning, not an event.
    x = track(1.2); put(x, glass(D5, 1.2, .7), 0, 0); put(x, body(D4, .6, .25), 0, 0)
    S['start'] = sp(x)
    # Goal reached: the motif blooms, root, fifth, ninth, with a breath of air. The one peak.
    x = track(2.0)
    for i, (f, v, p) in enumerate(((D5, .75, -.2), (A5, .8, 0), (E6, .85, .2))):
        put(x, glass(f, 1.9, v, ring=1.1), i * .085, p)
    put(x, body(D4, 1.0, .35), 0, 0)
    put(x, air(.17, up=True, vel=.8), 0, 0); put(x, air(.9, up=False, vel=.6, att=.01), .17, 0)
    S['goal'] = sp(x)
    # Fast ended: the motif lands, root and fifth together, settled.
    end = track(1.8)
    put(end, glass(D5, 1.7, .7), 0, -.15); put(end, glass(A5, 1.7, .55), .012, .15); put(end, body(D4, .9, .35), 0, 0)
    S['end'] = sp(end)
    # Hold to end: the landing's own echo reversed, with air rising under the finger.
    # a "bowed" glass: root and fifth growing under the finger, its echo reversed, a little air on top
    n = int(1.25 * SR); t = tt(1.25); g = (t / 1.25) ** 1.6
    bow = np.zeros(n)
    for f, a in ((D5, 1.0), (A5, .6), (D6, .18)):
        bow += a * .5 * (np.sin(TAU * (f - .4) * t) + np.sin(TAU * (f + .4) * t + .5))
    bow *= g
    h = swell(end, sp)[:, -n:]
    h = h / (np.abs(h).max() + 1e-9)
    w = sp(np.stack([bow, bow]) * .5)[:, :n]
    w = w / (np.abs(w).max() + 1e-9)
    ai = air(1.25, up=True, vel=1.0, lo=2500, hi=8000)
    S['hold'] = .55 * w + .35 * h + np.stack([ai, ai]) * 1.2
    # Ended early: the fifth alone, lower and soft. Open, warm, never a fail.
    x = track(1.3); put(x, glass(A4, 1.3, .55, ring=.9), 0, 0)
    S['end_early'] = sp(x)
    # Cheer sent: a star leaves. Quick high twinkle upward, a puff of air.
    x = track(1.0)
    for i, (f, v) in enumerate(((A6, .7), (D7, .6), (E7, .5))): put(x, glass(f, .8, v, ring=.8), i * .032, -.3 + .3 * i)
    put(x, air(.35, up=False, vel=.5, lo=4000, hi=11000, att=.015), 0, .2)
    S['cheer_send'] = sp(x)
    # Cheer received: a star arrives. High notes fall and land on the root's octave.
    x = track(1.3)
    put(x, glass(E7, .7, .5, ring=.8), 0, .3); put(x, glass(A6, .8, .6, ring=.8), .045, .1); put(x, glass(D6, 1.2, .75), .13, -.05)
    S['cheer_get'] = sp(x)
    # Long fast check-in: a calm low pair, root then fifth below. Not an alarm.
    x = track(1.6); put(x, glass(D5, 1.2, .6), 0, -.1); put(x, glass(A4, 1.4, .6), .2, .1); put(x, body(D4, .8, .25), .2, 0)
    S['checkin'] = sp(x)
    # Time to start: an invitation, fifth below rising to the root.
    x = track(1.6); put(x, glass(A4, 1.1, .55), 0, -.1); put(x, glass(D5, 1.4, .65), .18, .1)
    S['time_to_start'] = sp(x)
    return S

LEVEL = {'end_early': -6, 'checkin': -3, 'time_to_start': -3, 'hold': -4, 'start': -3, 'cheer_send': -2}
for name, x in set_h().items():
    print(name, round(finish(f'h-{name}', x, LEVEL.get(name, -1.0)), 2))
