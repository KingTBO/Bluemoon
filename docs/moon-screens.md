# The Moon on the phone's screen: StandBy (iPhone) and a live wallpaper (Android)

Tengbo, 2026-12-10, with a screenshot of the Moon close-up: "What if we can make as part of the phone screensaver". iPhone lets no app set the wallpaper or a screensaver, so Claude drew three ways the fast's Moon could reach the phone's screen anyway (board: `/mnt/project-files/fasting-app/screensaver/moon-screen-options.png`). Tengbo picked **A** and **C** (2026-12-11: "I will just do A & C"). **B**, a StandBy widget beside Apple's clock, was dropped (on a blue background it "looks weird").

Since 0.205.0.

## A · iPhone StandBy, full screen

StandBy is what an iPhone on iOS 17 or later shows while it charges on its side. A running Live Activity can fill that screen (tap it once if iPhone shows it small). In that full-screen presentation (`@Environment(\.isActivityFullscreen)`) the Live Activity draws `StandView` instead of the Lock Screen card (`mobile/ios/LightlyLive/LightlyLiveViews.swift`):

- On the left, the real Moon as large as the screen allows, lit from the right as far as the fast has come (a real phase, as in the close-up), its dark part faint in night blue. By day the Sun, whole and lit (the Sun has no phase in the close-up either).
- On the right, "Time left" / 剩余时间 ("Iftar in" / 离开斋还有 for a Ramadan fast), the big countdown that counts by itself, and the goal time. "Goal reached" in green once it is reached, then the time fasted counting up.
- Nothing else: no route, stage signs or End button, since the phone is across the room. StandBy's own night mode turns everything red in a dark room by itself.
- No setting: it is the same Live Activity as the Lock Screen and the Dynamic Island, so Me's Live Activity switch turns it off too. Before iOS 17 iPhone has no StandBy, and the card stays the Lock Screen one.

The picture's light moves when the Live Activity is updated, like the small disc on the Lock Screen: every minute while the app is open, and about every 15 minutes through iPhone's background refresh when iPhone allows it. The numbers count by themselves.

## C · Android live wallpaper

A wallpaper the person picks once, from **Me > Moon wallpaper** (月亮壁纸, Android only, under Live update). The row opens Android's own preview with its Set wallpaper button and says "On" once the Moon is the phone's wallpaper.

- `MoonWallpaper.kt` (a `WallpaperService`) draws the night sky of the close-up and the real Moon, its middle on the left edge so the lit side fills the screen, lit from the right as far as the fast has come. By day the Sun.
- Between fasts the Moon rests as full as the last fast made it until the eating window ends, then it is whole, as on Today. Before a first fast it is whole too.
- The lock screen alone carries two small lines low down, "Time left" and the hours and minutes ("Iftar in" in Ramadan, "Goal reached" at the goal). The home screen keeps the Moon alone, for the icons.
- It runs without the app and redraws once a minute while it shows (the Moon's light is worked out again only when it moves by 1/250), and when the screen comes on or the clock or time zone changes.
- What the app hands it (`lib/native/wallpaper.dart`, kept in the phone's own settings file `bluemoon_wallpaper`, never uploaded): a running fast's start and goal, whether it is a Ramadan fast, how full the last fast left the Moon and until when, the language, and the sunrises and sunsets from a day ago to three days ahead (`LiveFast.skyTurns`). Nothing about weight, plans, streaks, friends or the place itself. If the app is not opened for days, the sky's turns run out and the last known one stays.

## The pictures

`mobile/tool/standby/render_discs.py` renders the whole Moon and the Sun from the app's NASA maps in the close-up's colours, as discs with a clear background: `android/app/src/main/res/drawable-nodpi/wp_moon.webp` and `wp_sun.webp` (1024 px), `ios/LightlyLive/Assets.xcassets/StandMoon` and `StandSun` (640 px). The maps keep the south pole in their first row, so a point on the disc samples latitude `asin(-y)`. `wp_thumb.webp` is the card in Android's wallpaper picker.

## Rules

- No popup or nudge to set the wallpaper or use StandBy, ever: the Me row is the only way in on Android.
- Same limits as the Live Activity: nothing past the goal grows, no stage beyond the plan, nothing shared.
- Tests: `mobile/test/moon_wallpaper_test.dart` (what the app hands the wallpaper, the Me row). The Swift and Kotlin are built by CI.
