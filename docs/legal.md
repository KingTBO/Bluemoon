# Privacy policy and terms: how they work, and what is still open

Public pages (English and 中文, switch at the top, or add `?lang=zh`):

- Privacy Policy: https://bluemoonfast.com/privacy/
- Terms of Use: https://bluemoonfast.com/terms/

Both are **drafts for a lawyer to review**, marked so at the top. They are written from what the app really does (checked in the code on 2 November 2026) and are not legal advice. The files are plain HTML (`privacy/index.html`, `terms/index.html`), styled by `legal/legal.css`, language switch in `legal/legal.js`. The Me tab links to them (About group) and so do the delete-account page and the concept page.

## Real data practices the privacy page is based on (re-check when these change)

- Signed out: everything lives in the phone's own storage (`localStorage` key `lightly:v1`). Nothing is sent to us.
- Location: the phone gives coordinates, rounded to 0.01 degree, used only on the phone for sunrise and sunset. `scrub()` in `js/cloud.js` removes them from every backup and sign-in link, so only a city name leaves the phone.
- Signed in: Supabase (project in Ireland, eu-west-1) holds the account (email, plus Google name and photo address if Google is used) and one `lightly_state` row per person: fasts, plan, goal, cheat days, time off, settings, display name, profile picture (256 px copy, or which sky picture), city name, and `profile.safety`.
- Care mode (v0.72.0): `profile.care` lists which safety answers apply (`preg`, `diab`, `ed`, or `earlier` for people who answered before Care mode existed), `profile.safety` is true while any is on, and `profile.careOff` holds a pending 14-day easing. The answers are health-related and are in the backup on purpose: without them a new phone would offer long fasts and streaks to someone who was meant not to see them. The privacy page says the answers are saved (it used to say only a yes/no flag was).
- Weight (v0.73.0, simplified in v0.80.0): one optional onboarding step (not asked in Care mode; nothing is saved under 18; there is no BMI cut-off since v0.84.0, because BMI is too biased to decide anything) stores `S.body` = age, weight (kg, stored precisely), height (cm), the display unit, a date and (v0.82.0, only when Male or Female was chosen; nothing is stored for Prefer not to say) `sex`: 'm', 'f' or 'x' (non-binary, added in v0.84.0). The eating-habit questions and the 30-day estimate were removed in v0.80.0 (older saved eating answers are ignored). It is only used on the phone for the monthly check-in, goes in the cloud backup with the rest of the state, and is deleted from the state before the email sign-in link is built (`pack()` in `js/cloud.js`). From v0.84.0 the check-in card has "Don't ask me again" and Me > About you has a Monthly weight check-in switch (`S.body.checkOff`); while it is off the recap has no weight card at all. From v0.74.0 the monthly recap can add an optional check-in (`S.body.checks`, one weight per month, same handling). Me > Your data > About you (was Weight and height) shows it and removes it (checks included). Never shared with friends. This is health-related data: for EU/UK users it is part of the explicit consent question (item 7 below).
- Compare with others (v0.87.0): opt-in (`S.body.share`, off by default, needs an account, never in Care mode). Only the CHANGE in percent of the starting weight at about day 30, 60 and 90 (`C.trendPoints`/`trendBuckets`, within 15 days, max 30 percent either way) is sent, by `trend_share` in `supabase/trend.sql`, into `public.weight_trend` (user id, day, percent). No weight, age, gender, name or email. No client can read the table; `trend_compare` returns an average or a ranking only when at least 30 people have a value for that day, and only to people who share. Off, "Don't ask me again", removing the weight, Erase everything and Delete account (cascade) delete the rows (`trend_leave`; an offline deletion waits in `prefs.trendLeave`). The app never celebrates a ranking for a loss of 10 percent or more, and says nothing about rank when someone is slower. TO DO before launch: Google Play Data safety must list "Health info: weight change (percent), collected, optional, not shared" and gender; the privacy page has the wording (section 4, EN and 中文); lawyer to review; EU/UK explicit consent for the comparison (item 7).
- Friends (v0.83.0 to v0.89.0, behind a preview switch until launch): with an account and only if the person starts or joins a group, the server (`supabase/friends.sql`, no client can read the tables, only the security-definer functions) holds a group name, a profile name and one of eight sky pictures, a current state (fasting / resting / idle), the plan in hours and the start time of a running fast (never returned to other members; used to work out the disc), seven day rows (outcome, progress, plan hours), Cheers (who to whom, per day; a person only sees how many they received), invites (a code that expires after 7 days), join attempts (to limit guessing) and reports. Other members never receive hours fasted, times, place, weight, health answers, the reason for resting, or a streak (there is no streak column). Leaving a group removes the person's status and Cheers there; Delete account removes everything (cascade). TO DO before launch: Google Play Data safety must list name, and "app activity" (fasting status shared with other members, optional); lawyer to review the Friends section and the terms clause; `invite_preview` is callable without an account and has no attempt limit of its own.
- No ads, no analytics, no crash reporting, no cookies, no third-party scripts or fonts. Third parties that see data: Supabase (account, backup, sign-in email), Google (only if "Continue with Google"; the app also loads the Google photo from Google), GitHub Pages (hosts the app; sees IP addresses).
- Deletion: in-app Delete account and the public delete-account page remove the account, backup and profile picture at once (Edge Function `delete-account`). See `docs/delete-account.md`.
- No weight, no food, no payments, no contacts, no microphone, and the camera only when the person taps Scan QR code in Friends (frames are decoded on the phone with the vendored jsQR, never stored or sent; Play needs the CAMERA permission and a Data safety note "no camera data collected") (the photo picker only reads the one photo chosen).

If a change touches any of these (analytics, a new field in the backup, a new service, payments, friends), update the privacy page in the same change, and the Play Data safety form.

## What only the owner can decide or supply

Highlighted `[bracketed]` items on both pages:

1. Legal entity name and postal address (Play requires the entity named on the store listing to appear in the policy).
2. A privacy contact email and a support email (also wanted on the delete-account page).
3. Governing law and court for the terms.
4. Retention periods: how long Supabase keeps database backups after a deletion (depends on the Supabase plan), and how long logs are kept.
5. Mainland China is out of scope for now (Tengbo, 2 November 2026): it needs its own project (China-hosted data, PIPL consent and local rules, a Chinese entity). The pages therefore have no China section. The Chinese-language version is for Chinese speakers anywhere else. Before ever offering Lightly in mainland China, the policy needs a China-specific rewrite.
6. The 18+ age limit (assumed in both pages).
7. For EU/UK users, explicit consent for the health-related backup: a line at sign-in ("Back up my fasts to my account; this includes health-related information") is the usual way. Not built yet; ask the lawyer for the exact words, then it is a small app change.

## Google Play steps (owner)

1. Play Console, App content, **Privacy policy**: paste the privacy URL above. It must be a public page (not a PDF), and the app must also link to it (the Me tab About group does).
2. App content, **Data safety**: must match the policy (see `docs/delete-account.md`; add that the app does not collect location off the device).
3. App content, **Health apps declaration**: Lightly is a fitness and wellness timer, not a medical device. The Terms already say so.
4. Data deletion URL: https://bluemoonfast.com/delete-account/
5. Keep the developer name on the listing identical to the entity named in the policy.
