# CLAUDE.md

Claude Code reads this file on its own when it opens the repository. It is the starting point for **every** Claude working on Bluemoon, whoever's account it runs in, and for other coding agents too. It says what matters right now. The full rule book is [AGENTS.md](AGENTS.md), and how two people with two Claudes share this repository is [docs/working-together.md](docs/working-together.md). Both are imported at the bottom of this page, so Claude Code reads them as well.

If a rule here and an older line in AGENTS.md disagree, this page is newer. Fix AGENTS.md in the same pull request.

## The product in one minute

- **Bluemoon** in English, **轻伴** in Chinese (it was called Lightly until 2026-12-02, so you will still see that name in old code, data keys and history; leave the data keys alone). The English store name is "Bluemoon: Fasting Sky".
- A fasting timer that follows the sky. Today shows a moon at night and a sun by day, by the phone's local sunrise and sunset. The disc fills as the fast goes on and is full at the goal. Pull down or tap it for a close-up of the real Moon or Sun (NASA maps).
- Four tabs: **Today**, **Days** (history and calendar), **Friends**, **Me** (settings, account, Care).
- **Fasting alone is the main experience.** Friends (small groups under a star-sign sky, with Cheers) is a small, optional extra.
- For English and Chinese speakers. Every word people can see exists in both languages.
- **Owner: Tengbo** (GitHub `KingTBO`). Product and design calls are Tengbo's. For anything people will see, show pictures of two or three options and let Tengbo pick before building it for real.

## Where the work happens

- **Native app only.** The app is Flutter in `mobile/`, for Android and iPhone (Android first, iPhone right behind). The web app at the repository root (`index.html`, `js/`, `css/`) is **frozen** (Tengbo, 2026-12-04). Don't add features or fixes there, and don't port native features back to it.
- **Branches:**
  - `claude/project-thread-k4bkq4` is the **native app branch**. All app work merges here, always through a pull request.
  - `main` is the **website** at https://bluemoonfast.com (product page, privacy, terms, invite pages). Cloudflare deploys it on every merge. Don't change it unless Tengbo asks.
  - Pull request #339 (native branch into `main`) stays open on purpose: it is what makes the Android and iPhone builds run. Don't merge or close it.
- **Start every task from the latest native branch, on a new branch of your own:**
  `git fetch origin && git switch -c <your-branch> origin/claude/project-thread-k4bkq4`
- **Test builds:** every merge into the native branch is built for Android and iPhone and uploaded on its own: TestFlight (internal and external testers) and Google Play internal testing.
- **iPhone builds run on Tengbo's MacBook Pro** (a self-hosted runner, label `bluemoon-mac`, since 0.189.1), and on GitHub's Macs only when it is offline or for a pull request from a fork (`.github/workflows/mac-runner.yml`, `docs/mac-runner.md`). Keep every Mac job's `runs-on` on that picker, never a fixed `macos-latest`, and never let a fork's code reach the self-hosted runner. Signing jobs of both apps take turns through the step "Wait for our turn to sign" (`mobile/tool/signing_lock.mjs`, 0.201.1); never put them back in a shared concurrency group, which cancels a waiting upload.
- **Services** (no keys in the repository, ever; the Supabase anon key in the config is public by design):
  - **Supabase**: sign-in (Apple, Google, email link), backup, Friends, and the `notification_copy` table, where Tengbo edits the words of every notification in the Table Editor. For a database change, write a `.sql` file under `supabase/` and hand it to Tengbo to run. Don't change the live database on your own.
  - **Firebase**: push notifications only (Cheers from friends). See `docs/push.md`.
  - **Brevo**: sends the sign-in emails only.
