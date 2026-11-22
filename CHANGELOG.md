# Changelog

Lightly (轻伴). Every change that reaches GitHub gets a version number, a plain description and a category. Newest first. See [RELEASING.md](RELEASING.md) for the rules.

Categories: **feature**, **fix**, **design**, **copy**, **docs**, **performance**, **chore**. Version numbers are `0.MINOR.PATCH` until the first public launch: a feature or visible design change bumps MINOR, a fix, copy, docs or chore change bumps PATCH. Versions up to 0.19.2 were assigned afterwards from the commit history, so they are approximate; each has a git tag and a labelled issue.

## 0.123.0
- **feature** After you finish a 36-hour fast, 36 hours rests for 14 days. Tengbo asked on 2026-11-22 ("36 hours is quite extreme. Once users have done it, we shall lock it") and said "Yes do it" to a 14-day lock with a quiet date. It applies to everyone who can choose 36 hours, people who have fasted before and first-timers alike (first-timers waited 7 days before). In the plan sheet the 36 hours row is closed with "Rest first" and one line, "Opens again Sat, Dec 5" (12月5日周六再开放), in the phone's own date format. If 36 hours is still your plan, Today says "36 hours opens again Sat, Dec 5." (36 小时断食将于 12月5日周六 再开放。) instead of a finish time, and the button reads "Choose a plan" (选择计划) and opens the plan sheet instead of starting a fast. It counts a 36-hour fast that reached its goal; one ended early leaves it open. 24 hours is unchanged: open with its amber warning and no lock. Care mode still never offers either. English and 中文. The concept page says the same. New rule in `js/core.js` (`rest36`); tests in `tests/core.test.js` and `tests/longfast.test.js`.

## 0.122.2
- **fix** Ramadan and everyday fasting are now two separate modes, and a running fast never carries from one into the other. Tengbo found two bugs on 2026-11-21. Picking 16:8 while the day's Ramadan fast was running moved that fast over and its timer kept going. Picking Ramadan during a 16:8 fast said "End this fast first" but changed the plan anyway, so the prayer dots showed on the 16:8 arc. Now both ask first. Out of Ramadan: "Today's Ramadan fast stops here. Classic starts fresh when you tap Start", then the timer stops and nothing starts again by itself, not even at the next dawn. Into Ramadan: "Ramadan runs from dawn to sunset, so this fast ends now and is saved", then the 16:8 fast is saved and Ramadan takes over from dawn with its prayers. Closing the sheet changes nothing. A phone already left in the mixed state goes back to the running fast's own plan. Turning off Preview Ramadan mode also stops a running Ramadan fast. Picking Ramadan again while in Ramadan just closes the plan sheet. The ramadan-day test now expects the "Next: Dhuhr" line that v0.120.0 added.
- **fix** Ramadan days are clearly marked outside Ramadan mode, and a Ramadan day is saved only once. Tengbo noticed on 2026-11-21 that after leaving Ramadan mode, Days showed the Ramadan days like everyday fasts, and 20 November twice. In the everyday Days calendar a Ramadan day now carries a small crescent, the legend says "Ramadan" in a month that has one, and the day's row reads "Ramadan · Day 12" with "11 h 53 m · 05:01 → 16:54 · dawn to sunset". The double came from two phones signed in to one account, each saving the day at sunset under its own id, with the backup keeping both. Now a Ramadan day keeps one fast (a kept one first) when the app opens and after every backup sync, and the copy is removed from the backup too. Sunset never saves a day that is already kept.

## 0.122.0
- **feature** A Qibla compass in Prayer times. Tengbo asked on 2026-11-20 whether Lightly should show the Qibla itself instead of sending people to another app, looked at a drawing of four screens and said "Looks good! Let's implement it". A new Qibla row at the top of the Prayer times sheet already says the answer, for example "285° · west-northwest" from Shanghai. Tapping it opens a compass that turns with the phone: a gold line shows how far to turn ("33° Turn right"), and when the Kaaba mark reaches the pointer on top the ring turns gold, the middle says "Facing the Qibla" and the phone gives one soft buzz (it lets go only past 6°, so a shaky hand doesn't flicker it). The sheet also shows how far Mecca is. Everything is worked out on the phone: the great-circle direction from your place, and because phone compasses point to magnetic north, the World Magnetic Model 2025 turns that into true north (Shanghai is about 7° off, Toronto about 10°). On an iPhone one tap allows motion first; a laptop or a phone without a compass gets a still arrow from north and the direction in words. If your place only comes from the time zone it says "Only roughly placed" and offers Use precise location. Asks to hold the phone flat when tilted, and for a figure 8 when the iPhone compass is unsure. English and Chinese. The concept page says so too.

## 0.121.0
- **feature** Swipe between days in This month. Tengbo asked on 2026-11-20 for a left and right swipe on the Any day card of Prayer times, This month. The card follows your finger: swipe left for the next day, right for the day before. Past a quarter of the width, or with a quick flick, the old and new day slide side by side, as the days on a Friends group do; a short drag springs back, and at day 1 and the last day the card gives a little and stays. A vertical drag still scrolls the sheet. The ‹ › arrows stay and slide the same way. With Reduce Motion the new day fades in. The concept page mentions the swipe. Test: a swipe case in `tests/ramadan-prayers.test.js`.

## 0.120.0
- **feature** Prayer times in Ramadan mode: the five prayers on Today, a Prayer times sheet, your calculation method, quiet reminders and the month's timetable. Tengbo asked about prayer times on 2026-11-20 ("such a big thing across all the muslim apps"), shared the islamtaiwan.com prayer card as inspiration, saw the drawn screens and said "let's do that", with times, method and reminders as the scope. **Today.** The prayers that fall inside the arc sit on it as small dots with their names (Sunrise, Dhuhr and Asr by day; Isha in the evening), filled once passed. Next to "Iftar in" the small line names the next prayer, "Next: Asr 15:19" (下一次：晡礼 15:19), in place of the time elapsed. Fajr and Maghrib are left to the lines that already show them (suhoor ends, iftar). **Prayer times sheet.** Tapping the arc, or Prayer times in Me under This Ramadan, opens it: "Next prayer" with your place and a live countdown, the whole day's sun path above and below the horizon (filled dots have passed, the sun or moon is now, hollow dots are ahead), then Fajr, Sunrise, Dhuhr, Asr, Maghrib and Isha with the next one in a yellow pill, and a line with the date, method and Asr school, "Worked out on this phone." After Isha it shows tomorrow's times. **Calculation method.** Muslim World League (default), Umm al-Qura (Isha two hours after sunset in Ramadan), ISNA, Egyptian General Authority, Karachi, MUIS and JAKIM, Kemenag and Diyanet, and Asr Standard or Hanafi. Fajr on Today, where the fast begins, follows the method, and today's running fast moves with it. **Reminders.** A switch for each of the five prayers gives one quiet notification at that time, with no call to prayer; in the web app only while it is open in the background. **This month's timetable.** No table of numbers (Tengbo found it messy and picked "Only what changes" on 2026-11-20): two lines say how the month moves, "Suhoor ends 05:19 → 04:53, 26 min earlier by day 29" and "Iftar 17:34 → 17:56, 22 min later by day 29", then Any day shows one day's six times, stepped with ‹ › ("Day 14 · Sun, Feb 21 · Tomorrow"). Mosque minute adjustments, the call to prayer and the Qibla stay out for now. English and 中文, light and dark. The concept page's Ramadan phone shows Dhuhr and Asr on the arc and the next prayer, and a new paragraph describes the five prayer times. New rules in `js/core.js` (`prayerTimes`, `setPrayerMethod`, `PRAYER_METHODS`; `dawnHour` follows the method). New test: `tests/ramadan-prayers.test.js`; prayer cases in `tests/core.test.js`.

## 0.119.0
- **feature** Two optional taps give a Ramadan day something to do: "Break the fast" at sunset and "Remind me before dawn" at night. Tengbo found that Ramadan mode had no real interaction because the fast is on by default, and on 2026-11-20 picked "Automatic + optional taps": days stay kept automatically, with optional moments to tap. **Break the fast.** For two hours after sunset, on a day that was kept, the button on Today is a yellow "Break the fast" (开斋). One tap makes the moon glow, plays the goal chime and buzz, and Today says "Enjoy your iftar." The day was already kept at sunset, so a day nobody taps counts exactly the same, and nothing anywhere shows that it wasn't tapped. The tap is remembered with that day's fast. **Remind me before dawn.** At night the button that used to be hidden is "Remind me before dawn" (黎明前提醒我). One tap asks for notifications if needed and turns on a reminder half an hour before Fajr every night ("Suhoor ends at 05:09 · Half an hour left to eat and drink."). The button then shows "Reminder at 04:39", and a tap turns it off. In the web app a reminder only arrives while the app is open in the background, or where the browser can schedule one; the Android app will do it properly. On the evening of day 29, "Is Eid tomorrow?" comes first. English and 中文. The concept page's Ramadan phone uses the same words and the same order. Tests: `tests/ramadan-night.test.js` (break the fast, the reminder on and off), `tests/ramadan-eid.test.js`.

## 0.118.1
- **fix** Preview Ramadan mode works again outside Ramadan. In v0.118.0, with the preview switch on and Ramadan picked before the season, Today said "Ramadan begins · Tomorrow" and no fast started, because the preview has no Ramadan day number and was taken for the day before a later first day. Now only the calendar's real day 1, when you chose to begin a day later, waits like that; the preview runs the day's fast from dawn as before, and Moons shows the next season. Found right after merging, before Tengbo tried it. Test: a preview case in `tests/ramadan-eid.test.js`.

## 0.118.0
- **feature** Ramadan follows your mosque: day 1 can move a day later, and on the evening of day 29 Lightly asks whether Eid is tomorrow. Next piece of the second Ramadan design (B), which Tengbo picked on 2026-11-18. Countries begin and end Ramadan on different days, and the phone's calendar can't know when your mosque sighted the moon. **First day.** Me has a new group while Ramadan is your plan, This Ramadan (这个斋月), with First day, Last day and Days to make up. First day offers the calendar's date ("The calendar expects this") or the day after ("A day later"), under "Countries begin on different days. Follow your mosque." With a day later, the calendar's day 1 keeps Ramadan mode on but starts nothing: Today says "Ramadan begins · Tomorrow" and "Your first day is tomorrow, as you chose. Suhoor ends at 05:24." Moving it during the month renumbers the days and takes the calendar's day 1 out of the month. **Eid.** On the evening of day 29 the button on Today comes back as "Is Eid tomorrow?" (明天是开斋节吗？). It opens "Has the new moon been announced? Your mosque decides. You can change this later." with two choices. "Yes, Eid tomorrow" ends Ramadan after day 29. "Not yet" adds a day 30 that starts at dawn like the others. Until you answer, the plan button says "Eid night?" and Moons shows a dashed "?" as day 30 that opens the same question. Last day in Me opens it too. Days to make up moves into This Ramadan during the month. English and 中文, down to a 320 px phone. The concept page says the same. New rules in `js/core.js` (`setRamadanAdjust`, `ramadanCal`; `ramadanSeason` now applies the person's choices). New test: `tests/ramadan-eid.test.js`.

## 0.117.0
- **feature** In Ramadan mode the Days tab becomes Moons, a month of moons with your days kept and days to make up. Next piece of the second Ramadan design (B), which Tengbo picked on 2026-11-18. **The tab.** While Ramadan is your plan, the Days tab is called Moons (月相). Its title says "Ramadan 1448 · Feb 8 to Mar 8". Three tiles count the days Kept, Not fasting and Made up, and also serve as the legend. Under them is a weekday grid of the month, 29 or 30 days, where each day shows that evening's real moon. A solid amber ring means kept, a dashed ring means not fasting, and a ring with a dot means made up. Today has its number in yellow. A ✦ marks the odd nights of the last ten (21, 23, 25, 27, 29). The footnote reads "Each day marks itself at sunset. Tap a day to change it. ✦ Odd nights of the last ten." **Marks itself.** Every day that passes in Ramadan mode is kept at sunset, even if the app stays closed all day, unless you said "I'm not fasting today". Days before you chose Ramadan stay blank. Each day is marked only once, so a day you change stays changed. **Tap a day.** You get that day's moon, its Fajr and Iftar times and three choices: Kept, Not fasting ("Joins your days to make up") and Made up ("Fasted on another day"; once picked it shows the date, "On Feb 20"). Kept saves the day as a dawn-to-sunset fast. Not fasting and Made up remove it. Today can be changed after sunset; before that it says "Today marks itself at sunset.", and later days say "This day hasn't come yet." **Days to make up.** A row under the calendar shows how many are owed, with "Only you can see this." It opens a list of those days, each with a Made up button. The same row shows in Me, under Fasting, for as long as any days are owed, including after Eid. Out of Ramadan mode the tab is Days again. English and 中文, light and dark, down to a 320 px phone. The concept page describes the Moons calendar. New test: `tests/ramadan-moons.test.js`.

## 0.116.0
- **design** Ramadan nights show tonight's real moon, and the plan button names the day. Tengbo picked the second Ramadan design (B) on 2026-11-18; this is its first piece. **The moon.** After sunset and until dawn the moon on Today is the moon in the sky tonight: a thin crescent on the first nights of Ramadan, full in the middle of the month, waning towards Eid, lit from the right while it grows and from the left as it shrinks. It replaces the full moon that waned through the night (v0.114.1). The 3D moon shades the real phase; the flat moon draws the same shape. By day the sun still fills from dawn to sunset. **Day and night.** The plan button says "Day 13" (第 13 天) during a Ramadan day, and after sunset the night that has begun, "Night 14" (第 14 夜), because an Islamic day starts at sunset; before dawn it is still "Night 13". On the evening of the last day it says "Eid night". It never says "of 30", since the month may have 29 days. English and 中文. The concept page's Ramadan phone shows the same moon at night and names the night the same way, and its day number no longer runs one ahead while Ramadan is on. New rules in `js/core.js` (`moonAge`, `moonPhase`); `js/sphere.js` takes a phase.

## 0.115.0
- **feature** Ramadan days follow the Islamic calendar, and each day's fast starts by itself at dawn. Second step of building Ramadan mode (Tengbo, 2026-11-18). **Dates.** Ramadan's days now come from the Islamic calendar the phone already has (Umm al-Qura), counted by your own local date instead of a fixed list that assumed 30 days in UTC (audit item M3). Ramadan 1448 runs Monday 8 February to Monday 8 March 2027, 29 days; on Eid, Tuesday 9 March, your usual plan comes back. A written-out table of the same dates up to 2036 covers browsers without that calendar. Moving your first day for a local moon sighting comes in a later release. **Dawn.** With Ramadan chosen there is no Start button: the day's fast begins at dawn on its own, even if you first open the app at noon, and ends on its own at sunset (v0.114.1). Today counts down "Iftar in 5:44:34". The start time can't be edited by hand, because dawn sets it, and the line under the timer runs from Fajr to Iftar. **I'm not fasting today.** The button during a Ramadan day is a quiet "I'm not fasting today" (今天不斋戒) instead of a press-and-hold to end. It opens one sheet: "No reason needed. The day joins your days to make up, and only you see it." Nothing else is asked or stored, only the date; no fast is saved for that day. Today then shows "Iftar at 17:44" so you can still sit down with everyone, and "I'm fasting after all" brings the fast back from dawn. The count of days to make up appears with the Moons calendar in a later release. English and 中文, down to a 320 px phone. The concept page's Ramadan phone uses the same words and asks no reason, and its season is 29 days. New rules in `js/core.js` (`ramadanSeason`, `hijri`); new test: `tests/ramadan-day.test.js`.

## 0.114.1
- **fix** Ramadan mode knows when the day is over. The product audit found that after sunset Ramadan mode still said "Ready" with a Start fast button, still showed the streak card, and a fast that was still running kept counting up past sunset (audit items M1 and M2). Tengbo asked to start building Ramadan mode with this (2026-11-18). **Sunset.** A Ramadan fast that is still running at sunset now ends by itself at sunset. It is saved with sunset as its end and counts as kept, even if the app was closed and you open it hours later, and no summary sheet pops up. If the app is open at that moment it gives the usual goal sound and buzz, and Today says "It's time · Iftar" for half an hour, with "Today's fast is kept." under it. **The night.** After that Today shows the night: "Suhoor ends at 05:10" with the time in large digits, the moon full at sunset and waning until dawn, and the line under it running from sunset to Fajr. There is no Start button at night, because the next fast begins at dawn. Only the last two hours before Fajr count down ("Fast begins in 1:30:00 · Fajr 05:10"). Choosing Ramadan in the plan sheet at night starts nothing and shows the night. **Streak.** Ramadan has no streak card, and the regular streak waits: every day of a Ramadan in which you kept a fast holds it, like a break, so it carries on after Eid instead of breaking. **Dawn far north.** Where the sun never sinks far enough for Fajr (summer at high latitudes), dawn now follows the one-seventh-of-the-night rule instead of refusing to start. **Not yet.** During the day Ramadan still has its Start fast button and the countdown to sunset; the fast starting by itself at dawn, "I'm not fasting today" and the rest of the mode come in the next releases. English and 中文, down to a 320 px phone. The concept page's Ramadan phone uses the same words at night and the same half hour of iftar. New rules in `js/core.js` (`ramadanPhase`, `dawnHour`, `ramadanHold`); new test: `tests/ramadan-night.test.js`.

