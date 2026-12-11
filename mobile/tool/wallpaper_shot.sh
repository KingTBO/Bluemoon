#!/usr/bin/env bash
# Photographs the real Moon wallpaper (MoonWallpaper.kt, MoonRenderer.kt, res/raw/moon_wall.frag) on an Android
# emulator, so nobody has to take its look on trust (Tengbo, 2026-12-11, about the first wallpaper, which was shipped
# unseen: "so bad"). It installs the test APK, hands the wallpaper a fast 9 hours into 16 the way the app does
# (the phone's own settings file bluemoon_wallpaper), opens Android's preview as the close-up's button does, sets the
# wallpaper there, and takes pictures of the preview, the home screen and the lock screen, by night and by day.
#
#   tool/wallpaper_shot.sh <the test .apk> [<folder for the pictures>]
#
# The pictures land in the folder as PNG, and small JPEGs are printed in the log between "=====SHOT name" and
# "=====END" lines (base64), for reading without downloading anything. It fails when the emulator does not start or
# the preview shows no Moon; only a runner with no KVM at all gives a warning and no pictures.
set -uo pipefail

APK="${1:?the test .apk}"
OUT="${2:-wallpaper-shots}"
PKG=app.bluemoon.fasting
CMP="$PKG/app.fasting.fasting_app.MoonWallpaper"
IMG="system-images;android-34;default;x86_64"
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
export PATH="$SDK/cmdline-tools/latest/bin:$SDK/emulator:$SDK/platform-tools:$PATH"
mkdir -p "$OUT"

[ -w /dev/kvm ] || { echo "::warning::This runner has no KVM, so the emulator cannot start: no wallpaper pictures."; exit 0; }
yes | sdkmanager --licenses >/dev/null 2>&1
sdkmanager --install "emulator" "platform-tools" "$IMG" >/dev/null || { echo "::warning::Could not install the emulator: no wallpaper pictures."; exit 0; }
# avdmanager and the emulator must agree on where the phone is kept (on GitHub's machines they did not: run 48795893557)
export ANDROID_AVD_HOME="$HOME/.android/avd"
mkdir -p "$ANDROID_AVD_HOME"
echo no | avdmanager create avd --force -n moon -k "$IMG" -d pixel_6 2>&1 | tail -3
emulator -avd moon -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -camera-back none -camera-front none >"$OUT/emulator.log" 2>&1 &
EMU=$!
trap 'adb emu kill >/dev/null 2>&1' EXIT