- **Send feedback** (Tengbo, 2026-12-09): Me > About has "Send feedback" (意见反馈): Bug, Idea or Other plus a few lines, sent with only the app version, phone model and language (never fasts, health, place or the account), works signed out. Since 0.192.0 a switch "You can reply to me", off each time, adds an email (轻伴: email or 微信号) only when the person turns it on, and the Slack card links it. Bluemoon keeps it in Supabase (`feedback` table and function) and posts one fixed card per message to Slack #feedback-bluemoon; 轻伴 keeps it on the China server and Slack gets only daily counts. See `docs/feedback.md`.
- Every feature must also work for someone who is not signed in (except the China edition, which requires a phone sign-in, see below). Setup has no sign-in step, only one quiet line under Open Bluemoon on its last screen; signed out, the app offers it again after the first fast that reaches its goal and once more a week later, then never again (Tengbo, 2026-12-08, `mobile/lib/screens/save_card.dart`).
- **China edition** (Tengbo, 2026-12-05): 轻伴 for mainland China is a separate edition of the same code, built with `--dart-define=EDITION=cn` (`mobile/lib/core/edition.dart`). It signs in with a phone number (+86, 6-digit text code) and Apple on iPhone, never Google, email or WeChat, and talks only to its own Supabase in mainland China (`CN_CLOUD_URL`, `CN_CLOUD_KEY`). It is its own app, `app.bluemoon.fasting.cn`, named 轻伴, in 中文 only (no English, Tengbo 2026-12-06), opens only signed in (`Cloud.mustSignIn`), with no Import, no Ramadan mode and no Firebase, and its Friends sky follows the 24 solar terms (二十四节气) on paper instead of the star signs (Tengbo, 2026-12-06); `.github/workflows/ios-cn.yml` builds it for its own TestFlight using `dart run tool/apply_brand.dart --edition cn` on the runner only (never commit that result). A plain build is the global Bluemoon and must not change because of China work. Keep the two apart for testers too (Tengbo, 2026-12-06): a CHANGELOG line about 轻伴 alone starts with "轻伴 (China edition):" so Bluemoon's TestFlight notes leave it out (rule at the top of CHANGELOG.md). From 14 February to 6 March 2027 轻伴 alone wears 「节后轻断季」, the season after Spring Festival (Tengbo, 2026-12-10): cream paper, seal red and the 窗花 "月与梅", and on Today an ink-wash moon and a 朱砂 sun on paper (0.211.0) that turn into the real Moon and Sun as they are pulled down (0.214.0), with 吉祥四物 tab icons (0.213.0), by the date, with a 节日外观 switch in Me (`mobile/lib/core/season.dart`; rules and what Tengbo turned down in `docs/china-edition.md`). Details: `docs/china-edition.md`, `docs/sign-in.md`.

## Product rules (not up for trade-off)

- **No AI of any kind** in the app, ever. **No ads.**
- **No popups on Today.** Hints go in Days or Me. The one exception is the five first-time hints for someone who has never fasted (`mobile/lib/ui/first_hints.dart`).
- **Never share weight**, and never push anyone past their own plan. No streak-at-risk or come-back nudges.
- **Care mode** (for people whose health answers call for it): plans stop at 16:8, 24 h and 36 h fasts are locked, and streaks, cheat days, Ramadan mode, stages and the flame are hidden.
- **Long fasts stay gated**: first-timers unlock 24 h and 36 h step by step, and people who have fasted before get a warning. Don't loosen this.
- **First-timers' plans** (Tengbo, 2026-12-10): setup marks 13:11 "Recommended" for someone new and 16:8 for someone who has fasted before. A first-timer may still pick 18:6 or 20:4: they stay "Advanced" with the line "Do 16:8 four or five times first, then try 18:6, then 20:4" until 4 finished fasts at the plan below (`planStatus`/`planStepNote` in `mobile/lib/core/unlocks.dart`, `mobile/test/plan_ladder_test.dart`). Don't lock them and don't drop the line.
- **Ramadan mode is free**, calm, and never acts as a religious authority.
- **Iftar is never early** (Tengbo, 2026-12-09). Prayer times come from `mobile/lib/core/prayer.dart` (adhan_dart, on the phone), with each country's own method picked from the city (`defaultPrayerMethod`; France stays on the Muslim World League). `mobile/test/prayer_test.dart` holds official timetable rows: Maghrib may be 0 to 3 minutes after the official time, never before. Refresh those rows every January before Ramadan, and never loosen the check. "Match your mosque" in Prayer times (0.188.0) moves a time by up to 15 minutes, but Fajr only earlier and Maghrib only later (`prayAdjRange` in `mobile/lib/state/ram.dart`), so the fast never begins later or ends sooner than the method says; keep it that way.
- **Location is a city name only**, kept on the phone. There is no precise-location option.
- **Paid extras later, not now:** food logging, water, the monthly report and the weight check-in may only ever come as an optional premium. The 5:2 plan is parked.
- **Removed on purpose, don't bring back** without asking: Share a picture, the solo "Your sky" card, birds or anything else moving across the day sky.
- **Words:** short, say each thing once, kind (ending early is never red). Write Bluemoon / 轻伴 in new copy.