## 0.114.0
- **design** Sunrise and sunset is simpler: your time zone by default, precise location if you want it, and a search instead of a long list. Tengbo found the location feature too much and messy (2026-11-18). An audit found a list of 61 cities in no visible order and with no search, a 61-name wheel in setup for the same choice, a location question every new person had to answer, the same privacy paragraph twice, and today's times kept in another sheet. Tengbo picked "Automatic + search" from three designs. **Me, Sunrise and sunset.** The sheet opens on today's sunrise and sunset, then "Matched to" with three rows: the phone's time zone (Oslo, 上海; "Your phone's time zone. Automatic.", checked by default), "Precise location" ("A few minutes more exact."), and "Another city". One line under them: "Your location never leaves this phone." A city you picked shows as its own checked row ("Chosen by you"). **Another city.** A search field ("City or country"): a few letters, a country name or Chinese finds it ("os" gives Osaka and Oslo, "norway" or 挪威 gives Oslo and Bergen, 成都 gives Chengdu). It knows the 61 cities from before, the main city of every time zone in the world, and about 70 more big cities, including 30 across China (all of China is one time zone, so Chengdu's or Urumqi's sunrise is far from Shanghai's) and second cities that share a zone (Barcelona, Munich, San Francisco). Results show the country underneath. Back returns to the sheet. **Setup.** "Match the sky to your day" no longer asks first: it says "Matched to Oslo by your phone's time zone. Precise location never leaves this phone." with Continue, and "Use precise location" as the second button. The city wheel and "Choose a city instead" are gone; a city can be picked later in Me. **After a trip.** A shared location now remembers the time zone it was taken in. When the phone is in another time zone, the sky follows the new time zone until you share the location again, and the sheet says "Saved before your trip. Tap to update." **Everyone starts on the time zone.** A new phone starts on its own time zone even where a listed city shares it, so it moves with you when you travel. A city someone already picked stays. English and 中文, light and dark. The concept page's setup demo says the same and offers "Use precise location". New rules in `js/core.js` (`searchCities`, `hereStale`, the `pick` place for a searched city); tests: `tests/location.test.js` (rewritten) and `tests/core.test.js`.

## 0.113.2
- **fix** A phone in Oslo no longer gets London's sky. A friend of Tengbo's in Oslo tapped "Use my location" and the app said London (2026-11-17). **Why.** When the phone does not hand over a location (the person says no, location is off for the browser, or no fix comes), Lightly falls back to a place picked from the phone's time zone. The list has about sixty cities, and any European time zone missing from it, Oslo among them, fell back to London. That put Oslo's sunrise and sunset off by up to an hour and a half, and the app named the wrong city. The same shortcut sent other countries to New York or Shanghai. **Now.** The fallback is the phone's own time zone: every time zone has its own main city in the time zone database (Oslo for Norway's), so the moon and sun follow Oslo's real sunrise and sunset, and the place reads "Oslo" (奥斯陆; about 150 time zone cities have their Chinese name, and the rest use the phone's own wording). It follows the phone, so a new time zone after a trip moves with it. When a listed city shares the phone's time zone (Paris, Shanghai), that city is used as before. The sheet in Me, Sunrise and sunset, has a second row under Use my location when this applies: "Use my time zone. Oslo. No location needed." (使用我的时区), and the city wheel in setup lists it first. **Saying why.** If the person said no to sharing, the message now says so ("Location wasn't allowed, so Lightly is using Oslo."); otherwise it is "Couldn't get your location" as before. **People already set up.** Anyone still on the old London guess while their phone is on another time zone moves to their own time zone once; a city someone picked themselves is never changed. A backup without coordinates now restores to the phone's time zone instead of Shanghai. Nothing about a location leaves the phone, as before. English and 中文. The concept page needs no change: its demo has no time zone guess and always starts on its Shanghai sample. Rules in `js/core.js` (`zoneSpot`, `zoneName`, `guessCity`, `placeFix`); tests: `tests/core.test.js` and two new cases in `tests/location.test.js`.

## 0.113.0
- **feature** Custom is open to beginners, from 10 hours. A friend of Tengbo's pointed out that someone new to fasting may want to start shorter than 13 hours, on their own terms (2026-11-17). Until now a first-timer's shortest plan was 13:11, Custom stayed locked until three fasts of 13 hours, and its wheel started at 12 hours for everyone. **Now.** Custom can be picked by everyone from day one, in setup (a fifth tile under the four plans) and in the plan sheet, and its wheel starts at 10 hours (10:14). **How long it can go.** People who have fasted before: 10 to 23 hours, as before but from 10. First-timers: 10 to 16 hours at first, and 10 to 23 after three finished fasts of 13 hours or more, the same step that already opens longer plans. Care mode now gets Custom too: 10 to 13 hours at first, then 10 to 16 after three fasts of 13 hours, the same step as 16:8 in Care mode. The plan row says the range ("Choose 10 to 16 hours", 10 到 16 小时之间). A saved custom goal longer than someone's range comes down to it. **Setup and Care mode.** A health answer at the end of setup still lowers 16:8 and the other plans to 13:11, but a Custom plan stays: it is capped at 13 hours, and a shorter one is never pushed up, so the app never asks for more than the person chose. The last screen says "Care mode is on. You start at 11:13." with the real plan. **What does not change.** A finished 10 hour fast is a finished fast and a done day, because it met its own goal; it does not count toward opening longer plans (those still need fasts of 13 hours or more). 18:6 and 20:4 keep their "Advanced" note for first-timers, and 24 and 36 hours keep their own rules. English and 中文, down to a 320 px phone. The concept page's setup demo offers Custom to first-timers with the same ranges, and its plans section says Custom starts at 10 hours. New rules in `js/core.js` (`CUSTOM_MIN`, `customMax` now takes the fasts); new test: `tests/custom-beginner.test.js`.

## 0.112.1
- **fix** The phone's Back no longer closes Lightly by accident. Tengbo went back to the main page from another page and the app closed instead (2026-11-17). The app never told the phone about its own pages, so Back (Android's back button or gesture) had nothing to go back to and left at once. **Now.** Back steps back through what is open, one thing at a time: an open sheet closes first (a sheet with a second page, like Time off or the long-fast warning, goes back to its first page, the same as its Back button), then the monthly recap closes into Days, an open Friends group closes into its card (when you have two or more groups), and then Days, Friends or Me goes back to Today. Only Back on Today leaves the app, as before. In setup, Back goes to the step before, and leaves only from the first screen. **Never a wasted press.** Closing something yourself, with ×, Done, the group's Back or the Today tab, takes its step away again, so Back on Today always leaves at the first press, and moving between Days, Friends and Me counts as one step, not one per tab. **iPhone.** On a Home Screen app the swipe from the left edge now does the same; because the swipe already shows the screen underneath while your finger moves, what it closes goes at once instead of playing its own animation. Nothing changes in the app's own buttons and swipes: the Friends day swipe and the setup swipe still leave the screen edge to the phone. The concept page is a web page, so its demo phone is left as it is: Back there still leaves the page, as visitors expect. New test: `tests/back.test.js`.

## 0.112.0
- **design** Swipe between days on a Friends group. Tengbo asked for left and right swipes to move between the dates of a group, not only taps on the day strip (2026-11-17). **How it works.** Anywhere on the group page under its name (the days, the sky, the people) a swipe to the right goes to the day before and a swipe to the left goes to the next day, the same directions as the months in Days. The page follows the finger like a page being turned; let go past a short distance, or flick, and the day you were on and the new day move side by side on one spring. Let go early and it springs back. At today and at the first of the seven days the page only gives a little, like an iPhone list at its end. A tap on a day in the strip now slides the same way, and on a keyboard the left and right arrows on the days move one day. **What it leaves alone.** Up and down still scroll the page. A swipe that starts at the very edge of the screen is left to the phone (the iPhone's swipe back). A swipe that starts on a star or a name is a swipe, never a tap. New boards that arrive while a finger is on the page wait until it lifts. With Reduce Motion nothing follows the finger: a clear swipe changes the day with a short fade. English and 中文, light and dark, down to a 320 px phone. The concept page's demo phone swipes the same way. New test: `tests/friends-swipe.test.js`.

## 0.111.0
- **design** Editing a fast shows its total, and the fasting goal is a wheel. Tengbo forgot to end a fast, moved the end time back, and had no number that said how long the fast now was (2026-11-16). **Total.** The edit sheet (Edit times after a fast, or Edit on a day in Days) has a row under Started and Ended: "Total 16 h 20 m" (总时长 16 小时 20 分). It follows either wheel as it turns, so you see the fast add up while you fix it; if the end is not after the start it shows a dash. It is a plain row, nothing to tap, and screen readers hear it change. **Fasting goal (hours).** "Goal (hours)" was a number field that opened the keyboard. It is now "Fasting goal (hours)" (断食目标（小时）) with the same wheel as the times: whole hours that turn past a fixed "hours" (小时) on the band, like the hours of the iPhone timer, with the same tick. The row shows the number. The range is unchanged (1 to 36 hours). The Custom plan uses the same wheel and words in two more places: the plan sheet (12 to 23 hours, 12 to 16 in Care mode; the new plan applies when the wheel rests and the wheel stays open) and setup. Any open wheel now scrolls fully into view once it has opened. English and 中文, light and dark, down to a 320 px phone. The concept page's edit sheet has the Total row and the new name, and its setup wheel shows the hours the same way. New test: `tests/edit-total.test.js`; the flow and Care mode tests now turn the wheel instead of typing.

## 0.110.0
- **design** The Friends tab is never a near-empty list again. Most people have one group, two at most (friends and family), and the old list of group cards left most of the screen empty (Tengbo, 2026-11-16). **One group.** The Friends tab opens straight into it: the month's sky, the days and the people, with no list and no Back button. New group and Join with a code move into the group's ••• sheet. The first time, a small tip hangs under •••: "More groups. Start or join another group from here." It shows once, and × or a tap on ••• puts it away for good. **Two or more groups.** Each group is a card that shows its own sky of the month, small: its people are the stars with today's ring (you first, then in the order they joined), the open places are dashed, a small label names the month's sign ("Scorpio sky"), and the name and one line ("3 people · 2 fasting now") sit at the bottom with a round arrow. Up to five people the card is 262 points tall, from six people it grows to 330 to fit ten places. The whole card is one button; nothing in it is a separate control. New group and Join with a code stay under the cards. **Opening a group.** A tap on a card grows the group out of it: the page takes the card's place, size and corners and opens to the full screen on one spring, while the list sinks back. Back closes the group into the same card. The group shows today's board the card already held at once, then reads the whole week. With Reduce Motion it is a short cross-fade. Leaving one of two groups brings you straight into the one that is left. English and 中文, light and dark. The concept page's demo phone has the same two sky cards, the same motion, and, after leaving one group, the one-group tab with its tip. Today's board of each group is one small read per group a minute while the cards are on screen, kept on the phone under `lightly:friends` (never in the backup); the avatar stack and its roster reads are gone. Test: `tests/friends-ui.test.js` covers the one-group tab, the tip, the ••• rows, the sky cards, the opening motion and leaving down to one group.

## 0.109.0
- **design** Setup answers back, and Today is quiet during a fast. Tengbo asked for messages that are more interactive and fun in setup, and doubted the hints that appear during a fast (2026-11-13). **Setup.** The first screen says "Drag the moon." Drag it full and the line becomes "A full moon is a finished fast.", which is the whole idea of the app in one gesture. (With Reduce Motion the moon does not follow a finger, so the line stays "Fasting that follows the sky.") After "Have you fasted before?" a small moon answers with one line: "Welcome. We start easy, with 13 hours." or "Welcome back. Your past fasts can come too." On the plan step the line under the bar now speaks about the plan you tap: "The gentle one. Eat 09:00 to 20:00.", "The classic. Eat 12:00 to 20:00.", "A longer stretch.", "One main meal.", "Your own rhythm." for a custom plan. It replaces "Fast 20:00 to 09:00, eat 11 hours." and follows the start time. The last screen is one sentence instead of a table headed "You're set": "Tonight at 20:00, your first moon starts to fill." It says sun for a daytime start (by your own sunrise and sunset), and when the hour has already passed today it says "Your first moon is waiting. Start when you're ready." and still names the time below. Under it one quiet line has the plan and the place. **Today.** During an ordinary fast no hint appears under the timer any more ("Past halfway. Keep it light and keep sipping water." and four like it are gone). People open the app during a fast for the time left, and a sentence to read was in the way. "Your body now: switching fuel" stands there from the start. Kept, because they carry something you may need: the safety line of a 24 or 36 hour fast (water, salt, stop if unwell), the Ramadan line, the line after the goal ("Extra time isn't scored"), and the lines at rest, in the eating window and on a break. English and 中文, light and dark, down to a 320 px phone. The concept page's setup demo and demo phone do the same. New test: `tests/setup-replies.test.js`. The widget spec (`docs/widgets.md`) gains the idea of one short line that changes with the moment, for the Android app.

## 0.108.0
- **design** The birds are gone from the daytime sky. Small birds used to fly across Today every so often between sunrise and sunset. They were thin line drawings over a soft sky and a shaded sun, so they looked like scribbles, and their wings flipped as they flapped. Tengbo called it a design bug (2026-11-13). The daytime sky is now plain, as it was meant to be calm. Nothing else changes: the night keeps its stars and its shooting stars, and the sun and moon are as before. The concept page's demo phone loses its birds too. Test: `tests/day-sky.test.js` replaces `tests/birds.test.js`.

## 0.107.0
- **design** Two features are taken out again, at Tengbo's request after trying them on the phone (2026-11-11). **Share a picture** (v0.105.0) is gone: the round share button on the summary of a fast, the "Share a picture" row in the edit sheet, "Share this month" at the end of the recap, and the file that drew the pictures (`js/share.js`). **Your sky** (v0.106.0) is gone: the card under the calendar on Days and the sheet with the season's star sign. Tengbo found that the sky did not look good. **What stays.** "What is happening now" (v0.103.0) and "How did it feel?" (v0.104.0) are untouched, and so is the Friends sky with its twelve star signs. **Your data.** Nothing saved on the phone changes: neither feature stored anything of its own, so fasts, feelings, backups and exports are exactly as they were. The concept page loses both as well. The code of both stays in the git history (v0.105.0 and v0.106.0) in case a new design is wanted later.

## 0.106.0
- **feature** Your sky. Every day you finish a fast now lights a star. **Where.** The Days tab has a new card under the calendar, "Your sky", with the season's star sign, how many stars are lit and a small picture of the sky. A tap opens the sky itself: the sign's engraved figure (the same twelve as the Friends sky), one gold star for each day with a fast, and open places for the rest. **How it grows.** The first ten days light the ten stars of the figure, in order, and the figure shows through more clearly with each one. After that the figure is whole, and every further day adds a small star around it. **What counts.** Any finished fast, whatever its length and whether or not it reached its goal; a day counts once. A star looks the same for a 13 hour fast and a 20 hour one, so nothing here rewards a longer fast. **What it never says.** It counts what is lit and never what is left: no "3 to go", no streak, nothing lost when a day is skipped. A season with no fast is simply "A quiet season". **More.** A tap on a star names its day and its hours. Arrows under the sky step back through earlier seasons, as far as your first fast. The season follows the usual dates of the star signs (Scorpio is October 23 to November 21) and your own local date. **Where it is not.** Not shown in Care mode or while the plan is Ramadan, and a fast kept in Ramadan mode lights no star, the same fasts the streak leaves alone. Nothing is sent anywhere: the sky is drawn on the phone from the fasts already saved. English and 中文, light and dark, down to a 320 px phone. The concept page has the same card and sky on its Days tab, lit by the sample days of its calendar. New rules, with tests: `starDays` in `js/core.js`; `season`, `seasonStep`, `seasonText` and `extras` in `js/zodiac.js`. New test: `tests/your-sky.test.js`.

## 0.105.0
- **feature** Share a picture. A finished fast, or a whole month, can now leave the app as one clean picture. **A fast.** The summary of a fast has a round share button in its corner, and the edit sheet in Days has a row, "Share a picture". The picture shows the sky of the hour the fast ended, the sun or the moon filled as far as the fast got, the hours, the goal line ("16 h goal, reached") and the date. **A month.** The recap ends with "Share this month", under Done: the month's name, the hours fasted, one disc for each day and the count of fasts. **You see it first.** A sheet shows the exact picture before anything happens. Where the phone can share files the main button is Share and the system share sheet opens; everywhere else, and always as a second choice, Save picture puts a PNG in your downloads. **What is never in it.** No weight, no streak, no name, no place, and not how the fast felt. The picture is made on the phone and nothing is uploaded. It is the same picture for every length of fast, so it rewards no one for going longer. Not offered in Care mode or for a Ramadan fast. English and 中文. The concept page has the same button, sheet and picture, drawn by the app's own code. New file `js/share.js` (the drawing, 1080 by 1350 pixels); new test `tests/share.test.js`.

## 0.104.0
- **feature** How did it feel? When a fast ends, the summary asks one optional question with three choices: Easy, Okay, Hard. One tap picks it and saves it, the same tap again clears it, and the app says nothing back about the answer. **Where it shows.** The day in Days says "felt easy" after the times, the edit sheet can change or clear it (and a fast added by hand can carry one), and the monthly recap gains "How it felt": one bar and three counts from the fasts you marked, with no verdict. If nothing was marked the section is not there. **What it is not.** It is a note for you. No streak, unlock or reward reads it, hard is never drawn in red, and it is never shared with friends or groups. It is asked after a fast that ended early and in Care mode too, and not after a Ramadan fast. The spreadsheet export has a new last column, `felt`, and the backup file keeps it and brings it back on restore. English and 中文. The concept page has the same three choices on its summary, the line on its sample day and the section in its sample recap. The rule lives in `js/core.js` (`FEELS`, `feelOf`, `feelCount`); new test `tests/feel.test.js`.

## 0.103.0
- **feature** What is happening now. While a fast runs, a quiet line under the timer says what your body is doing: "Your body now: switching fuel". It takes the place of the hint once the hint has gone quiet (the hint still speaks for six seconds at each new hour), so nothing on Today moves and the timer stays the loudest thing. A tap opens a sheet, "What is happening now", with the stages of a fast as one list: Digesting (0 to 4 hours), Settling (4 to 8), Stored sugar (8 to 12), Switching fuel (12 to 18), New fuel (18 to 24) and Long fast (24 hours and beyond). The stage you are in is marked "Now" and open with two plain sentences; the others open with a tap. **The list stops at your plan.** A 16-hour fast shows the four stages that begin before its goal, and a later stage appears only if the fast really gets there, so the sheet never invites a longer fast. **The words are careful.** They say what usually happens and that bodies differ (the switch to fat comes "somewhere between 12 and 36 hours"), promise nothing, and never mention weight, calories or burning. Autophagy is left off the list on purpose, with a line that says why: its timing has not been measured in people. The foot says "General information, not medical advice" and names three sources as links (Anton and others, Obesity, 2018; Cahill, Annual Review of Nutrition, 2006; Bagherniya and others, Ageing Research Reviews, 2018). The line is not offered at rest, in the eating window, in Care mode or during a Ramadan fast. English and 中文. The concept page has the same line and sheet. The rule lives in `js/core.js` (`BODY`, `bodyStage`, `bodyShown`); new test `tests/now.test.js`, and the sky contrast test now measures the new line under all seven skies.

## 0.102.1
- **fix** The bar under the screen on iPhone now continues the screen instead of standing out. When Lightly is opened from the iPhone Home Screen, iOS lays the page out one status bar shorter than the screen (894 of 956 points on a Pro Max) and leaves a strip below it. This is an open bug in iOS itself (WebKit bug 313800, reported on iOS 26.3 and still in the iOS 27 betas): a web page cannot draw in that strip or be stretched into it, and the one thing it controls there is the colour. Until now the strip took the colour of the **top** of the Today sky, so at sunset a blue bar sat under a peach screen. It now takes the colour of the screen's **bottom edge**: the last colour of the sky on Today, the page colour on Days, Friends and Me, the sheet colour while a sheet is up (and the sky again once it has left), the dimmed page behind a centred dialog, night blue under the recap pop-up, each page's colour as the recap scrolls, and the setup page's colour, including the sky that arrives on its last screen. The tab bar's shadow now ends above the page's edge, so no cut line gives the edge away. Nothing changes in Safari, on Android, or on an iPhone whose Home Screen app already fills the screen. New test `tests/short-page.test.js` emulates the short page and compares the strip with the pixels along the page's bottom edge. The concept page is not affected (it is not a Home Screen app).

## 0.102.0
- **design** The rest of the UI audit: Days, Today at rest and the empty states. **A day that ended early is no longer ringed in orange.** It is a gold disc filled as far as the fast got (11 of 16 hours fills about two thirds, counter-clockwise like the timer disc), so the calendar shows how far you went instead of marking the day in a colour that read as red. Full days are the same gold circles as before. The legend and the monthly recap draw the same disc, and in dark mode the empty part is a mid grey so the date stays readable on both parts. **The day you tap opens inside the calendar card.** Its date, the fast with its times and an Edit button sit right under the grid, above the legend, and the screen moves just enough to keep them above the tab bar (the tab bar stays). Going to another month closes it. An empty day says "Nothing logged" with "Add a fast" and "Use a cheat day" as two buttons. The round floating button at the bottom right is gone: it was the one Material-style control in the app, and it covered dates on small phones. **The moon beside your total is Today's moon**, a pale moon filling a night disc, where it was a gold slice on a grey circle. **Today at rest shows the time that is loaded.** Before you start, the big readout is your plan's time (16:00:00), dimmed, with "Ready · 16-hour plan" above it (or "First fast" before your first), where it was the 64 px word "Ready". Start lights the same digits and they begin to count, so nothing jumps. The line under the moon already previews the coming fast: it marks the sunset or sunrise you will pass. Ramadan mode keeps its words. **Empty states lead with an example.** Signed out, Friends shows a small example group in the sky (five made-up people and two open places, marked "Example"), one sentence ("A private group, by invite only. See who is fasting today and cheer them on.") where there were three icon rows, and the Sign in button at the bottom of the screen. Signed in with no group it is the same example with "Start a group" and "I have an invite code" at the bottom. An invite keeps its own words. Before your first fast, Days shows an example week of discs above its one sentence and the Start a fast button. The examples are pictures: nothing in them can be tapped and screen readers skip them. The concept page matches: the loaded time at rest, the part-filled disc, the day opening under the grid with no floating button, Today's moon on Days, and the example group on Friends. Two things on the concept page were also brought in line with the app while there: finished days on its calendar are gold (they were black), and the button on its end-of-fast sheet is yellow (it was the last black button). Tested by `tests/days-detail.test.js` (new) and `tests/firstfast.test.js`; the flow and Friends tests were updated for the new screens.

## 0.101.0
- **design** The small release from the UI audit: one look per control, a quieter Today while you fast, and plan rows that show their day. **The end button is quiet.** While a fast runs, "Hold to end fast" is the same glass as the tab bar with dark or white words, so the moon or sun is the loudest thing on Today, not the button you should rarely press. It fills the same way as you hold it, stays quiet after the goal, and Start is still yellow. **One selected-tab look.** The pill under the selected tab is neutral on every tab and under every sky (it was white by day, pale yellow at night, strong yellow on Days, Friends and Me, olive in dark mode); the icon and the pill carry the state, and yellow is kept for actions. **One switch colour.** Switches are yellow everywhere (the Friends group sheet had a green one). **Three kinds of button.** Main (yellow), secondary (grey) and destructive (red). The black button is gone from the eight sheets that had it: "Start eating window" after a fast, "Done" after an import and "Sign out" are now the yellow main button, and Cancel on the Erase, Delete account, health answers, and leave or delete group sheets is the grey one. **Row arrows** sit at the right edge in the Friends group sheet, as in Me. **Plan sheet.** Each daily plan draws its share of the day as a bar (fasting hours filled, eating hours empty) and says when that fast would end: "Fast 16 hours, until 05:10" (断食 16 小时，到 05:10). From idle the time counts from now and the sheet says so; during a fast it counts from your start, and a plan you have already passed says "reached". The times keep up with the clock while the sheet is open. Locked plans keep their unlock bar, and 24 h and 36 h keep their own lines. **Small phones (320 px).** Calendar discs are round again (they were squeezed into ovals) and the rings round today and the chosen day keep clear of their neighbours; the tip under the timer balances its lines, so a last line is never one character (中文 "以。"); the last setup screen fits a 320 by 568 phone without scrolling. START and FINISH captions are 11 px, up from 10.5. The concept page's phone has the quiet end button, the neutral pill, the yellow switch and the 11 px captions, and its plans section says what the plan rows show. Not in this release (they belong to the next design release): Days discs and day detail, idle Today, empty states. Tests: tests/quiet-ui.test.js (new: the button by day and night, before and after the goal, and that holding still ends the fast; the pill on all four tabs in light and dark; switch colour in Me and in a sheet; no black button; the plan rows in English and 中文, idle, fasting, locked and More plans, and that open times keep current; captions, tip, calendar and the last setup screen at 320 px; the concept page), tests/sky-contrast.test.js (now also measures the end button's words: 252 text and sky pairs, all 4.5 or more, the button 7.8 at its lowest), unit tests, and the sheet, setup and Friends tests.

