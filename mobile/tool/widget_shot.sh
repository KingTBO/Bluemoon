#!/usr/bin/env bash
# Photographs Bluemoon's Android Home Screen widgets (HomeWidgets.kt, res/layout/widget_*.xml) on an Android emulator, so
# nobody takes their look on trust (CLAUDE.md: never call a screen outside the app done unseen). A script cannot put a
# widget on a launcher's home screen, so the app's WidgetPreviewActivity draws the widgets' own views (the very
# RemoteViews the launcher gets) at their design sizes on a plain wallpaper: the small one over the medium one, for a
# fast 9 hours into 16 by night and by day, past the goal, the eating window, before the first fast, time off, and 中文;
# then the group's widgets (GroupWidgets.kt): six people, ten, a stale look, nobody fasting, 中文 and no group.
#
#   tool/widget_shot.sh <the test .apk> [<folder for the pictures>]
#
# The pictures land in the folder as PNG, and small JPEGs are printed in the log between "=====SHOT name" and
# "=====END" lines (base64). It fails when the emulator does not start or when a picture shows no widget (a plain
# wallpaper where the small widget should be); only a runner with no KVM at all gives a warning and no pictures.
set -uo pipefail

APK="${1:?the test .apk}"
OUT="${2:-widget-shots}"
PKG=app.bluemoon.fasting
ACT="$PKG/app.fasting.fasting_app.WidgetPreviewActivity"
IMG="system-images;android-34;default;x86_64"
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
export PATH="$SDK/cmdline-tools/latest/bin:$SDK/emulator:$SDK/platform-tools:$PATH"
mkdir -p "$OUT"

[ -w /dev/kvm ] || { echo "::warning::This runner has no KVM, so the emulator cannot start: no widget pictures."; exit 0; }
yes | sdkmanager --licenses >/dev/null 2>&1
sdkmanager --install "emulator" "platform-tools" "$IMG" >/dev/null || { echo "::warning::Could not install the emulator: no widget pictures."; exit 0; }
export ANDROID_AVD_HOME="$HOME/.android/avd"
mkdir -p "$ANDROID_AVD_HOME"
echo no | avdmanager create avd --force -n widgets -k "$IMG" -d pixel_6 2>&1 | tail -3
emulator -avd widgets -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -camera-back none -camera-front none >"$OUT/emulator.log" 2>&1 &
EMU=$!
trap 'adb emu kill >/dev/null 2>&1' EXIT

