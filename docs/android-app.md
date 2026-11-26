# The Android app (Flutter)

**Decision (Tengbo, 2026-11-26):** Lightly becomes a real app by a **rewrite in Flutter**, Android first, iPhone after. Once the rewrite is complete, every change is made in Flutter (`mobile/`) and the web app is frozen. Until then the web app stays live as it is.

The other routes that were weighed: wrapping the web app (Capacitor, faster to Play, one codebase, but runs in a web view) and a plain web wrapper (Trusted Web Activity, ruled out: no real widgets and no vibration in silent mode). Flutter was chosen for the fully native feel.

## What stays the same

Apple's look on Android (Cupertino widgets, no Material), English and 中文, offline first, everything works signed out, no AI, no ads, and every product guardrail in AGENTS.md. The rules are the web app's rules, ported one to one and checked against it (see below).

## Name, icon and colours are not final

The creative team is finishing the UI, colours and branding, and the name may change ("Lightly" carries trademark risk). So all of it lives in `mobile/design/` and one script writes it into the app (`mobile/README.md` says how). The Android package id is a placeholder, `app.lightly.fasting.preview`; the final one is chosen right before the first Google Play upload, because Play never lets it change.

## Same rules as the web app

`mobile/lib/core/` is a port of `js/core.js`. `mobile/tool/goldens.js` runs a few hundred made-up situations (fast histories, profiles, Care mode, breaks, cheat days, clock changes) through `js/core.js` and saves the answers; `mobile/test/core_parity_test.dart` runs the same situations through the Dart port and must get exactly the same answers. The GitHub action re-creates the answers on every run, so a change to `js/core.js` that is not ported fails the check.

## Order of work (my estimate, about 4 to 6 months in total)

1. **Foundation** (v0.128.0): the Flutter project, brand and tokens in one place, the everyday rules ported with parity tests, vibration in silent mode, a plain Today to try on a phone, an automatic test build.
2. **Sky and calendar rules:** sun times, the sky by hour, moon phase, Ramadan dates and day, prayer times, Qibla.
3. **Storage and import:** a proper on-phone database, moving fasts from the web app (backup file), import from Zero and others.
4. **Notifications:** goal reached, reminders, suhoor and prayer reminders, all scheduled on the phone (no server), and the ongoing "fasting" notification.
5. **Widgets:** Android small and medium (docs/widgets.md).
6. **Account:** email and Google sign-in (through the phone's browser), backup and sync with the same Supabase project.
7. **Screens:** setup, Today, Days, Me, Friends, Ramadan mode, built from the creative team's final design.
8. **Closed test on Google Play**, then the store listing.

Steps 2 to 6 do not depend on the final design, so they come first while the team works.

## Try a test build on your phone

Every pull request and every change on `main` that touches `mobile/` builds an APK:

1. Open the pull request, then **Checks**, then **Android app** (or the Actions tab, workflow "Android app"), and open the latest run.
2. At the bottom, under **Artifacts**, download `lightly-android-<version>`. Unzip it.
3. Send the `.apk` to the phone and open it. Android asks once to allow installs from that app (Files, Chrome or Drive).
4. A newer test build installs over the old one and keeps your fasts, because all test builds share one test key. The test app is separate from the web app and from any Play version.

**Phone check** (the slider icon on Today) is for testing: every vibration, with the phone on ring, vibrate, silent and Do Not Disturb. All should buzz unless the Vibration switch is off (the phone's own "touch feedback" setting must be on).
