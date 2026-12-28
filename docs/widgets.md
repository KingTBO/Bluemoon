# Home-screen and lock-screen widgets

Status: **轻伴's iPhone widgets are built (0.228.0), and Bluemoon's on iPhone and Android (0.229.0).** The sections after "Built" are the first plan of 2026-11-02, kept for its reasoning; where they differ, "Built" wins.

## Built: 轻伴's widgets (0.228.0)

Tengbo (2026-12-11) asked for 轻伴's own widgets, a bit different from Bluemoon's, picked "甲 夜空" from three drawn options but with "乙"'s current 节气 and its seal instead of the lunar date ("不太喜欢正月初二初三的表达 ... 更喜欢乙的当下节气和节气小印 每十五天换一次"), then said to build them in 轻伴 first ("可以先做一下看看"); Bluemoon's come later, in the native-app work. Designs: Figma file a0rcHT2Y09NCRVbC9MebXs, page "10 轻伴 小组件"; board `qingban-widgets-final.png` in the project files.

- **Where:** `mobile/ios/LightlyLive/HomeWidgets.swift`, in the same extension as the Live Activity. 轻伴 is iPhone only in China, so there is no Android version of these. Bluemoon's own views (below) share the file and the snapshot.
- **Sizes:** small and medium on the Home Screen; circular, rectangular and inline on the Lock Screen.
- **Look:** everyday = Today's night sky with stars or day sky, the real Moon or Sun with Today's wedge (pictures from the app's own orb shader, `mobile/tool/widgets/discs/render.mjs`), the current 节气 in brush with a red seal (small: top left; medium: top right), Song digits ("4小时12分", "20:00", "16+8"). Since 0.267.0 the seal says the body's state (Tengbo, 2026-12-15: the seal "可以用这个来表达你身体的状态 ... 最多不要超过三个字", then "把中给去掉吧 我觉得 太多了", and picked "只放小组件" from a card): while a fast runs the stage of "Your body now" in two characters, one per stage of the sheet so the two never disagree (消化 0 to 4 hours, 平稳 4 to 8, 用糖 8 to 12, 燃脂 12 to 18, 生酮 from 18, never a stage beyond the plan: a 16 hour plan reaches 燃脂 at most), 达成 past the goal, 进食 in the eating window, 休息 on time off or a cheat day; a tap on it opens "Your body now" (Today when nothing runs). It keeps saying 节气 (简体 since 0.264.1, it was 節氣; 轻伴 in the season) before a fast, where the line already says 准备好了, in Care mode ("关怀模式 就是保留 节气和轻伴"), and for a fast the app sent no stages for; Today's and the Friends sky's seals are unchanged. The words come with the stages (`HomeWidgets.seal`, key `s`) and `care: 1` says Care mode; the medium widget's caption went back to "断食中 · 还剩" (its stage caption of 0.248.0 would have said the same word twice); its characters are in the cut Song font (`tool/cn_fonts.sh`). From 14 February to 6 March (节后轻断季, with Me's 节日外观 on) it wears Today's paper: the ink moon by night, the 金乌 gold sun by day (it was 朱砂 red until 0.233.0, read as a 血月), the seal says 轻伴 when it has no body state to say (0.243.1; it said 轻断), on 元宵 night "今晚元宵 · 还剩", and the medium widget shows "节后轻断 · 第 N 天" with the 21 days (not in Care mode). The Lock Screen has no paper or red (iPhone draws it in one colour), always the real Moon or Sun, a ring for the fast, and in the season a third line "节后轻断 · 第 N 天".
- **States:** fasting ("断食中 · 还剩", time left by the minute, "结束于 02:00"); past the goal ("已到目标 · 已断食", the hours fasted, the same colours); the eating window (the disc rests as full as the last fast left it, "下一次断食 20:00", a clock time, never a countdown); ready ("准备好了" or "准备开始", the plan, the waiting moon: whole and dim); time off or a cheat day ("今天 休息", no Start).
- **Rules kept:** no End button on Bluemoon's widgets (ending is a hold in the app); 轻伴's medium widget is the exception since 0.233.0, see "Start and End on 轻伴's medium widget" below; Start only on the medium widget, only when nothing runs and not on time off; no plan name on the Lock Screen; nothing changes colour after the goal; minutes, never seconds; the whole widget opens Today.
- **What the app hands over:** `mobile/lib/native/home_widgets.dart` (`HomeWidgets.payload`): the running fast's start and goal, the last fast's rest and until when, its length, the next planned start, the plan as written ("16+8") and its hours, whether there has been a fast yet, quiet (time off, cheat day, Ramadan's days), the sunrises and sunsets (`LiveFast.skyTurns`), and in 轻伴 the current and next two 节气 and the season's days (which had a fast, 元宵, Care). Never weight, streaks, friends, the city or coordinates, or the account. Tested by `mobile/test/home_widgets_test.dart`.
- **Where it lives on iPhone:** not an App Group (the app has none) but a keychain item in the access group `app.fasting.widgets`, which both targets' entitlements list (the app keeps its own group first, so nothing else moves). It is filed under the app's id, so the widgets of Bluemoon and 轻伴 on one phone never read each other's (the one reader across is a tester's switch, below), readable after the first unlock, never backed up (`HomeWidgetsBridge` in `AppDelegate.swift`; the team prefix comes from `AppIdentifierPrefix` in the app's Info.plist). The channel is `app.fasting/widgets`, method `state`; on Android `HomeWidgets.kt` answers it (below).
- **Bluemoon follows 轻伴's fast, for testers (0.333.2):** Tengbo tests both apps on one iPhone and asked whether Bluemoon can follow the fast started in 轻伴 (2026-12-28, "a personal request just for me"). A switch on the test page (Me, a tap on the version line; `mobile/lib/screens/phone_check.dart`), off for everyone; its row shows only where 轻伴's item is on the phone. Bluemoon reads that item (`HomeWidgetsBridge.readChina`, method `other`) when it opens and brings its own fast in line (`FollowCn.follow` in `mobile/lib/native/follow.dart`): start, end, goal. For the end 轻伴's snapshot also carries its last fast's start, end and goal (`last`, 轻伴 only). One way only, read only, no server between the two; a fast that follows is then Bluemoon's own and goes into Bluemoon's backup like any other. iOS lets no app wake another, so it happens when Bluemoon opens, not before. Don't turn it on by default, don't show the row to people with one app, and don't let 轻伴 read Bluemoon's. `mobile/test/follow_test.dart`.
- **Timeline:** while a fast runs, an entry on every minute the words change for the next hour, then a new timeline; otherwise entries at sunrise and sunset, the 节气's and the season's first days, midnight, the end of the eating window and the planned start, asking again at least every 6 hours. The app also asks the widgets to redraw whenever its state changes.
- **Seeing it:** `mobile/tool/widgets/preview.sh` draws the widgets' own views in an iPhone simulator (the iPhone job "widgets" runs it on a pull request that touches them, or with the label `widget-shot`). It cannot show iPhone's one-colour Lock Screen treatment or iOS 18's tinted Home Screen: check those on a phone from TestFlight.
## Built: Bluemoon's widgets (0.229.0)

Tengbo (2026-12-11, 22:52 Oslo): 轻伴's first, then "Blue Moon 也可以做 … 就在那个 Building Native App 那个 ticket 上面". Designs: Figma file a0rcHT2Y09NCRVbC9MebXs, page "09 Widgets"; boards `widgets-v2/widgets-redrawn-en.png` and `-zh.png` in the project files.

- **iPhone:** `BMWidget`, `BMCircular`, `BMRect`, `BMInline` in `HomeWidgets.swift` (`QBWidget` hands over when the snapshot says `ed: global`), the same five sizes and timeline as 轻伴's. Today's night or day sky with the real Moon or Sun and Today's wedge (`QBOrb`, `QBLook` everyday), Instrument Sans (Medium and SemiBold, now in the extension), English or 中文 as the app.
- **No animation between entries (iPhone, 0.240.1):** since iOS 17 WidgetKit animates each change between timeline entries (blurred text, cross-faded pictures); with an entry each minute while a fast runs the widgets blurred and faded every minute. `HomeWidgetEntryView` turns it off for everything under it (`.contentTransition(.identity)`, `.transition(.identity)`, `.animation(nil, value: e.date)`); keep it there.
- **Android:** `HomeWidgets.kt` (channel `app.fasting/widgets` in `MainActivity`, the snapshot in the phone's settings file `bluemoon_widgets`), `HomeWidgetSmall` (2 × 2) and `HomeWidgetMedium` (4 × 2), layouts `res/layout/widget_small.xml` / `widget_medium.xml`. The sky is a drawable (`res/drawable/widget_sky_day.xml`, `widget_sky_night_small/medium.xml` with the stars of `mobile/tool/widgets/stars.py`) and only the disc is a picture drawn on the phone (the iPhone's disc pictures, `res/drawable-nodpi/widget_*.png`), at most 3x: Android refuses a widget update over about 1 MB, and the whole sky drawn as one picture was up to 2 MB, sent each minute (0.240.1, Tengbo: "they are all very glitching"). Keep every picture in a widget update small. The words are text over it. While a fast runs the widget is drawn again on each minute its words change, by a quiet alarm that does not wake the phone (exact where the app may, else within 20 seconds); otherwise at the sky's turns, the goal, the end of the eating window, the planned start and every six hours.
- **Words:** small: "FASTING" / "4 h 12 m left" / "Ends at 02:00"; medium: "4 h 12 m" / "left · Ends at 02:00" / "Started 18:00 · 16:8" (since 0.248.0 the medium widget has three lines while a fast runs: the caption is the stage of "Your body now" once one has begun, "⬡ STORED SUGAR", then "🔥 FAT BURNING" / 燃脂中 · 还剩, in the caption's quiet type with only the flame coloured, and the "Started" line is gone; the app sends the stages inside the plan with short names in its language, `stages` in the snapshot, none in Care mode or Ramadan; tapping the caption opens the sheet in the app, `<app id>://body`, the rest of the widget Today); past the goal "GOAL REACHED" and "16 h 48 m fasted" in the same colours; eating window "NEXT FAST 20:00" (small, with "Last fast 16 h 30 m") or "EATING WINDOW 20:00 · Next fast" with Start fast (medium); ready "READY" or "FIRST FAST" with the plan; time off "TODAY · Rest". Past the goal the time reads "Reached 02:00". A Ramadan fast says "Iftar at". Never "Goal 02:00", which reads like a timer (Tengbo, 2026-12-12). 中文: 断食中 · 还剩 / 4 小时 12 分 / 结束于 02:00 and so on. Lock Screen: a ring round the Moon, "Ends at 02:00" over "4 h 12 m left" (past the goal "Goal reached"), the inline "4 h 12 m left" by the date; never the plan name.
- **Seeing it:** iPhone: the boards `bm`, `bm2`, `bmlock` of `mobile/tool/widgets/preview.sh` (job "widgets"). Android: `mobile/tool/widget_shot.sh` (job "widgets" in android.yml) opens `WidgetPreviewActivity`, which draws the widgets' own RemoteViews at their design sizes in an emulator, for nine states; it fails if the small widget is missing. A script cannot place a widget on a launcher, so check the real placement on a phone.

## Built: the group's widget (0.263.0)

Tengbo, 2026-12-14: "不打开App也看到朋友", then "先D1吧" (the widget only, no notifications about friends' fasts) and
picked "W2 头像" over the group's sky (pictures: `/mnt/project-files/fasting-app/friends-next/pat-and-group-widget-options.png`).

- A widget of its own, "Friends" (朋友), small and medium, on iPhone (`GroupWidget`, `GroupWidgetView` at the end of
  `mobile/ios/LightlyLive/HomeWidgets.swift`) and Android (`GroupWidgets.kt`, `res/layout/widget_group_*.xml`). The
  same picture in both apps: the night sky, the faces of the group (Alicja's thirteen profile pictures since 0.330.0, `Face_*` / `face_*`, written by
  `mobile/tool/avatars.py`), a gold ring round who is fasting or past the goal, dim for who is not fasting today, then the
  group's name and one line: "3 fasting now" (medium: "2 fasting · 1 reached goal"), "No one fasting right now".
  Small: two rows of three, and past six people the sixth place says "+5". Medium: one row, smaller faces past six, and past eight the eighth place says "+3" (the row must fit the narrowest phone).
- What it gets (`GroupWidget.payload` in `mobile/lib/native/group_widget.dart`): the first group's name, `until`, and
  per person a picture's name and `f`, `r`, `d` or `n`. Never a name, hours, times, days in a row or cheers. Kept on
  the phone: iPhone in a second keychain item (the app's id plus ".group"), Android in `bluemoon_widgets` ("group").
- Freshness: the phone cannot read the group without the app. The app reads today's board of that group when it opens
  or comes back, only while a group widget is placed (`groupOn`) and at most every two minutes, and hands it over
  whenever Friends reads it anyway. After `until` (three hours, or midnight) the widget marks nobody and says
  "4 people". In Ramadan mode it is plain too.
- No group, signed out, or Friends not offered: "Friends / Open the app to see your group". A tap opens Friends
  (`<app id>://friends`).
- Pictures: boards "group" and "group2" of `mobile/tool/widgets/preview.sh` (iPhone) and the `group-*` pictures of
  `mobile/tool/widget_shot.sh` (Android). Tests: `mobile/test/group_widget_test.dart`.

## 1. The short answer

- **The web app cannot make a real widget on Android or iPhone.** Widgets are drawn by the phone's launcher from native code (Android App Widgets, iOS WidgetKit). A browser can only add an icon ("Add to Home Screen").
- So the widgets come with the **native Android app first**, then iPhone with the iOS release. This matches the build plan (Flutter, Android first).
- What the web app can still do today is small: the installed web app can show shortcuts when you long-press its icon on Android (manifest `shortcuts`), and it can notify while it is open. Neither is a widget, so we do not call them one. Not built; say if you want the shortcuts.

## 2. What a PWA can and cannot do (checked 2026-11-02)

| Platform | Widget from a web app? | Notes |
| --- | --- | --- |
| Android (Chrome, installed PWA) | **No** | Adds an icon and a launcher shortcut menu only. I found no widget support for Chrome on Android in the documentation I could reach; worth one more look right before launch. |
| iPhone (Safari, "Add to Home Screen") | **No** | Icon only. WidgetKit extensions exist only inside a native app. |
| Windows 11 (Edge, installed PWA) | Yes, but a different thing | Microsoft documents PWA widgets for the Windows 11 Widgets Board: a `widgets` array in the manifest, Adaptive Card templates, and a service worker that must do all updating. The page names Windows 11 as the only host. It does not help phones. Source: [Build PWA-driven widgets](https://learn.microsoft.com/en-gb/microsoft-edge/progressive-web-apps-chromium/how-to/widgets) (Microsoft Learn). |

If we ever wrapped the web app instead of using Flutter (Capacitor, or a Trusted Web Activity): a **Trusted Web Activity cannot feed a widget**, because the web page's storage is not readable by native code and a TWA has no JavaScript bridge. **Capacitor** can, with a small custom plugin that writes the widget snapshot (section 4) from JavaScript. Flutter remains the recommendation because the build plan, the moon/sun shader and the notifications all live there. See the build plan: https://claude.ai/artifact/VXemQFNbiax5XUzp3Yf2A3.

## 3. The widgets

All widgets use the app's flat moon/sun disc (not the WebGL one), the same filling wedge (counter-clockwise from 12 o'clock, waning the same way), tabular rounded digits, 24-hour clock, the app's language (not the phone's), and Apple-style colours. The surface follows the phone's light/dark setting. No Material You dynamic colour.

| Widget | Platform | Size | Shows |
| --- | --- | --- | --- |
| Small | Android 2×2, iPhone `systemSmall` | about 160 dp/pt square | Disc, plan chip, caption, big time, one line (ends at...). Whole widget opens the app. No button. |
| Medium | Android 4×2, iPhone `systemMedium` | about 340×160 | Bigger disc, caption, plan chip, big time, start/end times. **Start fast** button when Ready or in the eating window. |
| Lock Screen | iPhone `accessoryCircular`, `accessoryRectangular`, `accessoryInline` | system sizes | Single-colour disc and time left only. |
| Ongoing notification | Android | n/a | Already planned. Disc, time left, End/Open actions as designed. Lock-screen version is private: it only says "Lightly" and "Fasting". |
| Week (second wave) | Android 4×2, iPhone medium | | Streak, total fasts, seven dots (hollow star for a cheat day). Not on Ramadan mode. |
| Sky styles (later, Plus) | both | | Same widgets on the sky colours of Today. The timer widgets themselves stay free. |

Android phones do not show third-party widgets on the lock screen (some tablets do), so there the ongoing notification is the lock-screen surface. Re-check this at build time, Android changes it between versions.

### States (every widget)

| State | Disc | Caption | Big number | Tap |
| --- | --- | --- | --- | --- |
| Ready | Empty | "16-hour plan" | "Ready" | Open Today. Medium: Start fast |
| Fasting | Fills | "Time left" | Time left, ticking | Open Today |
| Goal reached | Full, stays full | "Goal reached" | Elapsed, still ticking | Open Today |
| Eating window | Empties | "Eating window left" | Time left in the window | Open Today. Medium: Start fast |
| Rest or break | Empty | "Day 2 of 5" | "Rest" or "Break" | Open Today, no Start button |

Moon or sun follows the user's local sunrise and sunset, exactly as in the app. Ramadan mode shows "Dawn to sunset" and "Sunset has come" (the same strings as the app), no streak, no plan chip. Copy comes from the app's own strings so English and 中文 stay identical (`L(en, zh)`).

**One line that changes with the moment (added 2026-11-13, an idea for the designer).** Since v0.109.0 the web app shows no everyday hint under the timer during a fast, because people open the app for the time left and do not stop to read. The home screen is where they are during a fast, so the few words worth saying can live on the widget instead: the line under the big number (today "Started 18:30 · ends 10:30") may change with the moment. Five words at most, one line, never two. Examples: just started, "Started 20:04"; on waking, "You slept through most of it"; later, "Your body: switching fuel" (the same stage names as the app's `NOWTX`, never a stage beyond the plan); after the goal, "End when you are ready". Rules: no line praises or pushes a longer fast, nothing about weight, fat or calories, not shown in Care mode or Ramadan mode, and the long-fast safety line stays in the app. The widget may also wear the app's sky for the hour (night, dawn, day), which was already listed as a later style. Nothing here is decided; the designer decides how widgets work.

After the goal the widget stays quiet: the disc stays full, the number keeps counting, and there is no colour change, no "stop now" wording and no widget notification. Extra time is not scored.

## 4. What the widget reads (the snapshot)

The app writes one small JSON object, "the snapshot", to storage the widget can read. It is rewritten on every change (start, end, edit start time, plan change, time off, language or theme change, app open) and once a day. The widget never reads the app's database.

```json
{
  "v": 1,
  "lang": "en",
  "mode": "fast",              // ready | fast | eat | break
  "planLabel": "16:8",         // null in Ramadan mode and on the lock screen
  "ramadan": false,
  "startMs": 1762108200000,    // epoch ms, null when not fasting
  "goalMs": 57600000,          // goal length
  "eatEndMs": null,            // end of the eating window, when mode is eat
  "eatLenMs": null,
  "breakDay": null,            // e.g. {"n":2,"of":5,"kind":"rest"}
  "skyChanges": [1762121400000, 1762160400000],  // next sunrise and sunset times (epoch ms), 3 days
  "firstSky": "moon",          // moon or sun right now
  "weekDots": ["on","on","on","cheat","on","on","today"],   // second wave only
  "streak": 7, "total": 42,    // second wave only; leave "streak" out in Care mode (it has none)
  "updatedMs": 1762152000000
}
```

Everything else is derived on the phone widget side: elapsed = now − startMs, left = goalMs − elapsed, disc fill = elapsed / goalMs, moon vs sun by comparing now with `skyChanges`. So a widget keeps being right even if the app has not run for a day. Sunrise and sunset times are computed in the app from the location the user already chose, and only the resulting times are shared, never coordinates, so no background-location permission is needed.

**Never in the snapshot:** weight, name, email, the user's photo, coordinates, safety or unwell flags, break reason (only "Rest" or "Break"), friends, account state.

**Where it lives.** Android: the app's private `SharedPreferences` (not exported). iPhone: a keychain item shared only with the app's own widget extension (built that way in 0.228.0, see "Built"). Android and iOS widgets are signed with the app, so no other app can read them.

## 5. How it gets built

### Flutter (recommended)

- Use the [`home_widget`](https://pub.dev/packages/home_widget) package to write the snapshot and ask the widget to redraw (`saveWidgetData`, `updateWidget`), and its interactivity callback for the Start fast button. The widgets themselves are native: Android (Kotlin and XML, or Glance) and iPhone (SwiftUI in a WidgetKit extension). Flutter cannot draw inside a widget.
- The snapshot is built in Dart from the same rules as the app (`core.js` rules ported). One function, `buildSnapshot(state)`, covered by unit tests; golden test: the same inputs as `tests/core.test.js`.

### Android

- **Live number without updates:** a `Chronometer` in a `RemoteViews` layout counts down by itself (count-down mode, API 24+). The timer needs no app process and no polling. This is the one place Glance is awkward (it has no Chronometer of its own; it can wrap a RemoteViews layout), so version 1 uses classic `AppWidgetProvider` + XML for the timer text.
- **Disc:** pre-render about 72 frames of the disc (moon, sun, filling, waning) as drawables, and pick the frame from elapsed/goal. 16 h / 72 is about 13 minutes per frame, which is smooth enough; no custom drawing is needed in a widget.
- **Updates:** the system only refreshes on its own every 30 minutes at best (`updatePeriodMillis` is clamped to 30 minutes). Use that as a safety net, plus our own updates when the app changes the snapshot, plus an inexact alarm about every 10 minutes while a fast runs to move the disc. Avoid exact alarms (they need a permission).
- **Appearance:** use the system widget corner radius on Android 12+, fixed Lightly colours, and the system light and dark theme. Provide a preview layout and a description for the widget picker. Minimum tap target 48 dp.
- **Resizing:** small = 2×2 cells, medium = 4×2; also allow the user to resize to 3×2 by reflowing to the small layout.

### iPhone (WidgetKit, with the iOS release)

- **Live number:** `Text(timerInterval:countsDown:)` ticks in the widget without reloads.
- **Disc:** a timeline with one entry about every 10 minutes for the next 24 hours, each drawing the disc for its date. WidgetKit has a daily budget of roughly 40 to 70 reloads, so use long timelines and reload only when the snapshot changes.
- **Lock Screen** (`accessoryCircular`, `accessoryRectangular`, `accessoryInline`): single-colour drawing; disc and time only. Mark the plan or any text beyond the time `.privacySensitive()` so it hides when the user chooses to redact on the Lock Screen.
- **Start fast button:** iOS 17 interactive widgets with an App Intent. On iOS 16 fall back to opening the app with a link (`lightly://start`).
- **Live Activity and Dynamic Island** is a separate piece of work after the widgets (the concept page already shows it).

## 6. Tap actions

| Action | Where | How |
| --- | --- | --- |
| Open Today | Whole widget, every size, every state | Android: `PendingIntent` to the main activity. iPhone: `widgetURL(lightly://today)`. |
| Start fast | Medium widget when Ready or in the eating window | Starts a fast now with the user's current plan, then updates the snapshot. Android: broadcast to a receiver that calls into the Flutter background callback. iOS 17 and later: App Intent. Does nothing if a break is on; opens the app instead, and the app explains why (as today). |
| End fast | **Never from a widget** (轻伴's medium widget: two taps since 0.233.0, below) | Ending is a hold in the app, so a pocket tap cannot do it and the app never nudges either way. |
| Edit start time, plan, anything else | Never from a widget | Open the app. |

## 7. Privacy and safety

- The snapshot holds the minimum in section 4. It is never uploaded, and the widget makes no network calls.
- Fasting itself can be health-related for some people (the privacy policy treats the safety flag that way), so the **Lock Screen shows only the disc and the time**. No plan name, no streak, no cheat days, no Ramadan or break wording. Rest or break shows as "Rest" or "Break" on the home screen, never the reason.
- No widget notifications, no badges, no urgency colours, no wording that pushes past the plan. After the goal the widget is calm. No weight, no body imagery, no fat-burn stages, no food, no coach.
- Chosen language comes from the app setting.
- Accessibility: every widget has one spoken summary ("Fasting, 1 hour 28 minutes left, ends 10:30"), text scales with the system size, contrast meets WCAG AA in light and dark, widgets never animate (so nothing to turn off for Reduce Motion).
- The Google Play data safety form and the Apple privacy label do not change because of widgets: nothing new is collected.

## 8. Order of work

1. **Android small and medium** (about 1 to 1.5 weeks after the timer MVP exists, my estimate): snapshot, Chronometer, disc frames, Start fast, picker preview, light/dark, English and 中文. Ships with the closed beta.
2. **Android ongoing notification** polish (private lock-screen version).
3. **iPhone small, medium and Lock Screen** (about 1.5 to 2 weeks, plus the Swift/SwiftUI knowledge, with the iOS release). Needs the Apple Developer account first.
4. **Live Activity and Dynamic Island.**
5. **Week widget and sky styles** (Lightly Plus) once the free widgets are live.

Build first: Android small and medium.

## 9. Open questions for TEEBO

1. **Start fast button on the medium widget.** Recommended yes (ending stays in the app only). Say no if you want the widgets strictly read-only.
2. **Default look.** Recommended: clear white or dark surface that follows the phone, so it reads on every wallpaper. Sky colours become the Plus style.
3. **Long-press shortcuts in the web app** (Today, Days). Small and honest, available on Android today. Want it?
4. **China.** Xiaomi, Oppo and Vivo phones run normal Android widgets. Huawei's HarmonyOS uses its own "service cards", which belong to the separate China track.
5. **Check before launch:** whether Chrome on Android has begun to support PWA widgets, and whether Android lets apps put widgets on the lock screen of phones.

## Start and End on 轻伴's medium widget (0.233.0)

Tengbo, 2026-12-12: "我们widget上没有按键 可以直接通过widget来用 就是用来开始或者结束 断食", then picked "开始直接开始，结束要点两下" over opening the app for each.

- **开始断食** (eating window, ready): starts the fast at the tap without opening the app (`StartFastIntent`), as the Lock Screen's Start does. When something needs Today first (a long plan's check, a plan not open yet, or a tap more than 15 minutes after the planned start, where Today offers "Start from 20:00") the button opens the app as before (`startApp` in the snapshot, `startHere` in the view).
- **结束** (while a fast runs, bottom right, quiet ink capsule, never red): the first tap only arms it (`ArmEndIntent`, run in the widget extension, kept in its own settings for six seconds), and the widget shows 「再点一下结束」 filled with ink; the second tap ends the fast at that moment (`EndFastIntent`). Untapped, it falls back to 结束. Under 10 minutes the fast is not kept, as in the app. None for a Ramadan fast. Bluemoon's widgets keep no End.
- **How it reaches the app:** both intents are Live Activity intents (`mobile/ios/LightlyLive/WidgetIntents.swift`, compiled into the app and the extension), so iPhone runs them in the app's process, opening it in the background if needed. `HomeWidgetsBridge.command` (AppDelegate) keeps the tap with its time, changes the snapshot so the widget shows it at once, and hands it to Dart on `app.fasting/widgets` ("command"); `HomeWidgets.apply` starts or ends the fast as Today would, so the Live Activity, notifications and Friends follow. A tap Dart has not answered stays on the phone and is applied with its own time when the app next opens ("pending"). A tap the app has moved past (a fast started or ended since) does nothing.
- **Which process runs the tap (0.238.1):** since iOS 27 an intent built into several targets runs in any of them unless it names one, and on Tengbo's iPhone Start ran in the widget extension, where nothing could take it ("我按开始断食 啥也没有发生"). Both intents set `allowedExecutionTargets = .main`. If one still lands in the extension, `WidgetSnapshot.keep` changes the snapshot there (the widget shows the fast at once) and keeps the tap in it under `taps`, which the app takes with "pending" when it opens. In the app, after Dart has started the fast, the intent waits up to 2.4 s for the Live Activity, because the app may only begin one from the background while the intent runs.
- iOS 17+ only (iOS 16 keeps the link that opens Today and shows no 结束). Pictures: boards "buttons" and "buttons2" of `tool/widgets/preview.sh`. Not provable on the simulator: that iPhone opens the app in the background for the tap and Flutter answers in time (otherwise the tap waits for the next open); check on a real iPhone.
