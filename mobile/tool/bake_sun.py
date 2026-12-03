#!/usr/bin/env python3
"""Bakes the Sun's surface for the close-up of Today's sun (shaders/orb.frag) from NASA's whole-Sun map.

Source: https://svs.gsfc.nasa.gov/3851 (NASA's Scientific Visualization Studio, "STEREO+SDO: Around the Sun for 81
Days": the two STEREO spacecraft and the Solar Dynamics Observatory saw all sides of the Sun at once, in ultraviolet
light). NASA made it for pictures, not for science. Download one frame of the 4096 x 2048 sequence from that page:

    python3 tool/bake_sun.py solarSphere304A.0000.jpg

It writes assets/sun_hi.jpg (3072 x 1536; row 0 is the south pole), read only while the close-up is open by day.
NASA's frame is coloured red, as ultraviolet pictures of the Sun usually are; here its brightness is kept and the colour
is the gold of the app's own sun, so the small sun on Today and the large one are the same sun.
Needs numpy and Pillow.
"""
import os
import sys

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets')
W = 3072
# the side that faces us in the close-up before anyone turns it: a quarter turn on from the middle of NASA's frame,
# where two bright active regions sit a little above and below the equator
FACE = .699
DARK, MID, BRIGHT = np.array([.93, .40, .04]), np.array([1., .74, .28]), np.array([1., .97, .84])


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    src = Image.open(sys.argv[1]).convert('RGB').resize((W, W // 2), Image.LANCZOS)
    # the green channel carries the detail in NASA's red colouring
    t = np.asarray(src, dtype=np.float64)[..., 1] / 255
    lo, hi = np.percentile(t, 2), np.percentile(t, 99.7)
    t = (np.clip((t - lo) / (hi - lo), 0, 1) ** .8)[..., None]
    rgb = np.where(t < .5, DARK + (MID - DARK) * (t / .5), MID + (BRIGHT - MID) * ((t - .5) / .5))
    rgb = np.roll(rgb, int(round((.5 - FACE) * W)), axis=1)
    f = os.path.join(OUT, 'sun_hi.jpg')
    Image.fromarray((rgb[::-1] * 255 + .5).astype(np.uint8), 'RGB').save(f, quality=80, subsampling=1, optimize=True)
    print('sun_hi.jpg', (W, W // 2), os.path.getsize(f) // 1024, 'KB')


if __name__ == '__main__':
    main()