## 0.100.1
- **copy** The public pages say what is true. The concept page no longer says "Four questions, under a minute" (setup is now six to eight short screens): it says "A few quick questions, about a minute". The internal notes moved off the product page to the build-notes page (a new "Stores and widgets" section): that a mainland-China launch needs Huawei, Xiaomi and other local stores, and that the home-screen widget is Zero's best-loved feature on iOS. The product page keeps only "Lightly ships it on Android from day one". The Me phone on the concept page has the Vibration row the app has. The privacy page said GitHub hosts the app and sees your IP address; the app is now served by Cloudflare, so it says that (English and 中文). The privacy and terms pages are still drafts with their highlighted blanks, which need your answers. From the product audit, item S7 and the privacy host line of M6. The widgets page's "Read the build notes" link (audit S6) points at the repository file again now that GitHub is back, so it needed no change. Tests: tests/public-copy.test.js.

## 0.100.0
- **feature** Export my fasts now offers a spreadsheet, and says what a restore brings back. Me, Export my fasts opens a small sheet with two choices. "Spreadsheet (CSV)" saves one line per finished fast (start, end, duration in hours, goal hours, whether the goal was reached, plan name) in the phone's local time, ready for Excel, Numbers or Google Sheets; it has no weight or health answers in it, and Lightly can read it back. "Backup file (JSON)" is the same file as before (everything saved on this phone, including health answers and weight, so the sheet says to keep it private). Under both, a plain note: importing a backup brings back each fast's start, end and goal; plan, settings and health answers are not restored; signing in backs up everything. The Import sheet has the same sentence under "Lightly backup". The "Export my fasts first" button in the erase and delete sheets still saves the backup straight away. English and 中文; the concept page's export row says the same. From the product audit, item S4.
- **feature** 13 more places to pick sunrise and sunset from, so many Ramadan users find theirs in the list: Mecca, Medina, Jeddah, Doha, Kuwait City, Baghdad, Tehran, Kabul, Tashkent, Casablanca, Algiers, Tunis and Khartoum (麦加, 麦地那, 吉达, 多哈, 科威特城, 巴格达, 德黑兰, 喀布尔, 塔什干, 卡萨布兰卡, 阿尔及尔, 突尼斯, 喀土穆). The list now has 63 cities, and the phone's time zone picks Tehran, Doha or Kuwait City by itself where it matches. "Use my location" is unchanged. The prayer-time method per country still belongs to the Ramadan build. The concept page uses the same list. From the product audit, item S5. Tests: tests/export.test.js (the sheet, both downloads, nothing sensitive in the CSV, the restore note, the empty state, the erase sheet, 中文), tests/import.test.js (the CSV columns, order, quoting, a round trip back through the importer) and tests/core.test.js (every new city is complete, sits where it should, and has believable sunrise and sunset in November and in Ramadan 2027).

## 0.99.2
- **fix** Small text on Today is now easy to read under every sky, and nothing breaks on a 320 px phone. Measured with a script that reads the real colours behind each line under ten times of day (night to evening), in light and dark, English and 中文: the "Elapsed 6:00:00" line was only 3.1 against a 4.5 target on the day sky, "Time left" and the tip were just under (4.4), and the selected "Today" tab label was 3.4 at dusk. The elapsed line is now a lighter weight instead of faded, the morning and day sky text is a step darker, and at dusk the "Today" label is a paler yellow on a fainter pill. All 160 text and sky pairs now measure 4.5 or more (lowest 4.65). On a 320 px phone in 中文 the plan button ("16小时") stays on one line, the sky pill ("3 小时 17 分后日出") is no longer cut off with "…" (the little info icon hides on very narrow screens and the paddings tighten), and the Days average ("17.0 小时") no longer wraps, because its unit is now smaller. From the product audit, items S2 and S3. The concept page does the same. Tests: the plan chip and the sky pill were checked at 320 px across five times of day, eight plans, running and idle, in both languages (no wrap, no clipping, nothing outside the phone).

## 0.99.1
- **fix** The two developer switches in Me are hidden from everyone. "Preview Ramadan mode" (a tester switch that showed outside Ramadan) is gone from the list, and tapping the version line at the bottom no longer pops up screen sizes. Testers get them back by tapping the version line seven times in a row; it then says "· tester" and seven more taps turn it off. The setting lives on that one phone only (it is not saved with your fasts or the cloud backup). Anyone who already left the Ramadan preview on still sees the switch, so they can turn it off. From the product audit, item S1. The concept page's own phone keeps its Ramadan preview switch, because that is how visitors look at Ramadan there. Tests: tests/tester.test.js (nothing shown to a normal user, six taps do nothing, seven turn it on and off, the sizes and the switch work only for testers, an old preview can be turned off, 中文).

## 0.99.0
- **design** Today's daytime sky has birds instead of the two clouds. Every so often (the first one within about ten seconds, then every 20 to 50 seconds) one to three small birds fly slowly across the upper sky, above the moon or sun, flapping a few times and gliding, then fade out at the edge, like the shooting stars do at night. They show under the dawn, morning, day and sunset skies, never at night, never over a sheet or setup, and not at all with Reduce Motion. They leave and return with Today when you switch tab. The two blurred clouds are gone (they looked odd, just two of them). The concept page's demo phone does the same. Tests: tests/birds.test.js (a flock flies above the disc, moves, only by day, none with Reduce Motion, comes by itself, leaves with Today, no clouds left, app and concept page); the old clouds test is replaced.

## 0.98.6
- **fix** Switching from Today's daytime sky to another tab (Days, Friends, Me) no longer leaves grey smudges behind. The tab's plain background appeared at once, but the daytime clouds took a whole second to fade out, so they showed as dim blurred patches over the dark screen. The clouds now leave as quickly as Today's own content (about a fifth of a second) and come back gently (a third of a second) when you return to Today; while the sky itself changes through the day they still drift in and out slowly. The concept page does the same. Reduce Motion is unchanged (the clouds already stand still). Tests: tests/clouds-fade.test.js (the clouds are gone within 450 ms of leaving Today and back on return, app and concept, light and dark).

## 0.98.5
- **feature** Every version now also has a GitHub Release, with the version's changelog entry as its release notes and its category on top, so the Releases page reads like the changelog (192 past versions plus this one; the newest is marked Latest). The same Version tags action creates a Release for each new version after it tags it. `scripts/release-notes.sh <version>` builds the notes. The past releases carry today's date on GitHub (it cannot be set back); the tag dates are the original commit dates.
- **docs** RELEASING.md and AGENTS.md add the release to the tag step.

## 0.98.4
- **chore** Every version now has a version tag on GitHub (v0.1.0 up to this one, 192 tags). A small GitHub Action (`.github/workflows/version-tags.yml`) tags the commit as `v<version>` on every push to `main` and fills in any tag still missing from `scripts/version-tags.tsv`, which maps each past version to its commit. Existing tags are never moved. Two versions had the same number at the time: the "You're set" sky fix keeps `v0.94.0` and the health-answer hold is `v0.94.0-health`. No change in the app.
- **docs** RELEASING.md and AGENTS.md say the tag is automatic and what to check.

## 0.98.3
- **chore** The live site now builds straight from GitHub `main` (Cloudflare is connected to this repository), so the extra push to the GitLab copy is no longer needed. GitLab stays as a backup. No change in the app.
- **docs** README.md, RELEASING.md and AGENTS.md describe the GitHub deploy.

## 0.98.2
- **chore** Lightly's code is back on GitHub (https://github.com/KingTBO/Lightly-Fasting-App-Project) and GitLab stays as a backup copy. This release brings the GitHub history and the GitLab history together without losing either: GitHub had one change GitLab never received (the "You're set" sky fix, below), and GitLab had fourteen releases GitHub never saw (0.93.4 to 0.98.1). Nothing in the app changes except that the "You're set" sky fix is now included. Both lines had a 0.94.0, so the sky fix keeps its number with a note.
- **docs** README.md, RELEASING.md and AGENTS.md say the code lives on GitHub again, with GitLab as a mirror.

## 0.98.1
- **copy** The warning for 24 h and 36 h is much shorter. It is now a title and one line: "Done a 24-hour fast before? Only if you have done it before. Once a week at most." (for 36 h: "Twice a month at most."; 中文 "以前做过 24 小时断食吗？做过再选。每周最多一次。"). The amber line that shows when your own history suggests more rest is one short sentence too (for example "Your last long fast ended under 3 days ago. Rest a little more."). The buzz, the buttons and the rules are unchanged. The concept page says the same. Tests: tests/longfast.test.js checks the new words and that the warning stays short.

