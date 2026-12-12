# Membership 会员 — draft brief

Status: draft, not approved. Owner: Tengbo. Premium is Varun's area (he leads the ideas and their execution; Tengbo and the team approve), so this is **a draft for Varun to review**. Nothing here is built yet.
This is a product brief, not a spec. It decides *what* is sold and *what never is*.
It does not decide prices, screens or dates.

Written 2026-12-12 at Tengbo's request (skeleton drafted with WorkBuddy: check feasibility first, write no feature code).

## 0. How to read this

Every claim below needs a source, of one of two kinds:

- **Code or docs:** `path:line` in this repository (lines as of native 0.242.0, commit 29f0674).
- **Decision:** something Tengbo already decided in a conversation that is not in the repository yet, cited as *Decision (Tengbo, date)*. This brief is the first place those decisions are written down in the repository; Varun and Tengbo should check that each is quoted right.

A claim with neither is a guess and is marked **待确认**. Where the skeleton's rules and an earlier decision disagree, the decision stands and the clash is listed in §10, not settled here.

## 1. The problem it solves

Today Bluemoon / 轻伴 records every fast and shows it back: the fast itself, the calendar, the total hours and the average fast (`mobile/lib/core/days.dart:199`, `mobile/lib/screens/days.dart:33-35`). What it cannot do is tell a person what their weeks and months **add up to**: whether their fasts are getting steadier, which start times work for them, how their weight or sleep moves alongside, or how a shift rota fits a plan. It also cannot hold what they eat or drink. A membership lets a person who wants that depth get it, paid for by them rather than by ads (`CLAUDE.md:37`), while the person who only wants a calm timer keeps everything they have today.

## 2. Always free (the list that cannot shrink)

Rule: anything a person can do today stays free tomorrow. This list is the definition of "never". A change that moves an item from this table into §3 is rejected, not debated. It matches *Decision (Tengbo, 2026-11-30): "Your numbers are always free; Plus shows what they add up to over time"*, and never time-limit a person's own history, never lock what was free.

| Feature | Where it lives in code | Why it must stay free |
|---|---|---|
| The timer, the Moon and Sun on Today, the close-up | `mobile/lib/screens/today.dart:56` | It is the app. A fasting timer behind a paywall is a demo. |
| Every plan, the first-timer ladder | `mobile/lib/core/unlocks.dart:169` | Plans are the habit itself; `CLAUDE.md` first-timers' plans rule. |
| Long-fast gating and its warnings | `mobile/lib/state/store.dart:499`, `CLAUDE.md:41` | Safety. Never sold. |
| Care mode | `mobile/lib/core/fasts.dart:86`, `CLAUDE.md:40` | Safety for people whose health answers call for it. |
| Ramadan mode, prayer times, Qibla | `mobile/lib/state/ram.dart:36`, `CLAUDE.md:43` | "Ramadan mode is free"; faith is never sold. |
| Days: history, calendar, totals, average fast | `mobile/lib/screens/days.dart:90`, `mobile/lib/core/days.dart:199` | A person's own record, with no time limit (decision 2026-11-30). |
| Your last fast summary | `mobile/lib/screens/last_fast_sheet.dart:39` | Part of a person's own record. |
| Your body now: stages and the flame | `mobile/lib/screens/body_sheet.dart:71`, `mobile/lib/core/fuel.dart:40`, `:50` | General information, true for everyone (§4). |
| Days in a row and cheat days | `mobile/lib/core/days.dart:96`, `mobile/lib/screens/today_sheets.dart:419` | Already free; "rewards are for consistency" (`AGENTS.md`, Hard limits). |
| Friends, groups, Cheers | `mobile/lib/screens/friends.dart:59` | Already free; a social feature behind a paywall splits groups. |
| Sign-in and backup | `mobile/lib/cloud/cloud.dart:468`, `supabase/schema.sql:4` | Losing your history must never cost money. |
| Import and export | `mobile/lib/screens/me.dart:254-255`, `mobile/lib/screens/import_sheets.dart:557` | Your data leaves with you, free. |
| Setup's starting point and About you | `mobile/lib/screens/me_sheets.dart:1071` | Comment there: "the starting point from setup (free)". |
| Health read-outs on each fast (sleep, resting heart rate, newest weight) | `mobile/lib/native/health.dart:13-22` | "Your numbers are always free" (decision 2026-11-30). |
| Reminders, Live Activity, widgets, Moon wallpaper, sounds | `mobile/lib/native/notify.dart:32`, `live.dart:29`, `home_widgets.dart:36`, `wallpaper.dart:35` | Already free and they carry the running fast. |
| Send feedback | `CLAUDE.md` (Send feedback) | Hearing from people is our need, not theirs. |

