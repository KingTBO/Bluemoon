# Notifications (Cheers by push, your own fast on the phone)

Since 0.149.0 a Cheer also reaches the friend's lock screen: **"Maya is cheering for you now! ✨"** with the group's name under it
(中文: **"Maya 正在为你加油！✨"**; Tengbo's words since 2026-12-05, editable in `notification_copy`). Since 0.163.0 there are
five wordings (keys `cheer`, `cheer_b` to `cheer_e`: a shooting star ✨, a little light 🌟, a cheer your way 💪, cheering you on 🙌),
and each Cheer picks one at random in the friend's language. Nothing else is ever sent this way: no hours, no weight. Since 0.154.0 the phone also
makes three notifications about your own fast by itself (see "Your own fast" below), and Tengbo edits the words of every
notification in a Supabase table (see "Changing the words"). The whole plan: https://claude.ai/artifact/Xui4Zap624745izRNPgV2M

## How it works

轻伴 (the China edition) has no Firebase: its iPhone app talks to Apple's push service directly and our China server
sends the Cheers (0.181.0, docs/china-edition.md, docs/china-server.md). Everything below is Bluemoon.

1. The app asks for permission to notify the first time the person is in a group (Friends), never on Today. Me,
   **Notifications**, has a switch, **Cheers**, to turn them off on that phone.
2. Signed in, with permission, the app gives Supabase this phone's Firebase token and language (`save_push_token`,
   `supabase/push.sql`). Signing out removes it (`drop_push_token`); deleting the account removes every one.
3. After a Cheer is saved, the app calls the Edge Function **`cheer-push`** (`supabase/functions/cheer-push`). It waits
   6.5 s (the Undo toast stays 5.6 s), checks the cheer is still there, sends at most one notification per sender,
   friend and day (`cheer_pushes`), and sends it through **Firebase Cloud Messaging** to the friend's phones (Android
   directly, iPhone through Apple's push service with the APNs key stored in Firebase).
4. Tapping the notification opens Friends on that group, where the cheer flies in as usual.

**No service account key.** The Google Cloud organisation blocks those keys. `cheer-push` signs a 5-minute token with its
own key (`PUSH_SIGNING_KEY`, an Edge Function secret), Google trusts that key through the workload identity pool `push`
(provider `supabase`, its public half uploaded, issuer `https://bluemoonfast.com/push`, only subject `cheer-push`), and
the token is traded for a one-hour access token of the service account `bluemoon-push@bluemoon-fasting`, which may only send
Cloud Messaging messages. Same idea as the Play upload from GitHub ([android-app.md](android-app.md)).

Mainland China: Android phones there have no Google services, so no notifications there (separate China track later).

## Your own fast (made on the phone, 0.154.0)

`mobile/lib/native/notify.dart` schedules these on the phone with flutter_local_notifications. Nothing is sent anywhere.

