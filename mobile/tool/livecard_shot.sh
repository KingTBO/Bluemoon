#!/usr/bin/env bash
# Photographs the running fast's card outside the app on Android (LiveFast.kt): on Android 16 a Live Update, Android's own
# card with our words, bar and Moon, on the lock screen and in the pulled-down shade. A script cannot run a real fast in
# the app, so it writes the fast the app would hand over (lib/native/live.dart) into LiveFast's own settings and wakes
# its quiet alarm (LiveTick), which posts the very notification a phone gets. Never call the card done unseen
# (CLAUDE.md): Tengbo saw the first Live Update only on his own Pixel (2026-12-13, "looks so bad").
#
#   tool/livecard_shot.sh <the test .apk> [<folder for the pictures>]
#
# Pictures: a fast 54 minutes into 18 hours by night, the same by day (the Sun), 13 hours in (fat burning speeds up),
# the last 4 hours (the countdown), past the goal, and 中文; each in the shade, and the first also on the lock screen.
# Small JPEGs are printed in the log between "=====SHOT name" and "=====END" lines (base64). It fails when the
# emulator does not start or when no card from the app is there; a runner with no KVM only gives a warning.
set -uo pipefail

APK="${1:?the test .apk}"
OUT="${2:-livecard-shots}"
PKG=app.bluemoon.fasting
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
export PATH="$SDK/cmdline-tools/latest/bin:$SDK/emulator:$SDK/platform-tools:$PATH"
mkdir -p "$OUT"

[ -w /dev/kvm ] || { echo "::warning::This runner has no KVM, so the emulator cannot start: no pictures of the card."; exit 0; }
yes | sdkmanager --licenses >/dev/null 2>&1
# Android 16 (API 36) draws ProgressStyle; the Live Update's own look (chip, promoted card) came in 16 QPR1 (36.1)
IMG=
for img in "system-images;android-36.1;google_apis;x86_64" "system-images;android-36;google_apis;x86_64"; do
  if sdkmanager --install "emulator" "platform-tools" "$img" >/dev/null 2>&1; then IMG="$img"; break; fi
done
[ -n "$IMG" ] || { echo "::warning::Could not install an Android 16 emulator: no pictures of the card."; exit 0; }
echo "emulator image: $IMG"
export ANDROID_AVD_HOME="$HOME/.android/avd"
mkdir -p "$ANDROID_AVD_HOME"
echo no | avdmanager create avd --force -n livecard -k "$IMG" -d pixel_6 2>&1 | tail -3
emulator -avd livecard -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -camera-back none -camera-front none >"$OUT/emulator.log" 2>&1 &
EMU=$!
trap 'adb emu kill >/dev/null 2>&1' EXIT