## 3. Candidate premium (new value only)

Forbidden in this section: ads, AI of any kind (`CLAUDE.md:37`), grades or ranks between people, anything promising weight loss (`docs/store-listing.md:5`), anything that pushes a person past their own plan (`CLAUDE.md:39`), anything that interrupts Today during a fast (`CLAUDE.md:38`).

The list follows *Decision (Tengbo, 2026-11-21, 2026-11-29, 2026-12-08, 2026-12-09)*. Two ideas (PDF for a doctor, skins and themes) were ideas, not decisions.

| Idea | What data it needs | Does that data exist today | Why it is new value, not a locked door |
|---|---|---|---|
| Monthly report | A month of fasts | Yes: `mobile/lib/core/fasts.dart:6-9` (each fast's start and end); Days already plans "last month's recap" as later work, `mobile/lib/screens/days.dart:35` | Nothing like it is free today; history itself stays free. |
| Year in review | A year of fasts | Yes, same as above | New. |
| Best start times | Start times of finished fasts | Yes, `mobile/lib/core/fasts.dart:8` | New: a pattern worked out for this person. |
| Monthly weight check-in and weight trend | A weight per month; a history of weights | Partly. The starting weight: `mobile/lib/state/store.dart:192`. Health weights are read: `mobile/lib/native/health.dart:143`. A kept list of weigh-ins in the app: **待确认** (none found in `store.dart`). | Removed from the free app on 2026-11-29 before launch, so nobody loses it (`mobile/lib/screens/me.dart:165`). The latest weight stays free. |
| Fasting versus eating: sleep and resting heart rate | Health readings per fast | Yes, `mobile/lib/native/health.dart:19-20` | The readings stay free on each fast; the comparison over time is new. |
| Food and water log, with calories | Food and water entries | No, new | New. Off by default, never on Today or Friends, hidden in Care mode (decision 2026-12-09). Calories: see §10.1. |
| Shift calendar | A rota | No, new | New (decision 2026-12-08). |
| Fasting Coach (rules-based, no AI) | Fasts over weeks | Yes | New. Says "fast more" only when someone fasts very little (decision 2026-12-09); see §10.2. |
| "Take a break" suggestion | Fasts over weeks | Yes | New on top of the free safety (gating, Care mode). See §10.3. |
| Research-based education library | Written content, checked by a person | No, new | See §10.4: this is general information. |
| PDF for a doctor (idea) | Fasts, Health readings | Yes | New. Not decided. |
| Moon and Sun skins, themes, app icons (idea) | None | n/a | Cosmetic. Not decided. |

## 4. The line: general information vs personal insight

- **Free:** what is true for everyone: stage descriptions, safety notes, how a plan works.
- **Paid:** what is calculated *for this person*: their trend, their pattern, their suggestion.

The first is knowledge, the second is a service.

| §3 idea | Side of the line |
|---|---|
| Monthly report, year in review, best start times | Personal → paid |
| Weight check-in and trend; sleep and heart rate comparison | Personal → paid (the raw numbers stay free, §2) |
| Food and water log | A new tool, personal → paid |
| Shift calendar | Personal → paid |
| Fasting Coach | Personal → paid |
| "Take a break" | Personal → paid, but it touches safety: §10.3 |
| Education library | **General → free by this line**, but decided premium: §10.4 |
| PDF for a doctor | Personal → paid |
| Skins and themes | Neither: cosmetic. If sold, they must never change what the sky means. |

## 5. Where the paywall may appear

May appear:

- A **Membership** row in Me, which opens the offer.
- At the door of a paid feature, when the person taps it themselves (for example a "Your month" card at the bottom of Days once a month has ended, in the place Days already keeps for the recap, `mobile/lib/screens/days.dart:35`). Exact screens: pictures first, Tengbo picks (`CLAUDE.md:14`).

Never:

- **Today**, during a fast or not: "No popups on Today" (`CLAUDE.md:38`).
- During **setup** (setup has no sign-in step either, `CLAUDE.md:32`), or for anyone in **Care mode** (`CLAUDE.md:40`).
- In **Ramadan mode** screens (`CLAUDE.md:43`), Friends, the lock screen, the Live Activity, widgets or the wallpaper.
- In a **notification**: notifications are only about the person's own fast or their friends (`AGENTS.md`, Hard limits, "Rules for any new notification").
- In front of a **running fast**: nothing paid may block starting, seeing or ending a fast.
- To someone who **already paid**, or who closed it: once per door, then quiet.

## 6. Technical path

- **Stores.** iPhone: StoreKit 2, Apple's in-app purchase, the only allowed way to sell digital goods there (App Review Guideline 3.1.1). **Android (Bluemoon only):** Google Play Billing, which Google requires for digital goods; the skeleton's "StoreKit 2 only" covers iPhone. 轻伴 sells on iPhone only (decision 2026-12-08), and 轻伴 has no Android build anyway. Both editions are the same code (`mobile/lib/core/edition.dart:20`); 轻伴's products live in its own App Store Connect record, priced ¥25 / ¥128 (decision 2026-12-09), Bluemoon's $9.99 / $49.99 (decision 2026-12-08), no lifetime.
- **Flutter package.** `in_app_purchase` (the Flutter team's own plugin, StoreKit 2 and Play Billing) adds no third-party service. **待确认** with Varun before choosing.
- **Third-party billing SDKs.** The price model of 2026-12-08 assumed RevenueCat (1% of revenue). Recommendation: **never in 轻伴**: it would be a new SDK on the filing's list (`docs/china-edition.md:181-186` shows the one SDK 轻伴 lists today) and would send purchase data abroad. In Bluemoon, only if Varun wants its cross-platform sync and charts enough to justify the fee and the privacy-policy line; otherwise drop it. **待确认** (Varun).
- **Entitlement storage.** None exists today (no table in `supabase/` mentions purchases). It must **not** go into `lightly_state`: the person's own app can write that row (`supabase/schema.sql:20`), so they could grant themselves membership. If a server copy is needed (iPhone to Android, or a new phone), it goes in its own table that no client can write, filled only by a server function that checks the store's signed answer, the same lock-down pattern as `supabase/trend.sql:14-24`. 轻伴's copy would live on its own China server. At launch the app asks the phone's store first (StoreKit 2's current entitlements, Play's purchases) and keeps the answer in the phone's settings (`mobile/lib/state/store.dart:44`) only as a hint.
- **Signed out.** Every feature works signed out (`CLAUDE.md:32`), so buying must not need our sign-in: the purchase belongs to the Apple ID or Google account, and a **Restore purchases** button brings it back. 轻伴 is always signed in already (`mobile/lib/cloud/cloud.dart:166`).
- **Offline.** StoreKit 2 entitlements are signed and checked on the phone, and Play keeps purchases on the phone, so membership works offline until the paid period ends. How long to honour it past that with no network: **待确认** (suggest a few days' grace).
- **When membership ends.** Everything the person saved stays theirs and visible (food entries, weigh-ins); only the paid views stop (decision 2026-11-30). Export keeps working (`mobile/lib/screens/import_sheets.dart:557`).

## 7. Compliance

- **Auto-renew shown plainly before purchase** (Guideline 3.1.2): price, length, what is included, that it renews until cancelled, how to cancel, links to terms and privacy. Never a pre-ticked box.
- **China auto-renew rules.** Shenzhen's guidance of July 2026 for platforms bans default ticks and asks for a clear reminder 5 days before a renewal charge; national rules are tightening (2025 news). Whether Apple's own renewal emails meet this for an App Store purchase, and what 轻伴 must show itself: **待确认** (阿里云 / a lawyer).
- **Personal filing.** 轻伴's APP备案 is in Tengbo's personal name, which is meant for non-commercial use. Whether selling a subscription needs the filing moved to a company first: **待确认** (阿里云, before 轻伴 sells anything).
- **Guideline 5.1.1.** 轻伴 argues that its phone sign-in is required by China's Cybersecurity Law, Article 24 (`docs/china-edition.md:269-271`). Membership does not change that argument and must not be given as a reason to sign in. In Bluemoon, buying without signing in keeps 5.1.1(v) safe (Apple rejects apps that force registration to buy).
- **Words.** No 最 or 第一 (China's Advertising Law bans superlatives), no medical or weight-loss promise (`docs/store-listing.md:5`). The store line "No AI." (`docs/store-listing.md:32`, `:61`) becomes "No AI in the app" (decision 2026-12-08), not yet changed.
- **Privacy pages.** `docs/legal.md` and 轻伴's PIPL policy must say what a purchase shares (the store's receipt, an anonymous transaction id) before the first sale. **待确认** wording.

## 8. Phasing

**The one smallest paid point: the monthly report.**

Why it goes first: it needs no new data (the fasts are already there, §3) and no new health claim; it sits on the paid side of §4; its door (a "Your month" card in Days at a month's end) is already planned and is not on Today. Premium is planned for April to May 2027 (decision 2026-12-08), when early users will have two or three months of fasts.

The signal that it works: of the people who open last month's card, how many start a membership, and how many of them renew after the first month. The starting model assumed 3% of monthly users paying, about 200 payers by the end of July (decision 2026-12-08); those numbers are what to compare against.

## 9. Risks and what we will not do

- Charging for a habit we gave away free (§2 forbids it).
- Making the free tier feel like a demo: no greyed-out or blurred tiles in free screens, no locks sprinkled through the app.
- A paywall that reads as pressure: no countdowns, "last chance", streak-loss threats or offers timed to a fast.
- Selling safety: gating, warnings and Care mode stay free whatever the coach does.
- Letting a lapsed member lose their own data.
- Different rules for the two editions without saying so: 轻伴 and Bluemoon follow the same lists.

## 10. Open questions

1. **Calories** in the food log (decided yes, 2026-12-09) beside the flame's rule "no calories or numbers" (`AGENTS.md`, Hard limits). Is the flame rule only about the flame? — Tengbo.
2. **Coach saying "fast more"** (decided 2026-12-09) beside "No streak-at-risk or come-back nudges" (`CLAUDE.md:39`). Where exactly is the line? — Tengbo, Varun.
3. **"Take a break" as paid** (decided 2026-12-09) beside "safety and faith never paywalled" (decision 2026-11-21). Today's free safety stays; is the suggestion safety or insight? — Tengbo.
4. **Education library** is general information by §4, but was decided premium (2026-12-08). Free, paid, or split (short notes free, a full library paid)? — Tengbo, Varun.
5. Kept weigh-in list in the app (§3): exists or not? — 待确认 (code check).
6. RevenueCat in Bluemoon: yes or no? (§6) — Varun.
7. Offline grace period length (§6) — Varun.
8. Does a paid subscription need 轻伴's filing moved to a company? (§7) — 阿里云.
9. China 5-day renewal reminder: is Apple's notice enough? (§7) — a lawyer / Apple.
10. Doctor or dietitian review of the coach's thresholds: decided not needed now (2026-12-09); revisit before the coach ships? — Tengbo.
11. PDF for a doctor and skins: in or out? — Tengbo, Varun.

## 11. Evidence log

Code and docs (native 0.242.0, commit 29f0674):

- `CLAUDE.md:14` pictures first, Tengbo picks · `:32` works signed out, setup has no sign-in step · `:37` no AI, no ads · `:38` no popups on Today · `:39` never share weight, never push past the plan, no nudges · `:40` Care mode · `:41` long fasts gated · `:43` Ramadan mode is free · `:46` paid extras only as optional premium
- `AGENTS.md`, "Hard limits from design decisions": flame without calories or numbers; rules for any new notification; rewards for consistency
- `mobile/lib/core/days.dart:96` streak · `:199` totals and average
- `mobile/lib/core/edition.dart:20` the China edition switch
- `mobile/lib/core/fasts.dart:6-9` a fast's start and end · `:86` Care mode
- `mobile/lib/core/fuel.dart:40` stages · `:50` the flame from 12 h
- `mobile/lib/core/unlocks.dart:169` plan status
- `mobile/lib/cloud/cloud.dart:166` 轻伴 must sign in · `:468` backup
- `mobile/lib/native/health.dart:13-22` Health and the free/Plus rule · `:143` weights read from Health
- `mobile/lib/native/notify.dart:32`, `live.dart:29`, `home_widgets.dart:36`, `wallpaper.dart:35`
- `mobile/lib/screens/body_sheet.dart:71` Your body now
- `mobile/lib/screens/days.dart:33-35` Days, the recap left for later · `:90` Days screen
- `mobile/lib/screens/friends.dart:59`
- `mobile/lib/screens/import_sheets.dart:557` export
- `mobile/lib/screens/last_fast_sheet.dart:39`
- `mobile/lib/screens/me.dart:165` weight check-in is premium · `:254-255` import, export
- `mobile/lib/screens/me_sheets.dart:1071` starting point free, check-ins premium
- `mobile/lib/screens/today.dart:56`
- `mobile/lib/screens/today_sheets.dart:419` cheat days
- `mobile/lib/state/ram.dart:36` Ramadan mode
- `mobile/lib/state/store.dart:44` phone settings · `:192` starting weight · `:499` long-fast status
- `docs/china-edition.md:181-186` 轻伴's one SDK · `:269-271` the 5.1.1 argument
- `docs/store-listing.md:5` no weight-loss claims · `:32`, `:61` "No AI."
- `supabase/schema.sql:4`, `:20` backup row, writable by its owner
- `supabase/trend.sql:14-24` a table no client can touch

Decisions (Tengbo, not yet in the repository before this file): 2026-11-21 food and water as optional premium, no AI, safety and faith never paywalled · 2026-11-29 monthly report and weight check-in premium · 2026-11-30 "Your numbers are always free; Plus shows what they add up to over time" · 2026-12-08 premium list, "AI drafts, people check", prices, no lifetime, 轻伴 premium iOS only, premium April to May 2027 · 2026-12-09 calories yes, coach wording, "take a break" premium, no doctor review now, 轻伴 ¥25 / ¥128.

Outside sources: [App Review Guidelines 3.1.1, 3.1.2, 5.1.1](https://developer.apple.com/app-store/review/guidelines/) · [Shenzhen auto-renew compliance guidance, July 2026](https://www.sznews.com/news/content/2026-07/08/content_32115084.htm) · [Xinhua on auto-renew, December 2025](https://www.news.cn/20251224/15db57da25134659a7190ee08285e8f6/c.html)
