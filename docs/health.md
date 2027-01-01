# Apple Health and Health Connect

The native app's link to the phone's Health (mobile/lib/native/health.dart). Research and the free/Plus discussion:
https://claude.ai/artifact/AD67YSLodrccQDKK2uJD6N (Tengbo, 30 Nov 2026).

## What it does

| Switch (Me) | Reads or writes | Shown |
| --- | --- | --- |
| Weight from your scale (`w`) | reads WEIGHT, last 30 days | About you: `body.kg`, with `body.kgAt` and `body.src = 'health'`; `body.at` (setup time, the anchor for the yearly age) is never moved; `body.start` keeps the first weight |
| Save my weight (`ww`) | writes WEIGHT | the weight typed in setup or About you, once, at its own time |
| Sleep during fasts (`s`) | reads asleep stages, else the whole night (in bed / sleep session) | Days, on each fast: "slept 6h 40m" |
| Resting heart rate (`h`) | reads RESTING_HEART_RATE | Days, on each fast: "resting heart rate 58" |

- All off until the person turns them on. Weight is off in Care mode. Nothing is shared with friends.
- What is read stays on the phone (`lightly:health` in the phone's own storage). Only the switches are in the backup (`prefs.health`).
- Lightly never writes a fast: neither Health has a fasting type.

## Store paperwork before release

- **Google Play:** Health apps declaration in Play Console, and the Health Connect permissions form with one reason per permission
  (READ_WEIGHT, WRITE_WEIGHT, READ_SLEEP, READ_RESTING_HEART_RATE). Data safety: health and fitness data, not shared, not sold.
- **Apple:** HealthKit is on in Runner.entitlements; the reasons are NSHealthShareUsageDescription and NSHealthUpdateUsageDescription
  (tool/apply_brand.dart writes them in English and 中文). App Review 5.1.3: no ads or data selling, no health data in iCloud.
- **Privacy Policy:** add what is read, why, that it stays on the phone, and how to turn it off.
- **GDPR:** health data is a special category: the switches are the explicit consent. Add to the lawyer review list.

## Build notes

- Health Connect's client needs compileSdk 37 and AGP 9.1+ (already 9.1.0); minSdk is 26.
- MainActivity is a FlutterFragmentActivity so the Health Connect permission screen can open.
- Android 13 and older need the Health Connect app: the sheet offers to install it.