booted=
for _ in $(seq 240); do
  kill -0 "$EMU" 2>/dev/null || break
  [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { booted=1; break; }
  sleep 2
done
[ -n "$booted" ] || { echo "::error::The emulator did not start: no pictures of the card."; tail -30 "$OUT/emulator.log"; exit 1; }
adb root >/dev/null; sleep 2; adb wait-for-device
adb shell input keyevent 82
sleep 5
adb install -r "$APK" >/dev/null || { echo "::error::The test APK does not install on the emulator."; exit 1; }
echo "Android $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r')), screen $(adb shell wm size | tr -d '\r')"
adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS 2>/dev/null || true
adb shell appops set "$PKG" POST_PROMOTED_NOTIFICATIONS allow 2>/dev/null || true
adb shell cmd uimode night yes >/dev/null 2>&1 || true
# a lock screen to photograph: the swipe kind, no PIN (an emulator comes with it turned off)
adb shell locksettings set-disabled false >/dev/null 2>&1 || true
# the app's own data folder, found once (the settings file is written there as root)
DATA=/data/data/$PKG
UID_=$(adb shell "stat -c %u /data/data/$PKG" | tr -d '\r')

NOW=$(($(adb shell date +%s | tr -d '\r') * 1000))
H=3600000
M=60000

there() { adb shell dumpsys notification --noredact | grep -c "pkg=$PKG.*id=7301" | tr -d '\r'; }
MISSING=

# $1 = the picture's name, $2 = the fast as LiveFast keeps it (JSON, see save() in LiveFast.kt)
post() {
  adb shell am force-stop "$PKG" >/dev/null 2>&1
  local xml="<?xml version='1.0' encoding='utf-8' standalone='yes' ?><map><string name=\"fast\">$(printf '%s' "$2" | sed 's/&/\&amp;/g; s/"/\&quot;/g')</string></map>"
  printf '%s' "$xml" >"$OUT/lightly_live.xml"
  adb shell "mkdir -p $DATA/shared_prefs"
  adb push "$OUT/lightly_live.xml" "$DATA/shared_prefs/lightly_live.xml" >/dev/null
  adb shell "chown $UID_:$UID_ $DATA/shared_prefs $DATA/shared_prefs/lightly_live.xml; chmod 660 $DATA/shared_prefs/lightly_live.xml; restorecon -R $DATA/shared_prefs" 2>/dev/null
  # force-stop also takes the app's notifications away, sometimes a moment later: wait until the new card is really there
  # (0.256.0: two pictures of a run showed an empty shade), waking the alarm again if it is not
  sleep 2
  local i
  for i in 1 2 3 4 5 6; do
    adb shell am broadcast -n "$PKG/app.fasting.fasting_app.LiveTick" >/dev/null 2>&1
    sleep 3
    [ "$(there)" -ge 1 ] 2>/dev/null && return 0
  done
  echo "::error::No card from the app for $1."
  MISSING=1
}
shade() { # $1 = the picture's name
  adb shell cmd statusbar expand-notifications
  sleep 3
  adb exec-out screencap -p >"$OUT/$1.png"
  echo "took $1"
  adb shell cmd statusbar collapse
  sleep 1
}

# a fast that started at $1 ms ago, with a goal $2 ms from now, flame (12 h) at $3, sky turn $4 (0 night, 1 day), lang $5
fast() { echo "{\"start\":$((NOW - $1)),\"goal\":$((NOW + $2)),\"goalH\":$(( ($1 + $2) / H )),\"lang\":\"$5\",\"ram\":false,\"sky\":[[$((NOW - H)),$4]],\"flame\":$((NOW - $1 + 12 * H)),\"marks\":[],\"win\":false,\"lastH\":0,\"until\":0}"; }

post night "$(fast $((54 * M)) $((17 * H + 6 * M)) 0 0 en)"
sleep 5 # the first card takes a moment to reach the shade (the first run photographed it before it was there)
n=$(there); echo "cards from the app: $n"
[ "${n:-0}" -ge 1 ] || { echo "::error::No card from the app after the alarm: nothing to photograph."; adb shell dumpsys notification --noredact | grep -A3 "$PKG" | head -40; exit 1; }
shade shade-night
adb shell input keyevent 26; sleep 3; adb shell input keyevent 224; sleep 4
adb exec-out screencap -p >"$OUT/lock-night.png"; echo "took lock-night"
adb shell wm dismiss-keyguard; sleep 2
post day "$(fast $((54 * M)) $((17 * H + 6 * M)) 0 1 en)";        shade shade-day
post flame "$(fast $((13 * H)) $((5 * H)) 0 0 en)";                shade shade-flame
post near "$(fast $((15 * H)) $((3 * H)) 0 0 en)";                 shade shade-near
post reached "$(fast $((18 * H + 40 * M)) $((-40 * M)) 0 0 en)";   shade shade-reached
post zh "$(fast $((54 * M)) $((17 * H + 6 * M)) 0 0 zh)";          shade shade-zh
adb shell dumpsys notification --noredact | grep -A12 "pkg=$PKG.*id=7301" | head -30 | tr -d '\r' || true

# The card must come back by itself when Android has taken it away: after the app is updated (Play updates a test app
# often) and after the phone restarts. Android removes an app's notifications and alarms then (0.271.3; Tengbo,
# 2026-12-15: on his Pixel the card "one time" showed, "but then its gone").
post update "$(fast $((2 * H)) $((14 * H)) 0 0 en)"
adb install -r "$APK" >/dev/null || { echo "::error::The test APK does not install again."; exit 1; }
for _ in 1 2 3 4 5; do sleep 3; [ "$(there)" -ge 1 ] 2>/dev/null && break; done
n=$(there); echo "cards after an app update: $n"
if [ "${n:-0}" -ge 1 ]; then shade shade-after-update; else echo "::error::The card was gone after the app was updated and did not come back."; MISSING=1; fi
adb reboot
adb wait-for-device
up=
for _ in $(seq 120); do [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { up=1; break; }; sleep 2; done
[ -n "$up" ] || { echo "::error::The emulator did not start again after a restart."; MISSING=1; }
sleep 10
adb shell input keyevent 82; adb shell wm dismiss-keyguard; sleep 2
# Android hands BOOT_COMPLETED to the apps one after another once the phone is up, so ours can be half a minute behind
# "boot completed" on a runner's slow emulator: with a wait of 15 seconds the card was back in three runs of seven on
# 2026-12-22 and missing in the other four (0.295.1; the first run with this wait found it after 10 seconds). Wait for
# it for up to three minutes and say how long it took; a card that never comes back still fails.
t0=$(date +%s)
for _ in $(seq 60); do [ "$(there)" -ge 1 ] 2>/dev/null && break; sleep 3; done
n=$(there); echo "cards after a restart: $n (after $(($(date +%s) - t0)) s)"
if [ "${n:-0}" -ge 1 ]; then shade shade-after-restart; else
  echo "::error::The card was gone after the phone restarted and did not come back."; MISSING=1
  # what the next reader needs: was the app stopped, and did Android hand it the restart at all
  adb shell dumpsys package "$PKG" | grep -m3 -E "stopped=|firstInstallTime|lastUpdateTime" | tr -d '\r' || true
  adb logcat -d -t 400 2>/dev/null | grep -E "BOOT_COMPLETED|$PKG" | tail -25 | tr -d '\r' || true
fi
adb shell dumpsys notification --noredact | grep -A12 "pkg=$PKG.*id=7301" | head -20 | tr -d '\r' || true

python3 -m pip install --quiet pillow 2>/dev/null || python3 -m pip install --quiet --break-system-packages pillow 2>/dev/null
python3 - "$OUT" <<'PY'
import base64, glob, io, os, sys
try:
    from PIL import Image
except ImportError:
    print("::warning::No Pillow on this runner: the pictures are in the run's artifact only.")
    sys.exit(0)
for f in sorted(glob.glob(os.path.join(sys.argv[1], "*.png"))):
    im = Image.open(f).convert("RGB")
    small = im.resize((540, round(im.height * 540 / im.width)), Image.LANCZOS)
    b = io.BytesIO()
    small.save(b, "JPEG", quality=82)
    s = base64.b64encode(b.getvalue()).decode()
    print("=====SHOT " + os.path.basename(f)[:-4])
    for i in range(0, len(s), 20000):
        print(s[i:i + 20000])
    print("=====END")
PY
[ -z "$MISSING" ] || exit 1
