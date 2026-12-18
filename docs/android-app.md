# The Android app (Flutter)

**Decision (Tengbo, 2026-11-26):** Lightly becomes a real app by a **rewrite in Flutter**, Android first, iPhone after. Once the rewrite is complete, every change is made in Flutter (`mobile/`) and the web app is frozen. Until then the web app stays live as it is.

The other routes that were weighed: wrapping the web app (Capacitor, faster to Play, one codebase, but runs in a web view) and a plain web wrapper (Trusted Web Activity, ruled out: no real widgets and no vibration in silent mode). Flutter was chosen for the fully native feel.

## What stays the same

Apple's look on Android (Cupertino widgets, no Material), English and 中文, offline first, everything works signed out, no AI, no ads, and every product guardrail in AGENTS.md. The rules are the web app's rules, ported one to one and checked against it (see below).

## Name, icon and colours are not final

The creative team is finishing the UI, colours and branding, and the name may change ("Lightly" carries trademark risk). So all of it lives in `mobile/design/` and one script writes it into the app (`mobile/README.md` says how). The Android package id is a placeholder, `app.lightly.fasting.preview`; the final one is chosen right before the first Google Play upload, because Play never lets it change.

## Same rules as the web app

`mobile/lib/core/` is a port of `js/core.js`. `mobile/tool/goldens.js` runs a few hundred made-up situations (fast histories, profiles, Care mode, breaks, cheat days, clock changes) through `js/core.js` and saves the answers; `mobile/test/core_parity_test.dart` runs the same situations through the Dart port and must get exactly the same answers. The GitHub action re-creates the answers on every run, so a change to `js/core.js` that is not ported fails the check.

The sky follows the same rules too: sunrise and sunset, the sky colour by hour, how much moon or sun shows, and "Your body now" are checked against the web app in 400 made-up places (cities, time zones only, places picked on the map, polar summer and winter). The 63 cities and the time zone lists are copied out of `js/core.js` by `mobile/tool/gen_places.js`, and the action checks the copy is up to date.

The moon and sun are drawn by the web app's shader (`js/sphere.js`), ported to `mobile/shaders/orb.frag`. Since 0.134.0 the moon's surface is the real Moon: NASA's map (the CGI Moon Kit, svs.gsfc.nasa.gov/4720, credited at the bottom of Me), baked by `mobile/tool/bake_moon.py` into a colour picture and a slopes picture (`mobile/assets/moon_albedo.jpg`, `moon_relief.jpg`, and a finer `_hi` pair for the close-up). While any of the moon is left in the disc (at night, and through the 40 minutes around sunrise and sunset while it turns into the sun and back; since 0.134.1), a pull down on Today, or a tap on the moon, opens it large (`mobile/lib/ui/moon_closeup.dart`; since 0.135.0 the moon grows under the finger, a swipe up in the close-up sends it back, and a swipe up on Today pulls up the "Your body now" sheet (called "What is happening now" until 0.138.0; since then a rough fuel picture and the stages of the fast on the person's own clock, with their signs also under Today's curve), `SheetPull` in `mobile/lib/ui/sheet.dart`), where the light is a real phase and a drag turns the Moon. Since 0.136.0 the same pull or tap opens the sun by day, all of it lit, and since 0.137.0 Today's small sun is the same real Sun: NASA's whole-Sun map ("STEREO+SDO: Around the Sun for 81 Days", svs.gsfc.nasa.gov/3851, credited with the Moon's at the bottom of Me), recoloured to the app's gold by `mobile/tool/bake_sun.py` into `mobile/assets/sun.jpg` (Today) and `sun_hi.jpg` (read only while the close-up is open by day). If that map cannot be read, the shader paints a sun of its own, as it did before. If the phone can't run the shader, a flat moon or sun is drawn instead, and a tap opens nothing. Since 0.144.0 a Cheer can be seen (`mobile/lib/screens/friends_cheer.dart`): held, a gold ring runs round the button and a shooting star flies from your star to theirs; cheers to you fly in when the group comes into view; today's sky puts tiny stars by whoever got one (since 0.145.0 no line stays between friends after the star lands); your row names who cheered you and they get Cheer back. It reads `group_cheers`; without it the sky stays plain and your row keeps its count. Since 0.143.0 the close-up opens whenever Today shows a moon or a sun, also with no fast running: before a first fast, after the eating window, on a break and on a cheat day, with the words Today has there ("First fast · 16-hour plan" over the plan's hours, "Cheat day" over "Day off"); the waiting moon is not lit, as on Today. Since 0.143.0 too, every sheet (`_SheetFrame` in `mobile/lib/ui/sheet.dart`) goes down with a finger: once what is in it is at its top, a drag down moves the whole sheet point for point, and it closes when let go past 150 points (or a third of a short sheet) or with a flick, and springs back otherwise; a finger that comes back up brings the sheet back before anything in it scrolls; a wheel or a pager inside a sheet keeps its own drags. With Reduce Motion nothing follows the finger and a clear swipe down (48 points) closes the sheet.

## Order of work

