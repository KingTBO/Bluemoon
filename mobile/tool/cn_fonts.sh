#!/usr/bin/env bash
# Cuts Ma Shan Zheng and Noto Serif SC down to the characters 轻伴's solar-term sky uses (lib/core/solar_terms.dart,
# lib/screens/friends_sky_cn.dart) and the other words 轻伴 sets in them (listed below; test/qingban_song_test.dart checks
# the stage names), into assets/fonts/QingbanBrush.ttf and QingbanSong-400/700.ttf, and cuts LXGW WenKai down to the
# sentences of 轻伴's pull-down moon page (lib/core/still_words.dart) into assets/fonts/QingbanKai.ttf (0.316.0). Run from
# mobile/ after changing any of those words. Needs fonttools (pip install fonttools) and the full fonts (SIL OFL 1.1; the
# first three from Google Fonts, LXGW WenKai from its author, github.com/lxgw/LxgwWenKai, fonts/TTF):
#   tool/cn_fonts.sh MaShanZheng-Regular.ttf NotoSerifSC-Regular.ttf NotoSerifSC-Bold.ttf LXGWWenKai-Regular.ttf
# (the fourth may be left out: then only the first three are cut). The 楷 file is a cut, so a Modified Version under the
# OFL: its licence reserves the names 霞鹜 and LXGW, so the cut carries the name QingbanKai instead (the copyright and
# licence lines stay in it).
set -euo pipefail
brush=$1 song400=$2 song700=$3 kai=${4:-}
python3 - <<'PY' > /tmp/qb_song.txt
import re
src = open('lib/core/solar_terms.dart').read() + open('lib/screens/friends_sky_cn.dart').read()
s = set(c for c in src if '　' <= c <= '鿿' or '＀' <= c <= '￯') | set('節氣〇一二三四五六七八九十廿月日至')  # 一…十 and 月 also make the Days calendar's month title (lib/screens/days.dart)
s |= set('同辉')  # the lit sky's seal 同辉 (0.259.0, lib/screens/friends_sky.dart)
s |= set('0123456789:初正冬腊闰')  # 节后轻断季 on Today (0.211.0): the Song digits of the timer and the seal's 农历 date (lib/core/lunar.dart)
s |= set('消化平稳用糖燃脂生酮达成进食休息')  # the body's state on 轻伴's widget seal (0.267.0, HomeWidgets.seal in lib/native/home_widgets.dart)
# the body's stage under the moon on 轻伴's Today in the season (0.287.0, QbBody in lib/ui/today_dial.dart): every stage's
# name, and the hours Care mode shows there. 0.287.0 went out without them, so 肪, 烧 and 加 fell back to the phone's font.
s |= set(''.join(re.findall(r"n: \['[^']*', '([^']*)'\]", open('lib/screens/body_sheet.dart').read()))) | set('小时分钟')
s |= set('福')  # 节后轻断季's 「福」 seal under the date on Today (0.302.0, SpringFu in lib/ui/spring_card.dart)
# 节后轻断季's red envelope at the end of a fast (0.303.0, lib/screens/spring_end.dart): 「节后轻断 · 第 N 天」 on its flap
# and her line on four of the season's days (springWishes in lib/core/season.dart), in 「」
s |= set('节后轻断·第天「」') | set(''.join(re.findall(r"^  '\w+': '([^']*)',$", open('lib/core/season.dart').read(), re.M)))
# the sentence under the moon on 轻伴's pull-down page (0.304.0, StillSay in lib/ui/moon_still.dart): every sentence of
# lib/core/still_words.dart
s |= set(''.join(re.findall(r"'([^']*[，。][^']*)'", open('lib/core/still_words.dart').read().split('const stillWords')[1])))
print(''.join(sorted(s)))
PY
python3 - <<'PY' > /tmp/qb_brush.txt
import re
src = open('lib/core/solar_terms.dart').read()
print(''.join(sorted(set(''.join(re.findall(r"SolarTerm\('\w+', '(..)'", src))) | set('春夏秋冬'))))
PY
# 节后轻断季 (lib/screens/setup_spring.dart): the name 轻伴 in brush writing and the season's title in Song
season_brush='轻伴' season_song='节后轻断季'
pyftsubset "$brush" --text-file=/tmp/qb_brush.txt --text="$season_brush" --output-file=assets/fonts/QingbanBrush.ttf --layout-features='*'
pyftsubset "$song400" --text-file=/tmp/qb_song.txt --text=" $season_song" --output-file=assets/fonts/QingbanSong-400.ttf --layout-features='*'
pyftsubset "$song700" --text-file=/tmp/qb_song.txt --text=" $season_song" --output-file=assets/fonts/QingbanSong-700.ttf --layout-features='*'
if [ -n "$kai" ]; then
  python3 - <<'PY' > /tmp/qb_kai.txt
import re
print(''.join(sorted(set(''.join(re.findall(r"'([^']*[，。][^']*)'", open('lib/core/still_words.dart').read().split('const stillWords')[1]))))))
PY
  pyftsubset "$kai" --text-file=/tmp/qb_kai.txt --output-file=assets/fonts/QingbanKai.ttf --layout-features='*' --no-hinting
  python3 - <<'PY'
from fontTools.ttLib import TTFont
f = TTFont('assets/fonts/QingbanKai.ttf'); n = f['name']
for r in list(n.names):
    if r.nameID in (1, 4, 16): n.setName('QingbanKai', r.nameID, r.platformID, r.platEncID, r.langID)
    elif r.nameID in (3, 6): n.setName('QingbanKai-Regular', r.nameID, r.platformID, r.platEncID, r.langID)
    elif r.nameID not in (0, 2, 5, 13, 14): n.removeNames(r.nameID, r.platformID, r.platEncID, r.langID)
f.save('assets/fonts/QingbanKai.ttf')
PY
fi
ls -la assets/fonts/Qingban*
