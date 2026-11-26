# AGENTS.md

Instructions for coding agents (Codex, Claude Code, and others) working on Lightly 轻伴, a fasting timer that follows the sky. The owner is TEEBO (GitHub: KingTBO). These are the same rules the Claude threads follow, so a change looks the same whoever made it.

Read these first instead of re-deriving them. This file only points at them and adds what they do not say:

- [README.md](README.md): what the product is, file layout, how to run it, sign-in setup.
- [RELEASING.md](RELEASING.md): the release rules. They are the source of truth for versions, changelog, labels and checks.
- [CHANGELOG.md](CHANGELOG.md): newest first; read the top few entries to see the house style.
- [concept/notes/index.html](concept/notes/index.html): platform and naming notes.

## What this repo is

A real, installable web app (PWA) at the repo root, the code lives on GitHub (https://github.com/KingTBO/Lightly-Fasting-App-Project, `main` branch), with a backup copy on GitLab (https://gitlab.com/lightly-group/lightly-fasting-app); Cloudflare deploys from GitHub `main`. No build step, no framework, no dependencies except one vendored file: `js/vendor/jsQR.js` (Apache-2.0, licence beside it) reads invite QR codes from the camera and loads only when someone taps Scan QR code. Live: https://lightly-fasting-app.tengbo-zhuang.workers.dev/ (the old GitHub Pages address, https://kingtbo.github.io/Lightly-Fasting-App-Project/, is the same code and may also work again)

- `js/core.js` pure logic (sun maths, plans, long-fast unlock rules, streaks, cheat days). Unit-tested in Node. Put rules here, not in the UI.
- `js/app.js` UI and state (`localStorage` key `lightly:v1`). `css/app.css` styles. `js/sphere.js` the moon/sun.
- `js/cloud.js`, `js/config.js`, `supabase/schema.sql` optional email and Google sign-in with backup. Everything must keep working signed out. Never commit a `service_role` key or any secret; the anon key in `js/config.js` is public by design.
- `js/friends.js` the pure rules for Friends (what a phone shares, status words and discs, invite codes and links), tested by `node tests/friends.test.js`. `supabase/friends.sql` is its database (applied to the live project); its tests run with `scripts/test-friends-db.sh` on a local Postgres. The Friends brief is `docs/friends/` once merged.
- `js/friends-ui.js` the Friends tab, its group screen, join flow and sheets (the fourth tab; hidden for anyone with the eating-disorder answer); `js/qr.js` a small QR encoder for the invite (tests: `node tests/qr.test.js`, decodes with jsqr when installed with `npm i --no-save jsqr`); the browser test is `tests/friends-ui.test.js`.
- `js/import.js` imports fasts from other apps. Never put a user's export or password in the repo.
- `js/avatars.js` the profile-picture list (placeholder sky pictures designers can swap, see the comment at its top) and the crop maths. Tested by `node tests/avatars.test.js` (add `--e2e` with Playwright for the browser flow).
- `concept/` is the product landing page. `app/` is a redirect stub for an old URL; leave it.
- `.agents/` and `.claude/skills/` hold Supabase helper skills; do not edit them.

## Run and test

```
python3 -m http.server 8000                                   # open http://localhost:8000
node tests/core.test.js                                       # unit tests for the rules
node tests/import.test.js
NODE_PATH=$(npm root -g) node tests/launch.test.js         # opens from the saved copy on a slow network (service worker)
node tests/friends.test.js                                    # Friends rules (what a phone shares, words, discs, invite codes)
scripts/test-friends-db.sh                                    # Friends database privacy tests, on a throwaway local Postgres (psql and a running server)
NODE_PATH=$(npm root -g) node tests/friends-ui.test.js        # Friends tab in the browser against a mock Supabase (about 30 seconds)
NODE_PATH=$(npm root -g) node tests/friends-swipe.test.js     # swipe between days on a group: follows the finger, gives at the ends, vertical scroll and edge swipes left alone, no stray taps, arrow keys, Reduce Motion, concept page (about 40 seconds)
NODE_PATH=$(npm root -g) node tests/back.test.js              # the phone's Back: a sheet, the recap, an open group, then the tab back to Today; setup steps; no wasted press; Back on Today leaves; iPhone closes at once (about 40 seconds)
node tests/qr.test.js                                         # QR encoder
node tests/avatars.test.js                                    # profile pictures (NODE_PATH set or --e2e also runs the browser flow)
NODE_PATH=$(npm root -g) node tests/location.test.js          # "Use my location" in setup: working state, one request, 8 s fallback, late fix, refusal (about 40 seconds)
NODE_PATH=$(npm root -g) node tests/setup-plan.test.js        # the plan step of setup: pre-selected plan, custom hours, start time, reminder, first-timer note and bounce (app and concept, about 1 minute)
NODE_PATH=$(npm root -g) node tests/swipe.test.js             # swipe right to go back in setup: backwards only, wheels left alone, Reduce Motion (about 1 minute)
NODE_PATH=$(npm root -g) node tests/wheel.test.js             # wheel pickers: momentum, snap at rest, looping, 24-hour columns, haptic ticks (about 1 minute)
NODE_PATH=$(npm root -g) node tests/cloud.test.js --e2e       # only if cloud or sign-in code changed
NODE_PATH=$(npm root -g) node tests/signin-return.test.js     # coming back from a sign-in link never shows Today (a few seconds)
NODE_PATH=$(npm root -g) node tests/body.test.js              # optional weight in onboarding: about you, units, skip, who keeps a weight (adults, no BMI cut-off), gender, the opt-out of the check-in, the monthly check-in (about 30 seconds)
NODE_PATH=$(npm root -g) node tests/recappop.test.js           # the monthly recap pop-up: once a month on the 1st to 3rd, Later, See my recap, 中文, and the cases where it stays away
NODE_PATH=$(npm root -g) node tests/trend.test.js             # compare with others: only day and percent are sent, opt-in, offline deletion, the recap chart (Supabase faked); database: scripts/test-trend-db.sh
NODE_PATH=$(npm root -g) node tests/longfast.test.js         # 24 h and 36 h: open for people who have fasted before behind a warning and buzz, locked for first-timers, hidden in Care mode, 36 h rests 14 days after one is finished (about 1 minute)
NODE_PATH=$(npm root -g) node tests/day-sky.test.js            # the daytime sky is plain: no birds and no clouds, the night keeps its shooting stars, app and concept (about 40 seconds)
NODE_PATH=$(npm root -g) node tests/sky-contrast.test.js     # small text on Today is at least 4.5:1 under every sky, and a 320 px phone in 中文 keeps the plan button, sky pill and Days stats on one line (about 3 minutes)
node tests/public-copy.test.js                                  # the public pages: no question count, no competitor or China notes on the product page, Vibration row, privacy names Cloudflare
NODE_PATH=$(npm root -g) node tests/export.test.js           # Export my fasts: the spreadsheet and backup sheet, the restore note, the erase sheet (about 30 seconds)
NODE_PATH=$(npm root -g) node tests/quiet-ui.test.js         # one look per control: quiet end button, neutral tab pill, one switch colour, no black button, plan rows with a day bar and an end time, the 320 px fixes (about 1 minute)
NODE_PATH=$(npm root -g) node tests/setup-replies.test.js    # Setup answers back: "Drag the moon", a line for each answer and each plan, one sentence on the last screen; no everyday hint during a fast; 中文, 320 px, concept page (about 3 minutes)
NODE_PATH=$(npm root -g) node tests/edit-total.test.js       # Edit fast: the Total row follows the wheels, Fasting goal (hours) is a wheel with hours beside it, Custom plan in the plan sheet and setup; 中文, dark, 320 px, concept page (about 1 minute)
NODE_PATH=$(npm root -g) node tests/future-start.test.js     # no time after now on a date-and-time wheel: later hours and minutes greyed, the wheel glides back to now, no future pop-up; Today and Days, 中文, Reduce Motion, concept page (about 40 seconds)
NODE_PATH=$(npm root -g) node tests/custom-beginner.test.js # Custom for everyone from 10 hours: first-timers up to 16 h until three 13 h fasts, Care mode 13 h then 16 h, setup keeps a Custom plan in Care mode, 中文, 320 px, concept page (about 1 minute)
NODE_PATH=$(npm root -g) node tests/now.test.js              # What is happening now: the line under the timer during a fast, its sheet of stages, nothing beyond the plan, kind words, where it is hidden, 中文, 320 px, concept page (about 2 minutes)
NODE_PATH=$(npm root -g) node tests/feel.test.js             # How did it feel: the three choices on the summary, one tap saves and the same tap clears, the day line, the edit sheet, the recap section, not after Ramadan, 中文, 320 px, concept page (about 2 minutes)
NODE_PATH=$(npm root -g) node tests/short-page.test.js       # iPhone Home Screen short page: the strip under the page is the colour of the page's bottom edge on Today, the other tabs, sheets, dialogs, the recap and setup (about 1 minute)
NODE_PATH=$(npm root -g) node tests/days-detail.test.js      # Days: part-filled disc for an early day, the tapped day inside the calendar card, no floating button, Today's moon; example-first empty states on Days and Friends (about 1 minute)
NODE_PATH=$(npm root -g) node tests/firstfast.test.js        # Today at rest: the loaded time, dimmed, with First fast or Ready above it; Start lights it
NODE_PATH=$(npm root -g) node tests/tester.test.js           # tester options: the Ramadan preview switch and the screen-size pop-up are hidden until seven taps on the version line (about 20 seconds)
NODE_PATH=$(npm root -g) node tests/ramadan-day.test.js      # the Ramadan day: dates from the Islamic calendar (29 days in 1448), the fast starts itself at dawn, Iftar in, I'm not fasting today with no reason and only the date stored, 中文, 320 px, concept page (about 40 seconds)
NODE_PATH=$(npm root -g) node tests/ramadan-eid.test.js      # first day and Eid: a day later waits on the calendar's day 1, This Ramadan in Me, the evening of day 29 asks about Eid, Not yet gives day 30, 中文, 320 px (about 30 seconds)
NODE_PATH=$(npm root -g) node tests/ramadan-moons.test.js    # Moons: the Days tab in Ramadan mode, days mark themselves at sunset once, tiles, rings, odd nights, a day's Kept / Not fasting / Made up, days to make up in Moons and Me, 中文, dark, 320 px (about 30 seconds)
NODE_PATH=$(npm root -g) node tests/ramadan-night.test.js    # Ramadan after sunset: a running fast ends at sunset, Iftar, the night shows when suhoor ends (countdown only in the last two hours), no Start and no streak card, 中文, 320 px, concept page (about 40 seconds)
NODE_PATH=$(npm root -g) node tests/ramadan-switch.test.js  # Ramadan and everyday plans are separate modes: switching asks, stops or saves the running fast, no prayer dots on a 16:8 arc, 中文 (about 15 seconds)
NODE_PATH=$(npm root -g) node tests/ramadan-qibla.test.js  # Qibla in Prayer times: the row, the compass turning (Turn right/left, Facing with one buzz), no compass, rough place, iPhone tap, 中文 (about 20 seconds)
NODE_PATH=$(npm root -g) node tests/ramadan-prayers.test.js  # prayer times in Ramadan mode: dots on the arc, "Next: Asr", the sheet and its countdown, method and Asr, reminders, This month (what changes, any day), Me row, after Isha, 中文 (about 40 seconds)
NODE_PATH=$(npm root -g) node tests/care.test.js              # Care mode: health answers, plan caps, no streaks or cheat days, the 14-day wait (about 30 seconds)
NODE_PATH=$(npm root -g) node tests/flow.test.js              # end-to-end flows, about 2 minutes, needs Playwright
NODE_PATH=$(npm root -g) node qa/run-app.js --screens=idle    # alignment check for one scenario (idle, mid, goal, eat, empty, ob)
NODE_PATH=$(npm root -g) node qa/run.js index.html concept    # alignment check for the concept page
```

How much to test is set by the size of the change (RELEASING.md, step 5):

- **Every change:** the unit tests, the flow test, and a quick look at the screens you touched (a screenshot, or `qa/run-app.js --screens=...` for one scenario).
- **Full sweep (`--full`, 10 to 15 minutes):** only for big layout or design changes (a new or redesigned screen, new spacing rules) and before a bigger release. Do not run it for routine changes; the owner has said full sweeps are too slow.
- The flow test's onboarding steps sometimes flake on slow sandboxes, also on `main`. Rerun it, and say in the pull request that it flaked and then passed. It also depends on the time of day: the test runs in Asia/Shanghai time (set `TEST_TZ=<zone>` to use another one, though some steps are timing-sensitive on a slow sandbox and can flake in any zone), and in the first hours after midnight there the edit-start-time step shows "Yesterday" instead of "Today" and fails on `main` too. If that is the only failure, say so in the pull request. Never skip or delete a test to get green.

## Release rules (every change, no exceptions)

1. **Version.** Bump `js/version.js` (`0.MINOR.PATCH`) and the `V` cache name in `sw.js` (for example `lightly-v78` to `lightly-v79`) so installed copies update. A feature or visible design change bumps MINOR; a fix, copy, docs or chore change bumps PATCH. Check the top of CHANGELOG.md for the current version; another pull request may have taken the next one.
2. **Changelog.** Add an entry at the top of `CHANGELOG.md` in plain language, saying what people will see, with its category: feature, fix, design, copy, docs, performance, or chore.
3. **Commit and pull request.** (GitHub is the home again. If you ever have to use the GitLab backup, a pull request is called a merge request there; the labels are the same.) The commit message starts with the type and version: `fix: line up the In season badge (v0.28.1)`. The pull request description says in plain language what changed and why, and what was tested. Give the pull request the matching label (`type: feature`, `type: fix`, `type: design`, `type: copy`, `type: docs`, `type: performance`, `type: chore`) and an area label (`area: app`, `area: concept`, `area: cloud`, `area: import`).
4. **Issue (optional but preferred).** Open a GitHub issue with the same labels for a change or fix and link it from the pull request.
5. **Concept page.** Anything people can see in the app is mirrored on the concept page (`concept/index.html`, the product landing page) in the same change. Its text switches language with `data-zh` attributes.
6. **Merging.** TEEBO has said agents merge their own pull requests; they do not need to merge for you. Make sure the checks pass first. If a check fails, say so in the pull request and to TEEBO before doing anything else, and never merge over a red check. After merging, wait for Cloudflare to deploy from GitHub `main` (usually a minute or two), check that `js/version.js` at https://lightly-fasting-app.tengbo-zhuang.workers.dev/js/version.js shows the new version, then say what shipped and ask TEEBO to verify it live. Anything that is not a Lightly pull request still needs TEEBO's go-ahead. **Version tag.** Every release also gets a tag `v<version>` and a GitHub Release (its notes are the CHANGELOG entry, made by `scripts/release-notes.sh`), created automatically by the Version tags action (`.github/workflows/version-tags.yml`) when the change reaches `main`. After merging, confirm the tag and release exist (https://github.com/KingTBO/Lightly-Fasting-App-Project/releases, or the Actions tab, Version tags); if the action failed, say so in the pull request. Never move or delete an existing tag.

7. **Team change log.** Each contributor (and their agent) adds every merged change to the Notion page [Team change log](https://app.notion.com/p/40b24bd28b8d81e39691c9baaf823107) under their own name (Tengbo or Varun), in the matching category, newest first: version plus one plain sentence, for example `v0.49.1 Updated timer sound to the stock Android click`. Never write in another person's section. If you cannot reach Notion, say so in the pull request so the owner can add it.

## Design rules

- **Apple's look on every platform.** Follow Apple's Human Interface Guidelines for visual style, motion and typography, on Android and the web as well as iOS. No Material styling. Apple celebrates with restraint (one object, real material, a ring closing), not colour washes, rays or gold gradients.
- **Alignment (checked by `qa/run-app.js`):** 16 px side margin, tap targets of at least 44 pt (except standard switches and inline links), icons centred with their labels, no clipped text, nothing outside the phone. Text contrast must meet WCAG AA in light and dark.
- **Motion:** honour Reduce Motion (same colours, no movement), and Reduce Transparency.
- **One look per control (v0.101.0, from the UI audit).** Yellow is for actions: Start and the main button of a sheet. While a fast runs the main button is glass (`.act.end`), so the moon or sun stays the loudest thing on Today. The selected tab is a neutral pill on every tab and under every sky. Switches are yellow everywhere. Three button kinds only: main (`.btn`), secondary (`.btn.sec`, also for Cancel) and destructive (`.btn.red`); there is no black button. A row's arrow sits at the right edge. Checked by `tests/quiet-ui.test.js`.
- **Messages earn their place (v0.109.0, 2026-11-13, Tengbo's call).** Two rules. (1) Setup answers back: an answer gets one short line from the moon (`obSayHtml`, `obFastedSay`, `obPlanSay`, `obWelLine`, `obFirst` in `js/app.js`; `sayHtml` and friends on the concept page). One line at a time, never a second sentence about the same thing, and the line's element is always in the step so nothing jumps. The last screen is one sentence, not a table. (2) During a fast Today has no everyday hint under the timer: people open the app for the time left, a two-second glance. Only lines that carry something stay (`TIPS`: the long-fast safety line and the Ramadan line; the line after the goal; the lines at rest, in the eating window and on a break). Do not add encouraging or explaining sentences to Today during a fast; such words belong on the widget, as one short line (see `docs/widgets.md`). Checked by `tests/setup-replies.test.js`.
- **No birds (v0.108.0, 2026-11-13, Tengbo's call).** The daytime sky on Today had small line-drawn birds flying across. Tengbo found them weird, "a huge design bug", and they were removed. The daytime sky stays plain. Do not add birds, clouds or other things that move across the sky by day without showing the design as pictures or a clip first.
- **Taken out again (v0.107.0, 2026-11-11, Tengbo's call).** Share a picture (v0.105.0) and Your sky (v0.106.0, a card on Days where each day with a fast lit a star in the season's sign) were built, tried on the phone and removed; Tengbo found that the sky did not look good. Their code is in the git history under those versions. Do not bring either back, or build something like them, without asking first and showing the design as pictures.
- **How did it feel (v0.104.0).** One optional tap when a fast ends: Easy, Okay or Hard (`fast.feel`; rule in `js/core.js`: `FEELS`, `feelOf`, `feelCount`; words in `js/app.js`: `FEELTX`). It is a note for the person, shown on the day in Days and counted in the recap. Nothing may read it for a streak, an unlock, a reward or a nudge, the app says nothing back about the answer, hard is never red, and it is never shared (Friends does not send it). Not asked after a Ramadan fast. On the summary a tap saves at once; in the edit sheet it waits for Save. Checked by `tests/feel.test.js`.
- **What is happening now (v0.103.0).** The stages of a fast are a rule in `js/core.js` (`BODY`, `bodyStage`, `bodyShown`) with their words in `js/app.js` (`NOWTX`) and, copied, on the concept page (`LIGHTLY_NOW`): change both. The words say what usually happens, promise nothing, never mention weight, calories or burning, and every claim keeps a source at the foot of the sheet. Autophagy stays off the list (not measured in people). Stages beyond the plan are never listed until the fast reaches them. The line on Today shares the hint's place (`.tipbox`) and shows only when the hint is quiet, so it adds no height. Not offered at rest, in the eating window, in Care mode or in Ramadan. Checked by `tests/now.test.js`.
- **The strip under the page on iPhone (v0.102.1).** From the Home Screen, iOS 26 and 27 lay the page out one status bar shorter than the screen (WebKit bug 313800) and leave a strip below it. Nothing can be drawn there and the page cannot be stretched into it (v0.38.1 tried and the tab bar was cut off). The strip only takes the html background colour, so `chrome()` sets that to the colour of the page's bottom edge (`edgeColour()`: `--sky2` on Today, `--bg` on the other tabs, then whatever sheet, dim or recap lies over the edge) whenever `shortPage()` finds the gap (`html.short`). Anything new that can cover the bottom edge must be a layer `edgeColour()` knows, and nothing may be cut off at that edge (shadows end above it). Elsewhere `chrome()` keeps the top colour, which Android uses for its status bar.
- **The phone's Back (v0.112.1).** Android's back button and the iPhone's edge swipe walk the browser history, so every layer a person can be "inside" is one history entry: another tab than Today, an open Friends group (two or more groups), the recap, a sheet, a step of setup. `bkWant()` in `js/app.js` counts them and `goBack()` closes the top one; `backSync()` adds or takes away entries to match (call it whenever such a layer opens or closes). Anything new that opens over the page (a sheet-like layer, a full-screen page) must be counted in `bkWant()` and closed in `goBack()`, or Back will skip it or leave the app. Never call `history.pushState` or `replaceState(null, ...)` anywhere else: keep `history.state`. Back on Today must still leave the app at the first press. When the phone draws its own Back animation (`IOS`, or `hasUAVisualTransition` on Android Chrome), `bkSnap` is true while `goBack()` runs: the layer must close in the same frame, with no transition, entrance animation or `requestAnimationFrame` wait, or the swiped-away screen flashes back after the swipe (v0.123.1). A new layer's close must honour `bkSnap` too.
- **Days and empty states (v0.102.0, from the UI audit).** A day that ended early is a gold disc filled as far as the fast got (`--p` on the day, unlit part `--disc-u`), never an orange or red ring. The tapped day opens inside the calendar card (`#dayd`) with its own Edit or Add button; there is no floating button. At rest, Today's readout is the plan's time, dimmed (`.big.set`), with "Ready" or "First fast" above it. An empty state leads with an example of the real thing marked "Example" (a picture, `aria-hidden`, nothing tappable), says one sentence, and keeps its button at the bottom. Checked by `tests/days-detail.test.js` and `tests/firstfast.test.js`.
- **Today's vertical layout** uses weighted spacers (`.sp`, flex 1 : .5 : 1.5). When you change it, check 440x956, 390x844 and 375x667.
- **Wait for a pick.** TEEBO often publishes design options and chooses a letter. Do not build an option until it has been picked.

## Language: English and Chinese

Every user-visible string ships in English and Simplified Chinese (use the `L(en, zh)` helper in `js/app.js`; `data-zh` on the concept page). Add both in the same change, check the Chinese for length (it must not clip), and keep the tone calm.

## Product guardrails

These protect people who fast, and they are not up for trade-off:

- **Never share weight.** If weight is ever tracked, it is never shown to friends, groups or anyone else. The one exception Tengbo approved (2026-11-06) is the opt-in "Compare with others": only the change in percent at about day 30, 60 and 90, anonymous, with an average shown only when at least 30 people have a value, and no rank when someone is slower (see `docs/legal.md`).
- **Never push past the person's own plan.** No nudge either way, nothing that grows past the goal. After the goal the timer keeps counting quietly; the app does not urge people to stop or to continue. Ending early stays kind (no red).
- **No food logging and no AI coach.** They were left out on purpose. Do not add them.
- **No health or weight gamification.** No fat-burn stages, no body or scale imagery. Rewards are for consistency, never for longer fasts. "What is happening now" (v0.103.0, Tengbo's pick on 2026-11-11) is information, not a game: it describes the usual course of a fast in careful, sourced words, rewards nothing, marks no stage as a goal, shows no stage beyond the plan, and its line on Today never says fat, weight, calories or burning. Keep it that way.
- **Long fasts stay gated.** First-timers unlock 24 h and 36 h with progress (24 h: 6 fasts of 16 h over 2 weeks; 36 h: a 24 h fast and 2 more weeks), and a safety flag (Care mode) means they are never offered. People who answered "fasted before" get both from the start (v0.98.0), but choosing one always shows the amber warning and buzz ("only if you have done it before, not as a first time") with the advice of one 24 h fast a week and two 36 h a month at most. The rules live in `js/core.js` (`longStatus`, `longNote`) and are described in the CHANGELOG; do not loosen them further. The numbers are product judgement and still need a doctor or dietitian review.
- **Solo first.** Fasting alone is the main experience. Friends and groups are a small optional extra (the fourth tab, never on Today); they never share weight, hours, times, place or a streak, and nothing pushes anyone past their own plan.
- **Privacy.** Location is used on the phone only, never uploaded or shared. Never say "where you are". Ramadan and other sacred fasts are free, calm, dry-fast aware, and the app never presents itself as a religious authority.

## Do not

- Add a build step, a framework or a dependency without asking.
- Commit secrets, keys, personal data or exports.
- Skip hooks or checks, rewrite history on `main`, or force-push.
- Change the product name, "Lightly" in English and "轻伴" in Chinese.