booted=
for _ in $(seq 180); do
  kill -0 "$EMU" 2>/dev/null || break
  [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { booted=1; break; }
  sleep 2
done
[ -n "$booted" ] || { echo "::error::The emulator did not start: no widget pictures."; tail -30 "$OUT/emulator.log"; exit 1; }
adb root >/dev/null; sleep 2; adb wait-for-device
adb shell input keyevent 82
sleep 5
adb install -r "$APK" >/dev/null || { echo "::error::The test APK does not install on the emulator."; exit 1; }
echo "Android $(adb shell getprop ro.build.version.release | tr -d '\r'), screen $(adb shell wm size | tr -d '\r'), $(adb shell wm density | tr -d '\r')"

NOW=$(($(adb shell date +%s | tr -d '\r') * 1000))
H=3600000
# the sky: $1 = 0 night, 1 day (the last turn an hour ago)
sky() { echo "\"sky\":[[$((NOW - H)),$1]]"; }

# the stages of "Your body now" inside a 16 hour fast that began $1 ms ago (0.247.0): $2 = 0 English, 1 中文
stages() {
  local s=$((NOW - $1))
  if [ "$2" = 1 ]; then
    echo "\"stages\":[{\"at\":$((s + 4 * H)),\"k\":\"waves\",\"n\":\"回落平稳\"},{\"at\":$((s + 8 * H)),\"k\":\"sugar\",\"n\":\"动用储存的糖\"},{\"at\":$((s + 12 * H)),\"k\":\"flame\",\"n\":\"燃脂中\"}]"
  else
    echo "\"stages\":[{\"at\":$((s + 4 * H)),\"k\":\"waves\",\"n\":\"Settling\"},{\"at\":$((s + 8 * H)),\"k\":\"sugar\",\"n\":\"Stored sugar\"},{\"at\":$((s + 12 * H)),\"k\":\"flame\",\"n\":\"Fat burning\"}]"
  fi
}

# $1 = the picture's name, $2 = the state as JSON (what lib/native/home_widgets.dart hands over)
show() {
  adb shell am force-stop "$PKG" >/dev/null 2>&1
  adb shell am start -W -n "$ACT" --es state "'$2'" >/dev/null 2>&1
  sleep 4
  adb exec-out screencap -p >"$OUT/$1.png"
  echo "took $1"
}

show widgets-fast-night "{\"lang\":\"en\",\"start\":$((NOW - 9 * H - 48 * 60000)),$(stages $((9 * H - 48 * 60000)) 0),\"goal\":$((NOW + 6 * H + 12 * 60000)),\"plan\":\"16:8\",\"planH\":16,$(sky 0)}"
show widgets-fast-day "{\"lang\":\"en\",\"start\":$((NOW - 13 * H - 54 * 60000)),$(stages $((13 * H - 54 * 60000)) 0),\"goal\":$((NOW + 2 * H + 6 * 60000)),\"plan\":\"16:8\",\"planH\":16,$(sky 1)}"
show widgets-reached "{\"lang\":\"en\",\"start\":$((NOW - 17 * H - 12 * 60000)),\"goal\":$((NOW - H - 12 * 60000)),\"plan\":\"16:8\",\"planH\":16,$(sky 0)}"
show widgets-eating "{\"lang\":\"en\",\"rest\":1,\"restUntil\":$((NOW + 4 * H)),\"lastMin\":990,\"next\":$((NOW + 3 * H)),\"plan\":\"16:8\",\"planH\":16,$(sky 0)}"
show widgets-first "{\"lang\":\"en\",\"first\":1,\"plan\":\"13:11\",\"planH\":13,$(sky 0)}"
show widgets-ready-day "{\"lang\":\"en\",\"plan\":\"16:8\",\"planH\":16,$(sky 1)}"
show widgets-quiet "{\"lang\":\"en\",\"quiet\":1,\"plan\":\"16:8\",\"planH\":16,$(sky 0)}"
show widgets-fast-zh "{\"lang\":\"zh\",\"start\":$((NOW - 9 * H - 48 * 60000)),$(stages $((9 * H - 48 * 60000)) 1),\"goal\":$((NOW + 6 * H + 12 * 60000)),\"plan\":\"16:8\",\"planH\":16,$(sky 0)}"
show widgets-eating-zh "{\"lang\":\"zh\",\"rest\":1,\"restUntil\":$((NOW + 4 * H)),\"lastMin\":990,\"next\":$((NOW + 3 * H)),\"plan\":\"16:8\",\"planH\":16,$(sky 0)}"

# the group's widgets (GroupWidgets.kt, 0.263.0): $1 = the picture's name, $2 = what lib/native/group_widget.dart hands over
group() {
  adb shell am force-stop "$PKG" >/dev/null 2>&1
  adb shell am start -W -n "$ACT" --es group "'$2'" >/dev/null 2>&1
  sleep 4
  adb exec-out screencap -p >"$OUT/$1.png"
  echo "took $1"
}
SIX='["crescent","f"],["lantern","r"],["sunrise","f"],["blue4","d"],["redsun","n"],["star","n"]'
group group-six "{\"lang\":\"en\",\"name\":\"Morning crew\",\"until\":$((NOW + 3 * H)),\"people\":[$SIX]}"
group group-ten "{\"lang\":\"en\",\"name\":\"Morning crew\",\"until\":$((NOW + 3 * H)),\"people\":[$SIX,[\"full\",\"f\"],[\"blue1\",\"n\"],[\"moon3\",\"d\"],[\"crescent\",\"n\"]]}"
group group-stale "{\"lang\":\"en\",\"name\":\"Morning crew\",\"until\":$((NOW - H)),\"people\":[$SIX]}"
group group-quiet-zh "{\"lang\":\"zh\",\"name\":\"早起小队\",\"until\":$((NOW + 3 * H)),\"people\":[[\"crescent\",\"n\"],[\"lantern\",\"d\"],[\"redsun\",\"n\"]]}"
group group-zh "{\"lang\":\"zh\",\"name\":\"早起小队\",\"until\":$((NOW + 3 * H)),\"people\":[$SIX]}"
group group-none "{}"

python3 -m pip install --quiet pillow 2>/dev/null || python3 -m pip install --quiet --break-system-packages pillow 2>/dev/null
python3 - "$OUT" <<'PY'
import base64, glob, io, os, sys
try:
    from PIL import Image, ImageStat
except ImportError:
    print("::warning::No Pillow on this runner: the pictures are in the run's artifact only.")
    sys.exit(0)
out = sys.argv[1]
bad = False
for f in sorted(glob.glob(os.path.join(out, "*.png"))):
    im = Image.open(f).convert("RGB")
    small = im.resize((540, round(im.height * 540 / im.width)), Image.LANCZOS)
    b = io.BytesIO()
    small.save(b, "JPEG", quality=80)
    s = base64.b64encode(b.getvalue()).decode()
    print("=====SHOT " + os.path.basename(f)[:-4])
    for i in range(0, len(s), 20000):
        print(s[i:i + 20000])
    print("=====END")
    # the small widget sits in the upper middle of the screen: a drawn one has a sky and a disc, so its pixels vary;
    # a missing one leaves the plain wallpaper, which hardly does
    w, h = im.size
    box = im.crop((int(w * .3), int(h * .12), int(w * .7), int(h * .30))).convert("L")
    sd = ImageStat.Stat(box).stddev[0]
    print("%s: the small widget's area varies by %.0f (a plain wallpaper is under 12)" % (os.path.basename(f)[:-4], sd))
    # (the group's widget with no group has no faces there, only the sky: looked at, not measured)
    if sd < 12 and not os.path.basename(f).startswith("group-none"):
        print("::error::%s shows no widget: look at the pictures." % os.path.basename(f))
        bad = True
sys.exit(1 if bad else 0)
PY