booted=
for _ in $(seq 180); do
  kill -0 "$EMU" 2>/dev/null || break
  [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { booted=1; break; }
  sleep 2
done
# an emulator that was asked for and did not come up is a failure: a green check with no pictures proves nothing
[ -n "$booted" ] || { echo "::error::The emulator did not start: no wallpaper pictures."; tail -30 "$OUT/emulator.log"; exit 1; }
adb root >/dev/null; sleep 2; adb wait-for-device
adb shell input keyevent 82
sleep 5
adb install -r "$APK" >/dev/null || { echo "::error::The test APK does not install on the emulator."; exit 1; }
echo "Android $(adb shell getprop ro.build.version.release | tr -d '\r'), screen $(adb shell wm size | tr -d '\r'), $(adb shell wm density | tr -d '\r')"

# What the app hands the wallpaper (lib/native/wallpaper.dart, Wallpaper.payload): $1 = 0 night, 1 day; $2 = minutes
# into a 16 hour fast. Written straight into the app's settings file, which the emulator's root may do.
state() {
  local now json dir own
  now=$(($(adb shell date +%s | tr -d '\r') * 1000))
  json="{\"start\":$((now - $2 * 60000)),\"goal\":$((now + (960 - $2) * 60000)),\"sky\":[[$((now - 3600000)),$1]]}"
  dir="/data/data/$PKG/shared_prefs"
  printf "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>\n<map>\n    <string name=\"state\">%s</string>\n</map>\n" "${json//\"/&quot;}" >"$OUT/state.xml"
  adb push "$OUT/state.xml" /data/local/tmp/bw.xml >/dev/null
  own=$(adb shell stat -c %u:%g "/data/data/$PKG" | tr -d '\r')
  adb shell "mkdir -p $dir && cp /data/local/tmp/bw.xml $dir/bluemoon_wallpaper.xml && chown -R $own $dir && chmod 771 $dir && chmod 660 $dir/bluemoon_wallpaper.xml && restorecon -R $dir"
}

shot() {
  adb exec-out screencap -p >"$OUT/$1.png"
  echo "took $1"
}

# Taps the first thing on the screen whose words or id match the pattern $1.
tap() {
  local xy
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || return 1
  adb exec-out cat /sdcard/ui.xml >"$OUT/ui.xml"
  xy=$(python3 -c '
import re, sys
rx = re.compile(sys.argv[1], re.I)
for m in re.finditer(r"<node [^>]*>", open(sys.argv[2], encoding="utf-8", errors="replace").read()):
    n = m.group(0)
    b = re.search(r"bounds=\"\[(\d+),(\d+)\]\[(\d+),(\d+)\]\"", n)
    words = [x.group(1) for x in (re.search(r" %s=\"([^\"]*)\"" % a, n) for a in ("text", "content-desc", "resource-id")) if x]
    if b and any(rx.search(w) for w in words):
        x0, y0, x1, y1 = map(int, b.groups())
        print((x0 + x1) // 2, (y0 + y1) // 2)
        break
' "$1" "$OUT/ui.xml")
  [ -n "$xy" ] || return 1
  # shellcheck disable=SC2086
  adb shell input tap $xy
}

lock_and_home() { # $1 = the name the pictures end with
  adb shell input keyevent 26
  sleep 3
  adb shell input keyevent 224
  sleep 5
  shot "lock-$1"
  adb shell wm dismiss-keyguard
  # the Moon pulls back as the phone unlocks: one picture on the way, one at rest
  sleep 0.4
  shot "unlocking-$1"
  sleep 6
  shot "home-$1"
}

# 1. Android's preview, as the close-up's button and Me's row open it: a fast 9 hours into 16, at night
state 0 540
adb shell am start -a android.service.wallpaper.CHANGE_LIVE_WALLPAPER --ecn android.service.wallpaper.extra.LIVE_WALLPAPER_COMPONENT "$CMP" >/dev/null
sleep 12
shot preview-night
adb shell dumpsys activity activities | grep -m1 -i "resumedactivity" || true

# 2. Set it, then the home screen and the lock screen for real
if tap 'set.?wallpaper|^apply$|^set$'; then
  sleep 3
  tap 'home screen and lock|home and lock|^both' || tap 'home screen' || true
  sleep 5
  adb shell input keyevent 3
  sleep 6
  shot home-first
  lock_and_home night
  # a new Moon and a whole one, then the Sun: the wallpaper reads its settings again when Android restarts it
  for look in "0 110 crescent" "0 960 goal" "1 720 day"; do
    # shellcheck disable=SC2086
    set -- $look
    state "$1" "$2"
    adb shell "kill \$(pidof $PKG)" 2>/dev/null
    sleep 14
    lock_and_home "$3"
  done
else
  echo "::warning::Android's preview had no Set wallpaper button this script knows: only the preview was photographed."
  head -c 6000 "$OUT/ui.xml"
  echo
fi

python3 -m pip install --quiet pillow 2>/dev/null || python3 -m pip install --quiet --break-system-packages pillow 2>/dev/null
python3 - "$OUT" <<'PY'
import base64, glob, io, os, sys
try:
    from PIL import Image, ImageStat
except ImportError:
    print("::warning::No Pillow on this runner: the pictures are in the run's artifact only.")
    sys.exit(0)
out = sys.argv[1]
for f in sorted(glob.glob(os.path.join(out, "*.png"))):
    im = Image.open(f).convert("RGB")
    small = im.resize((540, round(im.height * 540 / im.width)), Image.LANCZOS)
    b = io.BytesIO()
    small.save(b, "JPEG", quality=72)
    s = base64.b64encode(b.getvalue()).decode()
    print("=====SHOT " + os.path.basename(f)[:-4])
    for i in range(0, len(s), 20000):
        print(s[i:i + 20000])
    print("=====END")

# Is the Moon there? 9 hours into 16, the lit side fills the right of the screen below the middle; the sky above stays dark.
im = Image.open(os.path.join(out, "preview-night.png")).convert("L")
w, h = im.size
def mean(x0, y0, x1, y1):
    return ImageStat.Stat(im.crop((int(w * x0), int(h * y0), int(w * x1), int(h * y1)))).mean[0]
moon, sky = mean(.62, .46, .92, .58), mean(.1, .12, .9, .22)
print("preview: the Moon's lit side %.0f, the sky above it %.0f (of 255)" % (moon, sky))
if moon < 50 or moon < sky + 25:
    print("::error::The preview shows no Moon where it should rise (lit side %.0f, sky %.0f): look at the pictures." % (moon, sky))
    sys.exit(1)
PY
