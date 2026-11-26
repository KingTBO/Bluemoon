# The Lightly app for Android (and later iPhone)

Flutter rewrite of the web app at the repo root, chosen by Tengbo on 2026-11-26 ("Rewrite in Flutter"). Android first, iPhone after.
The name, icon and colours are **not final** (the creative team is working on them), so they all live in `design/`.
See [docs/android-app.md](../docs/android-app.md) for the plan, the order of work and how to install a test build.

## Layout

- `lib/core/` the app's rules (plans, unlock ladder, 24 h and 36 h, Care mode, streaks, cheat days, breaks, totals), ported from `js/core.js`. Plain Dart, no Flutter.
- `test/core_parity_test.dart` runs hundreds of made-up situations through `lib/core` and checks the answers against the web app's (`test/goldens/core.json`, written by `tool/goldens.js` from `js/core.js`). If `js/core.js` changes, CI fails until the goldens are rewritten and the change is ported.
- `lib/native/haptics.dart` + `android/.../Haptics.kt` vibration that keeps working in silent mode, like the keyboard (docs/haptics.md).
- `lib/state/store.dart` what the app keeps on the phone. `lib/screens/` a first, plain Today and a Phone check page for testing on a phone. The real screens come from the creative team's design.
- `design/brand.json` app name (English, 中文), package id, icon, launch colour. `design/tokens.json` colours, spacing, radii (same format as the Figma handoff tokens).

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
flutter build apk --release        # the test APK (signed with the public test key; Play uses a separate upload key)
TZ=Europe/Oslo node tool/goldens.js  # after js/core.js changes: rewrite the goldens, then port the change to lib/core
```
