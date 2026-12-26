# AGENTS.md

Instructions for coding agents (Codex, Claude Code, and others) working on Bluemoon 轻伴 (called Lightly until 2026-12-02), a fasting timer that follows the sky. The owner is TEEBO (Tengbo, GitHub: KingTBO). These are the same rules the Claude threads follow, so a change looks the same whoever made it, and whoever's Claude made it.

**Start with [CLAUDE.md](CLAUDE.md).** It says what matters now: the native app in `mobile/` is the only app being worked on, app work goes through pull requests into the native branch `claude/project-thread-k4bkq4`, and the web app at the repo root is frozen (Tengbo, 2026-12-04). Sections below that describe the web app (`js/`, `tests/*.test.js`, `qa/`) are kept for reference. Two people working side by side, each with their own Claude: [docs/working-together.md](docs/working-together.md).

Since 0.242.1 this file holds the hard rules and points to the rest (Tengbo, 2026-12-12, after a count showed it at 60,000 characters, most of it design history and the frozen web app, read in full by every session). Design decisions moved word for word to [docs/design-decisions.md](docs/design-decisions.md) and the web app to [docs/web-app.md](docs/web-app.md). Keep it so: a hard rule goes here or in CLAUDE.md, the story of a decision in docs/design-decisions.md or the feature's own doc, and nothing in two places.

Read these first instead of re-deriving them. This file only points at them and adds what they do not say:

- [README.md](README.md): what the product is, file layout, how to run it, sign-in setup.
- [RELEASING.md](RELEASING.md): the web app's release guide. Where it and CLAUDE.md differ, CLAUDE.md's release rules win.
- [CHANGELOG.md](CHANGELOG.md): newest first; read the top few entries to see the house style.
- [docs/design-decisions.md](docs/design-decisions.md): what Tengbo picked for each part of the app, when and in his words. Read the part's section before you change it: The look and Today; Your body now, the flame and How did it feel; Setup and sign-in; Me; Friends; Ramadan; Notifications and the sounds; Outside the app (StandBy, the Moon wallpaper, the widgets).
- [docs/web-app.md](docs/web-app.md): the frozen web app (`js/`, `css/`, `tests/*.test.js`, `qa/`, `concept/`), how its tests ran, and the website's release steps on `main`.
- Feature docs: [docs/sounds.md](docs/sounds.md), [docs/moon-screens.md](docs/moon-screens.md), [docs/widgets.md](docs/widgets.md), [docs/push.md](docs/push.md), [docs/feedback.md](docs/feedback.md), [docs/china-edition.md](docs/china-edition.md), [docs/sign-in.md](docs/sign-in.md), [docs/android-app.md](docs/android-app.md) and the rest of `docs/`.

## What this repo is

The native app in `mobile/` (Flutter, Android and iPhone; layout in [mobile/README.md](mobile/README.md)). The web app at the root is frozen: [docs/web-app.md](docs/web-app.md).

- `mobile/` the Android app (and later iPhone), a Flutter rewrite Tengbo chose on 2026-11-26; see `docs/android-app.md` and `mobile/README.md`. Its rules (`mobile/lib/core/`) are a port of `js/core.js` and must give the same answers: if you change `js/core.js`, run `TZ=Europe/Oslo node tool/goldens.js` in `mobile/`, port the change, and run `TZ=Europe/Oslo flutter test` (the Android app action fails otherwise). The name, package id, icon and colours live only in `mobile/design/`. Once the rewrite is complete, changes go to Flutter only and the web app is frozen.
- `.agents/` and `.claude/skills/` hold Supabase helper skills; do not edit them.

## Run and test

Native: CLAUDE.md, Testing. The web app's commands moved to [docs/web-app.md](docs/web-app.md#run-and-test).

## Release rules (every change, no exceptions)