| Switch in Me, Notifications | When | Default |
|---|---|---|
| Goal reached | the moment the running fast reaches its goal | on |
| Long fast check-in | 4 hours past the goal (at 24 hours for someone who hasn't unlocked 24 hour fasts); not in Care mode for now | on |
| Time to start | every day at the usual start time (Me), the next 7 days; never during a fast or in Ramadan mode | off |
| Breaks (0.163.0) | **take-care note**: a few seconds after the person marks themselves unwell and leaves the app (07:00 if that is in quiet hours), once per break. **Morning note**: 08:00 the morning after an unwell or travel break ends | on |

Breaks notes: none in Care mode (Tengbo, 2026-12-05), none if the break was ended early or ended before the person left the
app, none for a fast running through that morning; a break already running when 0.163.0 was installed gets no late take-care
note. If the system was never asked for permission (nobody has started a fast yet), the note is not shown.

- Quiet 22:00 to 07:00 on the phone's clock: Goal reached still comes on time but without sound; the check-in waits for 07:00.
- The system is asked once, when the first fast starts (never at launch, never as a popup on Today). On Android, with
  Goal reached on, it then asks once for **Alarms & reminders** (exact alarms) so Goal reached is on time; without it the
  phone may deliver it some minutes late.
- Nothing pops up while the app is open (it shows in the notification list only). Tapping one opens Today.
- Everything is planned again whenever the fast changes and when the app comes back (`Notify.plan`), so an ended fast
  takes its notifications with it.

## Ramadan: suhoor wake-up and Eid Mubarak (0.200.0)

Two group notifications for Ramadan mode only (Bluemoon only, never 轻伴), sent by the same `cheer-push` function with a
`kind` in the request (Tengbo's go-ahead to deploy, 2026-12-10). Database: `supabase/ramadan_push.sql` (Tengbo runs it once);
until it runs both answer `not_ready` and the app says so or falls back to the share sheet.

- **Suhoor wake-up** (`kind: 'suhoor'`, `gid`, `night` = the date of the dawn). In the two hours before dawn, in Ramadan
  mode and not in Care mode, a group's page shows **Wake the table** under the lanterns (`WakeTable`, `ramWakeWindow` in
  `mobile/lib/screens/ram_table.dart`). One wake per group per night (`suhoor_wakes`); the others see who woke it
  (`suhoor_woken`). It reaches only phones whose owner turned on Me > Notifications > **Wake me for suhoor**
  (`push_tokens.suhoor`, off by default, shown only in Ramadan mode). Words: `notification_copy` key `suhoor_wake`
  ("Time for suhoor 🌙", "{name} woke {group}"). Android channel `suhoor` (high importance, sound `bm_checkin2`); on
  iPhone time-sensitive with the same sound.
- **Eid Mubarak** (`kind: 'eid'`, `gid`, `day`). On Eid day **Send Eid Mubarak** goes to each of the person's groups,
  once per sender, group and day (`eid_pushes`), to phones that take Cheers (channel `cheers2`, sound `bm_cheer2`). Words:
  key `eid` ("Eid Mubarak 🌙", "From {name} · {group}"). Signed out or without a group it opens the share sheet as before.

Both carry only a name and the group's name: no times, no place, nothing about anyone's fast. Tapping one opens Friends
on that group.

## Fasting together (0.260.0, switched off in 0.268.0)

Off since 0.268.0 (`frTogetherOn`), so the app makes no asks and sends no `together` push; the function and tables stay.

Someone asks their group to fast together (the same time, or the same plan; `mobile/lib/screens/friends_together.dart`).
Database: `supabase/group_fasts.sql` (Tengbo runs it once; until then the app shows nothing of it). Words:
`supabase/notification_copy_together.sql`.

- **The ask** (`kind: 'together'`, `gid`, `id` = the ask): `cheer-push` sends one notification to the others in the
  group, only for the sender's own ask of today and once per ask (`group_fast_pushes`): "Maya wants to fast together ✨"
  over "Morning crew · Open to see the time and join." (`together_ask`), or "Maya asks: 16:8 together today ✨"
  (`together_plan`). It carries a name, the group's name and for a plan its ratio; never a clock time (each phone has
  its own zone), nothing about anyone's fast. It goes to phones with Cheers on, on the cheer's channel and sound.
- **The start** (on the phone, `Notify.idTogether`): someone who joined a start time gets "Starting together now ✨"
  at that time, with the start sound, only if no fast runs, not in Ramadan mode and not on time off. Leaving takes it
  away. Nothing follows it.

No reminder to join, nothing when someone joins or leaves, nothing for people who did not join.

## 拍一拍, a friend's nudge (0.262.0; in English the app says Poke since 0.267.1)

A friend who has not fasted for three days can be nudged by someone in their group (`frPat`, `Friends.pat`). Needs
`supabase/group_pats.sql` (until it is run the app shows no button) and a `cheer-push` deploy.

- **The nudge** (`kind: 'pat'`, `gid`, `to`): `cheer-push` sends one notification to that friend only, for the sender's
  own nudge made in the last 10 minutes and once per nudge (`group_pats.pushed`): "Maya poked you 👋" over
  "Fast together tonight? · Morning crew" (`pat`), or, when the group has an ask to fast together today,
  "Morning crew is fasting together today. Join in?" (`pat_ask`). It carries a name and the group's name; never a clock
  time, a day count or anything about either person's fasts.
- **Who can be nudged** is decided in the database (`friends_private.pattable`): a member for three days who shares,
  with no fast today or on the two days before, who has not turned nudges off (`pat_off`, set from Me > Notifications >
  "Pokes", always off in Care mode), and whom this sender has not nudged in the last 7 days.
- It uses the cheer's channel and sound, and reaches only phones with "Cheers" on. The app never sends one by itself.

## Changing the words (Tengbo)

Run `supabase/notification_copy.sql` once in Supabase > SQL Editor. Then Supabase > **Table Editor** >
**notification_copy**: one row per notification and language (`key`, `lang`), with `title` and `body`. Double-click a
cell, type, press Enter.

- Words in `{braces}` are filled in: `{name}`, `{group}` (cheer), `{hours}` (goal, check, check_care), `{plan}`, `{time}`
  (start). The `note` column says which a row can use.
