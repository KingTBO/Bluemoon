# Seeing the body change: evidence instead of claims

Status: **a feasibility check and three proposals, nothing built** (Tengbo, 2026-12-13: "先核实可行性，再出方案。这一步不写代码、不出图"). Two things started it: Tengbo's own sense that "Your body now" (digesting, stored sugar, the flame) could be better, and testers saying the three small signs under Today's curve are hard to read. The brief this answers came through WorkBuddy; its rules are kept below where they hold, and marked where they collide with decisions Tengbo already made.

The idea: people want proof that something is happening in their body, and the app may not make a health claim. So the proof has to be **their own record** (a position, a comparison with themselves, a reading, a trace), never a promise about what fasting does.

## 1. What the code has today (checked against the native branch at 0.245.0)

### 1.1 "How did it feel" (Easy / Okay / Hard)

- Stored on each fast as `feel`: `mobile/lib/core/fasts.dart:12` (`final String? feel`), kept in the backup (`toJson`, `:38`). Values `easy`, `ok`, `hard` (`feels`, `:57`); `feelOf` (`:58`) and `feelCount` (`:60-70`) already count them over any list of fasts.
- So "M easy of your last N" is a one-line computation on data that exists: `feelCount(finished(s.fasts).takeLast(N))`.
- Shown today only on the fast itself: the day row in Days ("felt easy", `mobile/lib/screens/days.dart:873`, `:895`) and in "Your last fast".
- **A standing rule stands in the way:** the comment at `fasts.dart:57` says "nothing rewards or reads it for a rule", and `docs/design-decisions.md` (How did it feel) says "the app says nothing back about the answer". A count of answers is a reading of them, not a reward, and it says something back. Using it needs Tengbo's explicit yes; a proposal that uses it says so.

### 1.2 Fields that allow "compared with your past self"

