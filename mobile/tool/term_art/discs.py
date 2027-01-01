# The app's own NASA Moon and Sun maps (mobile/assets) as flat discs, toned for the paintings:
# a warm Moon for the night, and the Sun in the pale golds of each time of day.
# Tengbo, 2027-01-01: "太阳和月亮 是不是可以用真实的太阳和月亮", picked "乙 真实的,颜色调进画里".
import os
import numpy as np
from PIL import Image

ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets')


def disc(src, n=720, gain=1.0, gamma=1.0, limb=(1, 0, 1), tint=(1, 1, 1), ramp=None):
    m = np.asarray(Image.open(os.path.join(ASSETS, src)).convert('RGB'), dtype=np.float32) / 255
    H, W, _ = m.shape
    N = n * 2
    y, x = np.mgrid[0:N, 0:N]
    x = (x + .5) / N * 2 - 1
    y = 1 - (y + .5) / N * 2
    r2 = x * x + y * y
    ins = r2 <= 1
    z = np.sqrt(np.clip(1 - r2, 0, 1))
    lat = np.arcsin(np.clip(y, -1, 1))
    lon = np.arctan2(x, z)
    u = ((lon / (2 * np.pi) + .5) * W).astype(int) % W
    v = np.clip(((.5 + lat / np.pi) * H).astype(int), 0, H - 1)
    c = m[v, u]
    if ramp:
        l = c.mean(axis=2)
        l = np.clip(.5 + (l - l[ins].mean()) * 1.5, 0, 1)
        k = [np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)], dtype=np.float32) for h in ramp]
        t = l[..., None]
        c = np.where(t < .5, k[0] + (k[1] - k[0]) * (t * 2), k[1] + (k[2] - k[1]) * ((t - .5) * 2))
    c = np.clip(c, 0, 1) ** gamma * gain
    a, b, p = limb
    c = c * (a + b * z ** p)[..., None] * np.array(tint, dtype=np.float32)
    c = np.clip(c, 0, 1)
    c[~ins] = 0
    return Image.fromarray((c * 255).astype(np.uint8)).resize((n, n), Image.LANCZOS)


SUNS = (('day', ('#F6C768', '#FFE6A6', '#FFF8E0')), ('sunrise', ('#F6B458', '#FFD890', '#FFF4D2')),
        ('dusk', ('#EE8A34', '#FFB262', '#FFE2A6')))


def write(out):
    """720 px discs into `out`: moon2.jpg and sun-<time>.jpg, as kit.py reads them."""
    disc('moon_albedo_hi.jpg', gain=1.36, gamma=.78, limb=(.84, .16, .6), tint=(1, .955, .84)).save(
        os.path.join(out, 'moon2.jpg'), quality=90)
    for k, r in SUNS:
        disc('sun_hi.jpg', limb=(.86, .14, .7), ramp=r).save(os.path.join(out, f'sun-{k}.jpg'), quality=90)