- Cheers use new words at once (`cheer-push` reads the table on every send). The phone reads the table when the app opens
  and keeps the last words, so a change reaches a phone the next time Bluemoon is opened.
- Untick `active`, or empty the title, and that row falls back to the words built into the app.
- Keys: `cheer`, `cheer_b`, `cheer_c`, `cheer_d`, `cheer_e` (a Cheer picks one at random from the active ones in the friend's
  language; none active: the built-in words), `goal`, `check`, `start`, `unwell_note`, `break_over_unwell`, `break_over_travel`.
  (`check_care` is kept for later; Care mode gets no check-in and no Breaks notes for now.) The 0.163.0 rows are added by
  `supabase/notification_copy_breaks.sql` (run once; deploy `cheer-push` again for the random wordings).

## One-time setup (Tengbo)

### 1. Firebase

1. Done 4 Dec 2026: the Firebase project **bluemoon-fasting** (project number 192911569284), plan Spark (free; Cloud
   Messaging is free). Google Analytics stays unused (the app has no analytics).
3. Project overview, **Add app, Android**: package name `app.bluemoon.fasting`, nickname `Bluemoon`. Download
   `google-services.json` and skip the other steps.
4. **Add app, Apple (iOS)**: bundle ID `app.bluemoon.fasting`, nickname `Bluemoon`, App Store ID can stay empty.
   Download `GoogleService-Info.plist` and skip the other steps.
5. Neither file is secret (they only name the project). Their values are in `mobile/lib/native/firebase_cfg.dart` and
   `mobile/android/app/src/main/res/values/firebase.xml`; the files themselves are not needed in the repo.

### 2. Apple push key

1. https://developer.apple.com/account/resources/authkeys/list, **+**. Name `Bluemoon push`, tick **Apple Push
   Notifications service (APNs)**, Configure: environment **Sandbox & Production**, key restriction **Team Scoped**. Continue,
   Register, **Download** the `.p8` file (Apple lets you download it only once) and note the **Key ID**.
2. Firebase console, gear, **Project settings, Cloud Messaging**, Apple app configuration, **APNs Authentication Key,
   Upload**: the `.p8`, its Key ID and the Team ID (top right on developer.apple.com, also the GitHub secret
   `APPLE_TEAM_ID`). Firebase has TWO slots, development and production: upload the same `.p8` into **both**.
   TestFlight and App Store builds use the production one; with only the development key every iPhone cheer fails
   with `fcm 401 Invalid APNs credential` (found in the first test, 4 Dec).
3. Certificates, Identifiers & Profiles, **Identifiers, `app.bluemoon.fasting`**: tick **Push Notifications** and Save.
   (The TestFlight build would normally tick it by itself; ticking it first avoids one failed build.)
4. Keep the `.p8` in your password manager. It is not needed anywhere else.

### 3. Google trusts Supabase (no key file): run the script once on the Mac

In Google Cloud Shell (https://shell.cloud.google.com, signed in with the Firebase account; it has gcloud) or Terminal on a Mac with gcloud (the script is `mobile/tool/push_setup.sh`, also in the project files as `cheer/push/push_setup.sh`):

```
bash ~/Downloads/push_setup.sh
```

It turns on the needed APIs, makes the pool `push`, the provider `supabase` and the account `bluemoon-push`, and puts a new
private key on the clipboard (it is saved nowhere else).

### 4. Supabase

1. **SQL Editor**: paste `supabase/push.sql` (also in the project files as `cheer/push.sql`) and press Run.
2. **Edge Functions, Secrets, Add new secret**: name `PUSH_SIGNING_KEY`, value: paste from the clipboard (step 3).
3. The function `cheer-push` is deployed from the thread (or: `supabase functions deploy cheer-push --no-verify-jwt`).

## Checking it

- Supabase, Edge Functions, `cheer-push`, Logs: each cheer logs `cheer-push sent 1/1`, `withdrawn` (Undo),
  `already_sent`, `no_phones` (the friend has no phone with notifications on) or an error from Google.
- `sts 400 ... invalid_grant`: the secret does not match the uploaded key (run the script again and paste again).
  `iamcredentials 403`: the `workloadIdentityUser` binding is missing. `fcm 403`: the Cloud Messaging role or API.
  `fcm 401 THIRD_PARTY_AUTH_ERROR` / "Invalid APNs credential" for an iPhone: the APNs key in Firebase (missing from the
  production slot, Key ID or Team ID typed wrong, a key made for Sandbox only, or a revoked key). Upload it again under Project settings, Cloud Messaging.
  A cheer that reached no phone does not count as sent, so a cheer later the same day tries again.
