# The Moon on the phone's screen: StandBy (iPhone) and a live wallpaper (Android)

Tengbo, 2026-12-10, with a screenshot of the Moon close-up: "What if we can make as part of the phone screensaver". iPhone lets no app set the wallpaper or a screensaver, so Claude drew three ways the fast's Moon could reach the phone's screen anyway (board: `/mnt/project-files/fasting-app/screensaver/moon-screen-options.png`). Tengbo picked **A** and **C** (2026-12-11: "I will just do A & C"). **B**, a StandBy widget beside Apple's clock, was dropped (on a blue background it "looks weird").

First built in 0.205.0, without anyone seeing either screen drawn on a phone, and Tengbo turned both down the same day: the wallpaper "so bad" (a still picture with words on it), StandBy "extraordinary bad" (a grey box in a thin band), "I am expecting the design skill to be much much better". He asked for a real live wallpaper that "shall be moving by itself", set from the close-up ("an option to choose if they want to make it as a live wallpaper or not, for example on the top right corner"), and for Apple's design on StandBy. Both were drawn again as a page that moves (https://claude.ai/artifact/2JDGTwk3QD6qcYcxGCWTdY) and he picked **"Moonrise + the Moon leads"** (2026-12-11). That is what 0.210.0 builds, and what this page describes.

## A · iPhone StandBy: the Moon leads

StandBy is what an iPhone on iOS 17 or later shows while it charges on its side. A running Live Activity can fill that screen (tap it once if iPhone shows it small). In that full-screen presentation (`@Environment(\.isActivityFullscreen)`) the Live Activity draws `StandView` instead of the Lock Screen card (`mobile/ios/LightlyLive/LightlyLiveViews.swift`):

- Black to the screen's edges, like Apple's own StandBy screens (`activityBackgroundTint(.black)`: iPhone spreads the card's colour over the whole screen; a colour painted inside the card stays a band).
- On the left the real Moon, as large as the card allows (142 points, 284 on the screen), lit from the right as far as the fast has come. Its dark part keeps the seas faintly showing in night blue. By day the Sun, whole, with a soft glow. At the goal the Moon is whole, with a pale ring of light.
- Beside it "Time left" / 剩余时间 ("Iftar in" / 离开斋还有 for a Ramadan fast), the countdown in the phone's own type (42 points, 84 on the screen), and the goal time. "Goal reached" in green at the goal, then the time fasted counting up.
- Nothing else: no route, stage signs or End button, since the phone is across the room. StandBy's own night mode turns everything red in a dark room by itself.
- No setting: it is the same Live Activity as the Lock Screen and the Dynamic Island, so Me's Live Activity switch turns it off too. Before iOS 17 iPhone has no StandBy, and the card stays the Lock Screen one.

Three things iPhone asks of a Live Activity, each of which the first try got wrong:

- **Size.** StandBy shows the Lock Screen card at twice its size, and a card that asks for no height is given a strip. `StandView` takes the full 160 points; every size in it is half of what is seen.
- **Pictures.** iPhone refuses any picture larger than the card and draws a grey box instead. The ball is one whole picture of 142 points (`StandMoon`, `StandSun`) with the same ball laid over it as four quarters at twice the sharpness (`StandMoon1` to `4`), so it stays sharp at StandBy's double size (`StandBall`).
- **Movement.** iPhone redraws a Live Activity only now and then; between, only its own clocks and progress bars move. So the Moon's shadow is made of progress bars (`MoonShadow`): one thin bar across each strip of the ball, as wide as the ball is there, emptying from the right as the fast goes on. Side by side their ends draw the curved edge of a real phase, which reaches the left rim at the goal, with no update from the app. The strips are made one picture (`compositingGroup`) before they are softened and multiplied onto the Moon: without that iPhone softens each strip by itself and the shadow comes out pale grey and striped (the simulator's first photographs showed exactly that). Each strip reaches a little past the ball, so no pale line is left along the dark rim.

**The lock screen cannot become the Moon as a music player's cover does** (Tengbo asked, 2026-12-11). That full-screen cover belongs to iPhone's Now Playing, which needs sound really playing; an app that plays silence to get it is rejected by Apple, and no app can set the wallpaper. StandBy is the one place a fast can fill an iPhone's screen. Don't build a silent-audio trick.

## C · Android live wallpaper: Moonrise

A wallpaper the person picks once: from the **button at the top right of the Moon or Sun close-up**, beside Close (Android only), or from **Me > Moon wallpaper** (月亮壁纸, under Live update). Both open Android's own preview with its Set wallpaper button. The button is filled and the row says "On" once the Moon is the phone's wallpaper.

