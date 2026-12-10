# Sounds: the set "Light" (光), with Tengbo's picks for start, goal, reminders and cheers

**Since 0.171.0 (Tengbo, 2026-12-07 17:54 Oslo: "提醒的话 我想选A 开始断食 我选A 结束断食 我选B", then for the reminder "I will do B actually", exported as lossless WAV, "basically the highest quality"):** three moments have new sounds, picked from a listening page (https://claude.ai/artifact/MvAZojj8hGoLHwnWdrc2Vu) that Tengbo described in their own words:

- **Start fast:** a warm felt marimba plays three notes falling (E, D, A) over a deep singing bowl that blooms underneath, with a faint breath of air (about 3 s, like sunset). `mobile/tool/sounds/synth11.py`, option A.
- **Goal reached, and the end of a fast that reached it:** a clean piano and a soft celesta rise a fifth together (D to A), with small bell sparkles on top (about 2.5 s, like sunrise). This is also the Goal reached notification. `synth12.py`, option B.
- **Reminders (the long fast check-in, notes about a break, Time to start):** a felt mallet on a warm ceramic bowl (A), one gentle tone, with a tiny clear water drop after it (about 1.1 s). `synth13.py`, option B (Tengbo first said A, then at 17:59: "for the notification sound I will do B").
- **A cheer reaches you (in the app when its star lands, and the cheer notification):** a felt mallet bell rises a major third (D, then F sharp), with a faint warm hum swelling under it and a delicate glass shimmer on top (about 1.6 s). `synth14.py`, option B (Tengbo: "好友的加油我选B"). It is the one sound with a third: a cheer is the friendliest moment, and it is a friend's, not your own fast's.
- **Ending a fast before its goal (since 0.175.0):** a soft felt upright piano lets two notes settle, E down to D (the ninth coming home to the root), over a muted marimba holding D and A, in a small warm room (about 2 s, softer than the goal). `synth15.py`, option A (Tengbo, 2026-12-07 22:31 Oslo: "我觉得A挺好的 就选A吧"). Kind and calm, never a fail sound; clearer on a phone speaker than the first set's, which was very faint there.
- **Ending a fast past its plan:** no sound of its own. It ends on the goal sound, like any finished fast (Tengbo picked "和目标音一样", 2026-12-07): going longer earns nothing bigger, because the app rewards consistency, never longer fasts. Two "overtime" sketches were made and set aside (`/mnt/project-files/fasting-app/sound/beyond-plan-new/`); do not add one without asking.

Start, goal, reminder and the early end stay inside the motif's notes (D, A, E, no third). Sending a cheer and the wheel tick are still the first set's. All app sounds are lossless WAV; the picks are 24-bit, 48 kHz stereo (phones play at 48 kHz, so a higher rate would only be resampled), made with `render_hq.py 48000 <out>`.


Bluemoon and 轻伴 share one set of sounds, "Light". Tengbo picked it on 2026-12-07 after three rounds of sketches ("我觉得非常好 … 咱们就用这个"), and asked for it to go into the app straight away, made in code, with no sound designer. Listening page: https://claude.ai/artifact/AajobSzr383csfh2rCRHRK

## The idea

- **One material:** soft-struck glass. Each tone is a pair of close partials that beat slowly, so it shimmers like light, with a breath of filtered air around it.
- **One motif:** D, A, E (root, fifth, ninth). It has no third, so it is open: neither happy nor sad, never a "fail" sound.
- **Three registers, by whose moment it is:**
  - **Low** is your own fast: Start, an early end, the check-in, Time to start.
  - **Middle** is the goal, and only the goal. It is the one peak.
  - **High** is your friends: a cheer is a star.
- Short (under 2.3 s), with the energy between 500 Hz and 4 kHz so a phone speaker plays them clearly.
- Original: made from numbers with numpy (`mobile/tool/sounds/`), no samples, no AI, no song. Earlier ideas borrowed the feel of the 1950s "Blue Moon" or of 《稻香》; nothing of either song's melody is in the set.

## Which moment gets which sound

| Moment | File | Where |
| --- | --- | --- |
| Start fast | `start.wav` | Today, `beginFast` |
| Holding the end button | none: the hold is silent, its buzz and the growing glass are enough (Tengbo, 2026-12-07: "我觉得我们可以取消 长按结束音了") | Today, `_holdBegin` / `_holdEnd` |
| A finished fast ends (goal reached) | `goal.wav`, the same as the goal moment ("长按结束之后直接就用目标达成音") | Today, `endFast` |
| A fast ends before the goal | `end_early.wav` (felt piano settling E to D, gentler, never a fail sound) | Today, `endFast` |
| A fast ends past its plan | `goal.wav`, the same as any finished fast, never a bigger sound | Today, `endFast` |
| Goal reached while Today is open | `goal.wav` | Today, the goal moment |
| You send a cheer | `cheer_send.wav` (with the star's flight) | Friends, `friends_cheer.dart` |
| A cheer reaches you | `cheer_get.wav` (when its star lands) | Friends, `friends_cheer.dart` |
| A wheel turns one step | `tick.wav` (round 1's tick C, which Tengbo liked) | every `KeptPicker` wheel |

Notifications use the same sounds, played by the system: Goal reached `bm_goal2` (the goal sound), the check-in and the notes about a break `bm_checkin2` and Time to start `bm_start2` (both the reminder), a cheer `bm_cheer2`. The `2` names are new in 0.171.0: iPhone finds a notification's sound by its file name, and Android keeps a channel's sound for good.

## Rules

- A sound always lands with its haptic and never stands alone as a nudge.
- **No sound past the goal, and none for the flame** (it stays silent, like a stage sign). Nothing plays for anything a person did not do or receive.
- **No night rule for the in-app sounds** (0.202.0). 0.195.0 made the old 22:00 to 07:00 quiet time a Me switch, "Quiet at night"; Tengbo then took it out altogether (2026-12-11: "I dont know if having this quite time between 22 - 7 AM makes sense, and I will confuse users as well, let's remove it"). The app's sounds play at any hour; only Me > Sounds and the phone's silent mode stop them. An old saved `prefs.quietNight` is dropped on the next save. Don't bring a night rule back. The phone-made notifications keep their own quiet hours (`Notify.quietAt`: Goal reached comes without sound and the check-in waits for 07:00), which are about waking people, not about the app's sounds.
- **The phone's own volume and silent mode win:** on iPhone the sounds are system sounds (Audio Services, since 0.175.2), played at the Ringer and Alerts volume like the notifications and the keyboard clicks, never the media volume; the ring/silent switch mutes them and music keeps playing; on Android they are interface sounds (`USAGE_ASSISTANCE_SONIFICATION`) and are skipped in silent and vibrate modes. The haptics are different and keep working on silent (`docs/haptics.md`).
- **Me > Sounds** turns off the sounds inside the app. Notification sounds are the system's to switch off (Settings, or Me > Notifications per kind).
- Any new sound joins this set (same material and motif, the register of whose moment it is) and this table.

## How loud each one is (0.175.2)

Tengbo, 2026-12-08: the cheer button "is so loud, it almost sounds like it's a bug … make sure they are completely balanced based on the phone ringtone setup". A phone speaker plays little below about 450 Hz, so the low start and early end came out soft while the cheer's glass came out in full: through a phone, sending a cheer was about 8 dB louder than starting a fast. `mobile/tool/sounds/balance.py` measures each sound's loudest 400 ms, K-weighted, through a phone-speaker model and full range (blended 2:1), and gives each one plain gain to meet its target, never an EQ, so the picks sound as picked. The order, loudest first: the goal (the one peak, -13.5); the start, the reminders and a cheer you receive (-15.5 to -16); the gentle early end (-17); a cheer you send, which you tap often (-19.5). The tick is left alone. Run `python3 balance.py apply mobile/assets/sounds` after any re-render, then copy the notification ones to `res/raw/bm_*2.wav`; a new sound gets a target in `TARGET`.

## How it is built

- `mobile/lib/native/sounds.dart`: `Sounds.play(name)` / `Sounds.stop(name)` over the channel `app.fasting/sounds`; checks the Me switch and quiet hours, and holds the wheel tick to one per 45 ms. Tests: `mobile/test/sounds_test.dart`.
- iPhone: `SoundPlayer` in `mobile/ios/Runner/AppDelegate.swift` (system sounds, `AudioServicesPlaySystemSound`, made once at launch; they cannot be stopped, and nothing stops one). It copies the notification versions into `Library/Sounds/bm_*.wav`, where the system finds them for local notifications and for the cheer push, and replaces a copy whenever its content changes.
- Android: `Sounds.kt` (SoundPool). It copies the in-app sounds out of the APK once per app version (`cacheDir/sounds/<version code>`), so an update that changes a sound is heard at once. The notification versions are `res/raw/bm_goal2.wav`, `bm_checkin2.wav`, `bm_start2.wav` and `bm_cheer2.wav` (24-bit WAV, kept through resource shrinking by `res/raw/keep.xml`).
- Android fixes a notification channel's sound when the channel is first made, so a changed sound needs a new channel: since 0.171.0 they are `fast_goal2`, `fast_start2`, `fast_notes2`, plus `fast_quiet` (no sound, quiet hours). The older `fast`, `fast_goal`, `fast_start` and `fast_notes` channels are deleted on start, so switches set on them in the phone's settings start fresh. Cheers use `cheers2` (since 0.171.0); phones keep the older `cheers` and `cheers_light` for pushes sent before the function names `cheers2`.
- The cheer push (`supabase/functions/cheer-push`) names `cheers2` and `bm_cheer2.wav`. An app older than 0.171.0 does not have them and plays its default sound instead. The function must be deployed for the new cheer sound to be heard (Tengbo's go-ahead); until then it names `cheers_light` and `bm_cheer.wav`, which a phone that had 0.165.0 still has.

## Rebuilding the files

The three picks of 0.171.0: from `mobile/tool/sounds/`, `python3 render_hq.py 48000 out` writes `start.wav`, `goal.wav`, `reminder.wav`, `cheer.wav` and `end_early.wav` (24-bit; it runs `synth11.py` to `synth15.py` on the engine `synth2.py`). Copy `start` and `goal` to `mobile/assets/sounds/`, `reminder` to `checkin.wav` and `time_to_start.wav` there, `cheer` to `cheer_get.wav`, `end_early` as it is (in the app only, it has no notification), and to `res/raw/` as `bm_goal2.wav`, `bm_checkin2.wav`, `bm_start2.wav` and `bm_cheer2.wav`. A changed notification sound needs a new file name and channel id again.

The first set: `mobile/tool/sounds/`: `synth4.py` makes the set (it reads the shared engine `synth2.py` beside it, run it from that folder) and `final.py <in> <out>` masters them (60 Hz high-pass, tail cut at -55 dB, 16-bit with dither, 48 kHz stereo). Copy the masters to `mobile/assets/sounds/` (since 0.167.0 without `hold` and `end`, which the generator still makes but the app no longer plays), and make the notification versions with `ffmpeg -i goal.wav -c:a libvorbis -q:a 6 res/raw/bm_goal.ogg` (and the same for checkin, time_to_start as `bm_start`, cheer_get as `bm_cheer`).