## Design rules

- **Apple's look on both platforms** (Human Interface Guidelines: type, motion, materials), never Material. One exception is the tab bar: iPhone uses Apple's real tab bar (Liquid Glass on iOS 26+) without shrinking on scroll; Android has a fixed bottom bar with labels and no glass.
- **Font:** Instrument Sans, bundled. Chinese uses the phone's own font.
- **Sounds:** one set for Bluemoon and 轻伴 (Tengbo, 2026-12-07), all in the motif D-A-E with no third (one exception: a received cheer rises a major third): low for your own fast, middle only for the goal, high for friends. Start (felt marimba over a singing bowl), the goal (piano and celesta rising a fifth), the reminder notifications (a ceramic bowl and a water drop) and a cheer you receive (a felt bell rising a major third with a soft hum) are Tengbo's picks of 0.171.0, and the early end (felt piano settling E to D) of 0.175.0, lossless 24-bit WAV; sending a cheer and the wheel tick are the first set, "Light" (光). Holding the end button is silent and a finished fast ends on the goal sound (an early end on the gentle one) (Tengbo, 2026-12-07); a fast ended past its plan gets the same goal sound, never a bigger "overtime" one (Tengbo picked this, 2026-12-07). Levels are set by `mobile/tool/sounds/balance.py` (goal loudest, a cheer you send softest; run it after any re-render), and on iPhone the sounds play at the ringtone volume (system sounds), never the media volume (Tengbo, 2026-12-08). A sound lands with its haptic; none past the goal or for the flame; no night rule (Tengbo took the 22:00 to 07:00 quiet time out, 2026-12-11, 0.204.0), silent on the phone's silent mode; Me > Sounds turns them off. A new sound joins the set and the table in `docs/sounds.md`. Android notification channels fix their sound once made: a new sound needs a new channel id (and for a cheer, a cheer-push deploy, which waits for Tengbo's go-ahead).
- **The Moon outside the app** (Tengbo picked "A + C", 2026-12-11, after asking for the Moon as the phone's screensaver; then turned the first build down, "so bad", and picked "Moonrise + the Moon leads" from a page that moves, 0.210.0): on iPhone the running fast fills StandBy (the Live Activity's full-screen look, `StandView`: black to the edges, the real Moon large beside the time left, its shadow moving by itself); on Android a live wallpaper (`MoonWallpaper.kt`, `MoonRenderer.kt`, `mobile/lib/native/wallpaper.dart`) draws the close-up's own Moon or Sun, rising on the lock screen and pulling back to a whole Moon on the home screen, lit as far as the fast has come, moving by itself, with no words on it. It is set from the button at the top right of the close-up or from Me > Moon wallpaper; never a popup or nudge to set either. iPhone's lock screen cannot become the Moon the way a music player's cover does (that needs real sound; don't fake it). **Never call either screen done unseen:** the checks "wallpaper" (Android emulator) and "standby" (iPhone simulator) photograph them on every pull request that touches them; look at the pictures before merging. `docs/moon-screens.md`.
- **Reminding people to start the next fast** (Tengbo picked "A + A", 2026-12-11, after testers forgot to come back): the Live Activity / Android notification carries on through the eating window as "Next fast 20:00" (a clock time, never a countdown), then turns by itself into "Time to fast" with Start (`LiveFast.window` in `mobile/lib/native/live.dart`, `WindowLock`/`WindowIsland` in `LightlyLiveViews.swift`, `postWindow` in `LiveFast.kt`); Today offers "Start from 20:00" with a quiet "Start now instead" when opened after the planned time (`Store.missedStart`). No sound, buzz, alert or popup with either, and never a start later than now. `mobile/test/next_fast_test.dart`, `live_test.dart`.
- **Check every screen before you show it:** 16 pt side margins, tap targets of at least 44 pt, things centred with their labels, no clipped text, on 360, 412 and 430 pt wide phones, in English and 中文, light and dark, with Reduce Motion. The layout tests in `mobile/test/` (for example `alignment_test.dart`) do part of this. Add new blocks to them.

