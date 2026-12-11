"""The whole Moon and the whole Sun as flat pictures, for the places outside the app that can't run Today's shader:
iPhone's StandBy (ios/LightlyLive, StandMoon/StandSun) and the Android live wallpaper (res/drawable-nodpi, wp_moon/wp_sun, WebP).
Same maps and colours as shaders/orb.frag's close-up: NASA's Moon (assets/moon_albedo_hi.jpg) evenly bright to its rim,
as a full Moon is, and NASA's Sun (assets/sun_hi.jpg) in its gold, dimmer and redder toward the rim. The phase is put on
by each phone (the Moon only; the Sun has none). Run from mobile/:  python3 tool/standby/render_discs.py
"""
import numpy as np
from PIL import Image

def sphere(n):
    y, x = np.mgrid[0:n, 0:n]
    nx = (x + .5 - n / 2) / (n / 2)
    ny = (y + .5 - n / 2) / (n / 2)
    r2 = nx * nx + ny * ny
    inside = r2 <= 1
    nz = np.sqrt(np.clip(1 - r2, 0, 1))
    # the near side faces us, north up: screen y points down, and the baked maps keep the south pole in their first row (as the shader reads them)
    lon = np.arctan2(nx, nz)
    lat = np.arcsin(np.clip(-ny, -1, 1))
    u = lon / (2 * np.pi) + .5
    v = .5 + lat / np.pi
    # soft rim, one pixel wide
    a = np.clip((1 - np.sqrt(r2)) * n / 2 + .5, 0, 1)
    return u, v, nz, a, inside

def sample(tex, u, v):
    h, w = tex.shape[:2]
    xs = np.clip((u * w).astype(int), 0, w - 1)
    ys = np.clip((v * h).astype(int), 0, h - 1)
    return tex[ys, xs]

def moon(n):
    tex = np.asarray(Image.open('assets/moon_albedo_hi.jpg').convert('RGB'), dtype=np.float32) / 255
    u, v, z, a, _ = sphere(n)
    c = sample(tex, u, v)
    col = c * 1.1 * np.array([1, .985, .955]) * (1 - .1 * (1 - z)[..., None] ** 2.5)
    return col, a

def sun(n):
    tex = np.asarray(Image.open('assets/sun_hi.jpg').convert('L'), dtype=np.float32) / 255
    u, v, z, a, _ = sphere(n)
    sb = sample(tex, u, v)[..., None]
    lo = np.array([.93, .40, .04]); mid = np.array([1, .74, .28]); hi = np.array([1, .97, .84])
    sn = np.where(sb < .5, lo + (mid - lo) * (sb * 2), mid + (hi - mid) * (sb * 2 - 1))
    lb = (z ** .45)[..., None]
    col = sn * (.64 + .36 * lb) + np.array([.10, .02, 0]) * (1 - lb)
    return col, a

def save(col, a, path):
    rgba = np.dstack([np.clip(col, 0, 1) * 255, a * 255]).astype(np.uint8)
    im = Image.fromarray(rgba, 'RGBA')
    if path.endswith('.webp'):
        im.save(path, quality=88, method=6)
    else:
        im.save(path, optimize=True)

if __name__ == '__main__':
    for f, n, out in [(moon, 1024, 'android/app/src/main/res/drawable-nodpi/wp_moon.webp'),
                      (sun, 1024, 'android/app/src/main/res/drawable-nodpi/wp_sun.webp'),
                      (moon, 640, 'ios/LightlyLive/Assets.xcassets/StandMoon.imageset/stand-moon.png'),
                      (sun, 640, 'ios/LightlyLive/Assets.xcassets/StandSun.imageset/stand-sun.png')]:
        col, a = f(n)
        save(col, a, out)
        print(out)
