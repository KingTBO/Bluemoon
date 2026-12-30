# Privacy policy and terms: how they work, and what is still open

Public pages (English and 中文, switch at the top, or add `?lang=zh`):

- Privacy Policy: https://bluemoonfast.com/privacy/
- Terms of Use: https://bluemoonfast.com/terms/

Both are **drafts for a lawyer to review**, marked so at the top. Since 0.128.6 (4 December 2026) they describe the **iPhone and Android apps** (the web app is no longer developed) and were re-checked against the native app code at v0.143.0 and `supabase/friends.sql`. They are not legal advice. The review for the lawyer (what changed, the open legal questions L1 to L12, proposed text) is the Claude Doc https://claude.ai/artifact/Ltd1FwqovPtBmpThZLeBmE. The files are plain HTML (`privacy/index.html`, `terms/index.html`), styled by `legal/legal.css`, language switch in `legal/legal.js`. The app's Me tab links to them (About group), and so does the delete-account page.

**轻伴 (China edition) has its own pages** since 0.306.0: `supabase/china/site/privacy/` and `terms/`, served at
https://qingbanapp.com/privacy/ and /terms/ from the server in Hangzhou (`docs/china-server.md`), 中文 only, under Chinese
law. They were written from the code and have not been read by a lawyer. The rest of this file is about Bluemoon's pages.

## Real data practices the privacy page is based on (re-check when these change)

- Signed out: everything lives in the app's own storage on the phone. Nothing is sent to us.
- Location: Android asks for approximate location only (`ACCESS_COARSE_LOCATION`); the fix is rounded to 0.01 degree (`mobile/lib/native/location.dart`), used on the phone for sunrise and sunset and shown as the nearest city. `scrub()` in `mobile/lib/cloud/merge.dart` removes the coordinates from every backup, so a backup holds only a city picked from the list, never the person's own location.
- Sign-in: email link, Google (in-app browser, `prompt=select_account`) and Sign in with Apple on iPhone (email, possibly a private relay address, and first name if shared). Supabase project in Ireland (eu-west-1).
- Backup (`lightly_state`, one row per person): fasts, plan, goal, cheat days, time off, settings, display name, profile picture, picked city, setup answers (`why`, including `ramadan`), `ramOn` (Ramadan mode), `profile` (safety and Care answers), `body` (weight, goal weight, unit, dates; older web-app height and sex pass through), `bday`. Ramadan answers may reveal religion: lawyer item L2.
- Apple Health / Health Connect (`mobile/lib/native/health.dart`, off until turned on in Me, never in Care mode for weight): reads weight (becomes `body.kg`, so it is in the backup), writes typed weight, reads sleep and resting heart rate for each fast from the last 30 days. Sleep and heart rate are kept in their own phone storage (`lightly:health`), never backed up or uploaded. Play needs the Health Connect declaration; App Store needs the HealthKit privacy answers.
- Live Activity (iPhone) and Live Update notification (Android), `mobile/lib/native/live.dart`: made on the phone, no push service, nothing sent; visible on the lock screen; switch in Me.
- Cheer notifications (v0.149.0, Tengbo asked for Firebase push 2026-12-04): with an account and only if the person allows notifications, `push_tokens` (`supabase/push.sql`) holds the phone's Firebase Cloud Messaging token, platform, app language and the Me switch; `cheer_pushes` records which cheer already sent one (sender, friend, group, day). The notification says only "Maya is cheering for you ✨" and the group name, through Google Firebase Cloud Messaging (and APNs on iPhone). No analytics (Firebase Analytics is not included and is switched off in the Android manifest). Sign-out drops the phone's token; Delete account cascades. TO DO: Play Data safety ("Device or other IDs" for the push token, purpose App functionality) and App Store privacy ("Device ID"? lawyer to confirm), list Google Firebase as a processor in the lawyer review.
- Friends (`supabase/friends.sql`, only through security-definer functions): group name, profile name, one of eight sky pictures, today's state and progress, plan hours (hidden for a sacred fast), seven day rows, still fasting / goal reached (crown), days in a row from 2 on (0 in Care and Ramadan mode), Cheers, invites (7 days), join attempts, reports. The server also keeps the running fast's start time and a sacred flag, never returned to members. Cheers are named within the group for that day. Cap 4 members, 1 group (people already in bigger or more groups keep them). Push: a Firebase token per phone with platform, language and the Cheers switch; Pokes (sender, receiver, day) and who turned them off.
- Weight comparison (`weight_trend`) is not in the phone app; Erase everything and Delete account still call `trend_leave`. The privacy page no longer describes the feature.
- Reminders about the person's own fast (v0.154.0, `mobile/lib/native/notify.dart`): Goal reached, Long fast check-in (4 h past the goal), Time to start (off by default). Scheduled on the phone with flutter_local_notifications from the running fast already on the phone; nothing sent anywhere. Android asks once for "Alarms & reminders" (SCHEDULE_EXACT_ALARM) so Goal reached is on time; Play's exact-alarm declaration may be needed (alarm/reminder app use). The app reads `notification_copy` (`supabase/notification_copy.sql`, the words only, anonymous read, nothing about the person).
- Import (Zero zip, CSV, Bluemoon backup) is read on the phone. Camera only for Scan QR code (decoded on the phone).
- Send feedback (`feedback` table and function): type, words, app version, phone model and system, language, and an email only when the person asks for a reply. Not linked to the account, deleted from the table after two years, a copy goes to the team's Slack.
- No ads, no analytics or crash-reporting SDK, no AI, no payments. Third parties: Supabase, Apple (App Store, TestFlight, Sign in with Apple, Apple Health), Google (sign-in, Play, Health Connect), Cloudflare (bluemoonfast.com), Google Workspace (support@bluemoonfast.com mail), Firebase Cloud Messaging and Apple push (friends' notifications), Slack (feedback).
- Deletion: in-app Delete account and the public delete-account page remove the account, backup, profile picture and Friends data at once (Edge Function `delete-account`). See `docs/delete-account.md`.
- Premium (food logging, water, weight report, monthly report) is not built and is not on the pages. When it ships, add payments through the App Store and Google Play and the new data to both pages in the same release.

If a change touches any of these (a new field in the backup, a new service, payments, friends, health data), update the privacy page in the same change, and the Play Data safety form and App Store privacy answers.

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