- `MoonWallpaper.kt` (a `WallpaperService`) runs without the app and draws with OpenGL on a thread of its own, through `MoonRenderer.kt` and `res/raw/moon_wall.frag`, the close-up's own light (a port of `mobile/shaders/orb.frag`) on the app's NASA maps.
- **Lock screen:** the Moon rises from below, its rim low on the screen, under a dark sky that leaves the phone's clock clear. **Unlocking:** it pulls back to a whole Moon above the icons (a spring, about half a second). **Home screen:** the whole Moon rests in the middle of the screen on every page; turning a page nudges it the way the page goes and it settles back (until 0.211.1 it leaned with the pages for good and rested right of the middle on the first page; Tengbo: "the moon isn't positioned right in the middle").
- It moves by itself: a slow sway (the Moon's libration), stars that twinkle, a falling star now and then, the edge of the light creeping on with the fast. About 20 pictures a second while it rests and the screen's own rate while it moves; one picture a minute when the phone's animations are off or battery saver is on.
- Lit from the right as far as the fast has come. Between fasts the Moon rests as full as the last fast made it until the eating window ends, then it is whole, as on Today. Before a first fast it is whole too. By day the Sun, on a deep blue sky.
- **No words on the wallpaper** (the first one had "Time left" on the lock screen): the time left lives in the fast's notification, and the phone's clock is the only type on the screen.
- What the app hands it (`lib/native/wallpaper.dart`, kept in the phone's own settings file `bluemoon_wallpaper`, never uploaded): a running fast's start and goal, how full the last fast left the Moon and until when, and the sunrises and sunsets from a day ago to three days ahead (`LiveFast.skyTurns`). Nothing about weight, plans, streaks, friends, the language or the place itself. If the app is not opened for days, the sky's turns run out and the last known one stays.
- One thing the wallpaper's light has that the close-up's does not: a slope never tips past the horizon (`np.z` kept above 0.06 in `moon_wall.frag`). The lock screen shows the rim so large that a full Moon had black specks along it, where crater walls near the pole faced away.
- It keeps only the maps in the sky in memory (the Moon's two, or the Sun's), the middle six tenths of each. If the phone cannot draw it, a plain night sky shows instead.

## The pictures

`mobile/tool/standby/render_discs.py` renders StandBy's Moon and Sun from the app's NASA maps: the whole ball at 284 and 426 pixels (2x, 3x) and its four quarters at the same sizes, into `ios/LightlyLive/Assets.xcassets/StandMoon*` and `StandSun*`. The maps keep the south pole in their first row, so a point on the disc samples latitude `asin(-y)`. The wallpaper needs no pictures of its own: it draws from the maps in the app. `wp_thumb.webp`, the card in Android's wallpaper picker, is a frame of the wallpaper's own shader.

## Seeing it before it ships

Neither screen may be called done unseen again. Two checks photograph the real thing whenever a pull request touches it (or has the label `wallpaper-shot` / `standby-shot`, or the workflow is run by hand), and someone looks at the pictures before the merge:

- **Android** (`mobile/tool/wallpaper_shot.sh`, job "wallpaper" in `.github/workflows/android.yml`): installs the test APK on an emulator, hands the wallpaper a fast the way the app does, opens Android's preview, sets it, and photographs the preview, the lock screen, the unlock and the home screen, as a half Moon, a crescent, at the goal and by day, and the lock screen under 1, 3 and 6 notifications (`lock-notes-1`, `-3`, `-6`; Tengbo, 2026-12-11: "a lot of times that there are a lot of notifications ... they will probably cover the moon". A wallpaper cannot know how many there are, so nothing that matters may live only on the wallpaper: the time left is the fast's own notification). The emulator's lock screen is off as it comes, so the script turns it on. It fails if the preview shows no Moon, a Moon lit all over 9 hours into a fast of 16, no Sun by day, or a full Moon on the home screen whose middle is more than 1.5% of the width off the middle of the screen (0.211.1). (Its first pictures showed a whole Moon whatever the fast: the script itself had handed over a broken fast, an `&` that bash 5.2 reads as "what was matched". The checks are there so a picture like that fails by itself.)
- **iPhone** (`mobile/tool/standby/preview.sh`, job "standby" in `.github/workflows/ios.yml`): a simulator has no StandBy, and a branch reaches TestFlight only once merged, so a small stand-in app draws the Live Activity's own `StandView` the way StandBy shows it, at seven moments of a fast. It cannot show StandBy's red night mode or prove the shadow moves inside a real Live Activity: after the merge, check StandBy on a real iPhone.

The pictures are each run's artifact and are printed small in its log.

## Rules

- One hint for the wallpaper, in the close-up only (0.215.0, Tengbo asked for it and picked "A · A tip under the button" with the ring, 2026-12-11): a tip under the button, "Live Moon wallpaper" / "Your fast, live on your lock and home screen.", and a ring round the button that flashes twice. It shows on a phone that can have the wallpaper and has not got it, until the tip is closed or used, the button is tapped or the Moon is the wallpaper; then never again on that phone (`Wallpaper.hint`, `bluemoon:wallHint` in the phone's own settings). No other popup or nudge to set the wallpaper or use StandBy, and never on Today: the close-up's button and the Me row are the only ways in on Android.
- No words on the wallpaper. Don't bring "Time left" back there.
- Same limits as the Live Activity: nothing past the goal grows, no stage beyond the plan, nothing shared.
- Tests: `mobile/test/moon_wallpaper_test.dart` (what the app hands the wallpaper, the close-up's button and its hint, the Me row). The Swift and Kotlin are built by CI and photographed by the two checks above.