## 0.98.0
- **feature** People who have fasted before can now choose 24 h and 36 h right away. If you answered "fasted before" in setup, both long fasts are open in the plan sheet from day one, with an "Advanced" tag, no unlocking and no hard waiting. Choosing one opens an amber warning (the mark shakes and the phone buzzes, following the Vibration switch and Reduce Motion): "Done a 24-hour fast before? It is a long fast. We recommend it only if you have done one before, not as your first time. Please keep it to once a week at most." (for 36 h: twice a month at most). You tap "Yes, I have done this before" to go on, or "Not now" to go back; the short safety check before the fast starts is unchanged. How often is now advice, not a rule: the warning adds one amber line when your own history suggests more rest (a long fast ended less than 3 days ago, a second 24 h within a week, a third 36 h within 30 days, or an "I feel unwell" check-in in the last 14 days), and the plan row says "Maybe rest a few more days first", but nothing is blocked. This replaces, for these people only, the 3-fasts-of-16-h and one-24-h unlocks, the 3-day rest, the 14-day unwell pause, the first 61 days of one long fast a month and the weekly and twice-a-month limits. First-timers still start locked, with a shorter climb than before: 24 h unlocks after 6 fasts of 16 h or more over at least 2 weeks (it was 12 fasts of 16 h, 2 of them 18 h, over 4 weeks) with no "unwell" check-in in the last 14 days, and 36 h unlocks 2 weeks after a first 24 h fast (it was 4 weeks); their rests between long fasts stay as before. Care mode still hides both. English and 中文; the concept page mirrors the plan cards, the setup summary, the plan sheet and its warning. These numbers are product judgement and still need a doctor or dietitian to review them. Tests: tests/core.test.js (open at once with no fasts, Care mode, each advice note, the new first-timer climb) and tests/longfast.test.js (the warning and its buzz, Not now, Yes, a first-timer sees locked rows, Care mode, 中文).

## 0.97.2
- **design** The concept page's Friends section now shows all twelve star skies. Under the Friends card there is a tidy grid, "Each month has its own sky" with one line ("The group page shows the sign of the month, and changes with the date."), of twelve equal cards: the engraved figure softly tinted blue on the night-sky colours, the places (six people, four open seats) over it, then the name, dates, element and 中文 name under each. This month's sign is marked. English and 中文, light and dark, two columns on a phone, nothing moves by itself (so Reduce Motion needs nothing), and there is no horoscope or personality text. The figures are the same files as the app. The app itself is unchanged. Tests: tests/sky-signs.test.js now also checks the grid (twelve cards of the same size and proportions, every figure loads, this month marked for a date in every sign, English and 中文 text, fits at 1280, 390 and 320 px, no console errors).

## 0.97.1
- **fix** The star sky now follows the date by itself while the app is open. The sign comes from the phone's local date (Capricorn Dec 22 – Jan 19, Aquarius Jan 20 – Feb 18, Pisces Feb 19 – Mar 20, Aries Mar 21 – Apr 19, Taurus Apr 20 – May 20, Gemini May 21 – Jun 20, Cancer Jun 21 – Jul 22, Leo Jul 23 – Aug 22, Virgo Aug 23 – Sep 22, Libra Sep 23 – Oct 22, Scorpio Oct 23 – Nov 21, Sagittarius Nov 22 – Dec 21). Before, a group page left open past midnight, or an app brought back to the front the next day, could keep showing the old sign until the screen was rebuilt. Now the sky changes at the next local midnight, and also when the app comes back to the front, regains focus or is shown again from the cache. The caption (name, dates, element, 中文 name), the figure and the places change together; the old figure fades out while the new one rises from the Stars look, so nothing flashes. A past day picked in the week strip still shows today's sign. The concept page does the same. Tests: tests/zodiac.test.js now also checks the leap day (Feb 29 is Pisces) and the phone's local date far from UTC (the same moment is Scorpio at UTC-11 and Sagittarius at UTC+14, Shanghai, Los Angeles and Auckland at midnight); tests/friends-ui.test.js fakes the clock from Nov 21 23:59 to Nov 22 00:00 (Scorpio to Sagittarius, with the figure's opacity sampled for a flash), keeps a past day on today's sign, then moves a month ahead and brings the app back to the front (Capricorn, then Aquarius).

## 0.97.0
- **feature** Every star sign now has its own sky, not just Scorpio and Sagittarius. Capricorn, Aquarius, Pisces, Aries, Taurus, Gemini, Cancer, Leo, Virgo and Libra each get their engraved figure from Urania's Mirror (Sidney Hall, 1825, public domain, credited in the Terms and the README) behind the stars, with the same soft blue look and the same slow fade, and ten places that follow the shape of the figure: six for people along its body, then four open seats. All twelve figures sit whole inside the panel with a soft edge, so nothing is cut off; every avatar is at least 30 px from the panel edge, and no avatar, name or the caption sign name and dates ever overlaps another. The sign still follows your local date and the dates, elements and 中文 names are unchanged. One Sagittarius place moved 4 px so a name no longer touches the next avatar. The figures are smaller files (about 40 to 90 KB each) and are all kept for offline use. The concept page shows all twelve. Tests: tests/zodiac.test.js (every layout's spacing, edges and caption, every figure bundled, small and precached), tests/zodiac-art.test.js (every figure has a transparent border and no hard cut) and tests/sky-signs.test.js (a month in every sign, light and dark: the right sign and figure, nothing overlapping).

## 0.96.1
- **fix** The figure behind the star sign no longer flashes. Switching light and dark and coming back to the Friends tab used to rebuild the sky in the middle of its fade, which could show the whole panel in blue for a moment before the figure appeared and faded away. Now the fade starts again from the plain Stars look each time you open Friends or a group, rises out of the blur gently, and keeps going when the screen refreshes; the figure itself is kept, never rebuilt mid-fade. Also, the engraved scorpion was cut off by a straight line just above the bottom of the panel (its tail and stinger): both figures (Scorpio and Sagittarius) are re-fitted so the whole figure shows, tail curl and stinger, bow and hooves, with a soft fade at its edges and nothing touching the panel edge. A group that is just you no longer squashes the figure. The concept page is fixed the same way. Tests: tests/friends-ui.test.js now samples the figure on every frame across a theme switch and a trip to another tab and fails on a jump, a pop-in or a flicker (it fails without the fix); tests/sky-flash.test.js does the same on the concept page and under Reduce Motion; tests/zodiac-art.test.js checks that every figure sits inside the panel with a transparent border and no hard cut.

