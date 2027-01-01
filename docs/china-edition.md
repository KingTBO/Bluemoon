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
| Plan names | 16:8, 18:6 (also in 中文) | 16+8, 18+6, the way plans are written in China (Tengbo, 2026-12-10, "only in 轻伴"): `ratio()` in `lib/core/plans.dart` |
| Days | totals, the month in a card, the average | since 0.317.0 its own page: a greeting, the totals, four tiles that open in place (this week, fat burning, the average, her weight as a scale), then the chosen day large over a month of ink dots and that day's line of time; since 0.332.0 the whole page on Today's sky, in one ink, with the totals on the sky itself and without 这一周 ("轻伴's Days", below) |
| Days calendar | the date in its disc | the date plus a small 农历 line under it all year: the 农历 day, the month's name on 初一, 节气 and 节日 (除夕 春节 元宵 端午 七夕 中秋 重阳 腊八) in seal red (Tengbo, 2026-12-10). `lunarLabel()` in `lib/core/lunar.dart` (table 1999 to 2100, checked day by day against the Purple Mountain Observatory calendar); the month title is the month in 宋体 over "2027 · 丁未年正月" (`lunarMonthLine()`), the season header without its red (Tengbo, 2026-12-10); the season's festive Days page reuses both |
| Weight units | kg and lb (and 斤 in 中文) | 斤 and 公斤 only, no pounds (Tengbo, 2026-12-14); a weight kept in pounds shows in 斤. `weightUnits()` in `lib/core/fasts.dart` |
| App's own link | `app.bluemoon.fasting://` | `app.bluemoon.fasting.cn://` |
| Sign-in | optional (Apple, Google, email link) | optional since 0.271.0, as in Bluemoon: the timer, Days and Me work without an account; Friends and the backup ask for the phone number (+86) only, no Sign in with Apple (Tengbo, 2026-12-07), 本机号码一键登录 first where the phone allows it (below). From 0.159.0 to 0.270.0 it was required before the app opened (Tengbo, 2026-12-06); Tengbo picked "先用后登" on 2026-12-15 after WorkBuddy flagged that China's rules on necessary personal information (2021, art. 4: a fitness or utility app's basic function needs none) and App Review 5.1.1(v) both ask for the timer without an account. The first welcome asks once for the agreement (below) |
| Server | Supabase in Ireland | its own small Supabase on one Alibaba Cloud ECS in Hangzhou (`docs/china-server.md`, `supabase/china/install.sh`) |
| Import from other apps | yes | none (no app sold in mainland China exports its fasts; Zero is not there; checked 2026-12-06) |
| Ramadan mode, prayer times, Qibla | yes | none (religious content online needs a licence in mainland China; `Store.ramOn`) |
| Cheer notifications | Firebase | off for now (Google is blocked in mainland China; later Apple's push direct and the phone makers' push) |
| Friends sky | the month's western star sign (engraved figures) | the 24 solar terms (二十四节气) on 宣纸 paper (Tengbo, 2026-12-06, look "A+C"): see below |
| Store | every country but mainland China | mainland China only |

## 节后轻断季: the season after Spring Festival

Tengbo, 2026-12-10: 轻伴 launches on Sunday 14 February 2027, the first workday after the Spring Festival holiday, and
gets a season of its own for the three weeks that follow, "节后轻断季" (first drawn as 节后轻启季; Tengbo renamed it
on 2026-12-10, so older pictures and file names still say 轻启), to 惊蛰 on 6 March (21 days). It comes and goes
by the date, like Ramadan mode in Bluemoon, and Bluemoon never has it. He settled every screen from pictures, as one
package ("所有的都必须要打包设计"): `/mnt/project-files/fasting-app/china/spring-season/jiehou-qingqi-final-v5.png`
(HTML sources beside it in `src/`).

- **Dates:** `lib/core/season.dart` (`springSeasons`, `springDayOf`, `lanternDays`); a new year is a new line there once
  Tengbo has picked its dates. `lib/state/season.dart` asks the edition and the person's switch (`springDay`,
  `springLook`).
- **Look:** cream paper and seal red (`lib/ui/spring_look.dart`), and the 窗花 "月与梅" he picked (`CutArt` in
  `lib/ui/papercut.dart`: cut paper drawn in code, a ring and a middle that can be drawn apart). Its middle was cut again in
  0.278.0 ("月与梅再刻", below under 轻伴's own setup). Setup is on the paper,
  and since 0.211.0 Today is too (`SkyTheme.spring`, below); Days and Friends keep their own skies. Tengbo turned down
  decorations on Today's sky three times ("太丑", "多余", "太满"), a 节气 word in Today's pill ("太满了 真的") and
  lanterns, gold flecks and coloured tiles on Me ("有点cheap"): keep it to paper, red and one 窗花.
- **Dark mode** ("乙 夜里的白窗花", Tengbo picked it from real-app pictures after finding a warm black page with a
  bright red 窗花 "奇怪"): the page and cards stay the everyday black and grey, the large 窗花 is the colour of cream
  paper (`SpringColors.window`), line icons are cream, and red stays only on small things (a switch that is on, the
  plum mark). Don't tint the dark page or light the red up, and show the dark form of a screen before building it.
  轻伴's Days is the second exception (below, "轻伴's Days"): warm ink from 0.324.0 ("暖墨色"), and since 0.335.0 the
  ink night of the season's Today, by the sky and not by the phone's light or dark.
- **Setup at night** (0.283.0, Tengbo, 2026-12-21) is the exception: the black setup was "过黑" and "太过单一", and
  his rule is that the night keeps the day's colour roles ("light mode的时候 按键和副标题的颜色是保持一致的 … dark
  mode上也应该要求是这个样子"). So setup's night is warm ink paper ("甲 暖墨", `SpringColors.nightPaper`), one cream
  for the titles, the bold words and the button (`nightInk`), and the seal's jobs in a warm red ("甲 朱砂",
  `nightSeal`; a deeper red read as "血腥感"), with the check and 推荐 drawn in the paper's ink on it. Setup asks for
  `SpringColors.setup(dark)`; every other screen keeps `SpringColors(dark)` and the rule above. A new dark screen
  starts from the light one's roles, in pictures, before it is built.
