#!/usr/bin/env python3
"""Bakes the Sun's surface for Today's sun and its close-up (shaders/orb.frag) from NASA's whole-Sun map.

Source: https://svs.gsfc.nasa.gov/3851 (NASA's Scientific Visualization Studio, "STEREO+SDO: Around the Sun for 81
Days": the two STEREO spacecraft and the Solar Dynamics Observatory saw all sides of the Sun at once, in ultraviolet
light). NASA made it for pictures, not for science. Download one frame of the 4096 x 2048 sequence from that page:

    python3 tool/bake_sun.py solarSphere304A.0000.jpg

It writes, into assets/ (row 0 of both pictures is the south pole):
  sun.jpg     1024 x 512   for the small sun on Today
  sun_hi.jpg  4096 x 2048  every point NASA's frame has, for the close-up; read only while it is open by day
Both are grey: how bright the Sun is at each point. NASA's frame is coloured red, as ultraviolet pictures of the Sun
usually are; the shader gives the brightness the gold of the app's own sun instead (the same three colours as in
orb.frag), which also keeps the files small and free of colour blocks when the picture is shown large.
Needs numpy and Pillow.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets')
# the side that faces us in the close-up before anyone turns it: a quarter turn on from the middle of NASA's frame,
# where two bright active regions sit a little above and below the equator
FACE = .699

def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    src = Image.open(sys.argv[1]).convert('RGB')
    # the green channel carries the detail in NASA's red colouring; the same stretch for both sizes
    full = np.asarray(src, dtype=np.float64)[..., 1] / 255
    lo, hi = np.percentile(full, 2), np.percentile(full, 99.7)
    for name, w, q, sharp in [('sun.jpg', 1024, 88, 0), ('sun_hi.jpg', 4096, 74, 1)]:
        im = src if src.width == w else src.resize((w, w // 2), Image.LANCZOS)
        t = np.asarray(im, dtype=np.float64)[..., 1] / 255
        t = np.clip((t - lo) / (hi - lo), 0, 1) ** .8
        g = Image.fromarray((np.roll(t, int(round((.5 - FACE) * w)), axis=1)[::-1] * 255 + .5).astype(np.uint8), 'L')
        if sharp:
            # the large picture is shown at more than twice its size: take back the softness that brings
            g = g.filter(ImageFilter.UnsharpMask(radius=2.2, percent=90, threshold=1))
        f = os.path.join(OUT, name)
        g.save(f, quality=q, optimize=True)
        print(name, g.size, os.path.getsize(f) // 1024, 'KB')


if __name__ == '__main__':
    main()
