# The China edition: 轻伴 for mainland China

Tengbo picked a separate China edition on 5 Dec 2026 (plan with costs and the China filing:
https://claude.ai/artifact/57yTMdjy7K4HAcnK5CPahw). It is the same Flutter code as the global Bluemoon, built as its
own app with its own store listing and, later, its own server in mainland China. A plain build is always the global
Bluemoon; China work must not change it.

| | Global Bluemoon | China edition 轻伴 |
| --- | --- | --- |
| App id (iPhone and Android) | `app.bluemoon.fasting` | `app.bluemoon.fasting.cn` |
| Live Activity extension | `app.bluemoon.fasting.LightlyLive` | `app.bluemoon.fasting.cn.LightlyLive` (registered by the first build) |
| Name under the icon | Bluemoon (中文: 轻伴) | 轻伴 in every language |
| Language | English and 中文 (Me, Language) | 中文 only (Tengbo, 2026-12-06): no Language row, the phone's prompts in 中文 too (`Store.lang`, brand.json `zhOnly`) |
| App's own link | `app.bluemoon.fasting://` | `app.bluemoon.fasting.cn://` |
| Sign-in | optional (Apple, Google, email link) | REQUIRED before the app opens (Tengbo, 2026-12-06, picked "A · Sign in first, on the welcome"): phone number (+86), Apple on iPhone; only once the China server is set (`Cloud.mustSignIn`) |
| Server | Supabase in Ireland | its own Supabase in mainland China (Alibaba Cloud RDS Supabase), not made yet |
| Import from other apps | yes | none (no app sold in mainland China exports its fasts; Zero is not there; checked 2026-12-06) |
| Ramadan mode, prayer times, Qibla | yes | none (religious content online needs a licence in mainland China; `Store.ramOn`) |
| Cheer notifications | Firebase | off for now (Google is blocked in mainland China; later Apple's push direct and the phone makers' push) |
| Store | every country but mainland China | mainland China only |

## How a China build is made

Two switches, both only at build time, never committed:

1. `dart run tool/apply_brand.dart --edition cn` (from `mobile/`) swaps the app id, the name and the app's own link to
   the China ones from `mobile/design/brand.json` ("editions", "cn"). It rewrites files in the working copy, so it runs
   only on a CI runner. Never commit its result: `mobile/test/china_edition_test.dart` fails if the repo holds the China
   ids.
2. `--dart-define=EDITION=cn` turns on the China edition in the code (`mobile/lib/core/edition.dart`), with
   `--dart-define=CN_CLOUD_URL=… --dart-define=CN_CLOUD_KEY=…` for the China server.

## iPhone: TestFlight

`.github/workflows/ios-cn.yml` ("iPhone app (China edition)") builds 轻伴 on a Mac, signs it with the same App Store
Connect key as the global app and uploads it to the TestFlight of the 轻伴 app record in App Store Connect (Tengbo made it
on 6 Dec 2026, same individual developer account). It runs:

- for every merge into the native app's branch, like the global app;
- for a pull request with the label `china-testflight`, so a China change can be tried before it merges.

Its TestFlight version is the app's own version (`js/version.js`); `mobile/ios_testflight_version` is the global app's
only. The build number counts this workflow's runs, so it starts at 1. 轻伴 has internal testers only for now, so the
TestFlight gate (global external review) does not apply to it.

Owner steps:

1. App Store Connect, 轻伴, TestFlight: make an internal group (for example "轻伴 Team") and add yourself, with
   "Enable automatic distribution" on. Builds reach no one until a tester is in a group.
2. Once the China server exists: GitHub, Settings, Secrets and variables, Actions, **Variables** (not secrets, the
   values are public): `CN_CLOUD_URL` and `CN_CLOUD_KEY`. Until then the China build has no sign-in.

## Android

Not built yet. Mainland Android stores (Huawei, Xiaomi, OPPO, vivo, Tencent) each need the filing number first; the
build will use the same two switches with `flutter build apk`.

## App Review note for the required sign-in

Apple's guideline 5.1.1(v) asks apps without significant account-based features to work without a login, unless the law
requires it. When 轻伴 is submitted, the review notes should say: the account is a mainland China mobile number, verified
by a text code, as China's Cybersecurity Law (网络安全法, Article 24) requires real identity information for services where
people publish information (Friends: names, groups and cheers); and the backup lives on servers in mainland China. If App
Review still rejects it, the fallback is the global rule: the app opens signed out, and Friends asks for the phone number.

## Still to do before a China release

The China server and its sign-in settings (`docs/sign-in.md`), the APP备案 filing in Tengbo's name on Alibaba Cloud
and its number in App Store Connect, a China privacy policy, China push, and keeping mainland China unticked in the
global Bluemoon's availability.