- **Setup's last page** (0.284.0, Tengbo, 2026-12-21, picked "甲 最后一页留在纸上"): in the season it turns into
  Today's own paper for the hour (`SkyTheme.spring`, cream by day, the ink night after dark) with Today's paper disc
  on it, never into the real sky: Today is on paper in the season, and paper, sky, paper was too hard a cut ("这个背景
  的反差 差的有点太多了"). Whatever Today's season background becomes, this page follows it. The red paper crescent
  of the header fades out first and Today's disc comes in after it; it never fills to a whole red disc on the way
  (0.285.0, Tengbo: "那个月亮会先变红 再变白 有没有可能把这个变红的 先fade掉或者不要了").
- **Me** (0.197.0, "甲 窗花纸页"): the page on paper with the 窗花 at the top right, and the group 节后轻断季 with the
  switch 节日外观 (`Store.festive`, this phone only). Off, every screen is the everyday one; the dates go on.
- **Words:** no guilt (never 减掉年肥 or 赎罪), no long fasts, nothing about weight between people, and nothing the
  advertising law minds (no medical or weight-loss promise, no 最 or 第一). Chen reads the season's words before a
  build goes to the store.
- **Before February:** Me, the version line, 节后轻断季预览 pretends today is day 1, 7 (元宵) or 21
  (`Store.springPreview`, this phone only, changes no fast).
- **Setup** (0.201.0, `lib/screens/setup_spring.dart`, a part of `setup.dart`): the questions on paper
  (`_Ink.paper`), the opening page (brush 轻伴, the 窗花, 「节后轻断季」, the dates, one sentence), the four reasons
  (`_springWhy`: `lose`, `rhythm`, `snack`, `habit`), one line on the plan step. The 窗花 plays the part of setup's
  moon (`SetupState.springOn`, `_springTick`, `_springLayer`): its ring turns and follows a finger, the button folds
  it into a paper moon in the header that waxes with each step, and on the last step the ring stays behind and only
  the middle becomes the real moon or sun (Tengbo: "the outer ring must not come along"; motion approved from a
  prototype, "OK 完美了"). No banner on the last screen. The season is fixed when setup opens. New characters in the
  brush or Song type need `tool/cn_fonts.sh` (the season's are listed there). Tests: `test/season_setup_test.dart`.
- **Today while a fast runs** (0.287.0, Tengbo, 2026-12-21: "一张图片里面有三个标识来表达时间的 … 三个东西其实都在说一样东西 … 必须保留的是 月亮 以及开始的时间 和 结束的时间 还有就是 身体的这个过程 我甚至觉得这个过程比时间更重要", picked "甲 月亮表盘" in the look of the Figma draft 286:2121): the time is said once. No arc and no large countdown; the body's stages float round the moon (`QbDial` in `lib/ui/today_dial.dart`, no line or hour dots): now = a large bead with a ring at the light's edge, travelling with it, and growing up when a stage begins (`QbDialView`, none with Reduce Motion); passed = smaller beads near where they began; ahead = bare signs in pale ink; near and far and a few degrees off their hour, never a square (Tengbo: "太方方正正了 … 太死板了"). The light (`Orb.soft`, `uSoft` in `shaders/orb.frag`) has no hard edge: it falls off softly where the fast is now and comes up softly from 12 o'clock too, its glow follows the lit side, and a halo stands all round the ball like the draft's ("加上这个光环 … 带一点影子"). No straight line at 12 o'clock: Tengbo tried it back, plain and then with a shadow, and took it away (2026-12-21: "还是把线给取消吧"); don't draw one there again. Under the moon `QbBody` (身体此刻, the stage in Song, one line: 下一段 · clock time / 这次断食的最后一段 / past the goal 目标已达成，想什么时候结束都可以; tap = "Your body now") and `QbTimes` (开始 ✎ | 还剩, 已超出 past the goal; the tap for 已断食 went in 0.321.0 | 完成). The season card, 弹性日 and the streak step aside while a fast runs, and the pill shows sunrise or sunset as a clock time. No seconds on Today (they stay in the close-up). Care mode: no stages. Not fasting: no arc, the next start, the last fast's line and the season card. All 轻伴, every day and in the season; Bluemoon has the page too since 0.311.0, in English (CLAUDE.md, Design rules). Tests: `test/qingban_today_test.dart`.
- **Today's card** (0.288.0, Tengbo, 2026-12-21, on a 440 x 956 phone: "他好像太空了 … 开始结束 和 那个键的空隙 我的妈呀 太大了", "或者除了收紧 还能看看能怎么改这个界面"; of three arrangements, 甲 only tighter, 乙 tighter with a sentence of what she may notice, 丙 one card, he said "放在一张卡片的确不错"): while a fast runs `QbBody`, a hairline and `QbTimes` sit in one card (key `qbCard` in `today.dart`: 16 points from the sides, radius 26, 14 points above the button), the disc's box may grow to `QbToday.discMax` 350 (it was 300; the seals are drawn for `signBox` 300 and keep their size), and the spare height is shared evenly above and under the moon (two spacers 1:1; before, half of it fell between the times and the button). `QbToday.cardPad` and `air` are part of the height the page needs, so a small phone shrinks the moon instead of overflowing. The card's colour is a plain lift of white, white at 70% by day and 7% at night, with a hairline of the ink at 8%: Tengbo saw four (浮白, a wash of 朱砂, a wash of the 金乌's gold, an ink card) and picked "甲 浮白（现在这样）" (2026-12-21); don't tint it, and note that a red or gold wash turns grey on the everyday blue sky. Not in the eating window or with no fast, where the page keeps its own words. Tests: `test/qingban_today_test.dart` ("no empty stretch").
- **Today with no fast** (0.289.0, Tengbo, 2026-12-22: asked for a designer's look at the new Today, picked "先补没在断食的那一页", then of three real pages, 甲 only tighter, 乙 one card with a row of three, 丙 one card with the season's days inside, "丙 一张卡，圆点在卡里"): the page without a fast is laid out as the fasting one (`qbL` in `today.dart`): the disc's box up to `QbToday.discMax`, the spare height shared 1:1 above and under the moon, the 农历 seal at the right margin, the stars' clearing where the moon stands, and one card, `QbRest` (`lib/ui/today_dial.dart`, key `qbRest`), with the fasting card's look (`QbToday.card`), place and height, so the moon and the card do not move at Start (the tests compare the two rectangles on five sizes). Its upper half, `QbToday.bodyH` high: small words (`下次断食 · 6 小时后` in the eating window, `计划开始` when the planned start has passed, `准备好了`, `首次断食`, `生日快乐`), one large line at 38 points (Song on the season's paper): a clock time, or the plan's hours with 小时 beside them (it was "16:00:00", with seconds, in the countdown's own numerals), then `上次断食：16 小时 12 分 ⌃`, and with it the whole upper half opens that fast's summary, or one line of Today's own sentence (before a fast the shorter "现在开始，05:00 结束"; the usual start is not said there any more). Under a hairline, 52 points: the season's row (`SpringCard(bare: true)`: 节后轻断 · 第 N 天, the cheat days, the 21 dots) or the everyday streak row without its glass (`_streak(bare: true)`), each opening what it opened as a card of its own; Care mode has the week only and nothing to open, and before its first fast no lower row, so the card ends at the line (`QbToday.cardBare`). The eating window's rule holds: the large line is a clock time that stands still, never seconds, and the moon rests. During time off and on a cheat day the same card says the day since 0.343.0 (Tengbo, 2027-01-01, picked "乙 一张卡说完": 「弹性日 · 到今晚 19:00」 over 休息, 收回 small at its top right, no bar over the moon; `QbRest.action`, `QbToday.offCard`, `test/off_day_test.dart`; the rule is in CLAUDE.md, "Design rules"); they kept their own page until then. Bluemoon has the card since 0.311.0. Larger text: the small lines grow to 110% and the large line gives way first. Tests: `test/qingban_rest_test.dart`.
- **The seals can be touched** (0.290.0, Tengbo, 2026-12-22: "加两个轨道 … 用户可以去interact", "用户可以转动这些小星体 但是还是最后会回到原点", "对这个手机倾斜有一点视觉差 还挺感兴趣的"; from a page that moves he picked "还是现在的印" for the look and "按住看 + 拖动 + 倾斜"). Four things, each with its own switch in `QbToday` (`lib/ui/today_dial.dart`), so one can go alone after a look on a phone:
  - `orbits`: two whole hairlines round the moon (.8 point, the ink at 16% by day and 20% at night), `QbToday.orbR`: the near one where the stage now rides (30 points from the rim at full size), the far one 15 points on; the resting seals stand on them by turns and keep their few degrees off the hour. Both lie inside `QbToday.reach`, so the page's layout did not change. The lines open round each seal and never fill: they are not a second way to read the progress.
  - `peek`: a seal held for 180 ms (or dragged) says its stage in the card (`QbBody.peek`): `cnStageHours`, the name, and `cnStageOwn`, the line the stage's page already says ("大约 15:40 到这一段，还有 6 小时 30 分"). No new copy. Let go and the card goes back. Holding the stage now changes nothing.
  - `spin`: a drag that begins on a seal turns every seal round the moon one for one with the finger (`QbMotion.turn`), and on release they swing home on a spring that keeps the finger's speed (`release`: response .55 s, damping .82; past a quick flick, one more turn round first). A touch that begins on a seal is the seals' from the first moment (`QbSeals`, an eager recogniser), so the page neither pulls down nor swipes to the next tab under it; a touch that begins anywhere else is the page's as before. A finger can take them again mid-swing with no jump.
  - `tilt`: on an iPhone the seals shift with the phone's lean, 5 points on the near orbit and 9 on the far one at most (`QbToday.depth`), the orbits flatten by up to 7% and the stars go 4 points the other way. `TiltBridge` in `ios/Runner/AppDelegate.swift` sends gravity in the screen thirty times a second over `app.fasting/tilt` (`lib/native/tilt.dart`); Core Motion's device motion asks no permission (Apple's DTS, developer forums thread 762886) and the app declares none. The lean is measured from how she has been holding the phone, which follows her over about three seconds, so any way of holding it comes to rest level. Listened to only while Today is the tab in front, a fast with stages runs and the app is awake; never with Reduce Motion; the phone sends nothing in Low Power Mode. Nothing is kept and nothing leaves the phone. No Android side (轻伴 is an iPhone app).
  A tap (under 7 points and 320 ms) still opens the stage's page. No sound and no haptic with any of it: a stage's change stays silent. Reduce Motion: the seals follow the finger and are home at once, nothing leans. Care mode has no seals. Not felt on a phone when written: the drag beside the tab swipe, the lean's direction and size, the battery. The China privacy policy should say that the phone's motion sensor is read on the device for this picture and nothing of it is kept. Looks he turned down for the seals, not to be drawn again without asking: red spheres with the sign on them ("有点丑", "贴着一个icon在上面"), small real moons ("太相像了 不具有代表性"), four planets of their own. Tests: `test/qingban_orbit_test.dart`.
- **The plan's pill says 模式** (0.321.0, Tengbo, 2026-12-27: "有人和我说 那个16小时 那个右上角 最好能加上模式 两个字 这样更清楚 而且更清晰"):
  「16小时模式」 at the top right, the hours of the plan or of the fast that runs. Beside a clock time the hours alone could be
  read as a time. With the longest city names both pills are whole from 360 points up (`mobile/test/qingban_pill_test.dart`,
  measured in the app's own font). Bluemoon says it in 中文 too since 0.340.0 and keeps "16h" in English.
- **The two pills at the top left change places** (0.334.0, Tengbo, 2026-12-28, with both on his phone: "左上角写的是一段时嘛，这个挺好的，但是打开之后现在是
  日落的日出的时间其实不是很对 … 目标16个小时呢，我觉得就可以把它不要了，就因为大家都知道嘛 … 它就更不是要弹出来，它就一个窗口，就告诉你是这样子，你看一下，你决定一下 …
  换到大月亮的时候呢，那左上角 … 写的就是比如说奥斯陆，然后日出多少 … 如果要点进去的话，就是显示月亮和太阳这个样子"). The small moon's pill is about the fast,
  so what it opens is too; the large moon's pill is about the sky.
  - *Today:* a tap on 「已断食 9 小时」 opens the pill where it stands into a small window (`mobile/lib/ui/fasted_window.dart`): a ring,
    「已断食 9 小时 24 分」 (17 pt semibold) over 「已完成 58%」, 「已达成」 from the goal on. We chose the window over a sheet, because two
    short lines do not fill one. No goal hours (the plan's pill stands beside it) and no 深夜 (he found the sky's name "有点多余" in
    this pill on 22 December, and the sky says it). It goes on with the minute, a tap anywhere closes it, it closes by itself
    when the fast ends, and it never opens by itself. It keeps 8 points clear of the plan's pill. With Reduce Motion it only fades.
    Pill and window are one pane (0.334.1, Tengbo, 2026-12-29: "有点卡卡的 尤其是从大窗口退回到小窗口的时候"): it grows out of the pill and back
    into it on a spring without a bounce, the hours are the same words all the way and the small moon turns into the ring. The first
    build cut the edge over a finished window; don't go back to that. The frames are held by `qingban_pill_test.dart`.
  - *The large moon:* 「商丘 · 日出 06:53」 with a fast and without one, one line, no small moon beside the large one; a tap opens
    月亮和太阳 over the moon (「商丘今天的日出和日落。」), and closing it leaves the moon open. A place without a name: the turn alone.
  - Unchanged: with no fast, and in Care mode, Today's pill is the place and opens 月亮和太阳. The first-time hint that points at
    the place waits until no fast runs, for only then is the place there. Bluemoon has both since 0.340.0, in English. `mobile/test/qingban_pill_test.dart`, `qingban_moon_words_test.dart`.
- **While a fast runs the pill says only how long** (0.331.0, Tengbo, 2026-12-28, with the two lines of 0.321.0 on his phone:
  "左上角 不是我已经之前写了已断食多少多少小时么 下面的location和日出日落 有点太拥挤了 还是把下面的location和日出日落给去掉吧
  或者 你觉得放在哪里更加合适一点？"). The small line is gone: the pill is the small moon or sun and 「已断食 9 小时」 (15 pt
  semibold; minutes in the first hour), one line in the same 44 pt pill, and a screen reader hears 「已断食 9 小时. 打开说明。」.
  The place and the turn did not move anywhere new, because they already have two homes: a tap on the pill opens 月亮和太阳 (until 0.334.0, above),
  which draws the day with both clock times, and its line there is 「商丘今天的日出和日落。」 (it names the place, which the pill
  no longer does; Chen has not read it); and with no fast running the pill is 「商丘 · 日出 06:53」 as before. Unchanged: it
  is said once (the middle of the card always says 还剩), Care mode keeps the place in the pill because its card says the
  hours, past the goal it counts on in whole hours. With large text the line grows with it and shrinks only where the room
  beside the plan runs out. `_nav` in `mobile/lib/screens/today.dart`, `mobile/test/qingban_pill_test.dart`. Seen and not
  changed: with no fast, text at 1.6 times and a city of four characters on a 360-point phone the clock time is cut short.
- **How the pill came to say how long** (0.321.0, Tengbo, 2026-12-27: "目前的确focus都在月亮上或者太阳上了 但是
  还不够清楚对于 时间 … 当我们下拉月亮和太阳的时候 左上角的信息特别明确 … 但是不能重复 … 最好能让人知道 就是已经断了多少
  时间 … 但不用大改"). Shown on real pages: 甲 one line 「已断食 9 小时 12 分」 without the place, 乙 two lines, 丙 the pill as it was
  and 已断食 in the middle of the card. He picked "乙 左上角两行": 「已断食 9 小时」 (15 pt semibold; minutes in the first hour)
  over 「商丘 · 日出 07:24」 (12 pt), in the same 44 pt pill. A tap opens 月亮和太阳, whose line is then 「顶部的小字是商丘下一次
  日出或日落的时间。」 (Chen has not read it). It is said once: the middle of the card always says 还剩 and does not turn on a
  tap (nor does Bluemoon's since 0.340.0); in Care mode the card's large line says it, so the pill keeps one line; past the goal it counts
  on in whole hours, as the pull-down page does. Text grows to 1.3 times, and where the room runs out the small line shrinks
  rather than lose the time. The small line under the hours was taken out in 0.331.0 (above).
- **The pill names the place** (0.301.0, Tengbo, 2026-12-22, of the pill 「深夜 · 日出 06:36」 at the top left: "这个东西说实话有点怎么说呢，有点过于了，有点多余 … 很多东西其实它很好，但是呢它在阐明的事情上呢，它阐明的过多了。我们有多样的东西去阐明一件事情 … 它可以换一个，但是我现在还不知道换什么。我一开始想到是换就是你的地点，比如说奥斯陆"). Three ways were shown on real pages, the place alone with a pin (甲), the place and the next turn (乙), and nothing there (丙); he picked "乙 地点加日出".
  - *What it says:* the small moon or sun, the city the sky comes from, a dot, and the clock time of the next sunrise or sunset: 「商丘 · 日出 06:53」. No word for the sky (深夜, 破晓, 白天 …: the sky and the disc say it) and no info sign. A screen reader hears 「商丘, 日出 06:53. 打开说明。」.
  - *The city* is `placeWord` in `mobile/lib/core/search.dart`: the nearest listed city of a shared location (the 0.300.1 list), a picked city, a listed city, or, where nothing is shared, the city of the phone's time zone, which is the place the sky is then worked out for. Where a shared location has no listed city near it the name is left out and the time stands alone, because 当前位置 names no place; the same for a zone that is no city (UTC). Me and the sheets keep `placeName` and its 当前位置.
  - *A tap* opens the same sheet, 月亮和太阳, whose line now says what the pill shows: 「顶部写的是商丘下一次日出或日落的时间，不是你的断食时间。」 (Chen has not read it yet).
  - *Limits:* never a countdown in the pill (0.287.0), nothing added to it without asking, the name gives way before the time on a narrow phone or with large text. Bluemoon's pill is the same since 0.311.0, in English; its sky name and info sign went with it. `_nav` in `mobile/lib/screens/today.dart`, `mobile/test/qingban_pill_test.dart`.
- **The two sheets behind the pills** (0.309.0, Tengbo, 2026-12-24, with 你的计划 and 月亮和太阳 on his phone: "关于这两个UI 内容都很好 但你觉得还有什么提升的必要或者点吗？优化一下？"; three ways were shown on real pages, as they were, the colours alone, and the colours with each thing said once and a picture of the day; he picked "三处都按推荐的做", the third).
- **上次断食, the summary of a fast** (0.315.0, Tengbo, 2026-12-25: "你看下这个断完食之后的这个summary 我觉得我们需要可以改进一下这个UI", picked "乙 一条时间线"): one sheet for both apps (CLAUDE.md, "The summary of a fast is a line of time"; the story in `docs/design-decisions.md`). What is 轻伴's own: in 节后轻断季 it stands on the season's paper, cream by day and the warm ink paper at night, through `CnBodyLook` as 身体此刻 does, with the hours in Song (digits and 小时 / 分, already in the Song subset) and seal red for the check, the warm part of the line, 「持续了 8 小时」 and the sign of 脂肪燃烧加快 (the orange flame stays off the paper); on an everyday page it is the phone's own sheet in ink. The red envelope that ends a fast that reached its goal is unchanged but for 修改时间, now a quiet line; an early end in the season keeps the plain sheet with the ink button. Chen has not read 「持续了 8 小时」.
  - *What was wrong* (our reading, which he took): both sheets stood in the phone's grey-white with yellow over the season's paper, although 身体此刻 beside them already wore the page's colours; a plan's row said its hours four times (the name, 「断食 13 小时」, a yellow bar, 「13+11」), the chosen row had only a small tick, and the grey 完成 looked switched off; 月亮和太阳 had a title about the moon and the sun over two rows of clock times and an empty band.
  - *Colours:* `_cnLook` in `mobile/lib/screens/today_sheets.dart` asks `CnBodyLook` (the look 身体此刻 has: paper FBF6EC with white cards by day and the warm ink 262019 at night in the season, the phone's own sheet otherwise) and `CnBodyLook.wrap` puts a `PaletteScope` (`mobile/lib/ui/theme.dart`) round the sheet, which `Palette.of` reads before the phone's brightness. So `SheetHead`, `Group`, `ValueRow` and `Btn` inside take the page's colours without knowing of it. On an everyday page nothing is wrapped and only the yellow goes: the mark and the button are ink.
  - *你的计划:* a row is the name, one line and the two numbers. The line is when that plan is done, in the word Today's card uses: 「完成 14:55」, or 「已达成」 once it is behind her. No 「断食 18 小时，到 …」 and no bar: the numbers say the hours. The chosen row is tinted (`planChosen`) and carries a filled 24-point mark with a check (`planMarkOn`: seal red B7312C on paper, E05A3A at night, ink on an everyday page); a row that can be chosen has an empty ring, one that cannot (locked, resting, not offered in Care mode) has none, so a ring always means it can be tapped. The lines of the long plans and of 自定义 are as they were, and a locked plan's progress bar is ink. 完成 is a solid ink button (`planDone`). Nothing about which plans are offered, locked or warned of has changed.
  - *月亮和太阳, as 0.309.0 drew it* (replaced by the ring in 0.313.0, below, in both apps; `DayArc` is gone from the code)*:* one card, `DayArc` (`mobile/lib/ui/day_arc.dart`). A horizon; over it the sun's way as a half ellipse from sunrise at the left end to sunset at the right (east on the left, as on setup's compass, 上南左东右西); under it the night's way in dots. The sun is on it where the clock has it (`dayArcAt`): a filled dot with a soft light by day, a ring on the dots by night. It goes by the time, not by the sun's true height, so it is a picture of the day and not a chart. In the middle 「白天 5 小时 54 分」 and at the feet 日出 and 日落 with their clock times; the length is the difference of the two times as shown, so the three agree to the minute. Nothing in it moves. Where the sun does not rise or does not set there is no arc to draw and the two rows stand as before, with a dash. The sheet's line is the pill's (above). No real moon phase: Today's moon is how far the fast has come, and a second moon with another shape would be read as the same thing.
  - *月亮和太阳 since 0.313.0, the ring* (Tengbo, 2026-12-24, of the arc: "关于这个月亮和太阳 这个UI 我不是特别满意 我说实话 我觉得还是需要更好的一点 更有设计感一点"). Our reading: a white card with one hairline arc reads as a diagram and has nothing of the sky behind it. Three ways were drawn on real pages, all in the sky's colours: "甲 天色画" (the card is the day's sky from before sunrise to after sunset, the arc in white, recommended), "乙 天色带" (a large number over one band of the 24 hours) and "丙 天色环" (the 24 hours as a ring). He took the ring ("其实我觉得丙真不错 但是还有别的什么颜色吗 除了这个"), and from four colours for it on real pages, 浅天色 (as first drawn), 深天色, 金与夜蓝 and 墨色, he picked "金与夜蓝".
    - *The ring:* `DayRing` (`mobile/lib/ui/day_ring.dart`), 168 points, 15 thick. The middle of the day is on top and the day goes round with the clock's hands, so sunrise is on the left and sunset on the right (east on the left, as on setup's compass), at one height; a short winter day keeps to the top, a long summer day reaches under the middle. A fine cut in the card's colour marks sunrise and sunset. The sun stands on the ring where the clock has it (`dayRingAt`): by day a white disc in a gold line with a soft light, by night a ring on the night's blue. It goes by the time; an hour is the same step all the way round.
    - *The colours:* `dayRingTint` from the sun's real height at her place through this day (`sunHeight`, 96 steps): under about 7° below the horizon the night's blue 161D45 (2A3266 when the phone is in dark mode, so it shows on the dark card), through a dusk C0626A, to gold over the horizon, amber FFA83D while the sun is low and pale gold FFE19A when it is high. So in Oslo in January the whole short day is amber, and in 商丘 at midday it is pale. In the season the gold is D9A441 to F0D896, the night ink (3B3431, at night 131218), the sun seal red, and the numbers are in Song as Today's are.
    - *The words:* 日出 and its time on the left, 日落 and its time on the right, 白天 over 「10 小时 17 分」 inside the ring. The length is the difference of the two times as shown. The sheet's title and line are unchanged. Nothing moves. Where the sun does not rise or set, the two rows with a dash.
    - *Limits:* no real moon phase, no countdown, nothing that moves, no second ring; the ring's colours and the arc he did not pick are not brought back without asking. Bluemoon's "Moon and sun" is the same ring since 0.313.0 (Tengbo, 2026-12-24, picked "Bluemoon 也换成环" from real pages of its arc and the ring), in English: "Daylight" over "5 h 54 m", "Sunrise", "Sunset". Checked on real pages of the real build at 360, 375 (667 high), 393 and 430 wide, an everyday page in light and dark by day and at night, the season by day and at night, Oslo in January and 商丘 in June. Not seen on a phone.
  - *Limits:* the paper is 轻伴's; Bluemoon has both sheets since 0.311.0, in the phone's own colours. The other sheets opened from Today (the long fast's warning and check, cheat days, the start time) still wear the phone's look in the season; that is known and waits for his word. Chen has not read 「完成 09:55」 and 「白天 … 小时 … 分」. Checked on real pages at 360, 375 (667 high), 393 and 430 wide, the season by day and at night, an everyday page in light and dark. `mobile/test/qingban_sheets_test.dart`.
- **The aurora on some winter nights** (0.342.0, Tengbo, 2026-12-29; the pick and its limits are in CLAUDE.md, the story in `docs/design-decisions.md`). `QbAuroraSky` (`mobile/lib/ui/aurora.dart`) lies over the sky's colours and under the moonlight, the grain and the stars, clipped off the disc, whose unlit part is see-through. The curtains are a shader of a few folded sheets (`mobile/shaders/aurora.frag`), worked out at half the page's points and stretched, redrawn about twelve times a second by the timer of `QbSkyClock`, never by a ticker; Low Power Mode does not stop it, as it does not stop the stars. It fades with the stars (`QbSky.show`), so dusk and dawn have none. The night runs until noon, weeks begin on Sunday (so the 21 days are three whole weeks), and the nights come from `Store.auroraSeed`, a random number made once and kept on the phone (`qingban:auroraSeed`), never in the backup.
- **The real stars** (0.294.0, Tengbo, 2026-12-22: "月亮背景后的星空 我说实话 我一直都不是很满意 它完全现在没有这个星空的感觉 对我看来只是点 没有这种blingbling的感觉"; from a page that moves with three skies he picked "丙 头顶真实的星" over 会闪的星 and 加一条银河). At night Today shows the stars that stand over her city at that moment.
  - *Which stars:* every star down to magnitude 6.0, 5,044 of them, what a dark sky shows the eye (to magnitude 5.0 and 1,627 until 0.300.0) (`mobile/lib/core/star_cat.g.dart`, written by `mobile/tool/star_cat.mjs` from d3-celestial's `stars.6.json`, BSD 3-Clause, whose numbers are the Hipparcos compilation XHIP; the licence is `mobile/assets/licenses/d3-celestial.txt` and is listed with the app's licences). To change the limit or refresh the file, run the tool; it refuses a catalogue that is not the copy it was made from.
  - *Where they stand:* `mobile/lib/core/stars.dart` works out the sidereal time from the clock (`Now`) and the place's longitude, then each star's height and direction from the latitude: the same place the sunrise comes from, a city's coordinates and never more, on the phone only. The view takes in about 90° of sky from side to side on every phone (`QbSky.scale`; 62° until 0.300.0), drawn the way a wide photograph shows the sky, so Orion keeps his shape, and it turns to the season's figure (below); with `QbSky.turns` off it looks south-west and well up (`QbSky.az` 222°, `alt` 54°) as it did. Stars under 3° above the horizon are left out. The catalogue's places are for the year 2000 and the air's bending of light is ignored: both are under three points on the screen.
  - *How they look:* size and strength by magnitude, as the eye has it since 0.300.0: each magnitude is two and a half times fainter, so the few bright stars are large and the many faint ones fine dust (`QbSky.size`, `strength`; until then a star of magnitude 2 was only twice one of magnitude 4, and a figure did not stand out of the rest). Colour by the star's own colour index in five tints, the fifth the orange of Betelgeuse and Antares (cool ones allowed on the everyday blue night, only warm cream and gold on the season's paper), a soft glow on the brighter ones, a small cross of light on the few brighter than magnitude 1.9. Each breathes between about 0.5 and 1 of its strength on two waves of its own (one breath in 1.4 to 3.6 seconds under a swell of 3 to 7); the stars brighter than magnitude 3.6 carry a quick shimmer over it, two fine waves of 0.4 to 1.3 seconds that take up to a quarter of the light away, as the air does to a real star; about every 1.4 seconds one of the brighter ones flares for 0.9 seconds. That is "活一档" (0.299.0; Tengbo, 2026-12-22, with the first twinkle on his phone, a breath of 2.6 to 6.8 seconds and a flare every 2.7: "星星我看一开始我第一次打开的时候它会闪一闪，但是后面打开的时候我发现它好像就不怎么闪了 … 它不闪的时候像一张壁纸，像是个假的星空一样，我觉得它可能需要更加的活跃一点"; he was not in Low Power Mode, and nothing was found that stops the clock, so the slow breath itself read as a still picture). From a page that moves, real night pages with the stars drawn by the app's own sums at three strengths, he picked the middle one over "活两档" (every star shimmering, a breath of 0.9 to 2.4 seconds, two flares going at once). Between two of the twenty pictures a second no star changes by more than about a tenth of its light, so nothing blinks; the numbers are `QbSky.breathT`, `swellT`, `deeper`, `shimmer`, `shimmerMag`, `quickA`, `quickB`, `flareEvery`, `flareFor`, `flareGain` and `flares`, and the tests hold them between a floor and a ceiling. Not seen on a phone yet. The season's paper night, which held the old dots at half, shows the real stars in full.
  - *Told for the real sky* (0.300.0, both apps; Tengbo, 2026-12-22, after a friend asked whether the sky could look like the real one, "milkyway 比如": "你之前说 就是现在的星空 是真实的天空星空 不过 我完全看不出这个是真实星空 … 就它看起来 毫无关系 就很普通"; from a page that moves he picked "转向星座 + 按住看连线" over "只转向星座" and "只把亮暗拉开"). What was found: the fixed view rarely held a figure anyone knows (on the nights of the launch Betelgeuse, Rigel, Orion's belt and Sirius all stood behind the moon), bright and faint stars were drawn too alike, and nothing on the page was something only a real sky has.
    - *The view turns to a figure.* `skyFigures` in `mobile/lib/core/stars.dart` lists eight figures with a weight: Orion, Scorpius, the Big Dipper, the Southern Cross, Leo, Cygnus, Cassiopeia, Pegasus. `skyFigureAt` picks the one that stands best just now (nothing under 10° above the ground, full from 25°, less again above 58°, where a figure would be overhead and the view would have to tip over). Over Shanghai in the evening that is Orion in winter, the Big Dipper in April, Leo in May, Scorpius in summer, Cassiopeia in October, Cygnus in November; over Sydney the Southern Cross. `skyAim` then turns and tilts the view (it never rolls: up on the screen is up in the sky) so the figure stands in the open sky beside the moon, each figure with its own place there (`SkyFigure.turn`, `reach`), by a closed sum on the sphere, so the view follows the figure as steadily as the sky turns: through a year at five latitudes never more than three quarters of a degree a minute, where the sky itself turns a quarter. When another figure takes over (a few times a night) the stars dim and come back over about a second and a half (`QbSky.changeFor`); nothing slides before the eye.
    - *The Milky Way.* A faint light at its true place, from d3-celestial's `mw.json` (five brightness steps, after Jose R. Vieira's Milky Way Outline Catalog) turned into a small map by `mobile/tool/sky_figures.mjs` (`milkyMap` in `mobile/lib/core/sky_figures.g.dart`, `milkyWayAt`). At its brightest it adds about a quarter of white to the sky (`QbSky.milkyGain` × `milkyTop`), fades near the ground, round the moon and above the card, does not move by itself and is not there by day. Drawn alone on the old sky it looked like blotchy fog, which is why it was not offered alone.
    - *A finger on the sky.* A finger resting 300 ms on the open sky brings the lines of the well-known figures in view and their names (29 of them, `QbSky.names`: the twelve of the zodiac, Orion, the Dogs, the Bears, the Summer Triangle's three and so on; in English or 中文 by the app's language, in the phone's own font), the season's figure a little stronger, and they go when the finger lifts. `SkyHoldRecognizer` takes a touch only on open sky at night: below the bar, above the card, off the moon; a seal takes its own touch first; a tap, a pull down and a swipe up are the page's as before. The lines stop short of the moon, of the season's seal and of each seal round the moon; a name stands where no line runs, off the bar and the seals. The lines are d3-celestial's `constellations.lines.json` (after the IAU's pages).
    - *Its limits:* lines and names never stand unheld; nothing says the sky can be held (no hint, no popup on Today); no names of single stars, no planets; the Milky Way stays under its ceiling. Switches `QbSky.turns`, `milky`, `lines`.
    - *Open:* in 轻伴 the moon and its orbits leave a strip of about 77 points of open sky on each side, so the large figures stand at the edge or in a corner and read best once held; Orion, the launch weeks' figure, reads without lines. About 1,150 stars are in view at a time, many more than before, redrawn 20 times a second while they twinkle: the cost is not measured on a phone. Not seen on a phone.
  - *What it must never do:* nothing crosses the sky (no shooting star, no satellite, no cloud; "birds or anything else moving across the sky" stays removed), no sound, no haptic, nothing to tap. The stars turn with the Earth, and the view with its figure, together at most three points a minute. They keep off the moon's clearing and fade out above the card.
  - *When they stand still:* Reduce Motion, another tab in front, the app in the background, by day, or `QbSky.twinkle` off. Still means the same stars at four fifths of their strength, with their glow. Not in Low Power Mode (Battery Saver on Android) any more, in both apps: from 0.294.0 to 0.327.0 they stood still there too, until Tengbo, 2026-12-28: "晚上夜空 不能只在 取消low power mode时候才闪亮 请取消这个 对于bluemoon和轻伴" (0.328.1). The light by day still rests there.
  - *What it costs:* while they twinkle the sky is redrawn 20 times a second by a timer (`QbSky.step`), in its own layer, and not by a ticker, which would make the phone draw 60 or 120 pictures a second. The battery cost on a phone is not measured yet; if it shows, raise `QbSky.step` first.
  - *Behind the card* (0.336.0, Tengbo, 2026-12-29, picked "丙 透明玻璃" and "三样一起换"): Today's card is glass on an iPhone (`QbGlass` in `mobile/lib/ui/qb_light.dart`; the story in `docs/design-decisions.md`), so the sky is 150 points deeper and the stars go on behind the card and fade out inside it. Behind the glass a star shows four fifths of its light, none more than 0.42 of full, and none flares (`QbSky.through`, `throughTop`, `behind`); the Milky Way, the figures' lines and names and the finger's hold end at the card's top as before (`QbLook.open`). In 节后轻断季 the ink night has it too; the paper by day keeps its card. The cards of Days are the same glass without the blur (`QbGlass.days`).
  - *Down to the card* (0.309.0, Tengbo, 2026-12-24, with the night on his phone in Oslo: "现在的星空非常漂亮 但是它好像只占了上半部分下半部分有点稍微的空 用月亮来举例的话 好像就占了月亮的一半左右"). The view was never aimed lower than 40° (`skyAimLow`, chosen in 0.300.0 so that a low figure would not drag the view to the ground). On 轻伴's page the sky is deep: at 40° the horizon, under which no star is drawn (3°, `skyGround`), crossed the page half way down the moon, and everything under it was bare; in Oslo, where Orion never stands high, all night, further south in about four of ten hours. Three ways were shown on real pages: as it was, a higher view, and stars drawn under the horizon too (not her real sky, and not picked). Now `QbSkyView.low(w, floor)` works out, for the page it is drawn on, the height at which the ground meets the middle of the foot of the sky (3° + 2·atan(floor·(1 − eye) / (2·w·scale)), about 51.5° in the tests' page and 52.6° under an iPhone's insets, never over 76°), and neither the plain view nor `skyAim(low:)` looks lower. The stars from the middle of the moon down to the card are then real stars over her city, fading into the card over the last 56 points as before. What it costs: a figure that stands low cannot be brought as high beside the moon as it is asked (on the launch night in Shanghai Orion is still exactly where the picked page had it; in Oslo it stands at the right edge, lower). It is one rule for both apps; Bluemoon's sky box is 322 points deep, so there the height stays 40° on a phone 380 points wide or more and is 41.7° on one 360 wide. Don't lower the height or draw stars under the horizon without asking.
  - `QbSky.real` off brings the old dots back. Since 0.297.0 Bluemoon has the same stars, in its own 420-point sky box, never warm (Tengbo, 2026-12-22), they twinkle the same way there (0.299.0), and its sky turns to the figures, has the Milky Way and can be held the same way (0.300.0). `mobile/test/qingban_stars_test.dart`.
- **Light and depth** (0.295.0, Tengbo, 2026-12-22: "它还不太高级 … 怎么才能做的就更加有高级感、有质感一点，然后就是有层次感一点？因为现在就像一张平的一张纸，然后我们把东西只贴上去"; from three ways drawn on the real page he picked "甲 月光（淡）" over 月光（浓） and 纸感). The page has one light, the moon, and nothing new on it (`mobile/lib/ui/qb_light.dart`, `mobile/test/qingban_light_test.dart`).
  - *The sky:* `QbGlowPainter`, a layer over the sky's colours and under the stars. On a dark sky a wide glow (3.7 radii) and a brighter one at the disc's edge, warm in the season and cool otherwise, as strong as the disc is lit (`strength`, never under .3). On a blue sky by day the same in white and weaker. On the season's paper by day no glow: a pool of light above the disc and a warm shadow under it. Then the corners, a little darker. Nothing is drawn inside the disc, whose unlit part is see-through. The layer asks the disc's own box where it stands (`TodayScreen.orbSpot`): the page's own sum is ten points off on a squeezed page, which the stars' hole hid and a shadow does not.
  - *The grain:* `QbGrainPainter`. One tile of 200 points with about 3,000 specks is drawn once per screen density and laid over the sky as two masks, light and dark, so a frame costs two rectangles. It never changes.
  - *What stands in front:* `QbLift` round the card (with a fast and without), the two pills, the time-off pill and the button. Its shadow is drawn only outside the shape (an even-odd clip): the card and the pills are see-through, and a shadow under them shows as a second, dirty edge. A solid Start casts its own colour; a glass button's shadow has no fall. Over the card and the pills a hairline that is bright at the top; on the card it is brightest in the middle, and at night a tenth of the moon's light lies on the card's top (never by day, where it washed the words out). The card is `QbLight.card`: white only, more at the top, with the plain card's half point of border kept so the page is laid out the same.
  - *The button:* `QbLight.sheen`, lighter above and darker at its foot, under the words.
  - *What it must never do:* move (no shimmer, no light that follows the phone's lean; that was offered and waits for a yes), tint the card, draw inside the disc, or cover words with light. With Increase Contrast (`MediaQuery.highContrastOf`) none of it is drawn. Flutter does not tell the app about Reduce Transparency, so that setting changes nothing here.
  - *Not done:* the season's card and the streak card on a cheat day or time off kept their flat glass until 0.343.0, when those two days got the page of every other day. Not seen on a phone.
  - *Quieter* (0.298.0; Tengbo, 2026-12-22, with 0.295.0 on his phone: "感觉加的有点过头了 这个质感 可以稍微收敛一点 … 月亮的光晕 就是这个按钮的 影子有点过了 … 太阳这个也很重要 … 也要改"; from the strengths as built, a step lighter and two steps lighter on six real pages he picked "轻一档", compared again and took "轻两档": "我仔细对比了一下，我觉得要不还是轻两档，轻一档感觉有一点不够，因为我们其实已经有一个光晕在旁边了，然后又多加了一个，我觉得是有点太过了" (said by voice; the transcript wrote 清2档 and 光阴)). Against 0.295.0: the glow round the disc times .4 (the warm shadow under the paper's sun too), the solid button's shadow times .25 (.0875 of its own colour, where .35 read as a second glow under the button), the glass button's the same, `sheen` times .3, the card's and the pills' shadows times .7. Against the day's light as first built: its strength and the paper's warm wash times .45, six tenths of the flakes, each .7 as dense. Not changed: the stars, the grain, the corners, the bright edges. The tests hold each strength between a floor and a ceiling (`qingban_light_test.dart`, "what is drawn"). Don't make any of it stronger again without asking: he wants depth that is hardly noticed, and one light round the disc, not two.
  - `QbLight.glow`, `lift` and `grain` switch each part off alone. Bluemoon is untouched.
- **The day's light and the gold** (0.298.0, Tengbo, 2026-12-22, once the night had its real stars: "如果我们在月亮后面加了星星 那么早上的太阳我们加什么呢"; from a page that moves he picked "平日用甲，过年纸面加洒金"). By day nothing is put into the sky: the light itself lives (`mobile/lib/ui/qb_day.dart`, `mobile/test/qingban_day_test.dart`).
  - **The breath.** Over the still glow of 0.295.0 lies a second, wider one round the sun (to 3.3 radii, strongest at the disc's edge) whose strength follows `QbDay.breathAt`: one breath in 9 seconds and a slower swell of 23 under it, so no two breaths are alike. A fuller sun stands in a little more light (`QbDay.strength`), a bright sky takes 0.72 times the light and a dimmed one 0.27 (the phone in dark mode; 1.6 and 0.6 as first built, lowered with the rest, see "Quieter" under "Light and depth"), and nothing is drawn inside the disc. On the season's paper light cannot be added to cream: there the sun warms the paper round it, a gold wash to 2.5 radii that breathes the same way, over the shadow the disc already casts.
  - **洒金 (off since 0.302.0).** Tengbo, 2026-12-23, with the gold moon and the red sun in front of him: "现在的节后轻断季 的太阳时候 会有这个小的金箔 把它取消掉吧 没什么必要我觉得 不好看 反而看着很碍眼". `QbDay.leaf` is false, so the season's paper by day is plain cream; what follows describes the code that stays behind the switch, and it is not turned back on without asking. On the season's paper by day flakes of gold leaf lie in the sky, as in 洒金宣: about one to every 3,120 square points (57 on a phone 393 wide; 96 as first built), three to five corners each, 1 to 4 points across, scattered by a fixed seed so the sheet is the same sheet every time (`qbFlakes`). They keep off the disc, fade out over the last 52 points above the card and are pale (in the paper, not on it). Each catches the light on its own rhythm of 7 to 18 seconds, for a second or so; the larger ones with a small halo. As the evening's stars come the gold fades and it is gone before the paper turns to ink (`QbDay.leafOn`); the ink night has none.
  - **What it costs and when it stops.** One layer of its own, drawn ten times a second by a timer and not by the screen's clock (`QbSkyClock` in `qb_stars.dart`, the clock the stars run by, at twenty). The clock runs only by day, while Today is the tab in front and the app is open; with Reduce Motion or in Low Power Mode it stands, the light rests at its middle and no flake glints. At sunset the layer fades out in under a second and the moon's still light is alone again. With Increase Contrast it is not there (`QbLight.on`); Bluemoon has it too since 0.311.0, on its blue sky.
  - **Not picked, so don't add without asking:** "光尘", specks of light in an everyday blue sky (drawn on the same page; it read like stars by day), and the two together. Clouds and birds were not offered: her weather is not known, so a cloud would be made up, and nothing may cross the day sky. Switches: `QbDay.breath`, `QbDay.leaf`.
  - **Not seen yet:** a phone's screen (how strong the breath is in sunlight, the gold on OLED) and the battery; a break or a cheat day, whose smaller disc the light was not tuned for (they have the large disc since 0.343.0).
- **The stages in full** (0.288.0, Tengbo, 2026-12-21: "这个身体的stages … 还不够清晰 你能借鉴一下zero是怎么表达的吗？ … 点那个印记的时候 弹窗可以看到完整信息 … 我们需要更多的information来back up", picked "甲 一段一页"): every seal round the moon is a 44-point button (`QbToday.spots`, keys `qbSeal_<id>` in `today.dart`) that opens 身体此刻 on that stage's page (`CnNowSheet` in `lib/screens/body_cn.dart`; `nowSheet(context, s, at: id)`). The sheet: a row of this fast's seals with the clock time each begins (a tap turns to it), then the page: a chip 现在 / 已过 / 还没到, "通常在断食的第 X 到 Y 小时", the stage's name (Song on paper), one line of this fast's own clock ("约 06:58 进入这一段，已经 1 小时 12 分" / "昨晚 18:58 到 22:58 前后，这一段已经走过" / "大约 06:54 到这一段，还有 2 小时 24 分"), the stage's bar when it is the one now, and a card with 身体在做什么, 你可能会感觉到, 可以怎么做 (`cnStage`). A swipe sideways turns the page (no movement with Reduce Motion). Under it the picture 能量从哪里来. Since 0.290.1 no page shows a source (Tengbo, 2026-12-22: "身体阶段的那个 我想把 那个出处 都去掉 我觉得就是要总结 一句话 以上仅为一般知道 不涉及医疗建议 断食阶段因人而异 就是要依据自己的身体条件来看"): the foot says it once, `cnBodyNote`, 以上仅为一般知识，不涉及医疗建议。断食的阶段因人而异，请依据自己的身体状况来看。, and under it a 44-point row 参考资料 unfolds the studies' names (`cnBodyRefs`) for whoever wants them. Since 0.305.1 the sheet says nothing of 细胞自噬: the paragraph that stood over that sentence (「你可能听说过细胞自噬会在某个小时开始。那个说法来自动物研究，在人体中还没有测出具体时间，所以这里没有列出。」) is gone (Tengbo, 2026-12-24: "身体此刻 有一段小的事 你可能听说过细胞自噬什么之类的 把这个删了 也没有依据和事例"), and the review it rested on (Bagherniya 2018) left `cnBodyRefs` with it, since no page cites it. Bluemoon's sheet (`body_sheet.dart`) lost the same note, in English and 中文, in the same change ("也删了吧"). Each page's own studies stay in the code beside its words (`cnStage[..].src`), not shown. Its look follows Today's sky theme (`CnBodyLook`): the season's paper by day and warm ink at night with the seal red, the system sheet otherwise; `showSheet` takes that as `look`. What was borrowed from Zero (checked on zerolongevity.com, 2026-12-21: five fixed zones with an hour range and a sentence each, an indicator under the timer that opens the explanation): a fixed name, an hour range, plain sentences, the whole road in view. Not borrowed: the hours as hard borders (fat burning never "starts" at an hour), zones beyond the plan, logging, a paywall. Rules: never a stage the plan does not reach; "脂肪燃烧加快", never "开始"; no calories, numbers or promises; "可以怎么做" stays to water, rest, a pinch of salt when faint on a long fast and stopping when unwell; none of it in Care mode; Bluemoon's sheet untouched. The sentences are a draft until Chen has read them, and which study stands under which stage was assigned from the sheet's own list.
- **The moon page says one sentence** (0.304.0; Tengbo, 2026-12-22, two days after picking the clock below: "与其 把时间放在上面 其实也没什么用 倒不如我们可以放一些就是关于断食鼓励的话语 来循环播放一些 鼓励的句子"; 2026-12-23: "下拉的这个展开月亮和太阳这个东西 还是要改 我觉得可以把时钟去掉 然后换一些 比较激励人的话语 … 按场景投放比随机投放效果好得多 … 刚开始给 "相信"，中段给 "肯定"，深夜给 "陪伴"，复食给 "奖励" … 文案要短 … 最好控制在 20 字以内，最多不超过两行 … 给一个可以每天换的机制 … 按日期、断食阶段、时间段轮换，一个月不重复"; from three real pages, 甲 the stage line kept, 乙 the 农历 date kept, 丙 the sentence alone, he picked "乙 留农历日期"). Under the moon stands one sentence in Song at 23 points (`StillSay` in `lib/ui/moon_still.dart`), broken into two lines after the comma or full stop nearest its middle when it is longer than 13 characters, in a room of 84 points so the date under it never moves, then "冬月十四 · 周二" and the hint. The clock, the stage's sign and name, "10:57 完成" and the stage's sentence that rose for six seconds are gone; the pill is as it was, and with no fast its second line now carries Today's own words (they stood under the clock). The sentences and their rules are `lib/core/still_words.dart`:
  - **Nine scenes** the phone can know: 刚开始 (the first two hours; a fast begun between 05:00 and 11:00 may also say 「早安，今天也慢慢来。」), 前半段 (to half of her own goal), 过半, 13 小时之后 (until the goal), 深夜 (22:00 to 05:00 while a fast runs, after its first two hours), 达成之后, 进食窗口 (after a fast that reached its goal), 提前结束之后, and 没在断食. One sentence of the scene a day, in turn; the day is the one the fast began (for the eating window the one it ended), so nothing changes at midnight or while the page is open, only when the fast comes to its next scene, and then at once and silently.
  - **27 sentences**, from 豆包's sheet of 51 (drafted outside the app; the app makes and fetches nothing). Tengbo's own: 7 「现在的饿，不是缺，是在腾地方。」, 10 「此刻的饿，是脂肪在敲门，问能不能进来。」, 12 as 「你现在的样子，就是当初想要的样子。」, 13 trimmed to his 20 characters as 「现在忍住的，是上次吃完又后悔的。」, 14 trimmed as 「不是想吃，是想歇一会儿。可以歇，不用吃。」 ("可以放在 大概13小时-14小时开始之后"), and 26 「今天你已经做到了昨天觉得做不到的事。」 at the goal the first time she reaches a goal that long (he first thought of "历史最长" for 27; that would praise going longer, and he took "第一次完成这个计划"). He turned down 5, 11, 25 and 27. The others were picked and trimmed by us from the sheet and shown to him in a table by scene; where the sheet said 撑 or 坚持 the words were cut. Chen has not read them.
  - **Plain words** (0.316.1; Tengbo, 2026-12-26, with the page on his Mac: "有些话 他想说了 但又没说完 … 你不是在忍 你是在选 这都什么跟什么呀 说了像没说 忍什么 选又是什么？ … 这个点还醒着 身体在替你加班 … 干脆 用一些比较直白的话 比如说 早点歇息 别太累着了"). From a list of twelve rewrites he kept 「断食结束的那一刻，你已经比昨天更强了。」 and took the other eleven, so these are gone: 「这个点还醒着，身体在加班替你收拾。」, 「全世界都睡了，你和身体在悄悄变好。」, 「你不是在忍，你是在选。」, 「饿像潮水，会涨也会退。站着就行。」, 「想吃的东西明天还在，今天过去就不回来。」, his own 13 「现在忍住的，是上次吃完又后悔的。」 and 14 「不是想吃，是想歇一会儿。可以歇，不用吃。」, 「今天这一次，你只需要先开始，不用想全天。」, 「早安，今天身体会替你把存货用起来。」, 「今天你做到了，身体记住了这份守信用。」 and 「复食不是放纵，是给身体一份温和的奖励。」; in their places stand 「不早了，早点歇息，别太累着。」, 「夜深了，放下手机，好好睡一觉。」, 「饿了就喝口温水，慢慢来。」, 「饿是一阵一阵的，过一会儿就好了。」, 「想吃的东西明天还在，不着急。」, 「这会儿想吃很正常，喝点水，走一走。」, 「累了就歇一会儿，不一定是饿了。」, 「刚开始，不用想太远，先过眼前这一会儿。」, 「早安，今天也慢慢来。」, 「今天的目标达成了，辛苦了。」 and 「可以吃饭了，慢慢吃，好好享受。」. A new sentence says the thing itself: no figure of speech that has to be worked out. His own 7 and 10 (the hunger that makes room, the fat that knocks) were not on the list and stand. Chen has not read the new ones.
  - **Limits**: 20 characters at most without the marks; never 坚持, 再忍, 撑, 别放弃 or 加油; no numbers, no promises; past the goal one sentence that asks for nothing; hunger and fat only in the 13-hour scene (so never on a plan of 13 hours or less); Care mode, and a fast of 24 hours or more while it runs, get only 没在断食, 达成之后 and 进食窗口 (`stillLongH`); 26 never for a goal of 24 hours or more; after an early end three kind sentences, and in Care mode the eating window's own.
  - **Not there yet**: "一个月不重复". A scene has one to five sentences, so one comes round again within a week; about ten a scene are wanted from a second sheet. Not seen on a phone when written.
- **The moon clock** (0.288.0; its lower half was replaced in 0.304.0 and its pill in 0.334.0, above: the buttons stepping back, the screen staying on and the drift are as written here, Tengbo, 2026-12-21: "当我们全屏下拉的时候 显示整个月亮或者太阳 … 我们可以把它视作一种屏保 … 你可以选择 啥也不看 就下拉 然后进入app里的屏保模式"; on the first board: "我还挺喜欢 月亮这个 左上角写深夜 已9小时 然后进度多少 但就是要阐明更明确一点 … 很多人他不一定知道这个到底是什么意思 … 如果这个说明清楚了 就不需要剩余时间了"; picked "丙 月亮钟" from the second): 轻伴's close-up (`MoonInfo.still`, `lib/ui/moon_still.dart`, built in `today.dart`) says the fast once, in the pill: a ring that fills with the fast and two lines, "深夜 · 已断食 9 小时" and "目标 16 小时 · 已完成 59%" (hours, minutes only in the first hour, never seconds; past the goal "已达成" and a full ring; the eating window "进食中" and "下次断食 19:00" with no ring; with no fast the sky's name alone). The lower half is a clock: the time of day in Song at 88 points, "冬月十四 · 周二", and one line with the stage's sign, its name and when the fast is complete ("动用储存的糖 · 10:57 完成"; past the goal "达成于 10:58" and no stage; Care mode "12:40 完成"; with no fast Today's own words, never a call to start). No "剩余时间" and no countdown in the close-up; don't bring one back. As a screensaver: after 6 seconds without a touch the close button and the hint fade and the pill and the clock stay, the first tap only brings them back, a swipe up returns to Today; the screen stays on only while this page is up (`Device.awake`: iPhone's idle timer, Android's keep-screen-on flag, no new package), for 30 minutes after the last touch and beyond that only on a charger (`Device.charging`), and is let go the moment the page is left; when the fast reaches a new stage the sign and name grow a little and the stage's first sentence stands under them for 6 seconds, silently (no growing with Reduce Motion); the words move at most 2 points sideways and 1 up or down with the minute (`MoonStill.drift`) against burn-in. A taller dark veil stands under the clock so it reads on the Sun. Bluemoon's close-up keeps "Time left" and its count; its pill names the place since 0.340.0. Not checked on a phone when written: the screen staying on and what it costs in battery.
- **Today** (0.201.0, `lib/ui/spring_card.dart`, `_spring` in `today.dart`): only the cream card 「节后轻断 · 第 N
  天」 with 21 dots (lit = a day a fast ended, today ringed), in the streak row's place and opening the same sheet
  (Tengbo picked "甲 只放小卡"); at its right the cheat days in the everyday row's words, 「今晚元宵 · …」 on that night
  (0.227.0, Tengbo: "banner 最好也能加上，就是还有一个弹性日"); none in Care mode. Since 0.211.0 ("甲 水墨宣纸", Tengbo 2026-12-11, after finding a
  first round "只是改背景": "要体现出差异化 … 今天的月亮和太阳要不太一样") the page itself is paper for the season:
  `SkyTheme.spring(id)` in `lib/ui/sky.dart` (`paperDay`, `paperNight`, `paper: true`; `home.dart` picks it while
  `springLook` holds, through the usual cross-fade), the moon a gold wash with ochre seas and the sun 朱砂 red (0.302.0,
  below; from 0.211.0 the moon was washed in light ink, and from 0.232.0 the sun was 金乌 gold and ochre, because testers
  read the first red one as a 血月: "非常像血月 … 不合理还有不吉利", Tengbo 2026-12-12, who then picked "甲 金乌" over a
  pale gold with a 朱砂 rim and the everyday real Sun) (`Orb.ink`,
  `uInk` in `shaders/orb.frag`), Song digits (`cnSong`, digits added to the Song subset in `tool/cn_fonts.sh`), a small
  seal with the 农历 date beside the disc (`SpringSeal`, `lunarOf`), the flame disc and 开始断食 seal red, the card white
  on the paper. Nothing else goes on the sky, and no 节气 word in the pill ("上面就不用加这个节气这个东西 太满了 真的").
- **The red envelope, the fireworks and the gold leaf** (0.303.0, Tengbo, 2026-12-23). What the season adds that
  moves; his own exception to "nothing crosses the sky", for the season only. All of it only in 轻伴, only with
  `springLook`, none with Reduce Motion, none that loops, none with a sound or a buzz of its own. Two things move:
  the fireworks and the gold at the goal. The envelope stands still.
  - **The red envelope** (`lib/screens/spring_end.dart`, `endSheet` in `lib/screens/today_sheets.dart`). Asked what
    else he would add, a red envelope with a blessing for each day was drawn; he answered "太多了 … 我们其实可以把它这个
    小节做成就是一个红包的形态就可以了". Of three ways on real pages he turned the card in the middle of the screen down
    ("我很不喜欢这个甲的弹窗 我还是喜欢从下往上的弹窗"), asked for a sheet that rises closed and opens by itself, saw it,
    and took the plain one: "算了 还是 乙 升上来已经拆开吧 不过要写 节后轻断 第几天". So: the sheet that ends a fast that
    reached its goal is the same summary under a red flap (the sheet's `crown`, `lib/ui/sheet.dart`) with
    「节后轻断 · 第 N 天」 in pale gold Song and a gold 「福」 seal on its tip; cream paper, the main button seal red.
    The first build let the seal swell once and gold leaf fly up from it when the sheet stood
    (`SpringSprayPainter`). With the real pages in front of him he took it out before it shipped: "有这个太阳的金箔
    特效了 后面结束断食 再加这个红包的金箔特效 是不是有点太多余了" (by day the sun has just had its gold, and the two
    could play seconds apart). `SpringMoment.spray` is false; the code and its tests stay; not turned on without
    asking. A phone in dark mode keeps the
    everyday dark sheet with a deeper red flap and a warmer red button (the season never tints a dark page).
    An early end keeps the plain sheet: ending early is never red. Nothing to tap or open, no prize, no count.
  - **Her line on four days** (`springWishes`, `springWish` in `lib/core/season.dart`): the first day, the day the
    season is half done (the 11th of 21), the second-to-last and the last ("可以给第一天 … 50% … 倒数第2天和最后一天，
    我觉得就可以了"). They praise the day, never the hours, and ask for nothing. `SpringWish` keeps a line on one line where it fits
    and breaks it after its first sentence where it does not. Drafts; Chen reads them. They are set
    in Song, so `tool/cn_fonts.sh` reads them from that file and `test/qingban_song_test.dart` holds that every
    character is in the subset: change a line, rebuild the fonts.
  - **Fireworks at a Start under the moon** (`SpringMoment.fire`, `lib/ui/spring_moment.dart`). First planned for the
    goal at night. He asked who would see them; the answer from the code was few (the goal's moment only plays when
    Today is open at that second, and a fast begun after dinner reaches its goal by day). His turn: "不如我们逆向思维
    在晚上 她们开始断食的时候 如果在月亮的时候 我们开始断食 然后 放烟火". Three shells beside and above the moon, gold,
    朱砂 and pale gold, .35 s apart, each about two seconds, under three in all (it plays every evening of the season,
    so it is short), with the start sound. Only a Start made on Today (`beginFast`); none by day.
  - **Gold leaf at a goal under the sun** (`SpringMoment.burst`). "白天放金箔 但是金箔太少了 我觉得要很多 然后要一下子的
    那种感觉 哗啦一下"; from behind the sun, not from the top of the page ("选甲吧"). 420 flakes, all out within a sixth
    of a second, about three seconds. At the goal's second with Today open; otherwise once, without a sound, a moment
    after Today first shows past the goal (his pick on the card: "到点或之后第一次打开时"). Once per goal,
    kept as `CurFast.gold` and no longer by the fast's `reached` mark (0.341.1): a goal passed in the everyday look keeps
    its gold until Today first shows the season's ("如果在目标之后才打开节日主题 就留到打开之后的第一次", 2026-12-29). Nothing at a goal under the moon. One asked for while Today is not in front waits until it is.
  - Both are drawn in one layer over the sky and the stars and under the disc (`SpringMomentLayer` in Today's stack):
    never on the disc, never on a seal, not below the card's top.
  - Not built: the rabbit lantern for 元宵 (he liked the direction, "兔子灯 我觉得挺好的 就是 那个线最好从脖子那里
    延展出来 而不是脸上"; the drawing is not final). Don't add fireworks at a goal, a second gold moment, an envelope
    for an early end, or a line on more days without asking.
- **The gold moon and the red sun** (0.302.0, Tengbo, 2026-12-23). Once the everyday Today was redone he found the
  season's page the weaker one ("我反而觉得巨难看 … 原皮比这个节后轻断季要好看得多") and asked for it to be clearly
  a festival skin: "我们之前用的是水墨月亮 我觉得过白了 … 之前的朱砂红的太阳 我觉得还是可以用的 总之要换 要改".
  Three rounds of pictures on real pages: the everyday sky with small accents (not different enough); three colour
  worlds for the background, a warm ink paper, a wine night and a page in 春联 red ("我觉得改的不是背景 是月亮和太阳的
  样式 … 你这个背景的色调真的太丑了 … 还有这个春联红 感觉真的很不专业"); then the moon and the sun alone, where he said
  "金月和红日 我比较喜欢". Asked which background they stand on, he picked "现在的纸" over the everyday sky. So the paper
  and the ink night stay as they were and only this changes:
  - the moon is a gold wash, ochre seas to pale gold (8E7446 to FFE7B4 at first, a tenth darker since 0.305.0, below),
    with a soft gold halo; the sun is 朱砂, from
    E04A28 to FF7A4A, with a warm red breath (`shaders/orb.frag`; the same colours in the painted fallback in
    `lib/ui/orb.dart` and in the small discs of the pill and the times, `SkyGlyph.ink`). The red was the season's first
    sun and went gold when testers read its part in shadow as a 血月; he was told and took it back, brighter and more
    orange. Change neither disc without asking.
  - the gold moon's face is a tenth darker since 0.305.0: ochre seas 80693F to pale gold E6D0A2 (`Orb.goldMoon`). With
    the first build on his phone, a full moon at night: "金月的这个 我感觉比之前要亮一倍 我们之前已经减轻了两倍的亮度
    对吧？要不要就金月这个再减一倍？". Measured on his screenshot, the face sent out about 1.6 times the light of the
    everyday moon: a flat wash has no dark side, where the everyday moon is shaded like a ball. The light round the moon
    (the "轻两档" of 0.298.0) had not changed and is a little fainter than the everyday one, so only the face was
    lowered. From three strengths on real pages (as it was, a tenth darker, two tenths darker) he picked "暗一档"; two
    tenths is as bright as the everyday moon and the gold begins to turn khaki. The sun, the close-up's real Moon and
    the everyday moon are as they were. `test/season_today_test.dart` reads the wash in the shader and holds it between
    a floor and a ceiling; don't make it brighter or darker without asking.
  - under the 农历 date seal a solid seal 「福」, as wide as the date seal, the character in the paper's cream
    (`SpringFu`). He agreed to 「福」 over the year's 「羊」 (a lone 羊 reads like a label; the sheep may come as a drawing
    elsewhere). An ornament: silent to a screen reader, no tap. 福 is in the Song subset (`tool/cn_fonts.sh`).
  - the hairline in Today's card is a 回纹 in gold, old gold on the paper and pale gold at night (`cardLine`,
    `SpringKey`): whole keys only, centred, in the hairline's own place, so the card is as high as before.
  - on the ink night the stage seals are `SpringColors.nightSeal` (the 朱砂 he picked for setup at night) and the date
    seal, 「福」 and the season row's title `nightMark`, a step lighter for their thin strokes; the dark seal red sank
    there. By day every red is the paper's seal red as before.
  - what he turned down or put off, so it is not proposed again unasked: a pair of couplet lines beside the moon ("会
    很满"), a line figure of the 玉兔 in the moon ("没人会懂 还不如用兔子的图标"), a seal-red Start on the everyday sky
    ("太多红色了 没必要 还是按照原来的吧"; on the paper Start is seal red as it always was), a season timbre of the goal
    sound ("先不加 再议"), and 集福 on Days ("虽然好看管用 但是我们给不了什么东西 … 除非我们有实质的奖励机制").
  - the gold flakes in the paper by day went with it: "现在的节后轻断季 的太阳时候 会有这个小的金箔 把它取消掉吧 没什么必要我觉得 不好看 反而看着很碍眼" (`QbDay.leaf` off; "The day's light and the gold" above).
  - still to come, picked but not built: at the goal, once, fireworks behind the moon at night and a burst of gold
    leaf by day ("夜里就放烟花 白天放金箔 … 要很多 然后要一下子的那种感觉 哗啦一下"), and a rabbit on 元宵. The widgets
    still show the ink moon and the gold sun (their pictures are baked; `docs/widgets.md`).
  The pull-down and the close-up stay the real Moon and Sun; the painting turns into them as the disc grows and back as
  it shrinks (0.214.0, Tengbo picked "甲 下拉时画变成真月" over leaving the small disc real or painting the close-up too):
  the close-up passes `ink` to `paintOrb` and the shader fades it out with `uK`. Don't paint the close-up in ink.
  The tab bar's icons change with the paper too (0.213.0, "甲 吉祥四物", `lib/ui/spring_icons.dart`): the sun 日 (a ring
  with a dot, as the oracle bone script writes it) by day and the moon 月 (a crescent with one inner stroke) by night for
  Today (Tengbo: "今天 我觉得还是要以日月区分开来"), a 黄历 page, a round 灯笼 on its string for Friends (0.218.0, Tengbo: "朋友这一块儿，我觉得改成灯笼吧"; 双鱼 until then), a 中国结; the chosen one filled with its details cut
  out. One set of drawing steps feeds Flutter's painter and `tool/spring_tab_icons.mjs`, which draws the template pictures
  Apple's own tab bar needs (`ios/Runner/Assets.xcassets/Spring*.imageset`, `img:` names through `NativeTabBar`); run the
  tool after changing a drawing. Tests: `test/season_tabs_test.dart`.
  元宵 night (`Store.springLanternNight`: noon of
  元宵 to noon the next day, moon up) gives the close-up a full moon, 孔明灯 (`lib/ui/sky_lanterns.dart`) and
  「元宵快乐，月亮圆满。」 (`MoonInfo.lantern`, `greet`). The pill keeps the place and the sunrise that night too
  (0.334.0): the greeting names the night, once.
- **Days** (0.206.0, `lib/ui/spring_days.dart`, `_spring`/`_springMonth`/`_springLine` in `days.dart`): the calendar card
  on cream paper; a month with season days gets the red 黄历 band with a toothed edge (Tengbo's "丙 黄历加灯笼"), and each
  season day is a lantern (`LanternCell`): lit for a day with a fast, pale without one, dashed for days to come, today
  ringed, the 农历 still under it. Each lantern hangs from a small gold hook, with no string across the row (Tengbo:
  the gold line "真的很不好看", picked "乙 小金钩"; don't bring strings back). Under the calendar one line:
  plum mark, 节后轻断季, 「断食一天，点亮一盏灯」. Dark mode is "乙 只留一条红线": no red band, the month in cream
  Song type over a thin seal line with teeth, the everyday dark card. Tests: `test/season_days_test.dart`.
  Since 0.324.0 轻伴's new Days wears the season as a whole page ("轻伴's Days", "In 节后轻断季", below): the lanterns
  and the line are these; the red head went with 0.335.0, when the month came to stand on the paper itself. The card
  described here stands only with `DaysSeason.on` off.
- **Friends** (0.207.0, `lib/screens/friends_spring.dart`, `_springSky` in `friends.dart`): a group's sky is a night of red
  花灯 on a gold garland, one per person, lit while that person's fast runs (also past the goal), out once it is ended
  (0.209.0, Tengbo 2026-12-11: "如果已经断食完成并结束断食了 灯就要灭了"; `frSpringLit`; a past day keeps a lamp lit for a
  fast that day), dashed while resting (Tengbo's pick). The 节气 column stays on the right with its brush name and dates, a
  轻伴 seal (0.243.1; it said 轻断 until Tengbo asked for the name), and along the bottom 「二十四节气 ›」 (opens the ring, as all year) beside 「节后轻断 · 第 N 天 / 21」; the line under the sky says 「N 盏灯亮着 · M 人休息」 (`frSpringSummary`). Nothing
  is ranked or counted beyond that. Group cards (two or more groups) stay everyday. Tests: `test/season_friends_test.dart`.

## Home Screen and Lock Screen widgets (0.228.0)

轻伴 has its own iPhone widgets, a bit different from Bluemoon's (Tengbo, 2026-12-11): Today's night or day sky with the real Moon or Sun, the current 节气 in brush with a red seal that changes with each term (Tengbo did not want the lunar date: "不太喜欢正月初二初三的表达"), and Song digits. Since 0.267.0 the seal says the body's state in two characters while there is one to say (Tengbo, 2026-12-15: "可以用这个来表达你身体的状态", "把中给去掉吧", widgets only): 消化, 平稳, 用糖, 燃脂, 生酮 by the stage of "Your body now", 达成 past the goal, 进食 in the eating window, 休息 on time off, and 节气 (简体 since 0.264.1; 轻伴 in the season) before a fast and in Care mode; Today's and the Friends sky's seals stay as they were. In 节后轻断季 they wear Today's paper (ink moon, the 金乌 gold sun (0.233.0; it was 朱砂 red), the seal 轻伴 when the body has nothing to say, the 21 days on the medium one, 今晚元宵 on 元宵 night) and change back by the date. Small and medium on the Home Screen, circular, rectangular and inline on the Lock Screen; Start only on the medium one when nothing runs. Since 0.233.0 (Tengbo, 2026-12-12: "开始直接开始，结束要点两下") that Start starts the fast without opening the app, and while a fast runs the medium one has 结束, which needs two taps: the first shows 「再点一下结束」 for six seconds, the second ends the fast (iOS 17+; none for a Ramadan fast, which 轻伴 doesn't have anyway). Everything else (sizes, states, what the app hands over, the keychain group, the preview pictures): `docs/widgets.md`, "Built". New words on the widgets use the phone's own Chinese font except the digits, the seals and the 节气 names, which come from the cut Song and brush fonts (`tool/cn_fonts.sh`); a new character in those three places must be added there.

## Friends under the 24 solar terms

Tengbo, 2026-12-06: "朋友这个功能 在国外…设计星座对吧 但是在国内 可以是中国的24节气！" and "要有中国元素的特色设计 要体现出东方的艺术美学
还有就是要有中国本土特色". He picked look "A+C" from pictures (all 24: /mnt/project-files/fasting-app/china/solar-terms-all-24.png).

- **Under a painting since 0.344.0 (Tengbo, 2027-01-01, picked "乙 节气画").** The everyday page is the term's painting over a sheet
  of paper: the painting follows the sky of the minute as Today does, with the real Moon or Sun in it, the term's name in
  brush, its seal and the 候; the group's name, the chosen day, the week and the people as rows stand on the sheet
  (`lib/screens/friends_hero.dart`, `lib/ui/term_art.dart`, the 24 paintings from `tool/term_art`). The story and what was
  chosen here are in `docs/design-decisions.md`, "Friends"; the limits are in CLAUDE.md, "Design rules". The paper sky
  described under "Which mansion" and "The look" below is the page before: it stays in 节后轻断季 (with its 花灯), with
  Increase Contrast, and behind the switch `FrHero.on`. "Which term" holds for both.
- **Its sheets since 0.345.0 (Tengbo, 2027-01-02: "可以 做下一步吧").** Every sheet opened from the painting's page is that
  page's paper, by the sky (`frSheet`, `FrPaper` in `lib/screens/friends_hero.dart`). The invite says 「还有 2 个位子」 large
  over the code and its QR code, with 「发给微信好友」 wide and 保存二维码, 复制, 更多 as pills; 微信 answers with the sheet
  「邀请已复制」 and WeChat opens only from 「打开微信」; the join sheet asks 「加入“…”？」 large. What an invitation carries is
  unchanged (`cnInviteText`: the download link and the code). The phone's own sheets stay in 节后轻断季, with Increase
  Contrast and behind `FrHero.sheets`. The details were chosen here (`docs/design-decisions.md`, "Friends");
  `test/qingban_friends_sheets_test.dart`.
- **同辉 (0.259.0, Tengbo picked "甲 · 朱线 + 红印「同辉」", 2026-12-14):** on a day when everyone in the group who is not resting
  (at least two people) reached their own goal (since 0.266.1; before, only those who fasted counted), the 宿's lines between people turn 朱砂 red, the seal 同辉 is pressed at the foot of
  the right-hand column (a painting's 落款; no star of any term comes there) and the header says 今夜同辉, with a red dot
  under that day. Gold lines are Bluemoon's; the paper sky takes a seal. The other option shown, 洒金笺 (gold flecks on
  the paper), was not picked. The two characters are in the Song subset (`tool/cn_fonts.sh`). Rule: `frSkyLit`.
- **Which term:** `lib/core/solar_terms.dart` works out the sun's apparent longitude (Meeus, low accuracy, within about a
  quarter of an hour of the published moments; a term that begins within minutes of midnight could land on the
  neighbouring day). A term starts every 15° from 立春 at 315°, by Beijing time; a day belongs to the term in force at its
  end, as calendars count it. Each term has its three pentads (七十二候, one every 5°) with a plain gloss; the five that
  are ancient beliefs (鹰化为鸠, 田鼠化为鴽, 腐草为萤, 雀入大水为蛤, 雉入大水为蜃) say 古人以为…. Nothing about luck, fate or 宜忌.
- **Which mansion:** the 宿 the sun passes through in that term, from the mansions' determinative stars (Stellarium's
  Chinese sky culture). Each term has its own, 24 of the 28 (虚, 觜, 角 and 心 are too narrow to fill a term; 小雪 is 房).
  The ten places on the panel follow the mansion's real pattern, opened up so six names fit beside the term's column
  (`test/solar_terms_test.dart` checks they never overlap); friends take them in join order and the mansion's lines join
  them, dotted where a place is open.
- **The look:** paper in the season's tint (春 green, 夏 warm, 秋 ochre, 冬 grey; a dark paper at night), the term's name
  in vertical brush script with a 节气 seal (節氣 until 0.264.1), its dates in Chinese numerals, the pentad's line in vertical 宋体 with its
  gloss, a faint dotted 黄道, the mansion's name and a 二十四节气 › chip that opens the year's ring of 24
  (`lib/screens/friends_sky_cn.dart`). Group cards show the term's name as their pill.
- **The sentence under the moon is in 楷** (0.316.0; Tengbo, 2026-12-26): LXGW WenKai (霞鹜文楷, SIL OFL 1.1, from its author's repository) at 25 pt, a size up from the Song it replaced, because a 楷 character is smaller in its box. He had asked for a main font with more character, found the free Songs stiff ("宋体太拘谨了"), looked at 楷, rounded and sans faces for the whole app and kept the phone's own ("还是按照现在的来吧"), then took 楷 for this one sentence ("我觉得大一号是可以的") and picked 霞鹜文楷 over 文鼎楷体 and 寒蝉正楷 from real pages. The iPhone has no 楷 of its own: Kaiti SC (and Songti SC) are downloadable fonts, there only on a phone whose owner fetched them, so the face travels with the app as `assets/fonts/QingbanKai.ttf`, cut to the sentences' characters by `tool/cn_fonts.sh` (fourth argument) and renamed, since the licence reserves the names 霞鹜 and LXGW for unmodified copies. `test/qingban_song_test.dart` holds that the cut has every character of every sentence; run the tool again when a sentence changes. Only the sentence: the 农历 date, the pill and every other page are as they were.
- **Fonts:** Ma Shan Zheng (brush) and Noto Serif SC (宋体), SIL OFL 1.1, cut down to the characters used
  (`assets/fonts/Qingban*.ttf`, about 300 KB together). After changing any word in those two files run
  `tool/cn_fonts.sh` with the full fonts; the test fails if a character is missing.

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

Builds of the native app's branch also go to 轻伴's **external testers** by themselves (Tengbo made the external group on
9 Dec 2026: "以后你也请帮忙把同步的test"): job `external` runs `mobile/tool/testflight_external.mjs` with `EDITION=cn`,
which waits for Apple to process the build, writes What to Test in 中文 (轻伴's own CHANGELOG lines and the shared ones,
never what only Bluemoon has, such as Ramadan, Android, Google or WhatsApp), adds the build to the external group,
submits it for TestFlight review and expires older builds still waiting for review. Pull request builds
(`china-testflight`) stay internal. If 轻伴 ever has more than one external group, set the repository variable
`CN_TESTFLIGHT_GROUP` to its name.

Its TestFlight version is pinned in `mobile/ios_cn_testflight_version` (0.184.0 from v0.184.1, 0.262.2 from v0.262.2, when build numbers began at 1 again per version, 0.271.0 from v0.271.2 after one refused sign-in at Apple made the build numbers jump to 718; Tengbo picked "换新版本 0.271.0，从 1 开始"), like the global app's
`mobile/ios_testflight_version`: Apple fully reviews the first build of each version for external testers (hours), later
builds of an approved version usually in minutes. Change the file only when Tengbo asks for a new TestFlight version.
The app's own version (我, What to Test) still comes from `js/version.js`. The build number counts this workflow's runs.
The TestFlight gate on pull requests watches only the global app's review.

**Apple's reviewers need a way in.** 轻伴 asks for a mainland number before anything else, so on the server run
`bash install.sh review` once: pick a number nobody uses (for example one starting 1999) and a 6-digit code. That number
then signs in with that code and no text is sent. Put both in App Store Connect > 轻伴 > TestFlight > Test Information >
Sign-in required (and later in the App Review information of the store submission). `bash install.sh review off`
removes it.

Owner steps:

1. App Store Connect, 轻伴, TestFlight: make an internal group (for example "轻伴 Team") and add yourself, with
   "Enable automatic distribution" on. Builds reach no one until a tester is in a group.
2. Once the China server exists: GitHub, Settings, Secrets and variables, Actions, **Variables** (not secrets, the
   values are public): `CN_CLOUD_URL` and `CN_CLOUD_KEY`. Until then the China build has no sign-in.

## 本机号码一键登录 (one-tap with the phone's own number)

Tengbo, 2026-12-07 (a friend's screenshot of 贝壳): "本机号码直接读取 不需要用户自己再去填写了"; he picked "A · 弹窗里一键登录"
(`/mnt/project-files/fasting-app/china/one-tap/one-tap-options.png`). Tapping 手机号登录 first shows the carrier's own
sheet with the phone's number half hidden (139 **** 8762), 本机号码一键登录 and 其他手机号登录. 其他手机号登录, a phone
where the number can't be read (no cellular data, no SIM, a SIM from abroad, roaming outside mainland China, a carrier
that refuses), or a sign-in the server can't finish, all go to the usual number + text code sheet.

- **SDK:** Alibaba Cloud 号码认证 (the same service as our texts), Flutter package `ali_auth` 1.4.0 (bundles
  ATAuthSDK). Only 轻伴 carries it: `tool/apply_brand.dart --edition cn` ("oneTap" in brand.json) adds the package and
  `assets/cn/` and copies `lib/cn/one_tap_ali.dart` over the no-SDK `lib/cn/one_tap_impl.dart`, on the build machine
  only. The carriers require their own sheet, so the SDK draws it; its look is ours (see "Look" below).
- **Agreement:** never pre-ticked; the line names 《用户协议》, 《隐私政策》 and the carrier's own terms (the SDK adds them
  by carrier). The SDK must be listed under third-party SDKs in the privacy policy and in the APP备案.
- **Server:** the SDK's one-time token goes to `/functions/v1/one-tap`; the helper asks Alibaba for the number
  (GetMobile, the RAM user `sms` already may) and signs it in through Supabase Auth's own phone code, catching that code
  in its Send SMS hook instead of texting it (`docs/china-server.md`). One-tap is never held back by the limits on
  texts (0.183.0). While the server works the app says 正在登录…; if it can't finish, the code sheet opens with one line
  saying one-tap didn't work this time. `bash install.sh onetap` on the server shows what happened.
- **Owner steps:** 号码认证 console → 号码认证服务 → 认证方案管理 → 新增认证方案, iOS, Bundle ID
  `app.bluemoon.fasting.cn`; copy the scheme's 秘钥 into the GitHub Actions **variable** `CN_ONETAP_IOS_KEY` (it ships
  inside the app by design). Then re-run `bash install.sh` on the server for the new helper. Until the variable is set
  the sheet goes straight to the text code.
- **Testing** needs a phone in mainland China with a Chinese SIM and cellular data on.
- **Cost:** about 0.03 to 0.05 元 per successful one-tap (Alibaba packages, 2026).

Why it didn't come up (test builds): `ios-cn.yml` builds with `--dart-define=CN_ONETAP_DIAG=true`, so when one-tap
is unavailable the code sheet shows the SDK's result codes in small grey letters under the agreement line
("一键登录 · 600024 600008 …"; "timeout 12s" when the carrier's sheet never came). **Remove that define before the
App Store build.** The ali_auth plugin on iPhone never answers `initSdk` (when it goes ahead), `login`, `quitPage` or
`hideLoading` directly: never `await` them (0.175.1).


Look (0.183.0; Tengbo, 2026-12-09: "UI 实在太难看了 根本没有设计完整"): the sheet is Tengbo's pick "A", drawn like
the app's own sheets, and it is set **natively**, not through the plugin's settings (those could not do it: 0.180.1 was
sent to a phone in China unseen and its "agree first" card came out broken).

- `mobile/ios/Runner/OneTapSkin.swift` hooks the plugin's `+[PNSBuildModelUtils buildModelWithStyle:target:selector:]`
  and, when the settings carry `qbLook` (sent by `lib/cn/one_tap_ali.dart`), sets Alibaba's page model (TXCustomModel)
  by name: the title bar hidden, the sheet's colour and 34 pt top corners, the number, the carrier's line, a yellow
  capsule, the round tick, the two-line agreement, the "agree first" card (同意并登录 ticks and signs in), and our own
  views on top: grabber, 登录 and its line, ✕ (tag 1) and the grey 其他手机号登录 (tag 2). Those two answer through the
  plugin's button event, code 700005 with the tag; pulling the sheet down counts as ✕. `isHideToast` in the settings
  makes the plugin close the page itself on either. A name a later SDK drops is skipped and logged, never a crash.
- It links against nothing: Bluemoon compiles the same file and never runs it (no plugin class to find).
- **See it before shipping it.** Actions → "iPhone app (China edition)" → Run workflow → tick *preview* (looks:
  `app light plain`). The job builds for the simulator with `lib/cn/one_tap_preview.dart` as the start,
  `tool/onetap_preview_patch.py` makes the plugin open the SDK's own debug page (made-up number 000****0000, no SIM), and
  pictures of the sheet, the ticked state, the card, and the result of pressing ✕ and 其他手机号登录 are uploaded
  (artifact `one-tap`, small copies in the log). It uploads nothing to TestFlight but does use up a build number.
- What the simulator can't show: a real number, the carrier's real terms name, and the token going to our server. That
  part is checked on the server with `bash install.sh onetap` (docs/china-server.md) and by a phone in mainland China.

## Anonymous usage numbers (0.180.0)

Tengbo, 2026-12-09: 轻伴 counts how people use it, but with no outside analytics SDK (no TelemetryDeck, no Umeng), so
nothing new goes on the filing's SDK list and the data stays in mainland China. `lib/state/stats.dart` sends about a dozen
anonymous events to our own server in Hangzhou (`/functions/v1/events`, see docs/china-server.md):

| Event | When | Extra |
|---|---|---|
| `app_open` | the app opens or comes back (at most once per 30 min) | |
| `setup_done` | setup finished | plan id |
| `fast_start_first`, `fast_start_second` | the first and second fast start | plan id |
| `fast_end_first`, `fast_end` | a fast ends | plan id, `goal` or `early` |
| `group_make`, `group_join`, `invite_send`, `cheer_send` | Friends | |
| `care_on`, `cheat_day` | Care mode turned on, a cheat day used | |
| `sign_in` | signed in | `phone` or `onetap` |
| `live_on` | a fast starts with the Live Activity on (once a day) | |

Plus crash reports (error and stack, cut short, at most 5 a day per phone) to `/functions/v1/crash`. No Ramadan event
(no Ramadan in 轻伴). Later: paywall seen, trial started.

Each phone gets a random id (32 hex, made on the phone, not the account, the number or the device). Never sent: weight,
food, how many hours a fast ran, city, phone number, names, anything a friend wrote. Nothing is sent before the person
agreed to the privacy policy: in 轻伴 the agreement card on the first welcome ("同意并继续", 0.271.0) or the tick on the phone sign-in. Events wait on the phone (at most
200) and go in batches of 50. Bluemoon sends nothing from here. The server keeps the event list too: change both together.
The privacy policy on qingbanapp.com must say this (匿名使用统计, 崩溃信息).

## Cheer notifications without Firebase (0.181.0)

`design/brand.json` "noFirebase": `apply_brand --edition cn` takes firebase_core and firebase_messaging out of
pubspec.yaml and copies `lib/native/push_impl_cn.dart` over `push_impl.dart`, so Push uses `ApnsPort`
(`lib/native/push_apns.dart`): the iPhone side is `ApnsBridge` in `ios/Runner/AppDelegate.swift` (channel
`app.fasting/apns`, active only in a bundle id ending in .cn). The token goes to the China server like Bluemoon's, and the
server sends to Apple (docs/china-server.md). ios-cn.yml stops if Firebase is ever in the China build again. Apple's push
service is part of iOS, so the filing's SDK list doesn't change; the privacy policy should say push tokens are kept on our
server in China.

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

The 备案 is approved (24 December 2026; website 沪ICP备2026072439号-1, app 沪ICP备2026072439号-2A). The website, 隐私政策 and
用户协议 (`supabase/china/site/`, `docs/china-server.md`) are live since that day. Since 0.308.0 the app opens those pages
(`legalUrl` in `mobile/lib/core/edition.dart`) and Me ends with the app's number and beian.miit.gov.cn under it (`cnFiling`):
the ministry's 2023 notice on APP备案, item 8, asks for both, so neither may be taken out. Left:

- 公安联网备案 for the app within 30 days of its release. (The website's is done: 沪公网安备31010602010883号, in the footer of its
  three pages since 0.315.1.)
- Remove `CN_ONETAP_DIAG` (above). Keep mainland China unticked in the global Bluemoon's availability.
- Withdrawing the 同意 to anonymous counting needs an e-mail or deleting the app today; a switch in Me would be better (PIPL, Article 15).

## 轻伴's own setup (0.278.0)

Tengbo, 2026-12-20 (plan B: 轻伴's screens are reworked here if the team's redesign is late; setup first). Pictures of
every round: `/mnt/project-files/fasting-app/china/onboarding-redo/`. The whole story and what he turned down:
`docs/design-decisions.md`, "Setup and sign-in". In short:

- **Pages:** 开始, 为什么, 你的天空, 以前断过食吗, 每天想断多久, 几点, 再多了解你一点, 要我帮你挡住外卖吗 (0.281.0; iPhone with iOS 16 or
  newer, never after a health answer that means Care mode), and for 减重 生日, 体重, 目标, then the
  last page (`SetupAnswers.flow()`). No Import. Since 0.312.0 Bluemoon asks on the same pages, in English, with its
  Import as the last question and without the takeout page and 性别 (`newSetup` in `lib/core/edition.dart`; CLAUDE.md,
  "Setup is one question a page for Bluemoon and 轻伴"). A change to a shared page is seen in both apps: check both.
- **Words** (Tengbo, 2026-12-20: "我们的文字和话语可以更人性互动一点 … 方便问一下你的体重 … 你放心 我不会告诉别人
  只有你知我知"): setup speaks like a friend asking, in the first person (我 is 轻伴), not like a form: 方便问一下你的体重吗？
  / 放心，我不会告诉别人，只有你知我知。 Keep new lines in that voice: short, one thing each, never a promise the app does
  not keep ("不会告诉别人" holds because weight and birthday are never shown to anyone), and the safety and plan lines
  (Care mode, 进阶, under 12 hours) stay word for word. Chen reads them.
- **Centred by the ink** (`_cnMid`, `cnHang`): a full-width ？ or 。 fills a whole square and sits in its left, so a
  centred line that ends in one reads as pushed to the left ("这个你确定是居中吗？你和开 并在一起了"). Each centred line
  gets the empty part of its last mark added in front of it. Use `_cnMid` for a new centred line on these pages.
- **The compass of your sky** (`_CnCompass` in `setup_cn.dart`, `sunBearings` in `lib/core/sun.dart`; Tengbo, 2026-12-21:
- **No dark ring on the last page** (0.310.0; Tengbo, 2026-12-24: "最后月亮快结束的时候 会先有一圈黑色的外圈 然后再变白 …
  那个黑的能不能去掉", then "bluemoon也去掉"): the setup's moon has a small disc of night under it, so its unlit part
  has something dark behind it. On the last page a disc larger than the moon is a dark ring round it until the sky
  comes, so it ends two units inside the moon's edge, in both apps (`obFinNight` in `setup.dart`; half a unit still
  left a hairline). Since 0.310.1 it also draws in under the moon in a fifth of a second as the moon leaves the
  header (`obFinNightMs`): at the moon's own 950 ms it travelled down with the moon as a dark rim for half a second.
  Keep it inside the moon and quick (`expectNoRing` in `test/setup_test.dart`).
- **Back on a page with a ruler** (Tengbo, 2026-12-21: "在摆弄那个弧尺的时候 很容易就swipe right 到上一步"): on 多久, 几点, 体重 and 目标 (`cnRuled` in `setup_cn.dart`) the swipe back begins only at the left edge of the screen (`cnBackEdge`), as on iPhone; a slide that begins anywhere else belongs to the ruler or does nothing. A new page with a ruler joins `cnRuled`.
- **The birthday is a large reading too** (Tengbo, 2026-12-21: "其他的数据 居中放大 保持一致性"): `_cnDate`, the numbers at 56 pt with 年 月 日 small beside them, at the height of the hours, pale until the wheel has been turned, then the age under it. Every page that asks for a value shows it large in the middle, above its control.
  "那个日出日落的时间线 … 可以更加动态一点 比如这个compass 但是日出和日落 应该是E and W", picked "甲 罗盘，上南左东右西"):
  the location page shows a dial of ticks with 东 南 西 北 and one needle that carries the sun from the bearing where it
  rises in that city to the bearing where it sets, 日出 on the east side and 日落 on the west. The noon sun is on top: the
  south north of the equator (east on the left, the sun going left to right), the north south of it. It is a picture of
  the day and never turns with the phone; don't wire it to a sensor. No map on this page or anywhere in 轻伴 without
  Chen or a lawyer first: a dotted globe was drawn and left out because a map there may need review under China's map rules (not confirmed).
- **Layout** (`mobile/lib/screens/setup_cn.dart`, `_cnFrame`): Back and the moon in a 56 pt header, a centred title
  of 34 pt (30 on a phone under 700 pt high) on one line where its words allow ("这个应该写在一行里"; the two weight
  pages keep two, broken by hand; a long line shrinks, never breaks), one centred line under it, rows as
  outlined pills 24 pt from the sides (48 pt high, 64 with a second line), one ink button 240 by 54 in the middle and
  a 44 pt place under it that is kept when empty. The button is at the same height on every page; the test checks it
  on five screen sizes in four looks.
- **Rulers** (`mobile/lib/ui/ruler.dart`): `arcSlide` for how long and for the time, so the two arcs move the same way
  (0.286.0, Tengbo, 2026-12-21: "那个选择 断食多少小时滑动那个弧尺的动画 最好和几点不吃饭一样 保持一致性"): the mark stays
  at the top and the scale slides under it, an hour 9.6° apart on both. How long has ends and rests only on the open
  hours (a first-timer has 10 to 16, 18 and 20; the others are fine ticks with no number, passed over); the time has
  96 quarter hours and goes round. `arcRange` (the whole range with the mark moving, used until 0.285.0) is kept in
  the widget. The weight and the goal are `arcSlide` too since 0.321.0 (Tengbo, 2026-12-27: "所有需要用到尺子的都改成弧尺吧
  就是体重那两个 都改掉"), a 斤 or a 公斤 1.6° apart as on the scale of 日子, a longer tick every 5; the goal still ends at
  today's weight, which is 不设. `flat`, the straight scale, is Bluemoon's for a weight. Each step ticks and taps
  like a wheel; a screen reader gets a slider with its value; with Reduce Motion nothing glides.
- **Colours:** in 节后轻断季 the paper and ink, seal red only on the moon, the checks and the ruler's mark; every other
  day Today's evening sky with a black button (white at night). No red or yellow button anywhere in 轻伴's setup.
  Since 0.341.0 (Tengbo, 2026-12-29, of Alicja's newest version in Figma, section 487:2412: "你就按照她做的最新版来吧") a
  choice that is not picked has no fill, only its 1.25 pt ink outline (`_cnOff`), light and dark, and the evening sky by
  day has 20% white in it, `B1C3E0` to `F5C096` (`_cnDusk`), on every question; her copy leaves it off 每天断多久 and 准备好了,
  which we read as an oversight. Dark mode keeps its deep evening. 轻伴 alone: Bluemoon keeps its wash and its sky until he asks.
- **First page:** in the season 月与梅 whole, as wide as the page allows (`cnCutRadius`), turning and following a
  finger as before; every other day the sky with the waiting moon to drag.
- **月与梅 cut again:** the middle of the 窗花 (`CutArt.moonPlum`) is the round-5 drawing "甲": one connected sheet, a
  toothed crescent, old wood, larger blossoms, clouds on the border. Me's header in the season shows the same cut.
- Chen reads the new words (the page titles, the two lines under 第一次断食 and 以前断食过, 转一转滚轮, 断食到次日 …).

## 轻伴's Days (0.317.0)

Tengbo, 2026-12-26: "彻彻底底的大改日子这一页 … 一点也不热闹 一点不personal", and of three layouts: "我非常喜欢甲 … 我很喜欢 乙的这个就是选择这个日期 然后有这个大数字 在上面 … 两者结合一下". The story is in `docs/design-decisions.md` ("轻伴's Days, redone"); the rule and its limits are in CLAUDE.md ("轻伴's Days is tiles over a calendar of dots").

- **Where.** `lib/screens/days_cn.dart` is a part of `days.dart` and shares its state (`DaysState`: the month, the pager, the chosen day, the sheets for a fast and a cheat day). `build` goes to `_buildCn` when `newDays` is on (`lib/core/edition.dart`; 轻伴 only), and the calendar to `_calCn` in 节后轻断季 too since 0.324.0 (`_cnCal`; only with `DaysSeason.on` off does the season keep the old card with its lanterns under the new top).
- **On Today's sky (0.332.0).** Tengbo, 2026-12-28: "日子这个东西 看着有点花里胡哨 … 整体和今天的页面不是很搭 … 没有高级感了", and from real pages "丙二 累计直接站在天上". `DaysOnSky` in `days_cn.dart`: `lay` is the page's new parts (in 节后轻断季 too since 0.335.0), `at` the sky itself (not with Increase Contrast). `bands` is Today's own gradient (`SkyTheme.real`, top to horizon), a band moved only as far as the page's words need: Today chooses its ink for the middle of the screen, and this page has words from top to foot; at noon and at night nothing moves. `_OnSkyPalette` gives the page the sky's ink through a `PaletteScope`, so every part follows without knowing; `_cnCard` is Today's 浮白 card (`QbLift`, `QbLight.card`); `ink` the one colour of the pictures and dots. The palette goes by the sky and not by the phone: at night a light phone has the white words too, as on Today. The ground fades in 1.2 s when the sky changes, as Today's does, and `home.dart` keeps the tab bar in the sky's colours from Today to Days. The tiles are 燃脂时长, 平均时长 and 体重 (`TileGrid.wide`: 体重 is always as wide as the page, and 平均时长 too where there is no 燃脂时长); 这一周 is only there with `DaysOnSky.on = false`, which brings the page of 0.331 back with the colours below. Known: in the minutes in which the sky turns from light to dark some words are under 4.5 to 1 for a moment, as on Today; the red needle is weak at the very foot of a dark phone's day sky, and the weight stands beside it in ink. Since 0.333.1 断食次数 stands over the right one of the two tiles under it, as 累计断食 stands over the left one (Tengbo, the same evening, with it on his phone: "我们是不是可以把这个断时次数稍微往右移一点？是不是贴太近了？"); a total of four digits pushes it a little further, and where both no longer fit they shrink together, so the two numbers are always one size (`mobile/test/qingban_days_totals_test.dart`). In the calendar the ring of the chosen day reaches the edge of its box, so the 农历 line stands 3 points under it (`air` in `_gridCn`, 0.333.1); keep that room when a dot or the ring grows.
- **The top.** `_CnHello` (the greeting by the hour: 夜深了 before 5, 早上好 before 11, 中午好 before 13, 下午好 before 18, 晚上好; her name from Me when she gave one; her picture), `_CnSum` (累计断食 and 断食次数, large on the sky since 0.332.0; before, in a card with 「自 … 起」).
- **The tiles.** `_CnTiles` with `TileGrid` (`lib/ui/tile_grid.dart`): two columns; the open tile, and a tile with no neighbour in its row, is as wide as the page; places and widths move between the two arrangements in 460 ms, and the page scrolls so the open tile is above the tab bar. Which tiles there are: 这一周 and 平均时长 always; 燃脂时长 unless Care mode, or a plan of 12 hours or less with no flame behind it; 体重 only with a weight and never in Care mode. With Reduce Motion a tile opens at once.
- **The tiles' colours (0.318.0, until 0.331).** Tengbo, with 0.317.0 on his phone: "就是黑白两道，但是很难去区分 … 不要做的就是一个颜色放在一块", then "我们要不要试一下 用 那个天空的颜色变化", and picked "天色，拉开的这一版". `DaysSky` in `days_cn.dart`: `sky(id, dark)` is the tile's colour (这一周 `5BA4E4` midday overhead, 燃脂时长 `F7A85E` the golden hour's horizon, 平均时长 `5E4E8C` dusk's middle, on a dark card dawn's lighter `8E77A6`, 体重 `C26F76` dusk's horizon; all stops of `SkyTheme.real` in `lib/ui/sky.dart`), `ground` lays it on the card from `top` to `foot` (10% to 32%, on a dark card 16% to 40%), `hue` is the colour of the tile's own picture (a deeper blue `2F7FC8` and violet `6A5A9C` so they are seen on the wash at 3 to 1; the body's orange; the needle's seal red). `_SkyPalette` makes the small words 85% strong on a tile so they read at 4.5 to 1 on its foot. `DaysSky.at` is false in 节后轻断季 and with Increase Contrast, and the tiles are then as in 0.317. Known: fat burning's orange bars on their orange wash stand at about 2 to 1 (2.4 on white before); it is the app's one orange for fat burning and the numbers stand over the bars when the tile is open.
- **One tone, 雾色 (0.320.0, until 0.331).** Tengbo, of the black dots under four bright tiles: "日历上的这个圆圈圈好像是应该要自己的一个颜色 … 颜色不要太突出 … 一定要有高级感 … 不能杂不能乱", and from three whole pages picked "丙 雾色一套". `DaysSky.sky` is now the same four hues greyed and at one depth (雾蓝 `8DABC9`, 杏 `DDB38B`, 藕紫 `A398BF`, 豆沙 `CF9EAA`; dark `7391B0`, `B58A62`, `8C80AA`, `AC7D8B`), `hue` a grey blue and a grey violet for this week's dots and the average's bars (`4E7AA6`, `75689F`; dark `9DBBD8`, `B7ACD6`), the body's orange and the seal red as before. The calendar's dots take `DaysSky.dot` (`3F4D6C`, dark `5C6C90`), `dotOn` (white) and `dotSoft` (the pale ground of an early end) in `_gridCn` and `_legendCn`; `DayDot` has `plain` (the number of a day without a fast: the page's ink) and `over` (the upper part of an early day's number: white on a dark phone). With Increase Contrast and in the season nothing changes. The tests hold the four at one depth (lightness within .08), their saturation between .15 and .6, their hues 40 degrees apart, the dots' number at 4.5 to 1 and the dot at 3 to 1 on the page.
- **Bold names and the filled scale (0.319.0).** Tengbo, with 0.318.0 on his phone: "数据的名称有一点点的淡化 … 加成粗体", and of the weight tile "把那个 gap 给涂起来，这样子的话我们就知道大概是多少". The name of each number is 14 points, semibold, full ink (the tiles and the two totals; the season and Increase Contrast too). The tile's small dial carries a band of ink from the ring of her start to the needle (`ScaleDial.passed`, `band`): either side, to the dial's edge when the start is further, nothing when she has not moved; a picture and never a number.
- **The hills (0.323.0, their height 0.323.1).** Tengbo: "平均时长和燃脂时长都是bar chart … 其中一个要换成别的chart"; 0.322.0 had a ring that closed at her goal, and the same afternoon he asked "我觉得要不换成暖丘吧" and picked "上次那版暖丘". `burnShares` (`lib/core/days.dart`) gives the seven heights, 0 to 1, by the day's hours of fat burning (`WeekDay.burn`, never past her goal): the most of the week is the full height, but at least what the smallest of its days would have at its own goal (`WeekDay.span`), so a Monday with one early end is part of a hill; never under 6%, so a short one is still seen beside a very long one. In 0.323.0 a hill was as high as the fast came towards its goal, so 4, 6 and 8 hours stood equally high under different numbers; Tengbo saw it on his phone within the hour ("为什么这几个都看着是一样高低"). `BurnHills` (`lib/screens/days_cn.dart`) draws the week with it, Monday first: `mini` on the tile's face in the same 34 points as the average's bars, and 150 points high when the tile is open, with the hours over each hill (without 「.0」) and the day under it, today bold. A hill reaches the middle of the days beside it, so the hills lie over each other and the first and the last one stand a little in the tile's margin (`_FootClip` lets them); the orange fades from 92% at the top to 16% at the foot (100% to 45% with Increase Contrast). In the season they are the same orange on the white tile. On a plan that does not change, days that reached the goal are still equally high.
- **The sums.** `burnHours`, `burnTotal`, `weekOf`, `weeksBack` in `lib/core/days.dart`. Fat burning is the same sum as "For 8 h of this fast" in 上次断食: from the 12th hour to the end, no further than the goal.
- **The scale.** `ScaleDial` (`lib/ui/scale_dial.dart`): a tick is 0.1 公斤 or 0.2 斤; `needleAt` is the swing (since 0.335.1 1.6 s, from the left, over to about 11 degrees on the right, back to about 2 on the left, at rest; it was 1.9 s and three turns and a quarter). `Store.logWeight` keeps one entry a day in `body['log']` (400 at most) and makes it the weight of About you; `Store.weights` is the list (the start, the entries, About you's when newer). The entry uses `Ruler` with `RulerShape.arcSlide` in tenths.
- **The calendar.** `_calCn` (the large day, the month in `QingbanSong`, the day's 农历 with a festival or 节气 in seal red, the arrows over the last two columns), `_gridCn` with `DayDot`, `_legendCn`, `_dayCn` (the hours, an ink check only for a goal reached, the times, how it felt, the stages inside the plan with their clock times, warm from 脂肪燃烧加快; 补记断食 and 使用弹性日 on a day without a fast; since 0.321.1 today with a fast running says 「正在断食，结束后会自动记下来。」 and has neither, in Bluemoon too, and today with none running says 「今天还没有断食记录」).
- **In 节后轻断季, on the season's paper (0.335.0).** Tengbo, 2026-12-29: "对了 那我们的节后轻断季 日子也要改了吧". The season's page had stayed the one of 0.324 while the everyday one moved onto Today's sky: it still had 这一周, which he had taken out ("可以不要"), the totals shut in a card, a red line round every card, and a warm brown night by the phone's setting beside a Today whose night is near black and goes by the sky. Two ways on real pages, both the everyday layout on the season's Today: "甲" the month on the paper, "乙" the month still the 黄历 card with its red head. He picked "甲 月历直接在纸上". `DaysOnSky.lay` and `at` now hold in the season too (`DaysSeason.sky`), `_OnSkyPalette.season` is true when the sky is the paper (`SkyTheme.paperDay`, `paperNight`), and `_CnInk.season` then gives Song, the red day, 墨 for the pictures and the lanterns. The sheets for a fast (`fastSheet(days:)`) and the month picker go by the page's light or dark. With Increase Contrast `_SeasonPalette` has the same layout on a plain paper, by the phone's light or dark. Tests: the group "节后轻断季 stands on the season's paper as every day does" in `test/qingban_days_test.dart` (day and night, each on a light and a dark phone; every word on every band of the paper; five phones). Pages: https://claude.ai/artifact/SM6coMoAvtDb6T5QypHK8a. Not seen on a phone yet. The next point is the page before it, behind `DaysSeason.sky = false`.
- **In 节后轻断季 as a 黄历 (0.324.0 to 0.334).** Tengbo, 2026-12-27: "我觉得现在这个日子设计的不错说实话 那我们现在要 把这个设计成节后轻断季的模版和颜色和模式"; of three ways on real pages ("甲 素纸": the 雾色 page on paper; "乙 金月": gold moons for the days with a fast and no lanterns; "丙 黄历"): "我更倾向于丙 因为丙更有节日的感觉 不过 我觉得在日历上 二月下面 就直接写2027就好 不用再写别的了 不然太多了"; and for the night: "暖墨色". `DaysSeason` (the switch `on`, `at(store, now)`, the 墨 dots `dot`/`dotOn`/`dotSoft`, the cards' seal line `hair`). `build` puts a `PaletteScope` with `_SeasonPalette` (the paper FBF6EC, a white card, ink 2A221C; at night `SpringColors.nightPaper`, card 302A22, `nightInk`) round `_buildCn`, so every part of the page follows by itself; `_CnInk.season` is true under it, and `_CnInk.word` is the red for small words (`SpringColors.nightWord` at night, where `nightSeal` reads only 3.9 to 1 on the card). The numbers (the totals, the tiles, the large day) and the month are `QingbanSong`; its cut got '.' and ',' for 62.5 and 1,234 (`tool/cn_fonts.sh`, `test/qingban_song_test.dart`; every older glyph is unchanged). The greeting's small line is 「节后轻断 · 第 N 天」 (`springDay`) before the 农历 day. `_calCn` builds the month as the card `springCal`: `SpringMonthHead` with the arrows and `calTitle` over `calYear` (the year alone), the large day in seal red, the grid 6 points inside the card, `springLine` only when `_springMonth`, the legend; a day of the season is a `LanternCell` (`SpringDays(paper: true)` for the ink night's greys; `scale` and `lunarTop` make it as large as a dot with the 农历 line where a dot has it), any other day a `DayDot` in 墨. The month picker takes the same palette through `showFloat(palette:)`. On a phone 350 points wide or less the card stands 8 points from the sides, and the week tile's seven dots shrink to fit (they overflowed by 5 points at 320 before, in every season). Tests: the group "节后轻断季 is a 黄历" in `test/qingban_days_test.dart` and `test/season_days_test.dart`. Not seen on a phone yet; the other sheets opened from Days (a fast's times, 补记断食) still wear the phone's own look. **At night since 0.324.1** the dots are the day's the other way round: soft cream `DCCFB8` with 墨 numbers (`2A221C`), 9.2 to 1 on the card where the grey brown `6B5F52` of 0.324.0 stood at 2.3 (by day 墨 on white is 12.8), an early end the same cream from below on a ground of a fifth of it; and the lanterns that are not lit have lighter caps, lines and numbers (`SpringDays`, `_warm`). Tengbo: "不突出了一下子", picked "1 米白圆点".
- **Before the first fast (0.325.0, one card since 0.326.0).** Tengbo, 2026-12-27, after a friend's first minutes with the app: "这个app对她来说 就是空的 … 她有点无从下手 … 尤其是在日子上 … 不要给人感觉就是 哦没了". 0.325.0 was his first pick, "丙 两样都要" (her plan as a line of time, `_firstPath`, over three rows); with it built: "太多了 太杂了 … 我觉得还是做乙吧 就是任务 … 多加一个 … 创建账号 然后登入 这样就可以备份你的断食", so 0.326.0 is the rows alone. `DaysFirst` in `days_cn.dart`; `_firstCn` stands where `_firstUse` (the made-up week) stood while `finished(s.fasts)` is empty and is `_firstLook` alone: the title, one line under it (without 「不用等断食」 once a fast runs), the rows that apply, and 开始断食 (`widget.onGoToday`) while no fast runs. The rows: `orb` (`widget.onGoToday` then `Store.showOrb`, which Today sets and answers 260 ms later with the orb's own `open`), `sky` (only while `QbSky.show` of Today's sky is over a half), `widget` (`DaysFirst.widgets`, an iPhone; `_widgetHow` with `DaysFirst.widgetSteps(HomeWidgets.iosMajor())`: Apple moved "添加小组件" behind 编辑 in iOS 18, before it was a "+"), `body` (not in Care mode; `cnStagesAhead(at: the first stage, start:, goalH:, fromNow:)` in `body_cn.dart`, the start today at `Store.usualStart` or now to the minute: `CnNowSheet.ahead`, `cnStageAhead` for the page's own line, `FuelPainter` with `nowH` under 0 draws no mark for now; `nowSheet` once a fast runs), `friends` (`Store.goTab(2)`), `account` (only with `CloudCfg.ready` and signed out: `frSignInSheet(save: true)`, in 轻伴 the phone sheet with the save card's lede). The rows' small grounds take the page's four 雾色 hues in turn, ink on the season's paper and with Increase Contrast. Four Phosphor icons came with it (`Ph.star`, `Ph.squaresFour`, `Ph.path`, `Ph.cloudUp`).
- **Words** are drafts until Chen has read them: 「可以先逛逛」, 「这些现在就能看，不用等断食。」, the six rows with their small lines (「登录，备份你的断食」 · 「换手机也带得走」 among them), 「断食时的身体」, 「19:00 开始的话，大约次日 07:00 到这一段」, 「一开始就是这一段」, the widget sheet (「不打开轻伴，在桌面上也能看到月亮。」 and its steps, 「知道了」); the greetings, 「和轻伴的第 N 天」, the three notes under the tiles, 「记下今天的」, 「想记的时候再记，不用每天。只有你自己看得到。」, 「这一天没有断食」, 「今天还没有断食记录」, 「正在断食，结束后会自动记下来。」.
- **Not proven without a phone:** how the needle and the opening feel under a finger. Seen only in a browser build.

## 轻伴's icons: Phosphor (0.279.0)

Tengbo, 2026-12-21: "我们需要 好好的设计一下 每个的icon 我觉得现在的icon 还不够严谨和代表性 … 好好audit一下icon 找最全面的素材去放在这个app上". He picked "甲 Phosphor" from four sets (Phosphor, Lucide, Tabler, Remix, counted and shown side by side), then "就按这张图换" on a picture of every icon, now and after. Bluemoon keeps its own drawings.

- **Where they live:** `mobile/lib/ui/ph.dart`, written by `mobile/tool/ph_icons.mjs` from `@phosphor-icons/core` 2.1.1 (MIT; `assets/licenses/phosphor.txt` is registered with the app's licences in `main.dart`). Never edit the Dart file by hand: add a line to the tool's list and run it. Each constant is `@regular;bold` or `@regular;bold;fill`, and `LineIcon` reads it.
- **One icon for one meaning.** A new row or choice gets its own icon from the set; never reuse one that already stands for something else, and never hand-draw one where Phosphor has the object. `ph_icons_test` checks that no two names share a drawing and that no two rows of 我的 share an icon.
- **Weights:** regular from 20 points, bold below (the 18 point tiles, the small signs on Today's line), filled for the chosen tab, the place arrow, 旅行中 and 休养中. `LineIcon` picks by its size; a call site never names a weight.
- **Ours, on Phosphor's grid** (256 box, a 16 line, 24 in bold): the bathroom scale of 年后减重 (Phosphor's `scales` is the balance of justice) and the pill of 灵动岛. They are steps in the tool (`~w path` strokes).
- **Shared screens** take `Ph.cn(Ph.x, old)`: Phosphor's in 轻伴, the old drawing in Bluemoon. 轻伴's own pages (`setup_cn.dart`) name `Ph.x` directly.
- **The tab bar:** the bars Flutter draws use the constants; Apple's bar on iOS 26 gets `img:Ph…` template pictures (`ios/Runner/Assets.xcassets/Ph*.imageset`, drawn by `mobile/tool/ph_tab_icons.mjs` from the same drawings; run it after changing a tab's icon). In 节后轻断季 the bar wears 吉祥四物 as before.
- **Kept as they are:** Today's real Moon and Sun, the coloured flame, 吉祥四物, the brand marks, and the smallest marks of controls (tick, cross, chevrons: the same shapes in Phosphor, with line weights tuned per control).
- **What stands for what** is in the tool's list (the meaning is written beside each name). The seventeen meanings that changed their picture: 把作息调回来 bed, 戒掉夜宵和零食 cookie, 每天感觉更好 smiley, 这是第一次 footprints, 以前断过 seal-check, 弹性日 calendar-star, 断食时挡外卖 moped, 3D 月亮和太阳 sphere, 外观 palette (Tengbo, 2026-12-21, after seeing the first build: "3D月亮和太阳的icon还需要再换一下 不太合理 外观的那个也不太好", picked "甲 球体" and "甲 调色板" from pictures; the first build had a cube and a half-filled circle), 健康 heartbeat, 休息一下 armchair, 健康回答 clipboard-text, 位置 map-pin, 关于你 person, 邀请朋友 user-plus, 用邀请码加入 key, 从相册选择 images.
- **The stages of the body** (0.310.0; Tengbo, 2026-12-24, 19 hours into a 20-hour fast, with two flames round the moon: "当身体在用新燃料的时侯 这个图标是一样的 我觉得要换 要和燃脂区分开"): 燃脂, 新燃料 and 长时间断食 all pointed at the fire, against the rule above. From three ways on real pages he picked "甲 闪电": 消化 fork-knife, 平稳 waves, 用糖 hexagon, 燃脂 fire, 新燃料 lightning, 长时间断食 hourglass (`phStageSigns` in `mobile/lib/ui/body_signs.dart`), round Today's moon and in the row at the top of 身体此刻. Not picked: circles-three (the ketones; true but not read without its explanation) and sparkle (the sign of AI in many apps; 轻伴 has none). The orange flame beside the stage's name is the one that lights at 12 hours, not a stage's sign, and stays. Bluemoon's stages have the same six signs since 0.314.0, with its page per stage (`newStages`; `docs/design-decisions.md`, "Your body now").
- Tests: `test/ph_icons_test.dart`. Not yet seen on a phone when this was written: Apple's tab bar with the new pictures, and the two new signs.

## 性别 on the health step (0.276.0)

Tengbo, 2026-12-20, picked "甲 放在健康那一步" (`/mnt/project-files/fasting-app/china/gender/gender-options.png`): setup's
health step asks 性别 (女 / 男; 不想说 was a third choice until he took it out the same day, "去掉不想说", 0.278.0: not
answering is leaving both empty, the label says 可不选, and a second tap on the picked one empties it) above the health
answers, titled 再多了解你一点, and Me › 健康回答 can change it.
It exists for the period row: `Store.periodOk` is false only for 男 (and in Bluemoon). 男 also takes 怀孕或哺乳期 away.
Kept on the phone (`Store.sex`, `qingban:sex`), never in the backup, forgotten on erase. Chen reads the words. Tests:
`mobile/test/qingban_sex_test.dart`.

## The agreement on the first welcome (0.271.0)

Tengbo, 2026-12-15, picked "甲 第一次打开时弹窗" (`/mnt/project-files/fasting-app/china/sign-in-optional/privacy-consent-options.png`):
once 轻伴 opened without an account, the tick on the phone sign-in could no longer be the only agreement to the Terms and
the Privacy Policy, and stores and MIIT's checks look for it on the first start. The first welcome on a phone (轻伴 with
its server, signed out, never asked) shows one card over the dimmed welcome (`mobile/lib/screens/cn_consent.dart`):
欢迎使用轻伴, one short paragraph (records stay on the phone, signing in only for Friends and the backup, anonymous counts
of use and crashes), the two links, 同意并继续 and 不同意. The answer is kept on the phone (`Store.consent`,
`qingban:consent`), never in the backup, and the card never comes back either way. 同意 starts the anonymous counting
(`Stats.agreed`); 不同意 lets the person use 轻伴 all the same (its basic function needs no personal information) and
nothing is counted. The phone sign-in keeps its own tick. Chen reads the words. Tests: `mobile/test/china_edition_test.dart`.


## 断食时挡外卖, the takeout shield (0.275.0, with 15 minutes a week since 0.280.0)

Tengbo, 2026-12-20, after the study of 柠檬轻断食 and 怪兽轻断食 (怪兽 ships a 外卖锁 with a squat unlock): free, no limit on how many apps, shielded for the whole fast, and to open one she ends the fast. The paid part (her own time windows, presets like 宵夜断食 22:00 to 07:00) waits for the membership ("把会员的那部分先去掉 后面再加"). There was no pass at all until 0.280.0 (below).

- **How it works.** Apple's Screen Time interface, individual authorization (iOS 16+). `ios/Runner/TakeoutShield.swift` keeps the switch and Apple's opaque pick in UserDefaults and shields with a named `ManagedSettingsStore` ("takeout"). It follows the fast from the widgets' snapshot (`HomeWidgetsBridge` "state", and the widget's own Start and End), so every way a fast starts or ends reaches it: shielded while the snapshot has `start` and no `care` or `ram`, cleared otherwise.
- **The page.** The extension `ios/TakeoutShield` (ShieldConfiguration) draws it in 甲 · 月白 (0.277.0, Tengbo: "直接用我们的logo … 前往轻伴 … 高大上一点"): solid cream #F2F1EA, the logo (`ShieldLogo`), 断食中, then "还剩 4 小时 12 分 · 18:42 结束" over "结束断食后，就能打开" (past the goal "达成于 18:42"). The goal time comes from the App Group `group.app.bluemoon.fasting.cn` (`TakeoutShield.share`; the keychain was not readable there on a phone). Apple fixes the layout.
- **The buttons.** The extension `ios/TakeoutShieldAction` (ShieldActionDelegate). Apple lets a button only close the app or wait, never open another app, so 前往轻伴 closes it and posts one local notification "点这里回到轻伴。" (id `qingban.takeout.back`, replaces itself; until 0.280.0 it added "想吃就先结束这次断食", which is no longer the only way) that opens 轻伴, where a tap on it brings the question about her minutes; 我再等等 (Tengbo: "下面的改成我再等等") only closes. Neither lifts the shield.
- **Only 轻伴.** The project always has the targets, but only `apply_brand --edition cn` (`"shield": true`) embeds the three extensions in Runner and adds `com.apple.developer.family-controls` and the App Group to Runner.entitlements; `takeout_shield_test` checks the committed project stays clean. The App IDs `app.bluemoon.fasting.cn`, `app.bluemoon.fasting.cn.TakeoutShield`, `app.bluemoon.fasting.cn.TakeoutShieldAction` and `app.bluemoon.fasting.cn.TakeoutMonitor` need Family Controls (Development and Distribution) ticked in Certificates, Identifiers & Profiles, and all but the Action one the App Group `group.app.bluemoon.fasting.cn` (on a new App ID the App Groups "Configure" button appears only after the ID is registered; Tengbo made the Monitor one on 2026-12-21).
- **Privacy.** The app sees only a count of what she picked, never names, and nothing about use. Nothing leaves the phone.
- **Let go at the goal (0.282.0).** Tengbo, 2026-12-21: "只要是用户到了goal reached的时间了 那么app的限制就应该要解除掉 而不是彻底等用户自己结束". Until then a fast that ran past its goal stayed shielded until she ended it, which pushed her to end or to keep going hungry. Now `TakeoutShield.follow` treats a fast at or past its goal as not shielded, and for 轻伴 closed it sets two more DeviceActivity schedules, `qingban.takeout.goal` and `goal2`, that begin at the goal's minute (with the day in their date, since a goal can be more than a day away); `ios/TakeoutMonitor` then clears the store, and from then on never shields again for that fast. While 轻伴 is open, Dart asks the phone's status at that minute, which does the same. The fast, the moon and the timer are untouched. A pass that is open at the goal ends there and the minutes after it come back; nothing can be asked for past the goal (`TakeoutShield.reached`). Me's sheet then shows 已到目标 · 外卖 App 已经放开 in place of the minutes. The words say 到目标就放开 (the sheet, the setup page) and on the shield page 到了目标，就会放开. Not seen on a phone when written: Apple's timer firing at the goal with 轻伴 closed.
- **Asked once in setup (0.281.0).** Tengbo, 2026-12-21: "我在想要不要设置 让他们选择要不要打开就是外卖锁这个东西 在onboarding里". Three ways were drawn over real screenshots (its own page; a switch on the last page; not in setup) and he picked "甲 单独问一页", then asked "后面需要跳转页面吗 还是说 可以直接在这个页面 弹窗一个几乎全屏的页面来进行后续的操作？": nothing navigates. The page 要我帮你挡住外卖吗？ (`case 'takeout'` in `setup_cn.dart`) comes after the health answers, so someone in Care mode never sees it, and only where the phone can shield (`TakeoutShield.i.ready`: 轻伴 on iPhone, iOS 16+). Two rows, 好，帮我挡住 · 下一步选要挡的 App and 先不用 · 以后可以在「我的」里打开; 先不用 is where it starts, so 继续 alone asks the phone nothing. With 好, 继续 runs `TakeoutShield.setOn(true)`: Apple's own permission alert, then Apple's list as a sheet over the page; the line above the button says 正在请求屏幕使用时间权限… meanwhile (the alert can take ten seconds to come) and the button waits. Then the next page, whatever she did: a no, or an empty list, leaves the shield off and nothing asks again. If she later gives a health answer that means Care mode, 打开轻伴 turns the shield off. 先不用 has its own icon (Phosphor's `hand-waving`). `mobile/test/qingban_setup_takeout_test.dart`.
- **15 minutes a week (0.280.0).** Testers wrote that ending the fast to open a takeout app was too harsh (Tengbo, 2026-12-21: "I get quite some messages about this free version ... which is too harsh"). A pass on every fast was turned down ("that will completely break the purpose of this feature"), and so were "one pass, the next 7 days later", "two a month" and "one per five finished fasts", for his own idea: "max 15 mins in total when you actually need to use those apps within that week ... day 1 you use 3 mins then you still have 12 mins left". He saw six screens (`takeout-shield/pass/takeout-pass-15-minutes-a-week.png`) and picked "Build it as drawn".
  - **The rules** are `mobile/lib/core/takeout_pass.dart`, pure and tested on fixed days (`takeout_pass_test.dart`): 15 minutes a week (`passWeekMin`, one number), the question offers 10 minutes or all that is left (one choice at 10 or fewer), never two passes at once, 现在挡上 or the fast's end gives the whole minutes not used back (a started minute is used), the week is its Monday by the phone's time, nothing carries over, and a pass opened on Sunday night runs on into Monday and counts in the week it was taken. The state (`week`, `used`, `from`, `until`) is one SharedPreferences item, `qingban:takeoutPass`: on this phone only, never in the backup.
  - **By the clock, not by use.** Apple's usage meter (a DeviceActivity event threshold) was reported firing at once on iOS 26.2 (developer forum thread 811305; not seen fixed when this was built), and counting by the clock also keeps the promise that the app learns nothing about what she does in the apps.
  - **Asking.** 要我放开一会儿吗？ (`TakeoutPassSheet`) opens only after her own tap: on the shield's notification (前往轻伴; `TakeoutShieldBridge` hears the tap and tells Dart "want", or the next "status" carries it when 轻伴 was closed), which brings Today and the question over it, or from the row 这周还能放开 in Me › 断食时挡外卖. It is never opened by the app itself (no popups on Today), and not at all without a running, shielded fast, in Care mode, for a Ramadan fast, or with no minutes left. 还是算了 takes nothing. While the apps are open the row reads 外卖 App 开着 · 还剩 N 分钟 with 现在挡上.
  - **On the phone.** Dart tells `TakeoutShield.setPass` when the pass ends; until then `follow` leaves the store clear although a fast runs. A shield action cannot lift a shield reliably (forum thread 807934: it worked in debug and not on TestFlight), which is why the minutes are asked for in 轻伴 and not on the shield page. Putting the shield back with 轻伴 closed is the third extension, `ios/TakeoutMonitor` (a DeviceActivityMonitor): a schedule must last at least 15 minutes, so the app sets one that begins at the pass's last minute and the extension shields again as it begins (and a second one a minute later, and again at their ends, in case a call is missed; forum thread 783153). It reads the App Group only: `fasting`, `passUntil`, `pick` (a copy of Apple's opaque selection). It never opens anything. 轻伴 itself does the same whenever it is opened or hears of the fast. The shield page reads `passLeft` and `passWeek` from the same group for its line (真有需要，这周还能放开 N 分钟, or 这周的 15 分钟用完了，周一再有 over 结束断食后，就能打开).
  - **The warning** is one local notification two minutes before the end (还有 2 分钟，到点我再帮你挡上。), only when the pass is longer than that, removed when the shield goes back early. Like every notification it does not pop up while 轻伴 is open.
  - **Not proven without a phone:** that Apple's timer wakes the extension on time with 轻伴 closed, the tap route from the notification, and the shared named store. Try all three on TestFlight before calling it done.
  - **Words** are drafts until Chen has read them.
- **App Review.** Apple's terms for the entitlement speak of parental controls and personal device management; a self-chosen block during one's own fast is personal device management, and 怪兽 ships the same. If review objects, the row comes out and nothing else changes.
