#!/usr/bin/env python3
"""Bakes the Moon's surface for the app's moon shader (shaders/orb.frag) from NASA's CGI Moon Kit.

Source: https://svs.gsfc.nasa.gov/4720 (NASA's Scientific Visualization Studio; colour from the Lunar Reconnaissance
Orbiter camera, heights from its laser altimeter). Download two files from that page and pass them in:

    python3 tool/bake_moon.py lroc_color_poles_4k.tif ldem_16_uint.tif

It writes, into assets/ (row 0 of every picture is the south pole, the middle column is the middle of the near side):
  moon_albedo.jpg     1024 x 512   the surface's colour, for the small moon on Today
  moon_relief.jpg     1024 x 512   the surface's slopes (red = toward east, green = toward north; 128 is flat, 255 is a slope of 0.5)
  moon_albedo_hi.jpg  4096 x 2048  the same for the close-up, loaded only while it is open
  moon_relief_hi.jpg  4096 x 2048  (2048 until 0.155.0: the close-up's craters were soft)
Needs numpy and Pillow.
"""
import os
import sys

import numpy as np
from PIL import Image

Image.MAX_IMAGE_PIXELS = None
RADIUS = 1737400.0  # metres
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets')


def albedo(col, w):
    a = np.asarray(col.resize((w, w // 2), Image.LANCZOS), dtype=np.float64) / 255
    # the map is evenly lit and flat in tone; stretch it so the seas are dark and the rays bright, as the eye sees the Moon
    a = np.clip((a - .16) * 1.34, 0, 1)
    return Image.fromarray((a[::-1] * 255 + .5).astype(np.uint8), 'RGB')


def relief(dem, w):
    h = w // 2
    # average the heights down to this size first, so the slopes are the slopes a picture of this size can show
    z = np.asarray(Image.fromarray(dem.astype(np.float32), 'F').resize((w, h), Image.BOX), dtype=np.float64)
    lat = (.5 - (np.arange(h) + .5) / h) * np.pi
    mx, my = 2 * np.pi * RADIUS / w, np.pi * RADIUS / h
    east = (np.roll(z, -1, 1) - np.roll(z, 1, 1)) / (2 * mx * np.maximum(np.cos(lat), .03)[:, None])
    zp = np.pad(z, ((1, 1), (0, 0)), 'edge')
    north = (zp[:-2] - zp[2:]) / (2 * my)
    rgb = np.full((h, w, 3), 128, np.uint8)
    rgb[..., 0] = np.round((np.clip(east, -.5, .5) + .5) * 255)
    rgb[..., 1] = np.round((np.clip(north, -.5, .5) + .5) * 255)
    return Image.fromarray(rgb[::-1].copy(), 'RGB')


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    col = Image.open(sys.argv[1]).convert('RGB')
    dem = np.asarray(Image.open(sys.argv[2]), dtype=np.float64) * .5  # the file counts half metres
    for name, im, q in [
        ('moon_albedo.jpg', albedo(col, 1024), 90),
        ('moon_relief.jpg', relief(dem, 1024), 93),
        ('moon_albedo_hi.jpg', albedo(col, 4096), 82),
        ('moon_relief_hi.jpg', relief(dem, 4096), 90),
    ]:
        f = os.path.join(OUT, name)
        im.save(f, quality=q, subsampling=0, optimize=True)
        print(name, im.size, os.path.getsize(f) // 1024, 'KB')


if __name__ == '__main__':
    main()
