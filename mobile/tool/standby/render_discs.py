"""The whole Moon and the whole Sun as flat pictures for iPhone's StandBy (ios/LightlyLive, StandMoon and StandSun),
which can't run the close-up's shader. Same maps and colours as shaders/orb.frag's close-up: NASA's Moon
(assets/moon_albedo_hi.jpg) evenly bright to its rim, as a full Moon is, with its craters and ridges picked out by a
low light from the right (assets/moon_relief_hi.jpg), so the edge of the phone's shadow shows relief wherever it lies;
and NASA's Sun (assets/sun_hi.jpg) in its gold, dimmer and redder toward the rim. The phase is put on by the phone
(the Moon only; the Sun has none).

Sizes matter (0.205.0 shipped one 640 point picture and iPhone drew a grey box): a Live Activity only draws a picture
that is no larger than the activity itself, 160 points high. Each ball is 142 points wide on the Lock Screen card that
StandBy shows at twice its size, so it is made as one whole picture (142 points at 2x and 3x) and, laid over it, four
quarter pictures at twice that sharpness (71 points each, at 2x and 3x), every one under the limit.
Run from mobile/:  python3 tool/standby/render_discs.py
"""
import json
import os
import numpy as np
from PIL import Image

OUT = 'ios/LightlyLive/Assets.xcassets'
POINTS = 142   # the ball on the Lock Screen card, in points
OVER = 2       # worked out at twice the largest size, then brought down, for smooth craters


def bilinear(tex, u, v):
    h, w = tex.shape[:2]
    x = np.clip(u * w - .5, 0, w - 1.001)
    y = np.clip(v * h - .5, 0, h - 1.001)
    x0 = x.astype(int); y0 = y.astype(int)
    fx = (x - x0)[..., None]; fy = (y - y0)[..., None]
    if tex.ndim == 2:
        tex = tex[..., None]
    a = tex[y0, x0] * (1 - fx) + tex[y0, x0 + 1] * fx
    b = tex[y0 + 1, x0] * (1 - fx) + tex[y0 + 1, x0 + 1] * fx
    return a * (1 - fy) + b * fy


def sphere(n):
    y, x = np.mgrid[0:n, 0:n]
    nx = (x + .5 - n / 2) / (n / 2)
    ny = -(y + .5 - n / 2) / (n / 2)  # north up
    r2 = nx * nx + ny * ny
    nz = np.sqrt(np.clip(1 - r2, 0, 1))
    # the near side faces us; the baked maps keep the south pole in their first row (as the shader reads them)
    u = np.arctan2(nx, nz) / (2 * np.pi) + .5
    v = .5 + np.arcsin(np.clip(ny, -1, 1)) / np.pi
    # soft rim, one point of the final picture wide
    a = np.clip((1 - np.sqrt(r2)) * n / 2 / OVER + .5, 0, 1)
    return np.dstack([nx, ny, nz]), u, v, a


def moon(n):
    alb = np.asarray(Image.open('assets/moon_albedo_hi.jpg').convert('RGB'), dtype=np.float32) / 255
    rel = np.asarray(Image.open('assets/moon_relief_hi.jpg').convert('RGB'), dtype=np.float32)[..., :2] / 255 - .5
    o, u, v, a = sphere(n)
    z = o[..., 2:3]
    c = bilinear(alb, u, v)
    g = bilinear(rel, u, v)
    # the slopes, as in orb.frag: east and north on the ball, and the surface tipped by the relief
    east = np.dstack([o[..., 2], np.zeros_like(u), -o[..., 0]])
    east /= np.linalg.norm(east, axis=2, keepdims=True) + 1e-6
    north = np.cross(o, east)
    tip = o - 1.6 * (g[..., 0:1] * east + g[..., 1:2] * north)
    tip /= np.linalg.norm(tip, axis=2, keepdims=True) + 1e-6
    # a low light from the right, the same height above every part of the ground: flat ground stays as bright as the
    # full Moon, slopes toward the light gain a little and slopes away lose more
    x = np.array([1., 0., 0.])
    t = x - o * o[..., 0:1]
    t /= np.linalg.norm(t, axis=2, keepdims=True) + 1e-6
    el = np.radians(24)
    low = np.cos(el) * t + np.sin(el) * o
    r = np.sum(tip * low, axis=2, keepdims=True) / np.sin(el)
    r = np.where(r < 1, 1 - .62 * (1 - np.clip(r, 0, 1)), 1 + .16 * np.clip(r - 1, 0, 1.5))
    # the very rim has no room for slopes
    r = 1 + (r - 1) * np.clip(z / .25, 0, 1)
    # a little over the close-up's brightness: the phone's own shadow layer takes about a tenth off the lit side
    col = c * 1.1 * 1.08 * np.array([1, .985, .955]) * (1 - .1 * (1 - z) ** 2.5) * r
    return col, a


def sun(n):
    tex = np.asarray(Image.open('assets/sun_hi.jpg').convert('L'), dtype=np.float32) / 255
    o, u, v, a = sphere(n)
    z = o[..., 2:3]
    sb = bilinear(tex, u, v)
    lo = np.array([.93, .40, .04]); mid = np.array([1, .74, .28]); hi = np.array([1, .97, .84])
    sn = np.where(sb < .5, lo + (mid - lo) * (sb * 2), mid + (hi - mid) * (sb * 2 - 1))
    lb = z ** .45
    col = sn * (.64 + .36 * lb) + np.array([.10, .02, 0]) * (1 - lb)
    return col, a


def write(im, name, file, scale):
    d = f'{OUT}/{name}.imageset'
    os.makedirs(d, exist_ok=True)
    im.save(f'{d}/{file}@{scale}x.jpg', quality=90, optimize=True)


def catalog(name, file):
    images = [{'idiom': 'universal', 'scale': '1x'}] + [{'idiom': 'universal', 'filename': f'{file}@{s}x.jpg', 'scale': f'{s}x'} for s in (2, 3)]
    with open(f'{OUT}/{name}.imageset/Contents.json', 'w') as f:
        json.dump({'images': images, 'info': {'author': 'xcode', 'version': 1}}, f, separators=(',', ':'))


if __name__ == '__main__':
    for make, name, file in [(moon, 'StandMoon', 'stand-moon'), (sun, 'StandSun', 'stand-sun')]:
        top = POINTS * 3 * 2  # the four quarters at 3x, side by side
        col, a = make(top * OVER)
        # on black (StandBy is black to its edges): no see-through part, so no pale fringe at the rim
        big = Image.fromarray((np.clip(col, 0, 1) * a[..., None] * 255 + .5).astype(np.uint8), 'RGB')
        for old in os.listdir(f'{OUT}/{name}.imageset') if os.path.isdir(f'{OUT}/{name}.imageset') else []:
            if old.endswith('.png'):
                os.remove(f'{OUT}/{name}.imageset/{old}')
        for s in (2, 3):
            whole = big.resize((POINTS * s, POINTS * s), Image.LANCZOS)
            write(whole, name, file, s)
            sharp = big.resize((POINTS * s * 2, POINTS * s * 2), Image.LANCZOS)
            h = POINTS * s
            for i, (x, y) in enumerate([(0, 0), (h, 0), (0, h), (h, h)], start=1):
                write(sharp.crop((x, y, x + h, y + h)), f'{name}{i}', f'{file}-{i}', s)
        catalog(name, file)
        for i in range(1, 5):
            catalog(f'{name}{i}', f'{file}-{i}')
        big.resize((852, 852), Image.LANCZOS).save(f'/tmp/{file}-check.png')
        print(name)
