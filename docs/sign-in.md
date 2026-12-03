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

## Later

- Apple on Android would need a Services ID, a key and a secret that expires every six months. Most Android users have no
  Apple ID, so it is left out.
- Before launch, custom SMTP for the sign-in emails (as for the web app).
- The package id changed to `app.bluemoon.fasting` on 2 Dec 2026 (v0.130.2). If it ever changes again, change the link
  (`CloudCfg.redirect`, `AndroidManifest.xml`, `Info.plist`), the Redirect URL and the Apple Client ID together.