1. **Version.** Bump `js/version.js` (`0.MINOR.PATCH`), `mobile/pubspec.yaml` (`version: 0.158.0+158000`), `mobile/lib/ui/version.dart` and the `V` cache name in `sw.js` (for example `lightly-v78` to `lightly-v79`); `mobile/test/version_test.dart` checks the first three match. A feature or visible design change bumps MINOR; a fix, copy, docs or chore change bumps PATCH. Check the top of CHANGELOG.md on the latest native branch and the open pull requests into it for the current version; another pull request may have taken the next one. If two pull requests clash, the one merged second renumbers.
2. **Changelog.** Add an entry at the top of `CHANGELOG.md` in plain language, saying what people will see, with its category: feature, fix, design, copy, docs, performance, or chore.
3. **Commit and pull request.** (GitHub is the home again. If you ever have to use the GitLab backup, a pull request is called a merge request there; the labels are the same.) The commit message starts with the type and version: `fix: line up the In season badge (v0.28.1)`. The pull request description says in plain language what changed and why, and what was tested. Give the pull request the matching label (`type: feature`, `type: fix`, `type: design`, `type: copy`, `type: docs`, `type: performance`, `type: chore`) and an area label (`area: app`, `area: concept`, `area: cloud`, `area: import`).
4. **Issue (optional but preferred).** Open a GitHub issue with the same labels for a change or fix and link it from the pull request.
5. **Concept page** and 6. **Merging** (the website's deploy check and version tags): moved to [docs/web-app.md](docs/web-app.md#release-rules-that-belong-to-the-web-app-and-the-website-on-main); who merges and merge-on-green are CLAUDE.md, "Release rules" 6.

7. **Team change log.** Each contributor (and their agent) adds every merged change to the Notion page [Team change log](https://app.notion.com/p/40b24bd28b8d81e39691c9baaf823107) under their own name (add a section for yourself if there is none; ask Tengbo to share the page), in the matching category, newest first: version plus one plain sentence, for example `v0.49.1 Updated timer sound to the stock Android click`. Never write in another person's section. If you cannot reach Notion, say so in the pull request so the owner can add it.

## iPhone test builds: one build for everyone (Tengbo, 2026-12-05)

Internal and external TestFlight testers always test the same build. Do not merge or push anything into the native branch (`claude/project-thread-k4bkq4`) while the last iPhone build is waiting for TestFlight App Review: no direct pushes to that branch; open a pull request into it and merge only when its **TestFlight gate** check is green (re-run the check once Apple approves). Every merge uploads a build that goes to external testers by itself (`docs/android-app.md`). The TestFlight version is pinned in `mobile/ios_testflight_version`; change it only when Tengbo asks.

## Design rules

The design rules are CLAUDE.md, "Design rules"; the decisions behind each part of the app are in [docs/design-decisions.md](docs/design-decisions.md); the web app's own design rules are in [docs/web-app.md](docs/web-app.md#design-rules-of-the-web-app).

- **Motion:** honour Reduce Motion (same colours, no movement), and Reduce Transparency.
- **Today is one page for Bluemoon and 轻伴** since 0.311.0 (Tengbo, 2026-12-24: "yes both. Lets do it"): the dial with the stage signs and one card, and since 0.314.0 the same page per stage in "Your body now" (`newStages`). What is still 轻伴's alone, and the switches, are in CLAUDE.md, "Design rules".
- **Setup is one question a page for Bluemoon and 轻伴** since 0.312.0 (the same ask): 轻伴's redone setup in English, with a ruler for the hours, the time and the weight. What is Bluemoon's own, what stays 轻伴's, and the switch (`newSetup`), are in CLAUDE.md, "Design rules".
- **轻伴's Days is tiles over a calendar of dots** since 0.317.0 (Tengbo, 2026-12-26, "甲" and "乙" together): a greeting, the totals, four tiles that open in place (this week, fat burning, the average, her weight as a scale), then the chosen day large over a month of ink dots. Since 0.318.0 each tile wears its own colour of Today's sky (blue, orange, violet, rose; `DaysSky`), not in 节后轻断季 and not with Increase Contrast. Since 0.319.0 the name of each number is bold and in full ink, and the tile's small scale is filled from where she began to where she is now (a picture, never a number). Its limits (fat burning counted only to her own goal and never compared; a weight kept only when she asks, never in Care mode, never shared, its trend left to the membership) and the switch (`newDays`) are in CLAUDE.md, "Design rules". Bluemoon's Days is as it was.

## Hard limits from design decisions

Copied word for word from [docs/design-decisions.md](docs/design-decisions.md), where each sits in its full story. Break one of these and something goes wrong for people: their privacy, a store or filing rule, a build, or the calm the app promises.

- The eating window has no countdown (v0.142.0, Tengbo, 2026-12-03: a clock counting down there "feels quite pressure"): its large number is the clock time the next fast starts, with "Next fast · in 5 h 30 m" above it, never seconds; do not bring a ticking number back there. The moon or sun rests there too (Tengbo picked "B · Clock time, moon rests"): it stays as full as the last fast made it (`discFill(hours(le), le.goalH)` in `mobile/lib/screens/today.dart`, `wane: false`) and does not drain through the window; do not make anything on Today run out in the eating window. (from: Messages earn their place (v0.109.0, 2026-11-13, Tengbo's call))
- Every sheet closes on a swipe down ("I can swipe up but I can't swipe down"): the rule lives once, in `_SheetFrame` in `mobile/lib/ui/sheet.dart`, so a new sheet built with `showSheet` has it by itself; do not build a sheet that cannot be swiped down, and put a wheel or pager inside a sheet as its own scrollable so it keeps its drags (`mobile/test/sheet_drag_test.dart`). (from: Sheets go down with a finger, and the moon opens with no fast (native, v0.143.0, Tengbo, 2026-12-04))
- Rewards are for consistency, never for longer fasts. (from: No health or weight gamification)
- Keep its limits: "speeds up", never "starts" (fat burning never starts at an hour); no calories or numbers; no flame on plans of 12 hours or less, nothing past the goal inside the app (outside it, on the Lock Screen, the island and the Android notification, the flame stays lit past the goal until the fast ends, Tengbo, 2026-12-13, 0.250.0), no notification, none in Care mode or Ramadan mode; Reduce Motion shows it without the moment. (from: No health or weight gamification)
- Same limits again, and one more: the picture changes silently, the flame never arrives as a sound, a buzz or a notification of its own. (from: No health or weight gamification)
- Outside the app (0.247.0) the stage is one line, said as a clock time before the flame ("Fat burning from 09:14") and as the app's own "Fat burning speeds up" from 12 hours (the opened Dynamic Island says "Fat burning" / 燃脂中: the whole line does not fit beside the camera, 0.256.1); the three small signs are gone from the Live Activity, the Android notification and the widgets' lines. On the medium widget the stage is the caption (0.248.0: "⬡ STORED SUGAR", "🔥 FAT BURNING" / 燃脂中; three lines, no "Started" line while a fast runs). Tapping the stage words on the island, Lock Screen or medium widget opens "Your body now"; with no fast or in Care mode it opens Today. Nothing new on Today. (from: No health or weight gamification)
- Nothing may read it for a streak, an unlock, a reward or a nudge, the app says nothing back about the answer, hard is never red, and it is never shared (Friends does not send it). (from: How did it feel (v0.104.0))
- sent with only the app version, the phone model and the language (`mobile/lib/core/feedback.dart`), never fasts, weight, health answers, the city or the account; it works signed out and a failed send keeps the words. (from: Send feedback (native, v0.182.0, Tengbo, 2026-12-09, picked "Form in Me, saved in our database"))
- Never turn it on by default. (from: Send feedback (native, v0.182.0, Tengbo, 2026-12-09, picked "Form in Me, saved in our database"))
- At most two in any seven days, none in Care mode or time off, and the app never suggests using one. (from: One cheat day at a time (native, v0.179.0, Tengbo, 2026-12-09, picked "One at a time"))
- 轻伴 invites: never our invite link until its site is filed in China (from: The invite sends in one tap (native, v0.184.0, Tengbo, 2026-12-09, picked "A · A row of round buttons"))
- Keep it a glow: never show a count of cheers to others, never rank, never tie a cheer to the body; Reduce Motion keeps the cheer without the flight or the ring (`mobile/test/friends_ui_test.dart`, "cheers you can see"). (from: Cheers are named within the group, and the small island shows the goal time (native, v0.144.0, Tengbo, 2026-12-04))
- The privacy page says cheers are named in the group; change it with any change to who sees cheers. (from: Cheers are named within the group, and the small island shows the goal time (native, v0.144.0, Tengbo, 2026-12-04))
- The lit sky: someone resting or not fasting is not counted; never say or hint who fell short, never count lit nights, never rank groups or people, never a notification about it; its moment comes once per group and day; not in Ramadan mode or 节后轻断季 (`frSkyLit`, `mobile/test/friends_lit_test.dart`). (from: The lit sky (native, v0.259.0, Tengbo, 2026-12-14, picked "A + B" and for 轻伴 "甲 · 朱线 + 红印「同辉」"))
- Fasting together: one ask per group and day; never 24 h, 36 h or a custom goal as the shared plan; the shared plan changes one fast only and never the usual plan, and never lifts Care mode's 16:8 cap; one notification per ask and one at the start time for those who joined, never a reminder to join; never show who did not join or who left, never count or rank joins, nothing about anyone's fast beyond what the group already sees (from: Fasting together (native, v0.260.0, Tengbo, 2026-12-14))
- 拍一拍 (a friend's nudge, 0.262.0): sent by a friend's own tap only, never by the app and never suggested by it; only for a friend with three days without a fast; once per friend per week per sender; words invite ("Fast together tonight?") and never reproach, with no day count, no number and no ranking; never to someone in Care mode, never in Ramadan mode; the receiver can turn it off.
- NO service account key anywhere (the Google Cloud organisation blocks them): the function signs its own token with `PUSH_SIGNING_KEY`, trusted through the workload identity pool `push` (uploaded JWKS, `mobile/tool/push_setup.sh`). (from: Cheer notifications (native, v0.149.0, Tengbo, 2026-12-04))
- Change the privacy page with any change to what a notification carries. (from: Cheer notifications (native, v0.149.0, Tengbo, 2026-12-04))
- Rules for any new notification: only about the person's own fast or their friends, no pressure, no streak-at-risk or come-back nudges from the app (a friend's own 拍一拍 is the one exception), title plus one line, nothing pops up while the app is open, add its words to the table and the built-in fallback. (from: Notifications about your own fast, one page in Me, words in a table (native, v0.154.0, Tengbo, 2026-12-04))
- Nobody else's iftar time or place ever reaches the phone: `group_board` only says yes or no to `near_iftar` (last two hours), and Cheer shows only then (`frRamCheerable`). (from: Ramadan's family table (native, v0.190.0, Tengbo, 2026-12-09, picked "A · Lanterns"))
- Both go through `cheer-push` (`kind` suhoor or eid; `supabase/ramadan_push.sql`), carry only a name and the group's name, and never in Care mode or 轻伴. (from: Suhoor wake-up and Eid Mubarak in groups (native, v0.200.0, Tengbo, 2026-12-10: "Ok to deploy"))
- Never a reminder to wake others, no count of who woke, nothing about anyone's fast. (from: Suhoor wake-up and Eid Mubarak in groups (native, v0.200.0, Tengbo, 2026-12-10: "Ok to deploy"))
- Never a nudge to fast, nothing shared. (from: Eid and after (native, v0.196.0, Tengbo, 2026-12-10, picked "A · The moment"))
- Android fixes a channel's sound once made, so these have their own channels (`fast_goal2`, `fast_start2`, `fast_notes2`, `fast_quiet`, `cheers2`) and a changed sound needs a new file name and channel id. (from: Sounds, the set "Light" (native, v0.165.0, Tengbo, 2026-12-07: "咱们就用这个"))
- The app hands it only the start, goal, the last fast's rest and its end, the sky's turns and the waiting Moon's three words (`Wallpaper.payload`, kept in the phone's `bluemoon_wallpaper` settings, never uploaded). (from: The Moon outside the app (native, v0.205.0, rebuilt in v0.210.0; Tengbo picked "A · StandBy, full screen" and "C · Android live wallpaper" from pictures, 2026-12-11: "I will just do A & C"; B, a StandBy widget, was dropped))
- Never call either screen done unseen: the checks "wallpaper" (`mobile/tool/wallpaper_shot.sh`, an Android emulator) and "standby" (`mobile/tool/standby/preview.sh`, an iPhone simulator) photograph them on a pull request that touches them, and someone looks before the merge. (from: The Moon outside the app (native, v0.205.0, rebuilt in v0.210.0; Tengbo picked "A · StandBy, full screen" and "C · Android live wallpaper" from pictures, 2026-12-11: "I will just do A & C"; B, a StandBy widget, was dropped))
- Never put weight, streaks, friends, place or the account in it. (from: Home Screen and Lock Screen widgets (native, v0.228.0; Tengbo, 2026-12-11: 轻伴 first, picked "甲 夜空" with "乙"'s 节气 and seal, "可以先做一下看看"))
- The group's widget (0.263.0) gets only the group's name and, per person, a picture and one of four states (fasting, goal reached, fasted today, not); never a name, hours, times, days in a row or cheers, never ranked, and it marks nobody once the app's last look is three hours old or from another day.

Wait for a pick: see CLAUDE.md ("Product and design calls are Tengbo's ... let Tengbo pick before building it for real").

## Language: English and Chinese

Every user-visible string ships in English and Simplified Chinese (use the `L(en, zh)` helper in `js/app.js`; `data-zh` on the concept page). Add both in the same change, check the Chinese for length (it must not clip), and keep the tone calm.

## Product guardrails

These protect people who fast, and they are not up for trade-off:

- **Never share weight.** If weight is ever tracked, it is never shown to friends, groups or anyone else. The one exception Tengbo approved (2026-11-06) is the opt-in "Compare with others": only the change in percent at about day 30, 60 and 90, anonymous, with an average shown only when at least 30 people have a value, and no rank when someone is slower (see `docs/legal.md`).
- **Never push past the person's own plan.** No nudge either way, nothing that grows past the goal. After the goal the timer keeps counting quietly; the app does not urge people to stop or to continue. Ending early stays kind (no red).
- **No food logging and no AI coach.** They were left out on purpose. Do not add them. (Food and water logging may come later only as an optional premium extra, when Tengbo asks for it. No AI of any kind, ever.)
- **No health or weight gamification.** The full rule, with the four changes Tengbo made for the flame, is in [docs/design-decisions.md](docs/design-decisions.md#your-body-now-the-flame-and-how-did-it-feel); its limits are under "Hard limits from design decisions" above.
- **Long fasts stay gated.** First-timers unlock 24 h and 36 h with progress (24 h: 6 fasts of 16 h over 2 weeks; 36 h: a 24 h fast and 2 more weeks), and a safety flag (Care mode) means they are never offered. People who answered "fasted before" get both from the start (v0.98.0), but choosing one always shows the amber warning and buzz ("only if you have done it before, not as a first time") with the advice of one 24 h fast a week and two 36 h a month at most. The rules live in `js/core.js` (`longStatus`, `longNote`) and are described in the CHANGELOG; do not loosen them further. Since 0.252.0 Custom may go to 72 hours for someone who has finished a 36 h fast (since 0.273.0 to 36 hours after a finished 24 h fast), with its own rests and checks (Tengbo's pick, CLAUDE.md "Custom up to 72 hours"); do not raise it past 72 or drop those steps. The numbers are product judgement and still need a doctor or dietitian review.
- **Solo first.** Fasting alone is the main experience. Friends and groups are a small optional extra (free: one group of up to 4 people since 0.274.0, Tengbo 2026-12-19; 3 groups of 10 only later with the paid membership) (the fourth tab, never on Today); they never share weight, hours, times or place, and nothing pushes anyone past their own plan. Since 0.132.0 (Tengbo's decision, 2026-12-02) a person's days in a row are shown to their groups as a small count by the name: never a ranking (rows stay in join order, no longest streak), nothing when it ends, and none for Care mode or Ramadan mode.
- **Privacy.** Location is used on the phone only, never uploaded or shared. Never say "where you are". Ramadan and other sacred fasts are free, calm, dry-fast aware, and the app never presents itself as a religious authority.

## Do not

- The web app's build step rule: [docs/web-app.md](docs/web-app.md#do-not).
- Commit secrets, keys, personal data or exports.
- Skip hooks or checks, rewrite history on `main`, or force-push.
- Change the product name, "Bluemoon" in English and "轻伴" in Chinese. Stored data keys (`lightly:v1` and the like) and the import source name `Lightly` stay as they are.
