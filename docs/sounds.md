# Sounds: the set "Light" (光)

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
| A fast ends before the goal | `end_early.wav` (gentler, never a fail sound) | Today, `endFast` |
| Goal reached while Today is open | `goal.wav` | Today, the goal moment |
| You send a cheer | `cheer_send.wav` (with the star's flight) | Friends, `friends_cheer.dart` |
| A cheer reaches you | `cheer_get.wav` (when its star lands) | Friends, `friends_cheer.dart` |
| A wheel turns one step | `tick.wav` (round 1's tick C, which Tengbo liked) | every `KeptPicker` wheel |

Notifications use the same set, played by the system: Goal reached `bm_goal`, the check-in and the notes about a break `bm_checkin`, Time to start `bm_start`, a cheer `bm_cheer`.

## Rules

- A sound always lands with its haptic and never stands alone as a nudge.
- **No sound past the goal, and none for the flame** (it stays silent, like a stage sign). Nothing plays for anything a person did not do or receive.
- **Quiet hours 22:00 to 07:00** are silent in the app too (`Sounds.quietAt`), as for notifications.
- **The phone's own silent mode wins:** on iPhone the sounds play in the `.ambient` audio session (the ring/silent switch mutes them, music keeps playing); on Android they are interface sounds (`USAGE_ASSISTANCE_SONIFICATION`) and are skipped in silent and vibrate modes. The haptics are different and keep working on silent (`docs/haptics.md`).
- **Me > Sounds** turns off the sounds inside the app. Notification sounds are the system's to switch off (Settings, or Me > Notifications per kind).
- Any new sound joins this set (same material and motif, the register of whose moment it is) and this table.

## How it is built

- `mobile/lib/native/sounds.dart`: `Sounds.play(name)` / `Sounds.stop(name)` over the channel `app.fasting/sounds`; checks the Me switch and quiet hours, and holds the wheel tick to one per 45 ms. Tests: `mobile/test/sounds_test.dart`.
- iPhone: `SoundPlayer` in `mobile/ios/Runner/AppDelegate.swift` (AVAudioPlayer, preloaded). It copies the notification versions into `Library/Sounds/bm_*.wav`, where the system finds them for local notifications and for the cheer push.
- Android: `Sounds.kt` (SoundPool). The notification versions are `res/raw/bm_*.ogg` (kept through resource shrinking by `res/raw/keep.xml`).
- Android fixes a notification channel's sound when the channel is first made, so the sounded notifications have new channels: `fast_goal`, `fast_start`, `fast_notes`, plus `fast_quiet` (no sound, quiet hours). The old `fast` channel is deleted on start. Cheers use `cheers_light`; phones that already had `cheers` keep it for older pushes.
- The cheer push (`supabase/functions/cheer-push`) names `cheers_light` and `bm_cheer.wav`. An app older than 0.165.0 does not have them and plays its default sound instead.

## Rebuilding the files

`mobile/tool/sounds/`: `synth4.py` makes the set (it reads the shared engine `synth2.py` beside it, run it from that folder) and `final.py <in> <out>` masters them (60 Hz high-pass, tail cut at -55 dB, 16-bit with dither, 48 kHz stereo). Copy the masters to `mobile/assets/sounds/` (since 0.167.0 without `hold` and `end`, which the generator still makes but the app no longer plays), and make the notification versions with `ffmpeg -i goal.wav -c:a libvorbis -q:a 6 res/raw/bm_goal.ogg` (and the same for checkin, time_to_start as `bm_start`, cheer_get as `bm_cheer`).