## 0.96.0
- **design** The Friends tab after you sign in has a new look. (1) Your groups are cards in the same white (dark: charcoal) as the Me tab cards, 128 px high, with the group name, one line ("6 people · 4 fasting now", or "Quiet today") and a small stack of people. No big page title, and no star sign on the cards. "New group" and "Join with a code" sit below. (2) Inside a group, the page shows the sky of the month's star sign by your local date (this month, Scorpio, 天蝎座, Oct 23 – Nov 21 · Water; then Sagittarius from Nov 22), with no horoscope or personality text. People are the stars, in the order they joined, you first: a fasting ring, a dashed ring for resting, a small sun flare for a reached goal, and a name under each star. A thin line joins the people and a dashed line carries on through the open seats; each open seat is a dashed "+" that opens the invite. Tap a star for a card with that person's status and Cheer (the name opens their week). The day strip, the summary line and the list of people are still there below, which is also what VoiceOver reads. (3) For Scorpio and Sagittarius the sky has a soft engraved figure behind the stars (from Urania's Mirror, 1825, public domain, credited in the Terms and the README). About every 14 seconds the thin lines dim while the figure comes up out of a blur, holds, and dissolves; the stars keep glowing. Tap the sky to switch between Stars and Figure by hand. With Reduce Motion nothing cycles by itself. The other ten signs show stars and lines only for now, on a simple ring of seats. (4) A group that is just you shows you as the first star, nine open seats and the invite (code, Share link, Copy) right on the page. Light and dark skies, English and 中文; the concept page shows the same. Nothing new is shared: only status, plan hours and day discs, no streaks, ranking, percentages or weight. Tests: tests/zodiac.test.js (the sign by date, names, slots, art files) and tests/friends-ui.test.js (cards, sky, stars, seats, the Cheer card, tap the sky, Reduce Motion, light and dark, narrow phones, a group that is just you, 中文).

## 0.95.1
- **fix** Signing in now brings you back to where you started. Sign in from the Friends tab (the button there, or from an invite) and you land on Friends; sign in from Me and you land on Me, as before. If Friends is turned off by a Care mode answer (the eating-disorder one), you land on Me. A brand-new account still goes through setup first, and Today is still never shown while the sign-in finishes. The Google button and the email link both carry this, so it also works when the link opens in another browser. Tests: tests/signin-return.test.js covers Friends, Me, no tab, Care mode, an invite code, and the Google redirect.

## 0.95.0
- **design** Three small clean-ups in setup and Friends. (1) Gender is now asked on the health step ("Is any of this true for you?"), above the answers, instead of on the weight step, so choosing Male removes "Pregnant or breastfeeding" from the list and drops it if it was already ticked. "Prefer not to say" still shows every answer and still saves nothing. The weight step no longer has a gender row. (2) The warning that opens when you tick a health answer in Me is shorter: "Fasts stay at 16:8 or shorter, with no streaks. You can undo it for 24 hours." (plus "Friends is hidden." for the eating-disorder answer, or "Care mode is already on." when it is). The "You ticked ..." line and the extra note are gone; the hold-to-confirm button, shake and buzz from 0.94.0 are unchanged. (3) The signed-out Friends tab is clearer: the title is "Fast with friends", with the one-line promise "Make a private group and see who is fasting today.", three short points (private by invite, see each other's progress, cheer each other on) and one line saying only Friends needs an account. The sign-in sheet says "Only Friends needs an account." In English and 中文; the concept page mirrors all three. Tests: tests/body.test.js (gender on the health step, Male hides and clears the pregnancy answer), tests/friends-ui.test.js (new Friends copy) and tests/care.test.js (the shorter warning).

## 0.94.0
- **design** Turning on a health answer now takes a deliberate hold. Tapping an unticked answer in Me, Health answers opens an amber warning sheet ("Turn on Care mode?", or "Add this answer?" when Care mode is already on): the warning mark shakes and the phone buzzes once, then the button counts down 3, 2, 1 while locked, says "Hold to turn on" and must be held for 2 seconds. While you hold, the mark trembles and the phone buzzes; letting go early starts again and changes nothing. Cancel is the main button. The 24-hour "Added by mistake? Undo" from 0.93.4 stays. The buzz follows the Vibration switch and Reduce Motion stops the shaking. In English and 中文; the concept page's Care mode card says the same. Tests: tests/care.test.js covers the locked button, Cancel, a short press, the trembling mark and the full hold.

## 0.93.6
- **docs** The address in the notes is corrected. The live site is https://lightly-fasting-app.tengbo-zhuang.workers.dev/ (the Cloudflare Worker that builds from GitLab `main`), not the address the 0.93.5 notes named. The README, RELEASING.md, AGENTS.md and the 0.93.5 entry below now use it, including the sign-in redirect step and the delete-account link. The older Worker called "lightly" (https://lightly.tengbo-zhuang.workers.dev/) is stale: it still serves 0.93.4 and will not update, so do not use it or add it to the redirect allow-list. Nothing in the app or the concept page changed.

## 0.93.5
- **docs** The notes for anyone working on Lightly now say where things live. The code is on GitLab (merge requests instead of pull requests, the same labels) and the site is published by Cloudflare each time `main` changes, at https://lightly-fasting-app.tengbo-zhuang.workers.dev/ instead of GitHub Pages. The README, RELEASING.md and AGENTS.md say so, "check it went live" now means opening `js/version.js` at the new address and looking at the Cloudflare deployment if it is slow, and the old GitHub Pages address is kept only as the address that would return if the code moves back to GitHub. The sign-in setup step now lists the new address for the Supabase redirect allow-list. Every release rule is unchanged: version, changelog, category, concept page and checks in proportion. Nothing in the app or the concept page changed.

## 0.93.4
- **fix** Health answers can no longer be turned on by an accidental tap. Tapping an unticked answer in Me, Health answers now opens a short sheet first ("Turn on Care mode?", or "Add this answer?" when Care mode is already on) that lists what will change: plans stop at 16:8, no 24 h or 36 h fasts, no streaks, cheat days or Ramadan mode, and the Friends tab is hidden for the eating-disorder answer. Nothing changes until you tap "Turn on", and "Turn on" ignores taps for the first half second so a double tap cannot confirm it. After you confirm, the Health answers sheet offers "Added by mistake? Undo" for 24 hours: Undo removes the answer at once, with no wait and no doctor tick, and puts back the plan, custom hours and Ramadan preview you had before. After 24 hours the agreed rules apply as before (pregnancy or breastfeeding ends in one tap, diabetes medication needs a professional's OK and 14 days, an eating-disorder answer is contact-us only). Answers already ticked before this release have no undo. In English and 中文; the concept page's Care mode card says the same. Tests: `tests/care.test.js` now covers asking first, a tap right after the sheet opens, Not now, Undo restoring the plan, and the 24-hour limit.

## 0.94.0 (the "You're set" sky, shipped on GitHub on 7 November)
- **fix** The "You're set" background no longer goes dark and then light again. It used to slide in on a navy night sky and fade to the day sky, which felt strange and unnatural. Now it starts on the same plain background as the steps before it, and the sky glides in from there only when the moon turns into the sun (or settles into a full moon at night), so the page never takes a detour through night. It also no longer flashes the sky for a moment while the screen slides in.
- **design** The sky now follows the phone's light or dark setting as well as the real time where you are. In light mode it is the same bright dawn, morning, day or sunset. In dark mode it is a deeper, softer version of the same sky (plum and ember at dawn, deep blue by day), with light text, so a dark phone never gets a bright flash. At night the sky is navy in both. While the moon fills it keeps its own small night, as in the header, and the words and the Open Lightly button change colour smoothly with the sky. The concept page matches.
- **chore** tests/finale.test.js now follows the background colour through the whole finale in light and dark mode (day, dawn and night) and checks there is no dark detour or bright flash.

## 0.93.3
- **copy** Today says "First fast" (首次断食) instead of "Ready" until you have done your first fast, then it goes back to "Ready" (准备好了). The Chinese is four characters, the same length as before, so it fits the big text. The concept page's phone belongs to someone with a streak, so it keeps "Ready".

## 0.93.2
- **copy** Capital letters: the recap title is now "Your October Recap" (the card on Days and the report), and the small labels under the numbers start with a capital: "Day streak", "Fasts" and "Average" on Days, and the same on the end-of-fast summary and the import result ("Ended", "Reached the goal", "Skipped"). The concept page matches. The recap pop-up and the section titles inside the report stay in sentence case.

## 0.93.1
- **docs** RELEASING.md: when a Pages deploy times out and its re-run never starts (v0.80.0, v0.93.0), a re-run with no jobs cannot be cancelled, so ship a small follow-up release instead of waiting. This release also puts v0.93.0 (Friends spacing) live.

## 0.93.0
- **design** Friends has more room and matches the rest of the app. The big "Friends" title is gone (Today, Days and Me have none) and the group list has a small "Your groups" label like the sections in Me. The group screen has more air between the title, the seven days and the people, taller rows and a clearer gap before the Cheer chip and the sun. Group settings and a person's sheet use the same grouped rows as Me (Invite friends, Rename group, Leave group in red; Report and Remove from group) instead of a stack of three buttons. Sheets without a short line under their title get room below it, the picture grid in "Your name in groups" no longer touches Continue, and the invite and join sheets are spaced out. The concept page matches.

## 0.92.0
- **feature** Friends: scan an invite with the camera. In "Join with a code" there is now a "Scan QR code" button under the code field. Tap it and the phone asks to use the camera, then pointing it at the QR code on a friend's phone opens the same "Join this group?" sheet as a typed code or a link. Anything that is not a Lightly invite is ignored with a short message, a refused or missing camera says so and offers typing the code, and "Type the code instead" is always one tap away. The camera starts only when you tap the button, turns off the moment the code is read or the sheet closes, and each picture is read on the phone and thrown away (nothing is recorded, saved or sent). The Privacy Policy says so. The code reader is one small file (jsQR, Apache-2.0) that loads only when someone scans.

## 0.91.0
- **feature** Friends, step 5 of 5: Friends is live for everyone. The "Friends (preview)" switch in Me is gone and the fourth tab is simply there, next to Today, Days and Me. Everything from the last releases is now on by default: start a group or join one with a code or an invite link, a 7-day strip with a sun disc per person against their own plan, a silent Cheer, and group settings. The choices made for the open questions are now final: friends do not see each other's streak, discs are always a sun (a moon would hint at a time zone), Cheer is kept, there are four tabs, and only Friends needs an account. Today, Days and Me do not change, and nothing about Friends shows on them. Anyone who answered the eating-disorder question in Health answers never sees the Friends tab. The concept page no longer says "Coming later", and the short Friends section mentions joining with a code. AGENTS.md describes Friends as part of the app.

## 0.90.0
- **feature** A pop-up for the monthly recap. The first time you open Lightly on the 1st, 2nd or 3rd of a month, a night-sky sheet rises with a glowing gold moon: "Your October recap is ready", "See my recap" (opens the report) and "Later". It shows once a month, only when the recap exists (three or more fasts) and you have not already dismissed it, and never over onboarding or another sheet. The concept page shows it too, the first time the Days tab opens.
- **chore** New tests/recappop.test.js; the recap tests that open the app on the 2nd or 3rd mark the pop-up as already seen.

## 0.89.1
- **docs** The Privacy Policy (English and 中文) now has a section for Friends: exactly what other members of a group see (name, sky picture, fasting, resting or not, plan hours, seven days, silent Cheers) and never see (hours fasted, times, place, weight, health answers, streak), how to stop sharing or leave, and that Delete account removes it all. The short version, the "what we do not collect" list and the deletion list mention it. The Terms of Use have a short paragraph on using groups fairly. The legal notes list the Friends data and what is still to do before launch (Google Play Data safety, lawyer review).

## 0.89.0
- **feature** Friends, step 4 of 5: joining a group (still only with the "Friends (preview)" switch on in Me). On the Friends tab there is now "I have an invite code" (and "Join with a code" once you have a group): type the 8 characters, or open an invite link or scan its QR code. Either way you first see a sheet with the group's name, who invited you and how many are in it, and plainly what the group will see (your name and sky picture, whether you are fasting, resting or not, and your plan in hours) and never see (hours fasted, times, where you are, your weight, a streak). Only then does "Join group" join. If you have no name for groups yet it asks for one first and comes back to the invite. Someone without an account sees the group's name on the Friends tab with "Sign in to join"; the invite code is kept through sign-in, even when the sign-in link opens in another browser. A link that is no longer valid, or a full group, says so kindly and is forgotten, and for anyone who answered the eating-disorder question an invite link does nothing. After setup, a waiting invite is mentioned in a short message instead of interrupting. English and Chinese. The concept page has the same code and join sheets.

## 0.88.0
- **feature** Friends, step 3 of 5: a group you can open (still only with the "Friends (preview)" switch on in Me). Tap a group and you see its seven days along the top, then one row per person: you first, then in the order people joined, with their sky picture, a word (Fasting, Reached goal, Fasted, Resting or Not fasting) with their plan in hours, and a small sun disc that fills to their own plan and stops at full. There is no ranking, no percentage and no streak. On today, a silent Cheer button sits beside anyone who is fasting or at their goal (one per friend per day, with Undo, and you see only how many cheers you got, never from whom). Tap a person for their last seven days as seven small discs, and to report them (the owner can also remove them). The ⋯ button opens the group's settings: members, a "Share my status" switch (off means the group sees you as resting), Invite, Rename (owner) and Leave group. The group refreshes every minute while it is open. Your phone now shares your day with the groups you are in: whether you are fasting, resting or neither, your plan in hours, and seven small day rows. Never hours fasted, times, a place, a weight, a streak or why you are resting. A fast with a sacred plan such as Ramadan hides its length. English and Chinese, light and dark. The concept page has the same settings sheet.

## 0.87.0
- **feature** Compare with others, for the monthly weight check-in. After you save a check-in, the recap asks once: "Compare with others?" If you say yes (it needs an account and is off by default), only how much your weight changed, as a percent of your starting weight, is shared without your name at about day 30, 60 and 90. The recap then shows your line (yellow) and, once at least 30 people have a value, the average of everyone (grey) with a short line such as "Day 60: you −2.1%, average −1.4%". If you are ahead of most people (and your change is modest) it says so; if you are slower it says nothing about rank. Me > About you has a "Compare with others" switch; turning it off, "Don't ask me again", removing your weight, Erase everything and Delete account all delete what was shared. The privacy page, legal notes and concept page match (the concept page shows a sample chart).
- **chore** New database file supabase/trend.sql (a table nobody can read directly, plus three functions with the 30-people minimum built in), its tests (scripts/test-trend-db.sh) and tests/trend.test.js; the Me test and the location test were brought up to date.

## 0.86.0
- **feature** Friends, step 2 of 5: the Friends tab, for trying only. In Me there is a new switch, "Friends (preview)". It is off by default, and while it is off nothing about Friends shows anywhere, and Today, Days and Me look and work exactly as before. Turn it on and a fourth tab appears. Signed out it says Friends needs an account and everything else works without one; signed in you can start a group (first choosing a name and one of eight sky pictures, never taken from your email), then share its invite as a link, a code or a QR code. Your groups are listed on the tab. It is hidden completely for anyone who answered the eating-disorder question in Health answers. English and Chinese, light and dark.

## 0.85.0
- **feature** The location list has 50 cities instead of 13: the big classic ones such as Berlin, Paris, London, Jakarta, Mumbai, Cairo, Lagos, São Paulo, Mexico City, Toronto, Seoul and Auckland, in English and 中文. The phone's time zone now picks the right one (a phone in Paris starts on Paris, not London), and the list opens on your own city. The concept page has the same list.

## 0.84.0
- **design** BMI no longer decides anything. Before, nobody with a BMI under 18.5 had their weight kept for the check-in; now every adult (18 and over) can, whatever their weight. Under 18 and Care mode are unchanged (no weight questions).
- **feature** The gender choice also has Non-binary (Male, Female, Non-binary, Prefer not to say). It is saved only when chosen, and Me > About you shows it.
- **feature** The monthly weight check-in in the recap has a "Don't ask me again" button. After it, the recap has no weight card at all. Me > About you has a "Monthly weight check-in" switch to turn it back on, or off. The privacy page and legal notes say so. Concept page matches.

## 0.83.0
- **feature** Friends, step 1 of 5: the groundwork, nothing to see yet. The database design for small groups (up to 10 people, up to 3 groups each) is written with its privacy rules built in: friends only ever see a name, a sky picture, a plan in hours and a disc, never hours fasted, times, a place, a weight or a streak, and never why someone is resting. The rules a phone follows to share its day (a running fast, Time off, cheat days, the last seven days) and to read invite codes and links are in, with tests. Today, Days and Me look and work exactly as before, and nothing is shared. The new database is not switched on yet.

## 0.82.0
- **feature** "A little about you" has an optional gender choice: Male, Female or Prefer not to say (the default). It is private like the rest: on this phone, and in your backup only if you sign in. "Prefer not to say" saves nothing. Nothing in the app uses it yet. In Me, the Weight and height row is now "About you" and shows the gender if you chose one. The Privacy Policy now lists gender with age, weight and height. While there I fixed lines in it that were out of date since v0.80.0: it still described the removed 30-day estimate and the eating questions, and said Lightly does not ask for your weight. Concept page matches.

## 0.81.2
- **design** At the end of setup the sun (or the moon's glow) now appears sooner. It starts as the moon nears full instead of waiting for the slow last stretch of the fill, and the whole finale is about 0.8 seconds shorter. Concept page too.

## 0.81.1
- **fix** At the end of setup the moon no longer empties and then fills again. The progress carries on counter-clockwise from where the header left it and finishes full, then turns into the sun or stays the moon. Concept page too.

## 0.81.0
- **design** The moon on the first setup screen now rests completely dark, so the progress moon starts from nothing when it moves up to the top and fills counter-clockwise from there. (You can still drag it to light it.)
- **design** "You're set" now finishes properly: the moon empties, fills all the way to full, and then shows what the sky is doing where you are right now. By day it turns into the sun, with a sky to match the real time (dawn, morning, day or sunset); at night it stays a full moon under the night sky. Before, the fill stopped at your plan's share of the day (about half), and it always turned into a dawn sun, even at night. The strips around the phone take the sky colour. Reduce Motion goes straight to the final picture. The concept page does the same.
- **fix** The location step always has a Continue button. While Lightly is still finding your location there is now a Continue (it uses the nearest city if you move on), with a small "Finding your location…" row, instead of only a disabled button.

## 0.80.2
- **fix** During setup the strip behind the status bar and the strip at the bottom of the phone now have the same colour as the setup screen. Before, they showed the Today sky (light blue by day, navy at night) around a light or black setup screen, which looked like the app was not filling the screen.

## 0.80.1
- **docs** RELEASING.md has a last step: check the GitHub Pages deploy went live, and what to do if it sticks in the queue or times out (cancel and re-run it from the Actions tab). The v0.80.0 deploy got stuck, so this release also starts a fresh one.

## 0.80.0
- **feature** Setup is shorter: the "How do you usually eat?" and the "Your first 30 days" estimate steps are gone. "A little about you" stays, now saying what you get ("see your weight trend, with a check-in every month") and that it is private ("it stays on this phone, and in your backup only if you sign in"). A weight is only kept for adults with a BMI of 18.5 or more; nothing is saved, and nothing said, for anyone else. Concept page matches.
- **fix** The phone shell no longer scrolls by itself when a wheel hangs below the bottom edge (it shifted every later setup screen up and left a dark band under it, for example after choosing a city).

## 0.79.2
- **design** The safety question in setup ("Is any of this true for you?") now has its check on the right as a round circle, like every other answer card, instead of a square box on the left. Concept page matches.

## 0.79.1
- **design** The setup plan step no longer has the plan tiles touching the start-time card (or the custom hours wheel): every card on that screen now keeps the same 16 px gap, in the app and on the concept page.

## 0.79.0
- **feature** The setup plan step is now one screen. "Pick your plan" also has the start time and the "Remind me when I reach my goal" switch, so the separate "Make it yours" step is gone, and first-timers get the start time too, worded "When will you start?" (people who have fasted before keep "Usual start time"). The first fast in "You're set" shows that time for everyone.
- **feature** First-timers can now pick 16:8 from the start. 18:6 and 20:4 are marked "Advanced" and can be picked too: the tile bounces once (and gives a gentle tap) and a calm line says "New to fasting? Start at 13:11 or 16:8 and step up after a few fasts." It never blocks and goes away on 13:11 or 16:8. The same applies in the plan sheet on Today. 23:1 and custom stay locked for first-timers, 24 h and 36 h stay behind progress, and Care mode keeps its limits (no 18:6, 20:4 or 23:1).
- **feature** People who have fasted before see 16:8 first and pre-selected (it follows their answer until they pick something), and a Custom tile with a wheel for 12 to 23 fasting hours. 23:1 is not offered in setup but is still in the plan sheet. The concept page matches.
- **fix** A locked saved plan now falls back to the highest plan open without a warning (16:8 for first-timers, 13:11 under Care mode), and the "new plan unlocked" message only counts plans that lost their warning.

## 0.78.1
- **fix** "Use my location" in setup no longer leaves you waiting with nothing on screen. The button turns into "Finding your location…" with a small spinner right away and can't be tapped twice, "Choose a city instead" stays one tap away, and after 8 seconds Lightly says it is taking a while and shows the city list (a late answer is still used, unless you picked a city). Under it, a bug is fixed: trying the location again after a refusal could stop the screen from updating, leaving the city list and the wrong buttons in place.
- **copy** The location step now says why it asks: "Lightly uses your precise location only to match the moon and sun to your own sunrise and sunset. It stays on this phone and is never uploaded or shared." (English and 中文, concept page too)

## 0.78.0
- **feature** In setup you can now swipe right to go back one step. The screen follows your finger and the one before slides in behind it, like going back in an iPhone app. Swiping forward does nothing: you move on only with the buttons. A swipe that starts on a wheel, a field or the welcome moon is left to that control, a short slow drag springs back, and under Reduce Motion nothing follows your finger but a clear swipe still goes back. Your earlier answers stay chosen and the moon in the header moves back with the step. The concept page's phone does the same.

## 0.77.0
- **design** Setup screens now use the design page's parts, not only its moon. The answer to "Have you fasted before?" is a separate card with a yellow check circle (the plan ladder under it is gone), the safety answers are separate cards with square yellow boxes, and the plan step shows the big hours number over a 2×2 grid of plans, with the locked ones dimmed and marked "After 3 fasts". The sunrise and sunset cards have bigger numbers and the second button is filled. The welcome puts the language as a quiet link at the top right and the title lower. The header moon is bigger, a soft grey disc when the 3D switch is off. The "You're set" summary puts each value on the right. The concept page matches.

## 0.76.0
- **feature** Setup now has the full moon story. The welcome is a night sky with the big moon (3D when the 3D switch is on) that you can drag. After Get started the same moon travels up into the header and stays there as the progress bar, gaining a share with every step. On the plan step the fasting hours are one big number that rolls when you pick another plan, with a 24-hour strip showing the fasting window. On "You're set" the moon grows back, empties, fills counter-clockwise to your plan window and turns into the sun with a soft bloom while the sky goes from night to dawn (no sparks under Care mode). Open Lightly flies the sun into the disc on Today. Imported hours roll up in the import result. The concept page mirrors all of it.

## 0.75.0
- **feature** Setup now tells the moon story. The step dots are replaced by a small 3D moon in the header that fills counter-clockwise as you answer (a flat moon when the 3D switch is off). The welcome moon is the same big moon as in the recap, plan hours roll to the new number when you pick a plan, your sunrise and sunset roll in as 24-hour times, and imported hours roll up in the import result. On "You're set" the moon fills to your plan window and turns into the sun with a soft bloom, as the sky goes from night to sunrise (no sparks under Care mode, still under Reduce Motion). The concept page mirrors it.

## 0.74.3
- **fix** In dark mode the chosen answer in a segmented control (the eating questions in setup, the kg/lb/斤 and language switches, the Days chart range) had the same colour as its track, so it looked as if nothing could be chosen. The chosen segment is now a lighter grey, like iOS.

## 0.74.2
- **fix** Setup screens no longer leave a finished animation on their content (it could keep the wheels and the page below it from responding on some iPhones), and the weight wheel is shorter (about 350 rows instead of up to 490 in lb), so it is easier for a phone to draw.

## 0.74.1
- **fix** Erase everything now also empties your backup when you are signed in. Before, the next sync brought everything back and skipped setup. The sheet says "Your backup is erased too", and if the backup can't be reached nothing is erased.
- **fix** A wheel (such as the weight wheel) could stop turning for good if the app never saw a finger lift. The next touch now takes over after a moment.

## 0.74.0
- **feature** Monthly weight check-in. If you gave a weight in setup (and Care mode is off), your monthly recap ends with a quick, optional "A quick check-in": one weight wheel and Save. After saving it shows "Before 82 kg · now 80 kg" with no judgement and a Change button. Only you see it. The concept page's recap shows the same card.
- **fix** The weight and height from setup were dropped when the app was reopened. They are now kept, and removing them in Me also reaches your other phones.
- **docs** Privacy page (English and 中文) and legal notes cover the monthly check-in.

## 0.73.0
- **feature** An optional 30-day weight estimate at the end of setup (not shown in Care mode). Three short steps: age, weight and height (kg, lb or 斤); how you eat (last meal of the day, sugary drinks); then "Your first 30 days", a modest range such as "About 0.5–1 kg" with optional habit switches that add a little. It is an estimate, never a single number, never above 2.5% of body weight, and not shown under 18 or when the BMI is under 18.5. A BMI under 24 gets "Weight isn't the point" with no numbers. Skip anywhere. There is no goal weight and no weight logging.
- **feature** Me > Your data has a Weight and height row (once you have answered) where you can see what is saved and remove it. Weight, height and age are saved in the account backup but are left out of the email sign-in link.
- **docs** The privacy page (English and 中文), docs/legal.md and the concept page's onboarding demo cover the weight questions.

## 0.72.0
- **feature** Care mode. If you tick pregnant or breastfeeding, diabetes medication or an eating-disorder history when you start, Lightly stays gentle for good: there are no streaks (Today shows a quiet "This week" row of dots, Days shows days this month, the recap drops "days in a row"), no cheat days and no Ramadan mode. Plans stop at 16:8, custom stops at 16 hours, and the 24 h and 36 h fasts show "Not offered" with no progress bar to climb. People who answered before this update are in Care mode automatically.
- **feature** New "Health answers" row in Me, under Care. Adding an answer applies at once. Pregnancy or breastfeeding ending takes one tap. Diabetes medication (or an answer from before this update) needs "a health professional who knows my situation said it is fine" and then a 14-day wait you can cancel. An eating-disorder history is not changed in the app; the sheet points to the Privacy page to contact us. When the last answer is cleared, Care mode ends and long fasts start again from zero.
- **docs** The concept page has a Care mode card, a Health answers row on Me and the new onboarding note.

## 0.71.5
- **copy** While you are on a time-off break, Today now greets you in words instead of "Break" or "Rest": "Safe travels" (旅途平安) for a trip and "Get well soon" (早日康复) when you are unwell, with one quiet line beneath ("Your streak will wait." or "Rest up. Your streak is safe."). The concept page matches.

## 0.71.4
- **design** The concept page's phone now matches the app's Me tab: a Timeline row (Arc or Day strip) that really switches the Today timeline, Delete account inside Your data (signed in only), and Sign out written as "Sign out".

## 0.71.3
- **design** The Day strip shows the small Start (or Now) and Finish captions above the two times again, the same as the arc, so it reads as complete.

## 0.71.2
- **design** On the Me tab, Sign out is now a plain red button of its own at the very end (signed in only), and Delete account is back in the Your data group, below Erase everything. The Account heading is gone.

## 0.71.1
- **fix** On the Day strip, the finish time now sits at the right end of the strip, as the end of your fast, instead of under the goal mark. The strip runs from your start to your finish, with the sunrise and sunset marked inside it.

## 0.71.0
- **design** Today now has a living sky. The background shades from a deeper colour at the top to a lighter one at the bottom as the hours of the day pass, and soft clouds drift by in the daytime (still when Reduce Motion is on). Nothing else on Today moves or changes.
- **feature** A new "Timeline" setting on the Me tab (Arc or Day strip). The Day strip shows your 24 hours from the start of the fast in the colours of the sky, with your fast on it in gold, the goal mark, a small sun and moon at sunrise and sunset, and your start and finish times. Arc stays the default.

## 0.70.1
- **design** Delete account now sits in the Account section at the end of the Me tab, below Sign out, instead of in the middle of the page.

## 0.70.0
- **design** On the Me tab, the "Back up now" button is gone, since backup already runs by itself after every change, when you open Lightly and when you come back to it. If a backup fails, Lightly now tries again by itself a minute later (up to three times) and says so, instead of asking you to tap. Sign out moves from the profile card to an Account section at the very end of Me.

## 0.69.0
- **design** The Me tab is livelier. Every row has a small icon tile (gold for fasting and care, navy for the app, grey for your data and About, red for erasing), the switches are sun yellow, and the profile card has a bigger picture and name. When you are signed in, "Backed up just now" gets a green dot. Every row and its order are the same as before. The concept page matches.

## 0.68.0
- **design** The Days header has a moon beside the total hours. It fills counter-clockwise, one slice for every day this month with a fast on it, and says "9 of 30 days" (本月 9 / 30 天). It fills in as the number rolls up. With Reduce Motion it just appears. Everything else on Days stays as it was. The concept page matches.

## 0.67.2
- **fix** The sunrise time showed as NaN:NaN in the Moon and sun sheet, and the sky pill said "Sunrise NaN:NaN" (or counted down to NaN) whenever the moon was up. The timeline's turn marker also always said "Sunset", even where the moon turns into the sun. A typo in 0.65.0 looked up the sunrise under the wrong name. All three read the real sunrise again. Nothing to do with cheat days; it only showed up for people who opened the sheet or looked at Today at night.
- **chore** The flow test now fails if the Moon and sun sheet or the sky pill ever shows NaN.

## 0.67.1
- **copy** The Cheat days sheet now says what counts as a day: "A calendar day off, midnight to midnight. Your streak keeps going." (一个日历天，午夜到午夜，连续不会断。) It replaces the old first line, so the sheet stays short. The concept page matches.

## 0.67.0
- **feature** When today is a cheat day, Start fast is closed, the same way it is during time off. Today says "Cheat day" with "Day off" in the middle, a pill at the top reads "Cheat day today · Take back" (今天是弹性日 · 收回), and tapping Start fast gives a short shake and a line telling you to take the cheat day back first. Tap the pill (or the streak card) and take the cheat day back: it returns to your count and Start fast opens again. Your streak is unchanged either way. It ends by itself at midnight.
- **fix** A cheat day can no longer be used for today while a fast is running ("You're fasting now. End the fast first."), so a fast and a cheat day never land on the same day.
- **chore** `flexBlock` in `js/core.js` has a new `fasting` reason, with unit tests (also that no cheat day can be set for a future date). Flow test covers the closed button, the nudge, Take back, and the running-fast case. The concept page matches: the demo phone closes Start fast on a cheat day, shows the same pill, and the Cheat days sheet now has a Take back button.

## 0.66.0
- **design** The recap report opens on the 3D moon and sun from Today (when the 3D switch is on): the moon fills counter-clockwise, then turns into the sun with the soft goal bloom and sparks. With the 3D switch off, or on a phone without 3D, it does the same with the flat moon and sun. The first page is now a night sky so the sun shows up, and the card still grows from yellow into it. Concept page matches.

## 0.65.0
- **design** The recap report now opens on the real moon from the Today screen (soft craters, lit part filling counter-clockwise) instead of a plain white disc. When it has filled, it blooms with the same soft light and drifting sparks as reaching a goal. With Reduce Motion on it just shows the filled moon. The concept page matches.

## 0.64.0
- **feature** The monthly recap is now a card you open. It reads "Your October recap" (你的10月回顾), with the month in dots and a "See your recap" button. Tap it and it grows from the card to fill the whole screen, and shrinks back into the card when you close it (X, Done, Esc, or pull down from the top).
- **feature** The report is a short story of the month, in chapters: the hours fasted rolling up to the total next to a moon that fills with the days you fasted; your month in the sky (one disc a day, popping in as a wave); week by week average fasts; moon and sun (how many of your fasting hours fell at night and in daylight, by the real sunrise and sunset where you are); your rhythm (when you usually start and finish, on a 24-hour clock); highlights (goals reached, longest run of days, average, busiest week); and a closing line. It never compares months and never rewards longer fasts. With Reduce Motion on, everything shows at once with a simple fade.
- **feature** The total hours at the top of Days now roll up from 0 like an odometer every time you open the Days tab.
- **chore** `monthReport` and `skySplit` in `js/core.js` with unit tests; flow test opens and closes the report. Concept page shows the same card, report and rolling number with sample data.

## 0.63.0
- **design** The concept page now has a Friends tab. The demo phone gets a fourth tab, Friends, between Days and Me. Signed out it says Friends needs an account and everything else works without one; signed in it offers Start a group, then shows a sample group, "Morning crew": the last seven days to tap through, one line of who is fasting, and one row per person with a name, a one-word status, their plan in hours (for example "Fasting · 18h") and the same counter-clockwise sun disc as Today. You can send a silent Cheer, tap a person for their week, and open Invite for a code and QR. In English and 中文, light and dark. The "Fast with friends" section is rewritten to one line, now says friends see your status and plan (never weight, times or how long you've fasted), drops the old "9-day streak" example, and has a "Try it in the phone" button.
- **fix** On the concept page, tapping where the "ends" time sits on Today no longer opens the edit-start sheet while Days or Me is open.
- **chore** `qa/run.js` walks the new Friends screens on the concept page.
- **Not in the app.** Friends is still a design preview: the sample group, names and days are made up, and nothing is sent anywhere. Defaults used where TEEBO has not decided yet (see `docs/friends` in PR 143): friends do not see streaks, discs are always a sun (never a moon at night), Cheer is kept, Friends is the third of four tabs, and an account is required. Past days show the share reached with the word Fasted.

## 0.62.0
- **feature** Monthly recap. From the 1st to the 7th of a month, the top of Days shows last month in review: total hours, a dot for every day (gold when you reached your goal, ring when you ended early, dashed for a cheat day or time off), fasts, how many reached the goal, the average, and the week with the most fasts. It only appears if the month had at least three fasts, never sends a notification, and goes away for good with the X. For example, on 1 Nov it shows October.
- **chore** `monthRecap` in `js/core.js` with unit tests, and a flow test that checks the recap shows on 3 Nov, is gone after the X, and is not there on 10 Nov.

## 0.61.1
- **docs** Rule written down: on Android, Lightly's vibration must keep working when the phone is on silent, like the system keyboard, and only the Vibration switch on the Me tab turns it off (`docs/haptics.md`, plus a Vibration row on the concept notes page). Checked the app code: nothing in Lightly looks at silent mode, the Me tab switch is the only condition. **But the web app cannot deliver this:** Chrome on Android skips `navigator.vibrate()` when the phone is on silent, and a web page cannot override that (iPhone Safari has no vibrate at all). It will come with the Android app, which uses the system touch-feedback path the keyboard uses. The notes say how, and what to test on real phones. No change to how the app behaves today.

## 0.61.0
- **feature** The top of Days now shows how many hours you have fasted in all, as the big number ("2,218 hours, since April 2026"). Under it sit your day streak, your number of fasts and your average fast. Every finished fast counts, also one ended early or imported from another app, so the total only ever goes up. It replaces the ring toward the next streak milestone and the row of milestone badges.
- **feature** New chart under the calendar: Average fast. Weeks shows one bar per week of the month you are viewing (swipe the calendar and the bars follow), each bar is the average length of the fasts you ended that week. Months shows the last six months. Tap a bar for its exact figure; a dashed line marks your plan. A week without a fast stays empty, and bars above the plan line get no extra praise. Hidden until your first fast.
- **chore** New rules in `js/core.js` (`totals`, `weekAvgs`, `monthAvgs`) with unit tests, and the flow test now checks the totals, the chart and the Weeks/Months switch. The "one month of data" step no longer breaks in the first days of a month.

## 0.60.1
- **fix** After signing in on iPhone (Google, or the email link), the app no longer flashes the Today screen before jumping to Me. Cause: the app opened on Today first and only moved to Me once the server had answered the sign-in, which on a phone takes a moment. Now it shows a calm blank screen with a small spinner (in your light or dark colours) from the very first frame, then lands on Me already signed in. A brand-new account goes from the same screen straight to the welcome steps, and someone opening the link in a fresh browser goes straight to Me too. If the server takes longer than about nine seconds, the app opens anyway.
- **fix** If your connection drops right after you come back from Google or the email link, you are still signed in. Before, the sign-in was lost without a word because the link's details were already used up. Any other failure now says "Couldn’t sign in with that link. Send a new one." instead of nothing.
- **chore** New test `tests/signin-return.test.js` records every frame while coming back from a sign-in link and fails if Today is ever on screen (it fails on 0.60.0). The concept page needs no change: nothing new to see except the brief spinner.

## 0.60.0
- **design** Designs for Lightly widgets on the home screen and Lock Screen, on a new concept page: https://kingtbo.github.io/Lightly-Fasting-App-Project/concept/widgets/ (English and 中文, light and dark). A small 2×2 and a medium 4×2 widget show the filling moon or sun, the ticking time left and when the fast ends, in four states: Ready, Fasting, Goal reached and Eating window. The medium widget has a Start fast button when you are ready; there is never an End button, because ending always means opening the app and holding. iPhone Lock Screen widgets (circular, rectangular, inline) show only the disc and the time, never the plan name. A week widget and sky-coloured styles are drawn as a later second wave. The "See it without opening the app" section of the concept page now links to it. **These are designs, not a working feature:** a web app cannot put a widget on an Android or iPhone home screen (only a native app can), so the widgets arrive with the Android app first. Nothing changed in the app itself.
- **docs** `docs/widgets.md` explains what a web app can and cannot do about widgets (checked: only Windows 11 supports PWA widgets, and that is not a phone), how the Android (App Widget with a ticking timer) and iPhone (WidgetKit, Lock Screen, Live Activity) widgets would be built from the Flutter plan, the small snapshot of data they read (start time, goal, sunrise and sunset times; no weight, email or coordinates), tap actions, privacy rules, and the order of work (Android small and medium first). PNGs of every widget are in the Figma handoff pack, folder `widgets/`.

## 0.59.1
- **docs** The draft Privacy Policy no longer has a mainland China section or mentions China's personal information law (PIPL). China is its own later project, so these pages only cover everywhere else. The Chinese-language version stays for Chinese speakers anywhere. `docs/legal.md` says so, so nobody offers Lightly in mainland China on these texts by mistake.

## 0.59.0
- **feature** Lightly now has a Privacy Policy and Terms of Use, in English and 中文, as public pages: https://kingtbo.github.io/Lightly-Fasting-App-Project/privacy/ and https://kingtbo.github.io/Lightly-Fasting-App-Project/terms/ (add `?lang=zh` for Chinese). Google Play needs the privacy page as a public link, and the app has to link to it. The Me tab has a new About group with both, a link under the delete-account page, and a "Privacy and terms" note at the bottom of the concept page. The privacy page is written from what the app really does: nothing leaves the phone unless you sign in, then only your email (or Google name and photo) and the backup, never coordinates, no ads or analytics, how to delete everything, and the yes/no safety flag treated as health-related. The terms open with a not-medical-advice notice for fasting. **Both are drafts, marked as such at the top, for a lawyer to review:** the highlighted [bracketed] items (company name and address, contact email, governing law, retention periods) still have to be filled in by the owner. See `docs/legal.md`. Same on the concept page.

## 0.58.2
- **fix** Opening Lightly from the email sign-in link (or any time on a slow connection) no longer sits on the logo screen waiting for the network. The app still checks for updates first, but if the connection hasn't answered after about a second it opens from the copy already on the phone, and picks up the update on the next launch. Before, every file waited for the network with no limit, so a slow connection meant a long logo screen. The sign-in link itself opens from the saved copy too.

## 0.58.1
- **fix** The first tick sound after opening the app, for example when you pick a profile picture, was a quick stand-in click instead of the Android tick, and only later ticks sounded right. The real tick now loads on your first touch of the screen, so every tick sounds the same from the start.

## 0.58.0
- **feature** The Me tab now shows a name instead of your email. Signed in with Google, it is your Google first name. With email, it says "Add your name" until you choose one. Tap the name to change it (up to 24 characters, clear it to go back to the Google name). Your email moves into that sheet, where it says who you're signed in as. The name is saved in your backup, so it follows you to a new phone, and it leaves with the sign-in when you sign out. Same on the concept page.

## 0.57.1
- **fix** If you delete your account on one phone, your other phones now notice. Before, a second phone stayed signed in as the deleted account and just failed to back up. Now, the next time it backs up (when you open the app, or tap Back up now), it signs out and says "This account no longer exists, so you’re signed out. Your fasts are still on this phone." Your fasts on that phone are kept. If the sign-in has simply expired, it says so instead. Being offline or a server hiccup never signs you out.

## 0.57.0
- **feature** You can now delete your Lightly account. When you are signed in, Me shows a red "Delete account" under Your data (signed out there is nothing in the cloud to delete, so it stays hidden; Erase everything still clears the phone). It opens the same careful sheet as Erase everything: a red warning, "Your account, backup and profile picture are deleted for good. This can’t be undone.", Cancel as the main button, "Export my fasts first" one tap away, a 3 second lock and then a 2 second hold. The account, the cloud backup and the profile picture are deleted on the server with your own sign-in (never from the app with a secret key), you are signed out, and Lightly asks whether to keep the fasts on this phone or erase them. If the network fails nothing is deleted and you can try again. There is also a public page for people who no longer have the app, https://kingtbo.github.io/Lightly-Fasting-App-Project/delete-account/ (English and 中文): sign in with Google or an email link, optionally download your backup, hold to delete. The server part is `supabase/functions/delete-account` (see README for the one-time deploy). Same on the concept page.

## 0.56.0
- **feature** You can now choose your profile picture on the Me tab. Tap the picture (it has a small camera mark) to open "Profile picture". If you signed in with Google, your Google photo is used straight away. Otherwise you start with one of the little sky pictures (crescent moon, full moon, sunrise, morning star, your stars, lantern, a cup of tea, water drop; the Eclipse opens after 30 fasts), and you can pick another. Anyone, signed in or not, can also choose a photo from their photos: you move and scale it under a circle, and Lightly keeps a small 256 px copy, so it works offline and is part of your backup. "Google photo" brings the Google picture back, and "Remove photo" goes back to the default. If a picture can't load, a sky picture shows instead. The sky pictures are placeholders that designers can swap by editing one list in `js/avatars.js`. Same on the concept page, in English and Chinese.

## 0.55.0
- **feature** Zero's zip has a password (Zero emails it with the download), so Lightly now asks for it. Choose the zip, type the password in a small sheet (“It’s in the email with your download.”), and Lightly unlocks it, finds the right file and shows the usual preview. A wrong password says so and lets you try again. It opens both common kinds of zip password, and the password is used only on the phone and never stored or sent. This makes the 0.54.0 zip import work with a real Zero export, which it did not before. Same on the concept page.

## 0.54.0
- **feature** Importing from Zero is now two steps: choose the zip you downloaded and Lightly opens it for you. No more unzipping and hunting for firestore.json. It finds the right file inside, ignores the rest, and still shows the preview before anything is added. A password-protected zip gets a clear message asking to unzip it first. Plain CSV and JSON files still work, and CSV or JSON inside a zip works too. Same on the concept page. Everything is still read on the phone and never uploaded.

## 0.53.5
- **fix** Closing the Erase everything sheet before the 3 second countdown ends now stops the countdown. Before, it kept running in the background and the phone still vibrated when it finished.

## 0.53.4
- **copy** The Erase everything warning now asks "Are you sure?" and names what the person would lose with their own numbers, for example "You’ll lose all 128 fasts, your 12-day streak, your plan and settings. This can’t be undone." The streak is left out when there is none, and so are the fasts when there are none. Same on the concept page.

## 0.53.3
- **copy** The Erase everything sheet is shorter: the title and one line ("Everything on this phone is deleted for good: fasts, streak, plan and settings.") instead of a warning sentence plus three similar rows. The red warning mark, 3 second lock and 2 second hold are unchanged. Same on the concept page.

## 0.53.2
- **copy** The import step in setup is now a title and one line ("Optional. Zero’s firestore.json, or a CSV or JSON file."), instead of a title plus two lines that said the same thing. Same on the concept page.

## 0.53.1
- **copy** The setup screens say much less. Each step now has one short line, and nothing is said twice. The welcome line is just "Fasting that follows the sky." "Have you fasted before?" no longer has an intro line or descriptions under each answer (the plan buttons below it show what opens). "Pick your plan" drops its intro and the "Fast 13 hours" lines under every plan (only locked plans keep "After 3 fasts"). "Make it yours" has no intro. The safety note, the location line, the import text and the final "You're set" note are each cut to one or two short sentences, in English and Chinese. The concept page's setup demo matches.

## 0.53.0
- **design** Erasing everything now takes real care, because it can't be undone. The Erase everything sheet has a red warning mark, says plainly that everything on this phone is deleted for good, and lists what goes: your fasts, streak and cheat days; your plan, setup and unlocked plans; time off and every setting. Cancel is now the main button. The erase button starts locked and counts down 3, 2, 1, then turns solid red and has to be held for 2 seconds (a short press does nothing, and the button fills as you hold). There is a quiet "Export my fasts first" button on the sheet for people who want a copy. The concept page's Erase demo matches (nothing is erased there), in English and Chinese.

## 0.52.0
- **design** The import result now has a clear "done" moment before the numbers (TEEBO picked option B). When you tap Add, the preview sheet slides away, there is a short pause, and one new sheet rises with a green check already in its header. The check draws itself, and as it lands the soft chime and the success vibration play (still once, and still following the Sound and Vibration switches). Then "Import complete", the count of fasts (counting up), the goal and skipped numbers, the dates covered and the buttons arrive one after another. The buttons take taps only once they have arrived, so a double tap on Add cannot dismiss the result. With Reduce Motion on, the check is already drawn and things simply fade in. The concept page's import demo matches, in English and Chinese.

## 0.51.1
- **docs** Added a team change log on Notion (Lightly workspace, "Team change log"): one short plain-language list of every change, with a section per person (Tengbo, Varun), so the team can see who did what. The release rules and AGENTS.md now say every contributor, and their Claude, adds each merged change to that page under their own name. The app and the concept page did not change.

## 0.51.0
- **design** When an import finishes, the result now comes up as a bottom sheet instead of a small message at the top that was easy to miss and hard to read. It is the same kind of sheet as "Fast saved": "Import complete", the number of fasts added in large type, how many of them reached their goal, how many were skipped (already in Lightly, overlapping, or with unusable times), and the dates covered. Tap **Done**, or **See in Days** to go straight to the new fasts. The chime and vibration from 0.50.0 still play with it. During setup the sheet appears over the setup screen and has only Done. The concept page's import demo matches.

## 0.50.0
- **feature** When an import finishes and fasts were added, the app now plays the same soft chime as reaching a goal, with the same success vibration (three short pulses). It plays once per import, follows the Sound and Vibration switches in Me (turn Sound off and it is silent, turn Vibration off and it does not buzz), and stays silent when the file can't be read, has no fasts in it, or there is nothing new to add. The same happens when you import during setup. The concept page's import demo (in Me and in setup) does the same, and its Sound description now mentions it.

## 0.49.1
- **design** The wheel's tick is now the stock Android click (the open-source "Effect_Tick" sound from the Android Open Source Project, Apache 2.0 licence), chosen by TEEBO after hearing it, instead of the lookalike made in code. It is a short 94 millisecond clip, about as quiet as before, and still follows the Sound setting. It loads the first time you open a wheel and works offline; until it has loaded, the old click stands in. The concept page matches. The licence note is in sounds/README.md.

## 0.49.0
- **design** The wheel's tick sound is now a dry, short mechanical click, closer to the iPhone Clock picker, instead of the soft musical blip from 0.48.0 (which sounded odd). It is a 9 millisecond burst of filtered noise with a tiny low knock under it, still quiet, still following the Sound setting, still one per 40 milliseconds. Apple's own picker sound can't be copied into the app, so this is a lookalike made in code. The concept page matches. A preview recording is in the project files (fasting-app/sounds/wheel-click-preview.wav).

## 0.48.0
- **feature** The time wheels now make a very quiet tick as each value passes, on Android and iPhone (and the concept page). It is a very short, soft click, much quieter than the goal chime, and it follows the Sound setting: turn Sound off in Me and the wheels are silent. It is also kept to one tick every 40 milliseconds, so a fast flick sounds like a roll of ticks instead of a buzz.
- On Android the wheel's vibration is unchanged (a light 3 ms tick per value, still following the Vibration setting), but it is now kept to one per 40 milliseconds, so a fast flick is a gentle roll instead of a continuous buzz.
- The iPhone vibration trick from 0.47.1 stays in the code but is no longer a goal for now: TEEBO decided real iPhone haptics will come with the iOS app.

## 0.47.1
- **fix** The wheel's tick on iPhone. In 0.47.0 the iPhone workaround never fired: it checked for a feature that Safari does not report, so it switched itself off. It now runs on every iPhone and iPad, and it taps from inside the finger's own touch movement (the only place the iPhone trick has been seen to work), one fresh invisible switch per value. iPhone has no vibration API for web pages at all, so this stays a best-effort hack: it can only tick while a finger is moving on the wheel (not while the wheel coasts after you let go), and it needs iOS 17.4 or newer with System Haptics on. The Vibration setting now shows on iPhone and turns it off. The concept page matches.
- **chore** Added a small test page for trying the iPhone tap in different situations (`tests/haptic.html`, not linked from the app).

## 0.47.0
- **design** The wheels now feel like the Apple Clock picker. They follow your finger exactly, a flick carries on with real momentum and a long glide (a hard flick can pass dozens of values), and the wheel only lines up with a row as it comes to rest, so nothing feels sticky. A light tap on a row glides to it. The hour and minute wheels now loop, so 23 is followed by 00 and 59 by 00 with no end to hit. The mouse wheel, trackpad and arrow keys still work. With Reduce Motion on, the wheel follows your finger but jumps to a value instead of gliding.
- **feature** Every time in the app is now a 24-hour clock with no AM or PM: 08:30, 20:05. This covers the wheels (hour 00 to 23, minute 00 to 59), Today (when the sky turns, when a fast ends, sunrise and sunset), Days, edit and add sheets, onboarding, and the Chinese text, which no longer says 上午, 下午 or 晚上 before the time. Stored times were never kept as 12-hour text (a start time is saved as 24-hour HH:MM or a moment in time), so nothing needs migrating and every saved fast keeps its time.
- **feature** The light tick as each value passes is kept, and the Vibration setting still turns it off. Android and desktop Chrome use the phone's vibration. iPhone Safari cannot vibrate from a web page, so on iPhone the app borrows the small tap Safari 17.4 and later plays when a switch is toggled by touch; this is a best effort that only works while a finger is on the wheel, and it could not be tried on a real iPhone here. No new sound was added (the goal chime stays the only one).
- The concept page (and its older fast demo) match: onboarding wheels, clocks and examples.

## 0.46.0
- **design** The sky pill at the top left of Today now says what it counts to (TEEBO picked option C). Before, it read "Night · 1 h 22 m left" while you fasted, which looked like a second timer next to "Time left". Now it names the event: "Sunrise 6:12 AM" before you start, and "Sunrise in 1 h 22 m" while you fast or eat. The Chinese is 日出 上午 6:12 and 1 小时 22 分后日出.
- **design** The pill is now a button with a small info mark. Tapping it opens a short sheet, "Moon and sun": "The pill counts to the next sunrise or sunset. It's not your fast." with today's sunrise and sunset. It is the same sheet as the others (round X, the background dims and blurs).
- **fix** For screen readers the pill is now a button that reads, for example, "Night, Sunrise in 7 hours 42 minutes. Opens an explanation."
- The concept page's Today demo matches, including the sheet.

## 0.45.0
- **design** The time, date and city wheels now move like the Apple Clock timer picker. A flick keeps its momentum and carries past many values instead of stopping on every number, and the wheel only glides to the nearest value once it has come to rest. Rows curve away from the centre: they fade, shrink and tilt as they leave the selected line. Touch and the mouse wheel both work, arrow keys still step one at a time, and the light haptic tick per value still follows the Vibration setting. With Reduce Motion on, rows only fade (no tilt or scale) and the wheel jumps to a value instead of gliding.
- **design** In Days, when you edit a fast, the Goal (hours) box is now a compact field that fits its number (two digits) instead of a wide block, and the little up/down arrows are gone. The Fasting hours box for a custom plan uses the same size.
- The concept page's wheel pickers (onboarding) match.

## 0.44.0
- **design** Start fast during Time off now answers when you tap it, instead of doing nothing. It still looks unavailable (dimmed), but a tap gives a short, soft shake (the same "not now" gesture Apple uses), two light taps of haptic feedback, and a message at the top: "Ready to fast? Tap End break at the top first." The End break pill lights up for a moment so you can see where to go. With Reduce Motion on there is no shake; the message and the pill highlight still appear. The Chinese is 准备好断食了吗？先点上方的“结束休息”。
- **fix** For people using a screen reader or a keyboard, Start fast during a break used to be hidden from them as a disabled button. It is now a normal button that says it is dimmed, and activating it reads out the same message.
- A fast can no longer start during a break by any route (a safety check inside the start itself, as well as the button).
- The concept page's Today demo behaves the same: tap Start fast while a break is on.

## 0.43.2
- **fix** Cheat days are not offered while Time off is on. A break already holds your streak, so spending a cheat day then would only waste one. While you are travelling or resting, the Cheat days row is gone from Me, the streak card on Today still shows your streak and week but no longer opens the Cheat days sheet, and Days does not offer "Use a cheat day". Everything comes back when the break ends, and your cheat day count is untouched. The rule lives in `flexBlock` (it now returns `break`), with a unit test.
- The concept page's Today and Me screens match: end the break in the demo and the row and the tap come back. Also fixed on the concept page: "End break" (and Me, Time off while on a break) opened the Appearance sheet instead of the break sheet, because both used the same sheet number.

## 0.43.1
- **docs** Added `AGENTS.md` at the top of the repo, so other coding agents (such as Codex) follow the same rules as the Claude threads. It points to README.md and RELEASING.md instead of repeating them, and adds how much to test for each kind of change, the Apple look, English and Chinese copy, the product guardrails, and the merge rule. The app and the concept page did not change.

## 0.43.0
- **design** The two times under the progress line are redesigned (TEEBO picked option D). Each now has a small caption (Start and Finish, or Ended and Next fast while you eat), the moon or sun the sky will show at that moment, and the time at a larger size, so they read as part of the progress line instead of floating at the corners. Before your first fast the start says "Now". The Chinese captions are 开始, 完成, 结束于 and 下次断食.
- **fix** Before a fast has started, the start time is plain text. It used to be announced as a button although it did nothing. It becomes a button (tap to edit the start time) once a fast is running or you are in the eating window.
- The concept page's Today phone matches, with the streak card and moon slightly tighter to make room.

## 0.42.0
Today audit, first open.
- **design** The big empty block between the progress line and Start fast is gone. On taller phones the spare height is now shared around the moon (a little above it, a little below it, and the most above the button), so the screen looks balanced before your first fast. It was empty because the streak card is hidden until your first fast (by design since 0.30.0, so a new person doesn't see "No streak running" and empty dots), and nothing used that space.
- **fix** The two times under the progress line now look the same. The finish time was bold and "Now" (or your start time) was regular. Both use the same size, weight and colour.
- The concept page's time labels match.

## 0.41.1
- **fix** iPhone Home Screen: your phone gives Lightly a page that ends about 62 pt above the bottom of the screen (the in-app check shows a 894 pt page on a 956 pt screen), and nothing can be drawn below it. The app now notices that and stops leaving room for the home indicator at the bottom, so the tab bar sits just above the end of the page instead of floating high, and the strip below is the same colour as the screen. The cause is still on iOS's side, so this is a workaround. The concept page did not change.

## 0.41.0
- **design** The label at the top left of Today is now a frosted "sky pill" that pairs with the plan button: a small moon or sun, the part of the day in bold (Sunset, Night, First light), and one quiet detail. Before you start it says when the sky turns, for example "until 5:07 PM". While you fast or eat, the progress line already shows that time, so the pill counts down instead ("1 h 22 m left"), and it no longer repeats "Eating window" above a readout that says the same. The pill and the button now sit on the same line, where the old text hung about 12 pt lower. The Chinese wording is 日落 · 直到 下午 5:07 and 日落 · 还剩 1 小时 22 分. The concept page matches.

## 0.40.1
- **fix** Took back the screen-stretching part of 0.38.1. On TEEBO's iPhone it made things worse: the bottom of the tab bar was cut off at the edge of the page. The change that stays is that the colour behind the app now follows the screen (sky on Today, plain on Days and Me, light and dark), so the strip under the app is the same colour as the screen instead of navy. The strip itself is still being investigated: it looks like iOS gives the Home Screen app a page that ends about 62 pt above the bottom of the screen.

## 0.40.0
Round 3 of the "feel premium" pass: the concept page reads like a product page, not a spec sheet. The app itself is unchanged.
- **design** "How it reads at a glance" is now a real screenshot of the Today screen with four numbered points on it (the disc, the moon-or-sun line, the timeline, the big number), and a numbered list beside it, instead of four equal cards.
- **design** The remaining card grids ("Playful, never pushy", "New in the app", and the notes on the moon and sun) are now one running list with a hairline between rows, so the lines can be as long or short as the idea needs. The "Try the import" and "Watch it" buttons stay with their rows.
- **design** The "Apple's look, Android first" table and the name and version notes moved off the page to their own page at /concept/notes/, since only people building the product need them. The page keeps a short "Sample content" note and a link there.
- **design** The phone demos now show the same three tabs as the app (Today, Days, Me). The Friends tab is gone from the mocks, and the Friends section says the feature is coming later instead of pointing to a tab that does not exist.

## 0.39.0
Round 3 of the "feel premium" pass: onboarding steps that show the product.
- **design** The plan step now has a small moon in the empty space above Continue. The lit wedge is the share of the day you would fast, so 16:8 lights two thirds, with a line under it, for example "16 h of fasting, 8 h to eat. Start now and you finish at 8:12 AM." Pick another plan and the wedge slides to match and the time updates.
- **design** For people who have fasted before, the "Make it yours" step shows the same preview and updates live as you turn the start-time wheel: "From 8:00 PM, a 16 h fast ends at 12:00 PM." The "You're set" step now draws your plan's wedge, filling counter-clockwise like the real disc, instead of an old moon-phase shape.
- The safety and "have you fasted before" steps stay plain on purpose. The concept page's setup steps match, including the wedge.

## 0.38.1
- **fix** On iPhone, a dark navy band sometimes showed under the tab bar when Lightly was opened from the Home Screen, so the app did not fill the screen. Two changes: the colour behind the app (and the status bar) now always follows the screen you are on (sunrise, sunset, night, and the Days and Me tabs in light or dark), so even a gap would not show a different colour; and when the phone lays the page out shorter than the screen, the app now stretches to the full screen height, so the tab bar sits above the home indicator as designed. If the band is still there, tapping the version line at the bottom of Me shows the screen numbers. The concept page did not change.

## 0.38.0
Round 3 of the "feel premium" pass: a quieter, clearer end of a fast.
- **design** When you end a fast early, the moon now holds the phase you reached for a short beat before the summary opens, instead of jumping straight to the eating window. A fast that reached its goal keeps its celebration as before.
- **design** The summary says what you did against what you aimed for: the hours count up to their value, with a line under them, "of your 16 h goal" when you ended early and "Your 16 h goal, reached" when you made it. The Chinese wording follows.
- **design** "Start Eating Window" is now "Start eating window", and the concept page's summary sheet uses the same sentence case, the same line under the hours, and "Ended early" as its title.

## 0.37.0
Round 3 of the "feel premium" pass: one haptic and sound vocabulary.
- **design** Sound and vibration were already on by default; now they follow one fixed vocabulary so the same thing always feels the same. A tiny tick on every wheel detent. A light tap for touches (pressing the disc or the main button, switches, tab changes, Undo). A small tap when the hour turns. A medium tap when a fast starts or when a hold completes. A success pattern with a soft chime when you reach your goal. Nothing fires on routine saves.
- **design** The only sound in the app is now that one soft chime. The hourly tick, the start tone, the save tone and the drag blip are gone. Turning Sound on plays the chime once so you know what you chose. Phones that can't vibrate, such as iPhones in the browser, simply stay silent and still. The Me switch for Vibration only appears where the phone supports it.
- The concept page matches: one chime, the same taps, and the Sound note now says "One soft chime when you reach your goal".

## 0.36.0
- **design** The plan button at the top right of Today now shows the fasting hours, for example "13h", "16h", "18h" or "24h" (16小时 in Chinese), because testers said "16:8" and "13:11" look like a clock. A custom plan shows its own hours ("17h"), and Ramadan still says Ramadan. The plan sheet keeps the 16:8 style names, with the eating hours, since it is a list of plans and not a time. The concept page matches.

## 0.35.1
- **fix** On the concept page, the small progress icons in "Jump to a moment" (Start the fast, Hour 5, Hour 9, Sunrise, Reach the goal, Finish and celebrate, End and eat, and the Ramadan list) still showed the old moon-phase shapes. They now show what the app shows: a wedge of light that fills counter-clockwise from the top, and unwinds the same way while eating. The wording changed from "crescent" and "thin sliver" to "the disc starts to fill from the top", in English and Chinese. The Ramadan phone preview and the "Fuller means closer" card, and the 3D notes, follow. The app itself did not change.

## 0.35.0
- **design** The progress bar on Today now marks the moment the moon turns into the sun, or the sun into the moon, for example "Sunrise 6:08 AM" above the line at the right spot. This was on the concept page from the start but had never been added to the app. It shows during a fast and during the eating window when a sunrise or sunset falls inside it, and not before you start or in Ramadan, which runs dawn to sunset. The Chinese wording is 日出 and 日落.

## 0.34.0
Round 2 of the "feel premium" pass: Days.
- **design** The two stat tiles ("Longest streak" and "Fasts completed") are replaced by one quiet line under the streak ring, for example "7 fasts this month · longest streak 3 days". The milestone chips stay.
- **design** Before your first fast, Days shows no zeros. You see one line ("Fasts you finish show up here as filled days.") and one button, "Start a fast", with the calendar greyed out and no legend.
- **design** A past day with nothing on it says "Nothing logged" and offers two rows with icons: "Add a fast" and, when it is allowed, "Use a cheat day" (hold to confirm, like on Today). A future day still says "Nothing here yet."
- The concept page's Days screen is a static picture of a busy month, so it did not change.

## 0.33.0
Round 2 of the "feel premium" pass: one sheet pattern.
- **design** Every sheet now closes from its title row with a round X (the same as on the concept page) instead of a Cancel, Close or Done pill at the bottom. A sheet keeps one primary button: Save, Choose a file, Send sign-in link and so on. Sheets that only show information or choices have no bottom button at all. The grabber and swipe still work. Sign out and Erase everything keep their Cancel because they are questions you must answer.
- **design** Editing a fast no longer ends in three stacked pills. Delete this fast is a red row inside the form, and deleting shows a toast with Undo for about five seconds that brings the fast back, including on your other devices.
- The concept page's sheets already close from their title row, so it needed no change.

## 0.32.0
- **design** The cheat days sheet is much shorter. It says what a cheat day is in one line, shows how many you have left, and gives the Monday refill in one short sentence. The four rule lines that repeated each other are gone, and the reason a cheat day can't be used today still shows when it applies. The Chinese wording follows.
- **design** Using a cheat day now takes a press and hold, the same gesture as ending a fast, so a stray tap can't spend one. The button fills as you hold and says "Hold to use a cheat day". A short press does nothing. The concept page matches.

## 0.31.0
Round 2 of the "feel premium" pass, second part: the browser's own date, time and list controls are gone.
- **design** Start times (when you edit a running fast, or edit or add a past one), your usual start time and the nearest city in setup now use Lightly's own wheels. A row shows the value in a small capsule with tabular numerals; tap it and a wheel opens in place with a day, hour, minute and AM or PM column that snap, scroll by touch, mouse wheel or arrow keys, and follow the language. The same look on every phone and browser, with no system popup.
- The concept page's setup steps use the same wheels, and the flow tests drive them by scrolling.

## 0.30.0
Round 2 of the "feel premium" pass, first part: a calmer Today readout.
- **design** On Today, the other timer value (Elapsed or Left) moves up onto the label line beside "Time left", so the number stands alone with one line above it instead of one above and one below.
- **design** The hint under the timer only shows at moments: when a stage changes, at each new hour, and when you open the app. It fades out after about six seconds. Most of the time you see just the moon and the number. Notes that carry a fact (your plan before you start, a break in progress) stay.
- **design** The streak card stays hidden until your first fast is saved. After that it says what is true now ("3 days in a row" or "No streak running") and the cheat-day count lives only inside its sheet.
- The concept page matches.

## 0.29.1
- **fix** On "Is any of this true for you?" in setup, picking or clearing an option no longer makes the whole screen flash. The step was redrawing itself and replaying its entrance animation each time a note appeared or went away. Now only the note fades in. The concept page's setup has the same fix, and a flow test guards it.

## 0.29.0
Round 1 of the "feel premium" pass (colours, logo and type faces are unchanged).
- **design** The moon now hides the stars behind it, and no star sits on the text on Today. Stars that would land there fade out and come back when the layout moves.
- **design** One icon style: the edit mark next to the start time is a real icon (it was a text symbol), the tick on the location step is the same tick as everywhere else, chevrons and ticks share one line weight, and the Today tab shows a moon at night and a sun by day, following your real sky.
- **design** Rows with a second line (for example "Use my location / Stays on your phone") get more room above and below, and the app now uses one spacing scale (4, 8, 12, 16, 24, 32). On Today, the moon, label and number sit closer together, with more space before the timeline and the streak card.
- **design** Bold text is kept for the key item on each screen. The plan chip, the label above the timer, tab names, section headers, badges, weekday letters and secondary buttons are now medium weight.
- **design** The import step in setup shows a plain file icon instead of five coloured tiles that imitated other apps.
- **copy** "Start fast" and "Hold to end fast" are in sentence case like every other label.
- **copy** Zero units are left out: "1 h past your goal" instead of "+1 h 0 m over your goal", "16 h" instead of "16 h 0 m", and a saved 16-hour fast reads "16h". The Chinese wording follows.
- **copy** The Reminders note now says what you get: "You'll hear when you reach your goal, as long as Lightly was opened recently."
- The concept page matches (copy, tab icon, stars, weights, import step).

## 0.28.9
- **copy** The Time off descriptions are back in the pop-up sheet (Travel and I feel unwell), because the 0.28.8 change was on the wrong thing. The line under the Time off row in Me is removed instead. The concept page's Me row already had none.

## 0.28.8
- **copy** The Time off sheet is less packed: Travel and "I feel unwell" no longer have a description line under them, just the name and the arrow. The concept page matches.

## 0.28.7
- **fix** Switching Appearance no longer flashes the text on the sheet. Some parts faded with their own delay, so text passed through grey between black and white. Now every colour changes in the same instant and the blur stays steady. The concept page matches.

## 0.28.6
- **fix** Switching Appearance no longer makes the blur drop out and come back. The colours now fade together while the 4 px blur behind the sheet stays in place the whole time. The concept page matches.

## 0.28.5
- **fix** The Appearance sheet has the soft 4 px blur behind it again, with the lighter dim, so it looks like the other sheets while you can still see the colours change. The concept page matches.

## 0.28.4
- **fix** Switching between Today and the other tabs now changes the background colour at once. It used to fade over more than a second, because Today has the sky behind it and the other tabs a plain background. The screens still slide and fade as before.

## 0.28.3
- **fix** Switching Appearance is now a clean cross-fade of the whole screen. Some parts were still fading in on their own inside the cross-fade, so not everything changed at once. Now every part is in its new colours from the first frame. The concept page matches.

## 0.28.2
- **fix** Switching Appearance (Auto, Light, Dark) now fades the whole screen smoothly in one piece. Before, some parts changed instantly and others slowly, so it looked half-switched. With Reduce Motion it changes instantly.
- **design** The Appearance sheet now stays open after you choose, with a light dim and no blur, so you can see the change behind it. Close it with Done. The concept page's Appearance row now works the same way.

## 0.28.1
- **chore** The alignment checks are much faster: they now run a quick sweep by default (about 1 minute instead of 15 or more), run in parallel, and can be limited to some screens. The full sweep is still there with `--full`, for big layout changes and bigger releases. RELEASING.md says when to use which.

## 0.28.0
- **feature** "Continue with Google" is on the Me tab. It sends you to Google through Supabase and brings you back to the Me tab, with your fasts backed up and merged the same way as email sign-in. Until Google is switched on in the Supabase project, the button shows a short message and email keeps working. The concept page shows the button too.

## 0.27.1
- **fix** On Days, the date you tap is now clearly highlighted with a bold ring, including on the yellow filled days. Before, a tapped yellow day looked unchanged.
- **design** Days starts with no date selected, and the day description (and its fasts) appears only after you tap a date. Leaving and coming back clears the selection. The concept page matches.

## 0.27.0
- **design** Swiping between months is smoother: the old month slides away while the new one slides in beside it, carrying the speed of your swipe, and the card eases to the new height. The streak ring no longer redraws every time you change month or tap a day.
- **feature** Days has a round edit button at the bottom right. It slides in from the right once you tap a date: a pencil to change the fast on that day, or a plus to add one you forgot. It replaces the "Add a fast for this day" row under the calendar. The concept page matches.

## 0.26.0
- **feature** Days: swipe the calendar. Swipe right for earlier months, left for later ones; it follows your finger and springs back at the first and last month.
- **feature** Days: tap the month and year to open a floating picker over the blurred background, with a shortcut for every month and a year row. It appears only once you have more than one month of fasts, and only months with data can be chosen.
- **feature** The top of Days is now a milestone area: a ring that fills toward your next streak milestone (3, 7, 14, 30, 60, 100 days), plain-word numbers ("Longest streak", "Fasts completed"), earned milestone badges, and a "Your longest streak" badge when you are on a record. It replaces the three small numbers (streak, best, fasts).
- **design** The "Use a cheat day for this day" row is gone from Days, since cheat days live on the Today screen. The concept page matches all of this.

## 0.25.1
- **design** The blur behind sheets is lighter still, 4 px. The concept page matches.

## 0.25.0
- **design** The blur behind sheets is softer (6 px instead of 14 px), so the screen behind stays recognisable. The concept page matches.

## 0.24.0
- **design** Sheets now blur what is behind them instead of only darkening it: plans, Time off, edit times, cheat days, import and the rest. The dim is lighter, and the blur fades in and out with the sheet, including while you drag it down. With Reduce Transparency on, or where blur is unsupported, you get a plain darker dim instead. The concept page matches.

## 0.23.0
- **feature** Setup now ends with a "You're set" screen in the app too: your plan, how Lightly follows the sun, and when your first fast can start, then "Open Lightly". The concept page already had it; it now says "Sunrise and sunset".
- **design** The safety questions moved to the last step before that summary. If anything applies, the plan is set to 13:11 there and longer fasts stay off.
- **design** "Have you fasted before?" is fuller: four plan tiles (13:11, 16:8, 18:6, 20:4) light up as you choose, showing where you start and what opens later. No food or weight pictures. The concept page matches, and it no longer loses the Continue button after the doctor note.

## 0.22.2
- **fix** The Time off sheet no longer shows two huge black arrows. The Travel and "I feel unwell" options now have the small grey arrow every other list has, so their text has room again, in English and 中文, light and dark. The concept page shows the same arrows.

## 0.22.1
- **fix** Your precise location now really stays on the phone. The cloud backup and the sign-in link used to carry the saved coordinates; they now carry only that you use your location, and each phone keeps its own coordinates. A new phone signing in picks a nearby city until you allow location there.

## 0.22.0
- **design** The last onboarding step no longer asks "where you are". It is now "Match the sky to your day", says plainly that your location is used on this phone only to work out sunrise and sunset and is never uploaded or shared, and makes "Use my location" the main button. "Choose a city instead" is a quiet link underneath; the city list only appears if you ask for it or if location is not available.
- **copy** In Me, the row and sheet are now "Sunrise and sunset" (日出日落), with the same privacy wording and "Or choose a city" under the location button. The concept page matches, in English and Chinese.

## 0.21.5
- **design** The 3, 7, 10, 14 day quick picks now use a highlight that slides smoothly to the chosen day, and the day count, return date and arrows update in place instead of redrawing the sheet. With Reduce Motion it changes without sliding.

## 0.21.4
- **design** Travel sheet redesigned: a large day count with round minus and plus buttons, quick picks for 3, 7, 10 and 14 days, a divider above the return date, and a Back button. The unwell sheet also has Back now.
- **feature** While you are on a break, Today says "Break" (travel) or "Rest" (feeling unwell) with the day count, instead of "Ready". Start Fast is greyed out and cannot be pressed, a short line explains why, and the pill at the top reads "End break". The timeline is hidden during a break.
- **fix** The break pill showed the day count without "days" in Chinese.

## 0.21.3
- **design** The I feel unwell card uses a plain heart icon, without the bandage.

## 0.21.2
- **design** Time off cards use drawn icons again (a plane and a heart with a bandage) instead of emoji, so they look the same on every phone.

## 0.21.1
- **design** Time off uses the ✈️ and ❤️‍🩹 emoji for Travel and I feel unwell instead of line icons, in the app and on the concept page.

## 0.21.0
- **feature** New Time off sheet in Me, under Care (it replaces "I feel unwell"). Choose Travel and pick 1 to 14 days, or choose I feel unwell and a two-week break starts right away. A pill on Today shows which day of the break it is, and you can end the break early from there or from Me.
- **feature** Break days keep your streak, like cheat days, without growing it. They show as dotted days in the calendar. A break for feeling unwell also keeps long fasts paused for the two weeks, even if you end it early.
- **design** The big titles Today, Days and Me at the top of each tab are gone.
- **chore** Removed the Plan row in Me (the plan is still changed from the chip on Today) and the Redo setup row.

## 0.20.0
- **design** The app now has one accent: the sun yellow. The selected tab, links, back buttons, calendar arrows, check marks and tick boxes no longer use system blue. In light mode links and the selected tab use dark ink and a deep amber, because yellow text is too faint on white.
- **design** On Today the stars no longer run through the time and the sentences under the moon, and they no longer show across the moon itself. Secondary text on the night sky is a little brighter.
- **design** The floating tab bar has a plainer selected pill, slightly larger labels (larger still in Chinese), and content now fades out under it instead of being cut off.
- **design** Me: Usual start time shows "Not set" like any other row until you choose a time, instead of a blank browser time field. The Timer style row is gone (the large light numerals stay).
- **copy** Locked plans in onboarding say "After 3 fasts" instead of "Opens as you go".

## 0.19.4
- **chore** (this change) Added `scripts/tag-history.sh`, which creates the version tags for the past changes. The tags could not be pushed from the automated session, so they need to be pushed once from a normal clone.

## 0.19.3
- **docs** (this change) Past changes now carry version numbers, tags, releases and labelled issues. Version numbers before this one were assigned afterwards, so they are approximate.

## 0.19.2
- **docs** (commit 3ccf32e) Added the changelog, release rules, a version number and issue labels.

## 0.19.1
- **fix** (commit 60993a9) The In season badge on the Ramadan plan now lines up with its title.

## 0.19.0
- **design** (commit 836163e) Progress now fills the disc as a wedge growing counter-clockwise from 12 o'clock, and unwinds the same way while eating.

## 0.18.0
- **design** (commit 7391f02) Made the sweep a visible animation (replaced later).

## 0.17.0
- **design** (commit 448655a) Made the sweep counter-clockwise (replaced later).

## 0.16.0
- **design** (commit 90a9918) First try at a clockwise moon-to-sun sweep (replaced later).

## 0.15.1
- **docs** (commit c532ddb) The concept page gains a Days tab, Me settings that match the app and an Edit times sheet.

## 0.15.0
- **feature** (commit b456df8) Removed the Card timer style and added an optional import step to onboarding.

## 0.14.1
- **docs** (commit 901c401) The concept page can play the celebration and has a 'New in the app' section.

## 0.14.0
- **feature** (commit 1cfcd72) A short celebration when a fast reaches its goal.

## 0.13.4
- **fix** (commit 861c194) Undid the stretch, added iPhone launch images and a size readout in the Me footer.

## 0.13.3
- **fix** (commit bb7f45f) Tried stretching the app to the real screen height in Home Screen mode (later undone).

## 0.13.2
- **fix** (commit da5ba83) Tried filling the whole screen on phones to remove the strip at the bottom of the Home Screen app.

## 0.13.1
- **chore** (commit 12ef375) Added the Supabase agent skills to the repository.

## 0.13.0
- **feature** (commit 40b15b8) Import fasts from Zero and other apps, the tab bar hides while you scroll down, and better fit on every phone size.

## 0.12.0
- **design** (commit 9fe7aee) Shooting stars now and then under the night sky.

## 0.11.0
- **design** (commit 4574cdd) One blue accent for the tabs, Me settings open as pickers, and the usual start time is aligned right.

## 0.10.0
- **design** (commit 96774a5) A fluid tab bar with a gliding highlight, smoother screen changes and smoother onboarding.

## 0.9.0
- **feature** (commit 29f4134) The timer shows hours, minutes and seconds with rolling digits, with temporary style choices.

## 0.8.0
- **feature** (commit 3573d66) Plans open step by step (13:11 first, 16:8 after three fasts), a setup step for experienced fasters, overtime display and editable end times.

## 0.7.5
- **copy** (commit 2b23cda) Plan descriptions show only the fasting hours, and the Chinese plan names match the app.

## 0.7.4
- **copy** (commit b3f4df1) Plan rows lead with the fasting hours.

## 0.7.3
- **fix** (commit a24bc7f) The Suggested badge now lines up with the plan name in onboarding.

## 0.7.2
- **fix** (commit 3a9f08b) After a sign-in link you land on the Me tab.

## 0.7.1
- **fix** (commit 481f110) After a sign-in link, your onboarding choices are kept so you are not asked again.

## 0.7.0
- **feature** (commit 61e7d88) Turned on cloud backup for the live project.

## 0.6.0
- **feature** (commit bc861d0) Email sign-in now works with link-only emails, with a resend timer and a clear expired-link message.

## 0.5.4
- **chore** (commit 9aac783) Made the database setup safe to run again and limited access to signed-in people.

## 0.5.3
- **fix** (commit 79de577) Fixed a stray style rule left behind on the concept page.

## 0.5.2
- **docs** (commit e5879df) Removed the 'Not Boring Weather' section from the concept page.

## 0.5.1
- **docs** (commit 8add621) The concept page now mirrors the app and works as the landing page, with Open the app buttons.

## 0.5.0
- **feature** (commit 0608a98) Optional email sign-in and cloud backup (switched off until configured).

## 0.4.1
- **fix** (commit 56d67e8) The streak card no longer collides with the Start button on shorter phones.

## 0.4.0
- **design** (commit f7f274a) Welcome screen: one name per language and an animated moon you can touch.

## 0.3.0
- **design** (commit 48c45bc) A design pass: clearer text contrast, steadier motion, focus rings and sheets that drag smoothly.

## 0.2.2
- **fix** (commit 2e3cdd4) Fixed the welcome icon and its centring, and added icon and centring checks.

## 0.2.1
- **chore** (commit 9b39478) Added automatic end-to-end tests, and fixed the wording to 'hour to eat' in the singular.

## 0.2.0
- **feature** (commit c0cce62) The site root becomes a working app: a real timer, a sky that follows sunrise and sunset, plans, a Days calendar, a Me tab and first-time setup.

## 0.1.0
- **feature** (commit ad0213f) First installable version: a timer you can add to the Home Screen, with icons and offline support.

