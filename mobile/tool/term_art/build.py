#!/usr/bin/env python3
"""Writes mobile/assets/terms: the 96 layers of 轻伴's 节气 paintings and the four toned discs.

    python3 tool/term_art/build.py            (from mobile/; needs numpy, Pillow, node and playwright)
    python3 tool/term_art/build.py --check    (writes nothing; says which files would differ)

A painting is a picture per term and time of day (night, dusk, sunrise, day): its land, its one motif and a few
stars, on a clear ground. The sky, the halo, the Moon or Sun, the mottle and the grain are drawn by the app
(mobile/lib/ui/term_art.dart), so the colours follow the minute. This tool paints the whole picture as an SVG,
takes the sky, the halo and the disc out again, and lets a browser draw what is left.
"""
import io
import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', '..', 'assets', 'terms')
check = '--check' in sys.argv

work = tempfile.mkdtemp(prefix='term_art_')
for d in ('real', 'art6', 'cut', 'png'):
    os.makedirs(os.path.join(work, d))
os.environ['REAL'] = '2'  # kit.py: the real discs, toned
os.chdir(work)
sys.path.insert(0, HERE)

import discs  # noqa: E402

discs.write('real')

import kit  # noqa: E402
import winter, spring, summer, autumn, dongzhi  # noqa: E402,E401

for season in (winter, spring, summer, autumn):
    for name, fn in season.W:
        kit.save(name, fn)
for t in dongzhi.T:
    open(f'{kit.OUT}/dongzhi-{t}.svg', 'w').write(dongzhi.real(t))

# the sky, the halo and the disc are the app's: take them out, the stars, the land and the motif stay
names = sorted(f for f in os.listdir('art6') if f.endswith('.svg'))
assert len(names) == 96, len(names)
for f in names:
    s = open(f'art6/{f}').read()
    n0 = len(s)
    s = s.replace('<rect width="393" height="490" fill="url(#sky)"/>', '', 1)
    s, a = re.subn(r'<circle [^>]*fill="url\(#halo\)"/>', '', s, count=1)
    s, b = re.subn(r'<image href="data:[^>]*/>', '', s, count=1)
    assert a == 1 and b == 1 and len(s) < n0, f
    open(f'cut/{f}', 'w').write(s)

subprocess.run(['node', os.path.join(HERE, 'layers.cjs'), 'cut', 'png', '2'], check=True)

from PIL import Image  # noqa: E402

made = {}
for f in names:
    b = io.BytesIO()
    Image.open('png/' + f.replace('.svg', '.png')).save(b, 'WEBP', quality=80, method=6)
    made[f.replace('.svg', '.webp')] = b.getvalue()
for src, dst in (('moon2', 'moon'), ('sun-day', 'sun-day'), ('sun-sunrise', 'sun-sunrise'), ('sun-dusk', 'sun-dusk')):
    b = io.BytesIO()
    Image.open(f'real/{src}.jpg').resize((624, 624), Image.LANCZOS).save(b, 'JPEG', quality=84)
    made[dst + '.jpg'] = b.getvalue()

diff = []
for f, data in sorted(made.items()):
    p = os.path.join(OUT, f)
    same = os.path.exists(p) and open(p, 'rb').read() == data
    if not same:
        diff.append(f)
        if not check:
            open(p, 'wb').write(data)
shutil.rmtree(work)
print(f'{len(made)} files, {len(diff)} ' + ('would change' if check else 'written') + (': ' + ', '.join(diff[:12]) if diff else ''))
# mottle.jpg and grain.png in assets/terms are kept as they are; this tool does not make them.
