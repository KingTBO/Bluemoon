# The Bluemoon (轻伴) app for Android and iPhone

Flutter rewrite of the web app at the repo root, chosen by Tengbo on 2026-11-26 ("Rewrite in Flutter"). Android first, iPhone after.
The name, icon and colours are **not final** (the creative team is working on them), so they all live in `design/`.
See [docs/android-app.md](../docs/android-app.md) for the plan, the order of work and how to install a test build.

## Layout

- `lib/core/` the app's rules (plans, unlock ladder, 24 h and 36 h, Care mode, streaks, cheat days, breaks, totals), ported from `js/core.js`. Plain Dart, no Flutter.
- `test/core_parity_test.dart` runs hundreds of made-up situations through `lib/core` and checks the answers against the web app's (`test/goldens/core.json`, written by `tool/goldens.js` from `js/core.js`). If `js/core.js` changes, CI fails until the goldens are rewritten and the change is ported.
- `lib/native/haptics.dart` + `android/.../Haptics.kt` (Android) and `ios/Runner/AppDelegate.swift` (iPhone, system haptics) vibration that keeps working in silent mode, like the keyboard (docs/haptics.md). The same Swift class answers the phone's time zone for `lib/native/device.dart`.
- `lib/core/sun.dart` sunrise and sunset, the sky by hour, the moon amount and "Your body now", also checked against the web app (`sun`, `spots` and `bodies` in the goldens). `lib/core/fuel.dart` (native only, since 0.138.0) the rough fuel picture of "Your body now" (`fuelAt`: the last meal, sugar and fat as shares of one whole, drawn through the few points measured in people, never a measurement), the clock labels under it and where the stage signs sit on Today's curve; `lib/screens/body_sheet.dart` the sheet, `lib/ui/body_signs.dart` the signs. `lib/core/places.g.dart` the cities and time zone lists, written by `tool/gen_places.js` from `js/core.js` (CI checks it is current).
- `shaders/orb.frag` the moon and sun: the web app's shader in `js/sphere.js`, with the real Moon for its surface and, for the close-up, a real phase for its light. `assets/moon_*.jpg` the Moon's surface from NASA's CGI Moon Kit (svs.gsfc.nasa.gov/4720), baked with `python3 tool/bake_moon.py <colour.tif> <heights.tif>`: a small pair for Today and a fine pair (`_hi`) that is read only while the close-up is open. `assets/sun.jpg` and `sun_hi.jpg` the Sun's surface from NASA's whole-Sun map (svs.gsfc.nasa.gov/3851), recoloured to the app's gold by `python3 tool/bake_sun.py <frame.jpg>`: a small one for Today's sun (since 0.137.0) and a fine one that is read only while the close-up is open by day. `lib/ui/orb.dart` draws it, with a flat fallback; `lib/ui/moon_closeup.dart` is the close-up that a pull down on Today (or a tap on the moon or the sun) opens during a fast or an eating window: the Moon with a real phase at night, the real Sun, all of it lit, by day (since 0.136.0), and a mix of the two through the 40 minutes around sunrise and sunset.
- `lib/state/store.dart` what the app keeps on the phone, in the same shape as the web app's. `lib/screens/` the app frame (tab bar), Setup (`setup.dart` and `setup_steps.dart`), Today and its sheets, Days (`days.dart`), Me (`me.dart` and its sheets in `me_sheets.dart`), built like the web app until the creative team's design arrives; Friends is a placeholder. The test page (`phone_check.dart`) opens from the version line at the bottom of Me.
- `design/brand.json` app name (English, 中文), package id, icon, launch colour. `design/tokens.json` colours, spacing, radii (same format as the Figma handoff tokens).

## Alignment audit (every screen, before every test build)

Tengbo's rule (2026-11-27): moves between screens must stay smooth, also after the final design restyle. Anything that moves with an animation is computed inside the animation's builder (or a `*Transition` widget), never captured in `build()`, and moving pages are `RepaintBoundary` layers; `test/setup_test.dart` checks setup's steps slide on every frame `test/days_test.dart` the month slide on Days and `test/me_test.dart` the Time off page fade, so add the same check for each new screen move.

Tengbo's rule (2026-11-27): each screen is audited before it ships. `test/alignment_test.dart` (Today), `test/setup_test.dart` (every setup step) `test/days_test.dart` (Days) and `test/me_test.dart` (Me) check the 16 pt side margins, centring and the tab bar on 360, 412 and 430 pt wide phones, in English and 中文; add each new screen's blocks to it (give them a `ValueKey`). Then look at the screens side by side with the web app at phone size, with the design skills (apple-design, impeccable-evaluate, impeccable-polish).

## Change the name, icon or colours

1. Edit `design/brand.json` and/or `design/tokens.json`, or replace `design/icon.png` (1024 px square is best; keep the subject in the middle two thirds, Android trims the edge).
2. From `mobile/`: `dart run tool/apply_brand.dart`, then `dart run flutter_launcher_icons` if the icon changed.
3. Commit everything it changed. The package id (`appId`) can never change once the app is on Google Play: pick the final one right before the first upload.

## Run and test

```
flutter pub get
TZ=Europe/Oslo flutter test        # the rules must run in the time zone the goldens were made in
flutter analyze
flutter run                        # on a phone or emulator (needs the Android SDK)
flutter build ios --no-codesign     # the iPhone app (needs a Mac with Xcode; CI does it in "iPhone app")
flutter build apk --release        # the test APK (signed with the public test key; Play uses a separate upload key)
TZ=Europe/Oslo node tool/goldens.js  # after js/core.js changes: rewrite the goldens, then port the change to lib/core
node tool/gen_places.js             # after the city or time zone lists in js/core.js change
```
