# Renders the Live Activity's 3D moon and sun (ios/LightlyLive/Assets.xcassets, android res/drawable-*dpi/live_*_3d.png).
# Usage: python3 tool/render_live_icons.py assets <out dir> [size]; then resize to 112/168 px (iOS @2x/@3x) and 96/144/192 px (Android).
# Renders Today's 3D moon and sun (a numpy port of mobile/shaders/orb.frag, fully lit, no glow) into square PNGs.
import sys, numpy as np
from PIL import Image
A = sys.argv[1]; OUT = sys.argv[2]; S = int(sys.argv[3]) if len(sys.argv) > 3 else 384
alb = np.asarray(Image.open(A + '/moon_albedo.png').convert('RGB'), dtype=np.float64) / 255
ht_img = np.asarray(Image.open(A + '/moon_height.png').convert('L'), dtype=np.float64) / 255
H, W = ht_img.shape
def samp(img, u, v):  # bilinear, u wraps, v clamps; row 0 = v 0
    x = (u % 1.0) * W - .5; y = np.clip(v, 0, 1) * H - .5
    x0 = np.floor(x).astype(int); y0 = np.floor(y).astype(int); fx = x - x0; fy = y - y0
    x1 = (x0 + 1) % W; x0 %= W; y1 = np.clip(y0 + 1, 0, H - 1); y0 = np.clip(y0, 0, H - 1)
    if img.ndim == 3: fx = fx[..., None]; fy = fy[..., None]
    return (img[y0, x0] * (1 - fx) + img[y0, x1] * fx) * (1 - fy) + (img[y1, x0] * (1 - fx) + img[y1, x1] * fx) * fy
def hsh(p):
    p = np.modf(p * .3183099 + .1)[0] % 1.0; p = p * 17.
    return (p[..., 0] * p[..., 1] * p[..., 2] * (p[..., 0] + p[..., 1] + p[..., 2])) % 1.0
def n3(x):
    i = np.floor(x); f = x - i; f = f * f * (3 - 2 * f)
    def c(a, b, d): return hsh(i + np.array([a, b, d], dtype=float))
    fx, fy, fz = f[..., 0], f[..., 1], f[..., 2]
    m = lambda a, b, t: a + (b - a) * t
    return m(m(m(c(0,0,0), c(1,0,0), fx), m(c(0,1,0), c(1,1,0), fx), fy), m(m(c(0,0,1), c(1,0,1), fx), m(c(0,1,1), c(1,1,1), fx), fy), fz)
def fbm(p):
    a, s = .5, 0
    for _ in range(4): s = s + a * n3(p); p = p * 2.03 + np.array([1.7, 9.2, 3.1]); a *= .5
    return s
SS = 2; N = S * SS
yy, xx = np.mgrid[0:N, 0:N]
qx = (xx + .5) / N * 2 - 1; qy = 1 - (yy + .5) / N * 2
r = np.hypot(qx, qy); px = 2. / N
edge = 1 - np.clip((r - (1 - px * 1.5)) / (px * 1.5), 0, 1); edge = edge * edge * (3 - 2 * edge)
z = np.sqrt(np.clip(1 - r * r, 0, 1))
o = np.stack([qx, qy, z], -1)
L = np.array([.3, .25, .9]); L /= np.linalg.norm(L)
lon = np.arctan2(o[..., 0], o[..., 2]); lat = np.arcsin(np.clip(o[..., 1], -1, 1))
tu = lon / (2 * np.pi) + .5; tv = lat / np.pi + .5
c = samp(alb, tu, tv); du, dv = 1 / W, 1 / H
hE, hW_, hN, hS = samp(ht_img, tu + du, tv), samp(ht_img, tu - du, tv), samp(ht_img, tu, tv + dv), samp(ht_img, tu, tv - dv)
cl = np.maximum(np.cos(lat), .3)
E = np.stack([o[..., 2], np.zeros_like(z), -o[..., 0]], -1) + np.array([0, 0, .0001]); E /= np.linalg.norm(E, axis=-1, keepdims=True)
Nv = np.cross(o, E)
gx = (hE - hW_) / (2 * du * 2 * np.pi * cl); gy = (hN - hS) / (2 * dv * np.pi)
npv = o - .014 * (gx[..., None] * E + gy[..., None] * Nv); npv /= np.linalg.norm(npv, axis=-1, keepdims=True)
l0 = o @ L; lp = npv @ L
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
base = .42 + (1 - .42) * sm(0, .6, l0)
shade = np.clip(base + (lp - l0) * 1.2, 0, 1.15)
moon = c * shade[..., None] * 1.12 * np.array([1, .985, .955]); moon *= (1 - .18 * (1 - z) ** 2.5)[..., None]
gr = fbm(o * 4.)
# the icon's sun: Today's colours, with a deeper limb and light from the same side as the moon, so it reads as a ball when small
zz = np.power(z, .9)[..., None]
sun = np.array([.98, .42, .04]) * (1 - zz) + np.array([1, .9, .55]) * zz
sun *= (.93 + .14 * gr)[..., None]
sun *= (.8 + .28 * np.clip(l0, 0, 1))[..., None]; t = (.16 * sm(.55, 1, z))[..., None]; sun = sun * (1 - t) + np.array([1, .99, .9]) * t
def save(col, name):
    rgba = np.concatenate([np.clip(col, 0, 1) * edge[..., None], edge[..., None]], -1)  # premultiplied
    a = rgba[..., 3:]; rgb = np.where(a > 0, rgba[..., :3] / np.maximum(a, 1e-6), 0)
    img = Image.fromarray((np.concatenate([rgb, a], -1) * 255 + .5).astype(np.uint8), 'RGBA').resize((S, S), Image.LANCZOS)
    img.save(OUT + '/' + name)
save(moon, 'moon.png'); save(sun, 'sun.png')
