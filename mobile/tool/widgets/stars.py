#!/usr/bin/env python3
"""Draws the Android widgets' night stars (res/drawable-nodpi/widget_stars_{small,medium}.png).

The same scatter HomeWidgets.kt drew into its picture each minute until 0.230.2 (seed 7, one star per 1400 square dp),
now a static layer under widget_sky_night_*.xml, so the picture sent to the launcher each minute is only the disc.
Run from mobile/: python3 tool/widgets/stars.py
"""
from PIL import Image, ImageDraw

RES = "android/app/src/main/res/drawable-nodpi"


def stars(wdp, hdp, d, out, big=4):
    w, h = int(wdp * d), int(hdp * d)
    im = Image.new("RGBA", (w * big, h * big), (0, 0, 0, 0))
    g = ImageDraw.Draw(im)
    seed = 7

    def r():
        nonlocal seed
        seed = (seed * 9301 + 49297) % 233280
        return seed / 233280

    for _ in range(int(w * h / (1400 * d * d))):
        a = int(255 * (0.25 + r() * 0.55))
        x, y = r() * w, r() * h
        rad = (0.5 + r() * 0.9) * d / 2 + 0.3 * d
        g.ellipse([(x - rad) * big, (y - rad) * big, (x + rad) * big, (y + rad) * big], fill=(255, 255, 255, a))
    im.resize((w, h), Image.LANCZOS).save(out, optimize=True)


if __name__ == "__main__":
    stars(158, 158, 3, f"{RES}/widget_stars_small.png")
    stars(338, 158, 3, f"{RES}/widget_stars_medium.png")
