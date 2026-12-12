# The web app (frozen)

The web app was frozen on 2026-12-04 (Tengbo): don't add features or fixes there, and don't port native features back to it. Everything below is kept for reference only. It moved here from AGENTS.md word for word (0.242.1); the native app's rules are in CLAUDE.md and AGENTS.md, and `mobile/test/core_parity_test.dart` still checks the native rules against `js/core.js`.

## Where it was described

- [concept/notes/index.html](concept/notes/index.html): platform and naming notes.

## What this repo is (the web app)

A real, installable web app (PWA) at the repo root, the code lives on GitHub (https://github.com/KingTBO/Bluemoon, `main` branch), with a backup copy on GitLab (https://gitlab.com/lightly-group/lightly-fasting-app); Cloudflare deploys from GitHub `main`. No build step, no framework, no dependencies except one vendored file: `js/vendor/jsQR.js` (Apache-2.0, licence beside it) reads invite QR codes from the camera and loads only when someone taps Scan QR code. Live: https://lightly-fasting-app.tengbo-zhuang.workers.dev/ (the old GitHub Pages address, https://kingtbo.github.io/Lightly-Fasting-App-Project/, is the same code and may also work again)

- `js/core.js` pure logic (sun maths, plans, long-fast unlock rules, streaks, cheat days). Unit-tested in Node. Put rules here, not in the UI.
- `js/app.js` UI and state (`localStorage` key `lightly:v1`). `css/app.css` styles. `js/sphere.js` the moon/sun.
- `js/cloud.js`, `js/config.js`, `supabase/schema.sql` optional email and Google sign-in with backup. Everything must keep working signed out. Never commit a `service_role` key or any secret; the anon key in `js/config.js` is public by design.
- `js/friends.js` the pure rules for Friends (what a phone shares, status words and discs, invite codes and links), tested by `node tests/friends.test.js`. `supabase/friends.sql` is its database (applied to the live project); its tests run with `scripts/test-friends-db.sh` on a local Postgres. The Friends brief is `docs/friends/` once merged.
- `js/friends-ui.js` the Friends tab, its group screen, join flow and sheets (the fourth tab; hidden for anyone with the eating-disorder answer); `js/qr.js` a small QR encoder for the invite (tests: `node tests/qr.test.js`, decodes with jsqr when installed with `npm i --no-save jsqr`); the browser test is `tests/friends-ui.test.js`.
- `js/import.js` imports fasts from other apps. Never put a user's export or password in the repo.
- `js/avatars.js` the profile-picture list (placeholder sky pictures designers can swap, see the comment at its top) and the crop maths. Tested by `node tests/avatars.test.js` (add `--e2e` with Playwright for the browser flow).
- `concept/` is the product landing page. `app/` is a redirect stub for an old URL; leave it.

## Run and test

Every command below is the web app's. The native app's tests: `TZ=Europe/Oslo flutter test` and `flutter analyze` from `mobile/` (CLAUDE.md, Testing).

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

## Release rules that belong to the web app and the website on `main`

5. **Concept page.** Anything people can see in the app was mirrored on the concept page (`concept/index.html`, the product landing page on `main`). Since the web app was frozen (2026-12-04) native changes are not mirrored there; change `main` only when Tengbo asks. Its text switches language with `data-zh` attributes.

6. **Merging.** TEEBO has said agents merge their own pull requests; they do not need to merge for you. That holds for the teammate too (Tengbo, 2026-12-06): Varun and his Claude merge his pull requests on green, without waiting for a review, and Tengbo's agents do not merge them unless Tengbo asks for that one. Make sure the checks pass first. If a check fails, say so in the pull request and to TEEBO before doing anything else, and never merge over a red check. After merging, wait for Cloudflare to deploy from GitHub `main` (usually a minute or two), check that `js/version.js` at https://lightly-fasting-app.tengbo-zhuang.workers.dev/js/version.js shows the new version, then say what shipped and ask TEEBO to verify it live. Anything that is not a Lightly pull request still needs TEEBO's go-ahead. **Version tag.** Every release also gets a tag `v<version>` and a GitHub Release (its notes are the CHANGELOG entry, made by `scripts/release-notes.sh`), created automatically by the Version tags action (`.github/workflows/version-tags.yml`) when the change reaches `main`. After merging, confirm the tag and release exist (https://github.com/KingTBO/Bluemoon/releases, or the Actions tab, Version tags); if the action failed, say so in the pull request. Never move or delete an existing tag.

## Design rules of the web app

- **Alignment (checked by `qa/run-app.js`):** 16 px side margin, tap targets of at least 44 pt (except standard switches and inline links), icons centred with their labels, no clipped text, nothing outside the phone. Text contrast must meet WCAG AA in light and dark.
- **One look per control (v0.101.0, from the UI audit).** Yellow is for actions: Start and the main button of a sheet. While a fast runs the main button is glass (`.act.end`), so the moon or sun stays the loudest thing on Today. The selected tab is a neutral pill on every tab and under every sky. Switches are yellow everywhere. Three button kinds only: main (`.btn`), secondary (`.btn.sec`, also for Cancel) and destructive (`.btn.red`); there is no black button. A row's arrow sits at the right edge. Checked by `tests/quiet-ui.test.js`.
- **The strip under the page on iPhone (v0.102.1).** From the Home Screen, iOS 26 and 27 lay the page out one status bar shorter than the screen (WebKit bug 313800) and leave a strip below it. Nothing can be drawn there and the page cannot be stretched into it (v0.38.1 tried and the tab bar was cut off). The strip only takes the html background colour, so `chrome()` sets that to the colour of the page's bottom edge (`edgeColour()`: `--sky2` on Today, `--bg` on the other tabs, then whatever sheet, dim or recap lies over the edge) whenever `shortPage()` finds the gap (`html.short`). Anything new that can cover the bottom edge must be a layer `edgeColour()` knows, and nothing may be cut off at that edge (shadows end above it). Elsewhere `chrome()` keeps the top colour, which Android uses for its status bar.
- **The phone's Back (v0.112.1).** Android's back button and the iPhone's edge swipe walk the browser history, so every layer a person can be "inside" is one history entry: another tab than Today, an open Friends group (two or more groups), the recap, a sheet, a step of setup. `bkWant()` in `js/app.js` counts them and `goBack()` closes the top one; `backSync()` adds or takes away entries to match (call it whenever such a layer opens or closes). Anything new that opens over the page (a sheet-like layer, a full-screen page) must be counted in `bkWant()` and closed in `goBack()`, or Back will skip it or leave the app. Never call `history.pushState` or `replaceState(null, ...)` anywhere else: keep `history.state`. Back on Today must still leave the app at the first press. When the phone draws its own Back animation (`IOS`, or `hasUAVisualTransition` on Android Chrome), `bkSnap` is true while `goBack()` runs: the layer must close in the same frame, with no transition, entrance animation or `requestAnimationFrame` wait, or the swiped-away screen flashes back after the swipe (v0.123.1). A new layer's close must honour `bkSnap` too.
- **Days and empty states (v0.102.0, from the UI audit).** A day that ended early is a gold disc filled as far as the fast got (`--p` on the day, unlit part `--disc-u`), never an orange or red ring. The tapped day opens inside the calendar card (`#dayd`) with its own Edit or Add button; there is no floating button. At rest, Today's readout is the plan's time, dimmed (`.big.set`), with "Ready" or "First fast" above it. An empty state leads with an example of the real thing marked "Example" (a picture, `aria-hidden`, nothing tappable), says one sentence, and keeps its button at the bottom. Checked by `tests/days-detail.test.js` and `tests/firstfast.test.js`.
- **Today's vertical layout** uses weighted spacers (`.sp`, flex 1 : .5 : 1.5). When you change it, check 440x956, 390x844 and 375x667.

## Do not

- Add a build step, a framework or a dependency to the web app without asking. (Flutter for `mobile/` was approved on 2026-11-26; new Flutter packages still need a reason in the pull request.)