- Each fast: `start`, `end`, `goalH`, `plan`, `feel` (`fasts.dart:6-15`). Hours: `hours` (`:52`); reached its goal: `isDone` (`:55`, one minute of grace).
- Already aggregated in `mobile/lib/core/days.dart`: `finished` (`:194`), `totals` (`:210`), `avgOf` (`:221`), `weekAvgs` (`:233`), `monthAvgs` (`:249`), `monthRecap` (`:267-283`: count, hours, average, `reached`, days). Days shows totals, the average fast and the weekly or monthly bars free today (`mobile/lib/screens/days.dart:454`, `:1027`, `:1042`).
- Start-time steadiness: the data is there (every `start`, and the person's usual start `Store.usualStart`, `mobile/lib/state/store.dart:179`, with the planned next start `eatFor`/`nextPlanned`, `:445-466`), but **no code computes it**. It would be a new, small pure function ("starts within 30 minutes of 20:00: 9 of the last 12").
- Goal rate over a period: `monthRecap(...)['reached']` exists (`days.dart:282`).

### 1.3 Resting heart rate and sleep from Health

- Read by `HealthLink` (`mobile/lib/native/health.dart`): only when the person turned the switches on in Me (`_on('s')`, `_on('h')`), only **per fast**, keyed by the fast's start: `perFast: Map<int, (minutes asleep, resting heart rate?)>` (`:35-36`), kept on the phone under `lightly:health` (`:37`), never in the backup, only the last 30 days (`:38`, `_pullFasts` `:175-192`). `restingDuring` averages the readings inside a fast (`mobile/lib/core/health_math.dart:51-57`); `asleepMinutes` (`:11`) counts sleep inside it.
- Shown free on each fast in Days: "slept 6h 40m · resting heart rate 58" (`health.dart:194-201`, `days.dart:897`).
- **"Fasting day versus non-fasting day" is not possible today.** The readings for days without a fast are never kept: `_pullFasts` reads one window but stores a value only per fast. Making the split would mean keeping daily readings (new data on the phone, a privacy-policy change, GDPR special-category consent already covered by the switches, but the policy text would change), and it collides with Varun's membership brief, which lists "Fasting versus eating: sleep and resting heart rate" as a **premium** comparison (`docs/membership.md` §3 on the `teebo/membership-brief` branch, PR 509, not merged). Also, the comparison itself is a weak proof: resting heart rate moves with sleep, alcohol, illness and training more than with a 16-hour fast. Not proposed below.

### 1.4 What Today may say during a fast

- The line under the timer goes through `_tip` (`mobile/lib/screens/today.dart:144-159`): it speaks for six seconds when its text changes or a new hour begins, then goes quiet, unless `always`. During a fast only three texts exist: the Ramadan line (`:517`), the long-fast safety line (`:518`, repeated each hour), and after the goal "Extra time isn't scored, so end whenever you like." (`:524`). The native app has no `tipbox`/`TIPS`/`NOWTX` of the web app's kind; `TIPS` lives only in the frozen web app (`js/app.js:231`).
- The one standing thing is the "Your body now: *stage* ^" button (`today.dart:1302-1330`), shown when `showNow` (`:536`: not Care mode, not a Ramadan or sunna fast). It opens the sheet; so does a swipe up (`:337`).
- The first-time hints (`mobile/lib/ui/first_hints.dart`, order `Store.hintOrder` at `store.dart:161`) are for someone who has never fasted, one at a time, and are the only exception to "no popups on Today".
- Rule (`docs/design-decisions.md` §Messages earn their place, and CLAUDE.md "No popups on Today"): "Do not add encouraging or explaining sentences to Today during a fast". So: **nothing standing can be added**, and a six-second line only if it carries a fact the person needs then. None of the proposals below touches Today.

### 1.5 The stage table and its places for a sentence

- Stages: `mobile/lib/core/sun.dart:228-258`: `body` = digest 0-4 h, settle 4-8, sugar 8-12, switch 12-18, fat 18-24, long 24+; `bodyStage`, `bodyShown` (stages beyond the plan are never listed).
- Words: `nowTx` in `mobile/lib/screens/body_sheet.dart:26-70`, four strings per stage: `n` name, `s` the name in a sentence, `t` the explanation, `m` "You may notice". **`m` is empty for every stage except `sugar`** (`:31`, `:37`, `:52`, `:58`; the one text at `:43`). The sheet draws it under its own heading (`:277-279`) whenever it is not empty. That slot is the natural place for one sentence per stage, already designed, already tested, no layout change.
- The sheet also has: the stage name and "since" (`:198-200`), the drawn fuel picture (`:205-225`, "drawn, not measured"), the in-stage bar with "Goal" or "Next about" (`:280-310`), the list of this fast's stages (`:366`), the autophagy note (`:372`) and the sources (`:375`).
- **The three signs under the curve** (the testers' complaint): `stageMarks` (`mobile/lib/core/fuel.dart:40-46`) puts a sign where each stage begins inside the plan, so a 16:8 plan shows three: waves at 4 h (settle), a hexagon at 8 h (stored sugar), a flame at 12 h (fat burning speeds up). `TrackPainter` draws them (`mobile/lib/ui/today_parts.dart:121-134`) **with no label and no tap target of their own**; the only way to learn their names is the sheet's stage list (`body_sheet.dart:366`). The complaint is well founded: a hexagon and two waves name nothing by themselves.

### 1.6 Words already in the app that the brief forbids

The brief bans "燃脂、脂肪、代谢、排毒、自噬、卡路里、加速、更快、突破". The app already says, by Tengbo's own picks of 2026-12-03 (`docs/design-decisions.md` §Your body now): "Fat burning speeds up" / 脂肪燃烧加快 as a stage name (`body_sheet.dart:46`), "Fat burning sped up for 4 h of this fast" in Your last fast (`last_fast_sheet.dart:178`), and "Fat burning" / 燃脂中 on the lock screen and Dynamic Island. Autophagy appears once, to say it is **not** on the list (`body_sheet.dart:372`). These are general information with sources, not claims about this person, and the existing rules keep them that way ("speeds up", never "starts"; no numbers; nothing past the goal; none in Care mode). **This document does not propose removing them.** Everything new below keeps to the stricter list anyway (no fat, burning, metabolism, calories, faster, breakthrough, plateau), so the new words never lean on the old ones. If Tengbo wants the old stage names changed too, that is a separate pick from pictures.

## 2. Three proposals

Common rules for all three (from the brief and from CLAUDE.md): no claim about what fasting does to this person; no new standing text on Today during a fast; no badge, rank, score or streak-style count; anything inferred (not the person's own numbers) is worded so the inference shows ("usually", "most", "of your last"); none in Care mode; none for Ramadan or sunna fasts; free for good (membership.md §2, never §3); English and 中文 together.

### Proposal A · "Your last fast", with your own record beside it

- **Where:** the "Your last fast" sheet (`mobile/lib/screens/last_fast_sheet.dart`), a small block under the hero card, above the stages. The same sheet already opens from Today's swipe up after a fast and from the "Last fast" line in the eating window, so nothing new opens by itself. Optionally the same lines in the sheet that opens when a fast ends (`mobile/lib/screens/today_sheets.dart`, the `_EndSheet`), where "Eating again" went in 0.245.0.
- **When:** every time the sheet is opened, for the fast it shows. It is a record, not a message, so it never "stops after N times"; it simply is not there when the numbers are too few.
- **Lines (at most three, each with its own threshold, each dropped on its own):**
  1. *Position:* "Your 12th fast that reached its goal." Needs `isDone` over `finished(fasts)`; shown from the 3rd such fast (1st and 2nd read as a count-up).
  2. *Steadiness:* "Started 20:05. Your last 10 started within 25 minutes of each other." Needs ≥ 8 finished everyday fasts in the last 30 days and a spread under 90 minutes (a wider spread says nothing kind; the line is left out, never "your starts are all over the place").
  3. *Feel:* "Felt easy, like 6 of your last 8." Needs ≥ 5 answered of the last 8, and Tengbo's yes on reading the feel answers at all (§1.1).
- **Data:** all present (`start`, `end`, `goalH`, `feel`). One new pure function for the spread (and tests), nothing kept that is not kept today.
- **Too few samples:** fewer than the threshold, the line is not drawn. No "you're improving" from n = 2; no line ever compares with "last month" (that is proposal B's ground and the membership brief's).
- **Where it could be misread as a health claim:** "12th fast" can read as a score. It is kept a plain count, in the same type as the times under it, no tick, no colour, no "well done"; and "reached its goal" names the person's own plan, not an effect. "Felt easy" is the person's own word, repeated.
- **Copy samples**
  - EN: "Your 12th fast that reached its goal." / "Started 20:05. Your last 10 started within 25 minutes of each other." / "Felt easy, like 6 of your last 8."
  - 中文: 「这是你第 12 次达成目标的断食。」 / 「20:05 开始。最近 10 次都在前后 25 分钟内开始。」 / 「感觉轻松，最近 8 次里有 6 次也是。」

### Proposal B · Days: this month beside last month

- **Where:** the totals card at the top of Days (`mobile/lib/screens/days.dart:454`), one more row under "Average fast": the same three numbers for this month and the month before, side by side. No new screen.
- **When:** always there once both months qualify; it is part of the record. Nothing pops.
- **Numbers:** fasts that reached their goal "11 of 12 · last month 9 of 12" (`monthRecap[...]['reached']`), average fast "16.1 h · last month 15.4 h" (`monthAvgs`), and the start spread as in A. Numbers only, no arrow, no colour, no "up"/"better".
- **Data:** present, all in `core/days.dart`. The spread needs the same new function as A.
- **Too few samples:** both months need ≥ 6 everyday fasts (`everyday()` leaves Ramadan and sunna fasts out, as the totals do). Otherwise the row is absent, not "not enough data yet".
- **Where it could be misread:** a pair of numbers invites "I am getting better", which slides into "fasting is working on me". Also the sharpest **conflict with the membership brief**: §3 lists "Monthly report" and "Best start times" as premium and §4 draws the line at "what is calculated for this person: their trend". A month-on-month row is a trend. If Tengbo wants B, §2 and §3 of `docs/membership.md` must be changed together, with Varun.
- **Copy samples**
  - EN: "Reached the goal 11 of 12 times · last month 9 of 12" / "Average fast 16.1 h · last month 15.4 h" / "Most starts within 20 minutes of 20:00 · last month 35"
  - 中文: 「达成目标 12 次中 11 次 · 上月 12 次中 9 次」 / 「平均断食 16.1 小时 · 上月 15.4 小时」 / 「多数在 20:00 前后 20 分钟内开始 · 上月 35 分钟」

### Proposal C · The signs explain themselves, and each stage says what you may notice

- **Where:** two small things in places that exist. (1) Under Today's curve, the lit sign gets its stage name in small type beneath it (`TrackPainter`, `today_parts.dart:121-134`), the way prayer dots already carry a label (`:136-149`); the unlit signs stay wordless. (2) In "Your body now", the empty "You may notice" slot (`nowTx[...].m`, `body_sheet.dart:31-58`) gets one sentence for every stage, and the stage list (`:366`) shows each sign beside its name, so the three glyphs are learned once.
- **When:** the name under the lit sign is part of the curve, not a message, so it is always there while a stage is lit; it adds no height and no popup. The sentences live in the sheet only.
- **Data:** none. This is general information, like the rest of the sheet, with the same sources at its foot.
- **Too few samples:** not applicable; nothing is inferred about the person.
- **Where it could be misread:** "You may notice" sentences are the one place where a careful phrase turns into a promise ("you will feel lighter"). They must describe what people commonly notice, hedged and bodily ("hunger often comes and goes"), never a result (weight, energy "boost", "clearer head"), and never a number. The name under the lit sign is the existing stage name, so it inherits §1.6.
- **Honest limit:** C answers the testers' complaint and makes the sheet kinder, but it gives no evidence from the person's own record. It is the floor, not the answer to "let me see my body change".
- **Copy samples** (the `m` lines; the sign label is the existing stage name)
  - EN: settle "Many people feel ordinary here; the last meal is still with you." / sugar (exists) "Hunger often comes around your usual mealtimes, then eases." / switch "Hunger tends to come in waves and pass. Thirst can read as hunger: drink first."
  - 中文: 回落平稳 「这时多数人没什么特别感觉，上一餐还在起作用。」 / 动用储存的糖（已有）「饥饿感常在平时吃饭的时间出现，过一会儿会减轻。」 / 脂肪燃烧加快 「饥饿感往往一阵一阵，会过去。口渴有时像饿，先喝水。」

Not proposed: anything on Today during a fast (rule), the Health fasting-day/non-fasting-day split (not possible with what is kept, weak as proof, premium in the brief), a "progress" line from fewer than the thresholds above, and any new badge or count that grows.

## 3. Side by side

| | A · Your last fast, your own record | B · Days, this month beside last | C · Signs named, stages say what you may notice |
|---|---|---|---|
| Change | Small: one block in an existing sheet, one pure function + tests | Small to medium: one row in the totals card, same function | Small: labels in `TrackPainter`, five strings, a legend in the sheet |
| Risk | Low. One rule to settle first (reading the feel answers, §1.1) | Highest: a trend, a direct collision with membership §3/§4; invites "it's working" | Lowest; the only risk is the wording of the `m` lines |
| Today | None. Opens from the swipe up people already use | None | A name under the lit sign on the curve; no new line, no height, no popup (needs Tengbo's eye, since Today is the quiet screen) |
| New data | None kept; one computation | None kept; one computation | None |
| Evidence from the person's own record | Yes, per fast | Yes, per month | No |
| Free for good | Must be written into membership §2 | Must be written into §2 **and** taken out of §3's "Monthly report / best start times" | Already covered by §2 ("Your body now: stages and the flame") |

## 4. Recommendation

**A, with C's two small fixes alongside.** A gives the thing people asked for, a sign that their own record is moving, from numbers that already exist, in a sheet that already opens itself after every fast, with no trend and no month, so it stays on the free side of Varun's line without a fight. C fixes the three signs testers cannot read and fills the empty "You may notice" slots, which costs nothing and should have been done anyway. B is the one to leave: it is a monthly report in a row, the membership brief has already put that on the paid side, and a month-on-month pair is the wording most likely to be read as "fasting is working on my body".

Before A is built, one decision is Tengbo's alone: may the app count the Easy/Okay/Hard answers back to the person? If no, A ships with lines 1 and 2 only.

## 5. What goes where once something is picked

- `docs/membership.md` §2 (always free), in Varun's draft (PR 509, branch `teebo/membership-brief`, not merged; it is his to edit): add one row, "Your own record beside a fast (count, start steadiness, your own feel answers) · `mobile/lib/screens/last_fast_sheet.dart` · A person's own record (decision 2026-11-30)". Nothing from here may be listed in §3.
- `docs/design-decisions.md` §Your body now, and CLAUDE.md's product rules: the thresholds and the no-trend rule, in the same pull request as the code.
- Tests: `mobile/test/last_fast_sheet_test.dart` (the lines appear and disappear at the thresholds, 中文, Care mode, Ramadan), `body_sheet_test.dart` (every stage has its `m` line), `alignment_test.dart` (the label under the lit sign).
- Pictures of A and C before building, light and dark, English and 中文, for Tengbo to pick (CLAUDE.md: "show pictures of two or three options").

## 6. Decided (Tengbo, 2026-12-13)

- **No names on the signs.** The stage signs stay pictures, under Today's curve and outside the app; a word beside or under them "看着实在是太乱了". Proposal C's label under the lit sign and the legend are dropped.
- **"You may notice" in "Your body now" stays** (already in the app since 0.246.2).
- **Proposal A, your own record beside a fast, is not built now.** Tengbo sees it as a premium feature: when premium ships, free users may see a locked preview in that place ("如果买了会员 在这里栏 你还可以看到更多的信息 但是要解锁"). Not before premium, and nothing locked shows until then. This takes the place of §5's line for `docs/membership.md` §2: that row is not added; the premium team (Varun) decides where it lands in §3.
- Proposal B stays out.