## Release rules (every change, no exceptions)

1. **Version number** `0.MINOR.PATCH`. A feature or visible design change bumps MINOR; a fix, copy, docs or chore change bumps PATCH. Change it in all four places: `mobile/pubspec.yaml` (`version: 0.158.0+158000`, the number after `+` is MINOR × 1000 + PATCH), `mobile/lib/ui/version.dart`, `js/version.js`, and the `V` name in `sw.js` (one up). `mobile/test/version_test.dart` checks they match.
2. **Pick a free number.** Before you bump, fetch the native branch and look at the open pull requests into it. Another person or Claude may already have taken the next number. If two pull requests end up with the same number, whoever merges second renumbers.
3. **CHANGELOG.md**: a new `## 0.x.y` entry at the top. Each line starts with its category in bold (**feature**, **fix**, **design**, **copy**, **docs**, **performance**, **chore**), says in plain words what people will see and why (quote the ask), and ends with a `- Tested:` line.
4. **Commit message** starts with the type and version: `fix: line up the In season badge (v0.28.1)`.
5. **Pull request into `claude/project-thread-k4bkq4`.** Never push straight to that branch. Give it a `type: …` label and an `area: …` label, and describe in plain words what changed, why, and what was tested. A GitHub issue per change, linked from the pull request, is preferred.
6. **Merge only on green.** Every check must pass, including **TestFlight gate**, which stays red while the last iPhone build is waiting for Apple's TestFlight review. Wait, re-run it after Apple approves, then merge. Never merge over a red check. Don't change `mobile/ios_testflight_version` or `mobile/ios_cn_testflight_version` (轻伴's) unless Tengbo asks. **Each person merges their own pull requests** (Tengbo, 2026-12-06): the teammate (Varun) and his Claude merge his once every check is green, and Tengbo's Claude leaves them to him unless Tengbo asks for that one.
7. **Team change log** in Notion: after merging, add one line (version plus one sentence) under your own name. Ask Tengbo to share the page if you can't open it.

## Testing

- From `mobile/`: `TZ=Europe/Oslo flutter test` and `flutter analyze`. CI runs the tests in Oslo time.
- Run the tests for the screens you touched. Save the whole suite for big changes.
- Some tests depend on the date or hour (near midnight, the start of a month). To try a test file at another hour without waiting, run it under `TZ=Etc/GMT-3` and similar (the sign is flipped: `GMT-3` means UTC+3). Run single files in other zones; a whole-suite run in another zone shows false failures.
- Never skip, delete or loosen a test to get green.

## Things that have bitten before

- **No builds after a push?** The builds run through pull request #339. If `main` has drifted and conflicts with the native branch, no builds start. Merge `main` into the native branch (keep `main`'s privacy and terms text), through a pull request.
- **Version clashes** between pull requests that were open at the same time (see release rule 2).
- **Secrets:** never paste a key or token into a chat, an issue or a file. If one leaks, tell Tengbo so it can be revoked.

@AGENTS.md
@docs/working-together.md
