# 轻伴 launch film

The launch film for 轻伴's China launch (14 Feb 2027). So far: the opening act, "最后一口", 1080×1440, 30 fps, about 20 s, and still frames for three story ideas.

- `scene3d/foods.py` the 12 foods and the chopsticks, modelled in code (Blender's Python module, Cycles on the CPU). `stills.py` renders one picture per food, `shots.py` the moving shots.
- `film.js` type, clock, wall, sky, moon and logo. `draw(f)` draws frame f and depends on nothing else. The moon and sun are the app's NASA maps; the logo outline is read from `mobile/design/icon.png`.
- `sound.py` places the app's own tick, start and goal sounds on the timeline.
- `boards.js` the storyboard stills.

Setup: Python 3.13 with `pip install bpy pillow numpy` in `ven/`, Node with Playwright, ffmpeg, and `fonts/NotoSansSC.ttf` (Google Fonts, SIL OFL 1.1) plus `mobile/assets/fonts/InstrumentSans-SemiBold.ttf`.

    python prep.py            # moon, sun, logo outline into assets/
    sh render_all.sh          # 3D frames into render/ (about 45 minutes on 4 cores)
    node make.mjs out/film.mp4
    node boards.mjs           # storyboard stills into out/board/

`fonts/`, `assets/`, `render/` and `out/` are not committed. The phone screens in the boards are placeholders until the app's screens are final.
