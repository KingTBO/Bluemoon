# Signing in on the phone apps

The Flutter app (`mobile/`) signs in to the same Supabase project as the web app, so one account works in both. The code is
`mobile/lib/cloud/cloud.dart` (a port of `js/cloud.js`) and the screens are in `mobile/lib/screens/account.dart`.
Signing in only backs up and syncs; every feature works signed out.

| Way | Android | iPhone | How it comes back to the app |
| --- | --- | --- | --- |
| Email | yes | yes | Supabase emails a link. Tapping it opens Supabase in the browser, which sends the phone to `app.bluemoon.fasting://auth?code=…` |
| Google | yes | yes | Google's page opens in an in-app browser, then the same link |
| Apple | no | yes | Apple's own sheet gives a token; Supabase checks it (`grant_type=id_token`) |

Every sign-in uses PKCE: the code in the link only works together with a secret the phone kept, so another app that catches
the link can do nothing with it.

## When the app offers to sign in (since 0.176.0)

Setup never asks: it has no sign-in step. Someone who already has an account signs in from the line under Get started (0.145.0). On the last screen, You're set, one quiet line under Open Bluemoon offers a backup to anyone signed out ("Want a backup of your fasts? Sign in", key `obSaveLine`; Tengbo, 2026-12-08: "we can also do A as well, just last one at the onboarding"): a new account stays there and is told its fasts will be backed up, an account with a backup fades onto Today (`SetupState.signIn(save: true)`, `_cloudChanged`). After setup, sign-in is offered once a fast is worth keeping (Tengbo picked "B · After the first fast", 2026-12-08): a small card in the sheet that opens when the first fast reaches its goal, kept in "Your last fast" for that fast, once more on a fast that ends a week later, then never again (sign-in stays in Me and Friends). Its ✕ ends it for good. Code: `mobile/lib/screens/save_card.dart`; the rules are `Store.saveAskDue`, `saveAskMade`, `saveAskOn`, `saveAskOff`, kept on the phone in `prefs.saveAsk` (`{n, at, fid, off}`). The same in 轻伴 since 0.271.0, with the phone number (it signed in first until then).

## Settings only the project owner can change

1. **Supabase, Authentication, URL Configuration, Redirect URLs:** add `app.bluemoon.fasting://**` (keep `app.lightly.fasting.preview://**` while old test installs exist).
   Without it Supabase sends the email link and Google back to the web app instead of the phone.
2. **Supabase, Authentication, Sign In / Providers, Apple:** switch it on and put `app.bluemoon.fasting` in
   Client IDs (comma-separated, next to the old `app.lightly.fasting.preview`). The phone app needs no secret key; the Services ID and secret key fields are only for signing in with Apple
   on a web page.
3. **Apple Developer, Certificates, Identifiers & Profiles, Identifiers, `app.bluemoon.fasting`:** Sign In with Apple
   should be ticked. The TestFlight build normally ticks it by itself (automatic signing with `-allowProvisioningUpdates`);
   tick it by hand only if a build fails with a message about `com.apple.developer.applesignin`.

Google needs nothing new: the Google provider the web app uses also serves the phone.

Google is always asked for its list of accounts (`prompt=select_account` on the authorize link, v0.142.2). Google's page
runs in the phone's browser, which remembers the last account; without the list it signed in with that one and never
asked, so a wrong account picked once kept coming back, also after the Bluemoon account made with it was deleted.

## The China edition: phone number (since 0.158.0)

Tengbo picked a separate China edition of 轻伴 on 5 Dec 2026 (plan with costs and the China filing:
https://claude.ai/artifact/57yTMdjy7K4HAcnK5CPahw). It is the same code, built with
`--dart-define=EDITION=cn` (`mobile/lib/core/edition.dart`). A plain build stays the global Bluemoon.

| Way | Android | iPhone | How it works |
| --- | --- | --- | --- |
| Phone number | yes | yes | `POST /auth/v1/otp` with the number (+86 only); Supabase texts a 6-digit code; `POST /auth/v1/verify` with `type: sms` swaps it for a session. No link, so no PKCE. |
| Apple | no | yes | as above |

No Google and no email in the China edition. The sheet is "A · Number in the sheet" (Tengbo's pick,
`mobile/lib/screens/phone_sign_in.dart`): number on top with a fixed +86, Get code, the agreement tick (never ticked for
the person; Chinese stores require it, and Apple waits for it too), Apple below on iPhone; the code then takes the
number's place and signs in at the sixth digit. Resend after 60 s, "改号码" goes back to the number.

The China edition talks to its own Supabase in mainland China (Alibaba Cloud RDS Supabase), never the global one:
`--dart-define=CN_CLOUD_URL=https://… --dart-define=CN_CLOUD_KEY=sb_publishable_…` (the publishable key is public like the
global one; never a secret). Until that project exists both are empty and the China edition simply has no sign-in.

Owner steps once the China project exists (the filing holder's Alibaba Cloud account):

1. Alibaba Cloud RDS Supabase, Authentication, Phone: switch it on, Aliyun as the SMS provider (AccessKey of a RAM user
   with SMS rights, sign name, template code), OTP length 6, expiry 300 s. A person can start with Alibaba's own
   signature and template (`GOTRUE_SMS_ALIYUN_IS_TEST=true`, 号码认证 · 短信认证); our own 【轻伴】 signature needs a company.
   The key is pasted there by the owner, never in a chat or a file.
2. Apple provider with the China edition's own app id `app.bluemoon.fasting.cn` as Client ID.
3. Run `supabase/schema.sql`, `friends.sql`, `push.sql`, `notification_copy.sql` and `trend.sql` there, as on the global project.

Since 0.271.0 the China edition opens without an account, like Bluemoon (Tengbo, 2026-12-15, picked "先用后登"): the line under 开始, the line on the last setup screen, the card after the first fast, Friends and Me all open the phone sheet. Its first welcome asks once for the agreement to the Terms and the Privacy Policy (`mobile/lib/screens/cn_consent.dart`, `docs/china-edition.md`).

Since 0.159.0 the China edition is its own app (`app.bluemoon.fasting.cn`, 轻伴) with its own TestFlight build and no
Firebase: `docs/china-edition.md`. Not yet: China push (Apple's push direct on iPhone, the phone makers' push on Android)
and the China privacy policy.

## Later

- Apple on Android would need a Services ID, a key and a secret that expires every six months. Most Android users have no
  Apple ID, so it is left out.
- Before launch, custom SMTP for the sign-in emails (as for the web app).
- The package id changed to `app.bluemoon.fasting` on 2 Dec 2026 (v0.130.2). If it ever changes again, change the link
  (`CloudCfg.redirect`, `AndroidManifest.xml`, `Info.plist`), the Redirect URL and the Apple Client ID together.
