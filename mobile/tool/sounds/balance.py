"""Evens out how loud the app's sounds are on a phone (0.175.2, Tengbo 2026-12-08: the cheer button "is so loud, it
almost sounds like it's a bug ... make sure they are completely balanced").

Loudness here is the loudest 400 ms of a sound, K-weighted (as LUFS does), measured two ways and blended 2:1:
  * through a phone speaker: a 2nd-order high-pass at 450 Hz and a gentle roll-off above 9 kHz, because the low notes
    of start and the early end barely come out of a phone, while the glass of a cheer comes out in full;
  * full range (headphones, a car).
Each sound gets one plain gain (no EQ, so Tengbo's picks sound the same, only louder or softer) to meet its target.
The targets keep an order: the goal is the one peak; your own start, the reminders and a cheer you receive sit a little
under it; the gentle early end lower; a cheer you send (you tap it often, at arm's length) lowest. The tick is left alone.

  python3 balance.py report <dir>          # measure every .wav in <dir>
  python3 balance.py apply  <dir>          # rewrite them at their targets (same bit depth, TPDF dither)
Run `apply` after render_hq.py, then copy the notification ones to android/app/src/main/res/raw/bm_*2.wav.
"""
import sys, os, glob, wave
import numpy as np

TARGET = {  # blended loudness, dB (2/3 phone speaker + 1/3 full range)
    'goal': -13.5,
    'start': -15.5,
    'checkin': -15.5,
    'time_to_start': -15.5,
    'cheer_get': -16.0,
    'end_early': -17.0,
    'cheer_send': -19.5,
}
CEIL = -1.0  # dBFS, sample peak after the gain (4x oversampled)


def read(p):
    w = wave.open(p)
    n, sw, ch, sr = w.getnframes(), w.getsampwidth(), w.getnchannels(), w.getframerate()
    b = w.readframes(n)
    if sw == 3:
        a = np.frombuffer(b, np.uint8).reshape(-1, 3).astype(np.int32)
        x = a[:, 0] | (a[:, 1] << 8) | (a[:, 2] << 16)
        x = np.where(x & 0x800000, x - 0x1000000, x) / 8388608.0
    else:
        x = np.frombuffer(b, '<i2') / 32768.0
    return x.reshape(-1, ch), sr, sw


def write(p, x, sr, sw):
    ch = x.shape[1]
    full = 8388608.0 if sw == 3 else 32768.0
    rng = np.random.default_rng(7)
    d = (rng.random(x.shape) - rng.random(x.shape))  # TPDF, one LSB
    q = np.clip(np.round(x * full + d), -full, full - 1).astype(np.int32)
    if sw == 3:
        u = (q.reshape(-1) & 0xFFFFFF).astype(np.uint32)
        b = np.stack([u & 255, (u >> 8) & 255, (u >> 16) & 255], 1).astype(np.uint8).tobytes()
    else:
        b = q.astype('<i2').tobytes()
    w = wave.open(p, 'wb')
    w.setnchannels(ch); w.setsampwidth(sw); w.setframerate(sr); w.writeframes(b); w.close()


def _shape(x, sr, gain):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / sr)
    return np.fft.irfft(X * gain(np.maximum(f, 1e-3)), len(x))


def kweight(f):
    shelf = 1 + (10 ** (4 / 20) - 1) / (1 + (1500 / f) ** 2)
    hp = (f / 60) ** 2 / np.sqrt(1 + (f / 60) ** 4)
    return shelf * hp


def speaker(f):
    hp = (f / 450) ** 2 / np.sqrt(1 + (f / 450) ** 4)
    lp = 1 / np.sqrt(1 + (f / 9000) ** 4)
    return hp * lp


def loudest(x, sr, win=0.4):
    n = int(sr * win)
    c = np.cumsum(np.r_[0, x ** 2])
    r = (c[n:] - c[:-n]) / n if len(x) > n else np.array([c[-1] / n])
    return 10 * np.log10(r.max() + 1e-12)


def measure(x, sr):
    m = x.mean(1)
    full = loudest(_shape(m, sr, kweight), sr)
    phone = loudest(_shape(m, sr, lambda f: kweight(f) * speaker(f)), sr)
    return phone, full, (2 * phone + full) / 3


def peak(x):
    m = x.shape[0]
    up = np.fft.irfft(np.fft.rfft(x, axis=0), 4 * m, axis=0) * 4
    return 20 * np.log10(np.abs(up).max() + 1e-12)


def main():
    mode, d = sys.argv[1], sys.argv[2]
    print('%-14s %7s %7s %7s %7s %7s' % ('sound', 'phone', 'full', 'blend', 'peak', 'gain'))
    for p in sorted(glob.glob(os.path.join(d, '*.wav'))):
        name = os.path.basename(p)[:-4]
        x, sr, sw = read(p)
        ph, fu, bl = measure(x, sr)
        g = 0.0
        if name in TARGET:
            g = TARGET[name] - bl
            g = min(g, CEIL - peak(x))
        print('%-14s %7.1f %7.1f %7.1f %7.1f %+7.1f' % (name, ph, fu, bl, peak(x), g))
        if mode == 'apply' and abs(g) > 0.05:
            write(p, x * 10 ** (g / 20), sr, sw)


if __name__ == '__main__':
    main()