Tengbo decided on 2026-11-26: until the creative team's final design arrives, the native app is built to look and work exactly like the web app does now, one screen at a time, and each screen ships as a test app. When the final design arrives, the screens are updated to it.

1. **Foundation** (v0.129.0): the Flutter project, brand and tokens in one place, the everyday rules ported with parity tests, vibration in silent mode, an automatic test build.
2. **Today** (v0.129.0): the real sky by your sunrise and sunset, the moon and sun shader, the timer in every state (ready, fasting, goal reached, eating window, break, cheat day), hold to end, the plan sheet with the unlock rules and 24 h / 36 h safety, editing the start, the end-of-fast sheet, the sky and "Your body now" sheets, cheat days (the streak card is there from day one, also before a first fast; in Care mode it waits for a first fast), the glass tab bar, which shrinks to a small pill of icons while you scroll down (Tengbo's ask, 2026-11-28, like Instagram and Safari) instead of hiding as the web app's does.
3. **Setup** (v0.129.0): the moon story and the questions (why you fast, the sky and Use my location or Pick your city, the plan, the health check and Care mode, your starting point, You're set), Back and swipe back. "Used another fasting app?" for people who fasted before. Still to come: the friend-invite welcome.
4. **Days** (v0.129.0): totals and the month moon, the calendar sliding between months (arrows, swipe, Go to a month), the tapped day with Edit, Add a fast and Use a cheat day, the legend, Average fast, the example before the first fast. Bring your past fasts (the empty card and the "Used another app?" line). Still to come with the database work: the monthly recap and Moons in Ramadan mode.
5. **Me** (v0.129.0): the account card (signed out until sign-in comes), Why you fast, Fasting (sunrise and sunset, usual start time, cheat days), App (language, appearance, vibration, 3D moon and sun), Care (Time off, Health answers and Care mode), Your data (About you, Import from another app, Export my fasts, Erase everything), About; a tap on the version line opens the test page. Sign-in and backup are in (docs/sign-in.md). The profile picture is in (Profile picture with the sky pictures, the Google photo and Choose from photos with Move and scale). Still to come with their own work: This Ramadan, Timeline, Sound and Reminders.
6. **Ramadan mode** (dates, prayer times, Qibla).
7. **Friends** (v0.129.0): signed out and empty states, one group as the tab, two or more as sky cards that grow into their group, the day strip and swipe, the star-sign sky with its fading figure, cheers with Undo, the person sheet (report, remove), new group with your name and sky picture, the invite (QR, code, Share link, Copy), joining with a code, the ⋯ sheet (Share my status, rename, leave). Scan QR code with the camera (`mobile_scanner`). Invite links (`https://<the web app>/join/?join=CODE`) open the app: Android App Links (intent filter in `AndroidManifest.xml`, keys in the site's `.well-known/assetlinks.json`) and iPhone Universal Links (`applinks:` in `Runner.entitlements`, team and app in `.well-known/apple-app-site-association`). When the site moves to its own domain, change the host in all four places and in `frBase` (`lib/core/friends.dart`). A new signing key (for example the store app's) must be added to `assetlinks.json`.
8. **Phone parts:** a proper on-phone database and moving fasts from the web app, notifications scheduled on the phone, widgets, email and Google sign-in with the same Supabase project.
9. **Closed test on Google Play**, then the store listing.

## Try a test build on your phone

Every pull request and every change on `main` that touches `mobile/` builds an APK:

1. Open the pull request, then **Checks**, then **Android app** (or the Actions tab, workflow "Android app"), and open the latest run.
2. At the bottom, under **Artifacts**, download `lightly-android-<version>`. Unzip it.
3. Send the `.apk` to the phone and open it. Android asks once to allow installs from that app (Files, Chrome or Drive).
4. A newer test build installs over the old one and keeps your fasts, because all test builds share one test key. The test app is separate from the web app and from any Play version.

**Phone check** (the Me tab, for now) is for testing: every vibration, with the phone on ring, vibrate, silent and Do Not Disturb. All should buzz unless the Vibration switch is off (the phone's own "touch feedback" setting must be on).

## Try it on an iPhone

The iPhone app is the same Flutter code. Every pull request and every change on `main` that touches `mobile/` also builds it on a Mac (workflow "iPhone app"), so the iPhone version never falls behind. The run attaches `lightly-iphone-<version>-unsigned`, an unsigned `.ipa`.

An iPhone only installs an app that is signed with an Apple account, so there are two ways to put it on a phone:

- **TestFlight** (Tengbo chose this on 2026-11-27; needs the Apple Developer Program, $99 a year): the "iPhone app" workflow's `testflight` job signs and uploads every change once four repository secrets exist: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_PRIVATE_KEY` (an App Store Connect **Team** key with the **Admin** role, the .p8 text) and `APPLE_TEAM_ID`. The app record in App Store Connect uses bundle id `app.lightly.fasting.preview` and SKU `lightly-preview`. Until then the job skips itself.
- **External testers, automatically** (v0.155.1, Tengbo 2026-12-05: externals were always many builds behind and every build had to be sent by hand): after each upload from the native app's own branch, the `external` job (`mobile/tool/testflight_external.mjs`, on a Linux runner) waits until Apple has processed the build, writes **What to Test** from `CHANGELOG.md` (feature, fix, design, copy and performance lines since the build external testers have now), adds the build to the external TestFlight group and submits it for TestFlight App Review. Older builds that are still only *waiting* for review are marked expired, so Apple reviews the newest one; Apple's API cannot withdraw a review, and builds in review, approved or in testing are never touched. Feature-branch builds stay internal. Optional repository variables (Settings > Secrets and variables > Actions > Variables): `TESTFLIGHT_GROUP` (the external group's name, only needed if there are several), `TESTFLIGHT_EXTERNAL_BRANCH`, `TESTFLIGHT_EXPIRE_SUPERSEDED=false`, and `IOS_TESTFLIGHT_VERSION`. **One TestFlight version** (Tengbo, 2026-12-05, "One version, I say when"): every upload uses the version in `mobile/ios_testflight_version` (the variable overrides it) and only the build number climbs. Apple fully reviews the first build of each version and usually passes later builds of an approved version within minutes. Change the file only when Tengbo asks for a new TestFlight version; empty it to go back to a new version per build. The app's own version (shown in Me and in What to Test) is unchanged. **Build numbers** (v0.262.2, Tengbo 2026-12-14): each upload takes the next number within its TestFlight version, starting at 1 (`mobile/tool/build_number.mjs` asks App Store Connect for the highest so far); a new TestFlight version starts at 1 again. Both apps moved to the TestFlight version 0.262.2 then. Since v0.271.2 the script tries App Store Connect again when it refuses (a 401 too) and otherwise fails the job for a re-run; it never takes the run number, which had made 轻伴's builds jump to 718, 719, 720 within 0.262.2 (Apple never lets a version's numbers go back down), so 轻伴 moved to the TestFlight version 0.271.0.
- **Same build for internal and external testers** (v0.155.2, Tengbo 2026-12-05): nothing is merged into the native branch while the last iPhone build is waiting for TestFlight review. Every change goes through a pull request into the native branch (no direct pushes); its **TestFlight gate** check (`.github/workflows/testflight-gate.yml`, `mobile/tool/testflight_gate.mjs`) is red while a build waits for or is in review and names it. When Apple approves, re-run the check and merge. Only the native branch uploads to TestFlight; feature branches build but do not upload.
- **Free Apple ID**: install the `.ipa` with Sideloadly or AltStore from a Mac or PC. It stops opening after 7 days until it is installed again.

Vibration on iPhone uses the system haptics, which keep working with the ring/silent switch on silent; only the app's Vibration switch and the phone's System Haptics setting turn it off. The name under the icon is 轻伴 on phones set to Chinese, like Android.

## Updates through Google Play (internal testing)

So testers get every change as a normal Play update instead of installing APKs (Tengbo, 2026-11-27). The test app on Play is
**Bluemoon**, package `app.bluemoon.fasting` (Tengbo chose this final id on 2026-12-02; a package id can never change on Play).
The first test app, Lightly Preview (`app.lightly.fasting.preview`), is no longer updated. The iPhone app uses the same id as its bundle id.

The `play` job in the "Android app" action builds a `.aab` signed with the **upload key**. Google signs what testers get with its
own app signing key (Play App Signing), so the upload key only proves an upload is ours. Two repository secrets
(Settings → Secrets and variables → Actions):

- `PLAY_UPLOAD_KEYSTORE`: the upload key, base64. Never in this repo or in chat; keep a copy in a password manager.
- `PLAY_UPLOAD_PASSWORD`: its password (alias `upload`).

Without them the job skips itself. With them it attaches `lightly-play-<version>` to the run and sends it to the internal
testing track. Google only accepts the **first** upload of a new app through the website, so that one went in by hand
(Testing → Internal testing → Create new release). The build number is the action's run number, so it only goes up.

**The upload uses no key** (Tengbo chose keyless on 2026-11-27; his Google Cloud organisation blocks service account keys, and
rightly so). It uses Workload Identity Federation in the Google Cloud project `lightly-516017`:

- the service account `lightly-play-upload@lightly-516017.iam.gserviceaccount.com`, invited in Play Console (Users and
  permissions) with "Release to testing tracks" on Lightly Preview, and no other rights;
- the workload identity pool `github` with an OIDC provider `github` that only accepts GitHub Actions tokens from
  `KingTBO/Lightly-Fasting-App-Project`, which alone may act as that account (`roles/iam.workloadIdentityUser`).

In the job, `google-github-actions/auth` swaps GitHub's token for a 15-minute Google access token for that account, and
`mobile/tool/play_upload.sh` sends the bundle with the Android Publisher API (open an edit, upload, set the track, commit). The
provider and account names in `android.yml` are not secrets. To undo it: delete the pool in Google Cloud (IAM → Workload Identity
Federation) and remove the account in Play Console.

A new personal Play account must run a closed test with at least 12 testers for 14 days before the first production release;
internal testing (up to 100 testers) has no such wait.
