# 轻伴's 节气 paintings

The pictures at the top of 轻伴's Friends page (0.344.0): one painting for each of the 24 solar terms, in four times of day. They are made here and kept in `mobile/assets/terms/`.

## What is in a painting

A painting is 393 x 490 points. The app draws it in layers (`mobile/lib/ui/term_art.dart`):

1. the sky of that minute (`SkyTheme.real`, the same sky as Today),
2. a halo and the real Moon or Sun, toned (`moon.jpg`, `sun-day.jpg`, `sun-sunrise.jpg`, `sun-dusk.jpg`),
3. the term's own layer: a few stars, a low band of land and one motif across the disc (`<term>-<night|dusk|sunrise|day>.webp`, 786 x 980, clear ground),
4. a soft mottle and a fine grain over all (`mottle.jpg`, `grain.png`).

Only layer 3 is a picture per term and time, because its colours are toned one by one (a white petal stays whiter at night than a leaf does), which one colour filter in the app cannot do. Between two times of day the app cross-fades two layers.

## The 24

| Season | Terms and motifs |
|---|---|
| Winter | 立冬 残荷, 小雪 芦苇, 大雪 松, 冬至 梅, 小寒 鹊始巢, 大寒 竹 |
| Spring | 立春 迎春花, 雨水 雨, 惊蛰 桃始华, 春分 玄鸟至, 清明 柳, 谷雨 牡丹 |
| Summer | 立夏 紫藤, 小满 麦, 芒种 石榴花, 夏至 荷, 小暑 芭蕉, 大暑 牵牛花 and fireflies |
| Autumn | 立秋 梧桐, 处暑 禾乃登, 白露 鸿雁来, 秋分 桂, 寒露 菊有黄华, 霜降 枫 |

Seven motifs are the term's own 候 from the app's 七十二候 table (鹊始巢, 桃始华, 玄鸟至, 禾乃登, 鸿雁来, 菊有黄华 and 大暑's fireflies, 腐草为萤); the others were chosen here and are not from a source. No people and no food in any of them.

## Files

- `kit.py`: the shared kit. Today's sky stops, the tones of each time of day (`tone`, with a `keep` per colour), the land bands, the stars, the painted edge (an SVG displacement filter).
- `winter.py`, `spring.py`, `summer.py`, `autumn.py`: five or six terms each, as functions of the time of day. `dongzhi.py` is 冬至, the first one painted, on its own.
- `discs.py`: the app's own NASA Moon and Sun maps (`assets/moon_albedo_hi.jpg`, `assets/sun_hi.jpg`) as flat discs in the paintings' colours. The credits are the app's own (Me, and the licences).
- `layers.cjs`: a browser draws each SVG to a PNG (Flutter has no displacement filter, so the app cannot draw the SVG itself).
- `build.py`: runs it all and writes `assets/terms/`.

## Run it

From `mobile/`, with numpy, Pillow, node and playwright (with its Chromium) installed:

```
python3 tool/term_art/build.py --check   # writes nothing, says what would change
python3 tool/term_art/build.py
```

It takes about four minutes. On 2027-01-01 a run gave the 100 committed files byte for byte; another Chromium or Pillow may give slightly different bytes for the same pictures.

`mottle.jpg` and `grain.png` are kept as they are; the tool does not make them.

## Changing a painting

Change the term's function, run `build.py`, and look at all four times of day on a real page before it goes out (the layer is only half of what people see). The painting's frame and where the disc stands are `TermArt.w`, `h`, `disc` and `r` in the app and `CX`, `CY`, `R` in `kit.py` (the SVG shifts everything down by 30); change them together. A new time of day or a 25th picture needs the app's list (`termTimes`) and `mobile/test/qingban_friends_hero_test.dart`, which checks that every file is there.

The pictures are Tengbo's pick of 2027-01-01 ("乙 节气画", then the real Moon and Sun: "乙 真实的,颜色调进画里"); don't repaint or recolour one without asking.
