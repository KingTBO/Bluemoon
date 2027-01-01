#!/usr/bin/env python3
"""The profile pictures of the app and the group widget, from Alicja's originals.

  python3 -I mobile/tool/avatars.py <folder>

<folder> holds one square PNG a picture, 600 x 600, exported at 2x from Figma (file "Bullshit UI", page Components, the
frames named "Avatar"), named as in PICS below. Writes
  mobile/assets/avatars/<id>.webp                         288 px, square (the app clips the circle)
  mobile/ios/LightlyLive/Assets.xcassets/Face_<id>        120 px, round
  mobile/android/app/src/main/res/drawable-nodpi/face_<id>.png
and prints the colour each picture has at its edge, which mobile/lib/ui/avatars.dart shows until the picture is read.
Needs Pillow and numpy.
"""
import json
import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw

# id in the app: the original's file name
PICS = {
    'redsun': 'redsun', 'sunrise': 'sunrise', 'lantern': 'lantern', 'star': 'stars',
    'crescent': 'crescent', 'blue1': 'b1', 'blue2': 'b2', 'blue3': 'b3', 'blue4': 'b4',
    'full': 'n4', 'moon1': 'n1', 'moon2': 'n2', 'moon3': 'n3',
}
APP, FACE = 288, 120


def square(im):
    """The round export with its corners filled from the circle's own edge, so a clip never shows a pale rim."""
    a = np.asarray(im.convert('RGBA'))
    n = a.shape[0]
    y, x = np.mgrid[0:n, 0:n]
    c = (n - 1) / 2
    d = np.hypot(x - c, y - c)
    keep = n / 2 * .975
    k = np.where(d > keep, keep / np.maximum(d, 1), 1.0)
    return Image.fromarray(a[(c + (y - c) * k).round().astype(int), (c + (x - c) * k).round().astype(int), :3])


def main(src):
    root = pathlib.Path(__file__).resolve().parents[1]
    app, droid = root / 'assets/avatars', root / 'android/app/src/main/res/drawable-nodpi'
    ios = root / 'ios/LightlyLive/Assets.xcassets'
    app.mkdir(parents=True, exist_ok=True)
    big = Image.new('L', (FACE * 4, FACE * 4), 0)
    ImageDraw.Draw(big).ellipse((0, 0, FACE * 4 - 1, FACE * 4 - 1), fill=255)
    mask = big.resize((FACE, FACE), Image.LANCZOS)
    for pic, name in PICS.items():
        sq = square(Image.open(pathlib.Path(src) / (name + '.png')))
        sq.resize((APP, APP), Image.LANCZOS).save(app / (pic + '.webp'), quality=96, method=6)
        face = sq.resize((FACE, FACE), Image.LANCZOS)
        face.putalpha(mask)
        face.save(droid / f'face_{pic}.png')
        out = ios / f'Face_{pic}.imageset'
        out.mkdir(exist_ok=True)
        face.save(out / f'face_{pic}.png')
        (out / 'Contents.json').write_text(json.dumps({
            'images': [{'filename': f'face_{pic}.png', 'idiom': 'universal', 'scale': '3x'}],
            'info': {'author': 'xcode', 'version': 1},
        }, indent=2, separators=(',', ' : ')) + '\n')
        edge = np.asarray(sq)[4:40, 250:350].reshape(-1, 3).mean(0).round().astype(int)
        print(pic, '0xFF%02X%02X%02X' % tuple(edge), (app / (pic + '.webp')).stat().st_size)


if __name__ == '__main__':
    main(sys.argv[1])
