#!/usr/bin/env bash
# Photographs the real Moon wallpaper (MoonWallpaper.kt, MoonRenderer.kt, res/raw/moon_wall.frag) on an Android
# emulator, so nobody has to take its look on trust (Tengbo, 2026-12-11, about the first wallpaper, which was shipped
# unseen: "so bad"). It installs the test APK, hands the wallpaper a fast 9 hours into 16 the way the app does
# (the phone's own settings file bluemoon_wallpaper), opens Android's preview as the close-up's button does, sets the
# wallpaper there, and takes pictures of the preview, the home screen and the lock screen, by night and by day, of
# the lock screen under 1, 3 and 6 notifications, and of the Moon that waits before a fast starts: dark, with its words
# as the screen wakes ("Bluemoon · Ready for your first fast"), without them a few seconds later, at home (where the
# Moon stays as it rose, since 0.242.0) after the unlock and after a tap, by day on the Sun, in 中文, and under
# notifications from several apps.
#
#   tool/wallpaper_shot.sh <the test .apk> [<folder for the pictures>]
#
# The pictures land in the folder as PNG, and small JPEGs are printed in the log between "=====SHOT name" and
# "=====END" lines (base64), for reading without downloading anything. It fails when the emulator does not start, when
# the preview shows no Moon or one lit all over, when the day brings no Sun, when the home screen has no rising Moon or
# something bright in the sky above the apps, or when the waiting Moon is lit, says nothing as the screen wakes or still says it eight
# seconds later; only a runner with no KVM at all gives a warning and no pictures.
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
# into a 16 hour fast; $3 = the language (en). Written straight into the app's settings file, which the emulator's root may do.
# Each hand-over writes a new settings file, so the wallpaper's count of the line about the double tap starts again.
state() {
  local now
  now=$(($(adb shell date +%s | tr -d '\r') * 1000))
  hand "{\"start\":$((now - $2 * 60000)),\"goal\":$((now + (960 - $2) * 60000)),\"lang\":\"${3:-en}\",\"sky\":[[$((now - 3600000)),$1]],\"tap\":\"$(tapline "${3:-en}")\"}"
}

# The line about the double tap on the Moon at home (lib/native/wallpaper.dart, Wallpaper.tapWords).
tapline() {
  if [ "$1" = zh ]; then printf '双击月亮，打开轻伴'; else printf 'Double-tap the Moon to open'; fi
}

# No fast and no eating window, as the app hands it over before a fast starts: the Moon waits, with its words.
# $1 = 0 night, 1 day; $2 = the three words, as JSON (or null: the Moon waits without words, as on time off);
# $3 = the language of the line about the double tap (en).
waiting() {
  local now
  now=$(($(adb shell date +%s | tr -d '\r') * 1000))
  hand "{\"wait\":1,\"say\":$2,\"sky\":[[$((now - 3600000)),$1]],\"tap\":\"$(tapline "${3:-en}")\"}"
}

hand() {
  local json dir own
  json="$1"
  dir="/data/data/$PKG/shared_prefs"
  # sed, not bash's own ${json//\"/&quot;}: since bash 5.2 an & there means "what was matched", and the wallpaper was
  # handed {"quot;start"quot;..., read nothing from it and drew a whole Moon whatever the fast (run 48800352330)
  printf "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>\n<map>\n    <string name=\"state\">%s</string>\n</map>\n" "$(printf '%s' "$json" | sed 's/"/\&quot;/g')" >"$OUT/state.xml"
  adb push "$OUT/state.xml" /data/local/tmp/bw.xml >/dev/null
  own=$(adb shell stat -c %u:%g "/data/data/$PKG" | tr -d '\r')
  adb shell "mkdir -p $dir && cp /data/local/tmp/bw.xml $dir/bluemoon_wallpaper.xml && chown -R $own $dir && chmod 771 $dir && chmod 660 $dir/bluemoon_wallpaper.xml && chcon -R \$(stat -c %C /data/data/$PKG) $dir"
  echo "handed over: $(adb shell cat "$dir/bluemoon_wallpaper.xml" | tr -d '\r' | grep -o '<string.*')"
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
  adb shell dumpsys window | grep -m2 -i -E 'mDreamingLockscreen|KeyguardShowing|showing=' | tr -d '\r' || true
  adb logcat -c 2>/dev/null || true
  # Tengbo, 2026-12-11: "there's a lag from lock screen to home screen". The wallpaper's log below says which signal
  # told it of the unlock first, and how long after it the next one came (the Moon used to wait for the last).
  adb shell wm dismiss-keyguard
  # the Moon pulls back as the phone unlocks: one picture on the way, one at rest
  shot "unlocking-$1"
  # the first times the home screen shows, a line under the words says a double tap on the Moon opens Bluemoon
  # (photographed once it has risen: at 2 s the emulator was still pulling back and the line was half there)
  sleep 3.5
  shot "home-hint-$1"
  sleep 4
  shot "home-$1"
  echo "unlock ($1), what the wallpaper saw:"
  adb logcat -d -s MoonWallpaper:I 2>/dev/null | grep -i unlock | tr -d '\r' | sed 's/^/  /' || true
}


# 1. Android's preview, as the close-up's button and Me's row open it: a fast 9 hours into 16, at night
state 0 540
adb shell am start -a android.service.wallpaper.CHANGE_LIVE_WALLPAPER --ecn android.service.wallpaper.extra.LIVE_WALLPAPER_COMPONENT "$CMP" >/dev/null
sleep 12
shot preview-night
adb shell dumpsys activity activities | grep -m1 -i "resumedactivity" || true

# 2. Set it, then the home screen and the lock screen for real. An emulator comes with its lock screen turned off
# (the first pictures of "the lock screen" were the home screen): turn it on, the swipe kind, no PIN.
adb shell locksettings set-disabled false 2>&1 | tr -d '\r' | tail -1
if tap 'set.?wallpaper|^apply$|^set$'; then
  sleep 3
  tap 'home screen and lock|home and lock|^both' || tap 'home screen' || true
  sleep 5
  adb shell input keyevent 3
  sleep 6
  shot home-first
  lock_and_home night
  # a new Moon and a whole one, then the Sun, a fast past its goal and one in 中文: the wallpaper reads its settings
  # again when Android restarts it. Each lock screen carries the fast's words under the clock (lock-crescent is where
  # they are counted: there the Moon under them is dark).
  # While a fast runs our own notification is on the lock screen, so Android keeps its clock small at the top and the
  # time left sits on the Moon's upper face, clear of the fingerprint reader (Tengbo's phone covered it at 76%). One
  # notification stands in for ours here; it has the tag note1, so step 4 starts from it, and step 3 hides it.
  adb shell settings put secure lock_screen_show_notifications 1
  adb shell settings put secure lock_screen_allow_private_notifications 1
  adb shell pm grant com.android.shell android.permission.POST_NOTIFICATIONS 2>&1 | tr -d '\r' | tail -1
  adb shell "su shell cmd notification post -S bigtext -t 'Fasting' note1 'Ends at 02:00'" 2>&1 | tr -d '\r' | tail -1
  for look in "0 110 crescent" "0 960 goal" "1 720 day" "0 1000 reached" "0 540 night-zh zh"; do
    # shellcheck disable=SC2086
    set -- $look
    state "$1" "$2" "${4:-en}"
    adb shell "kill \$(pidof $PKG)" 2>/dev/null
    sleep 14
    lock_and_home "$3"
  done
  # 3. Before a fast starts (Tengbo, 2026-12-11: "they get to know that ... this is from blue moon and you haven't
  # started fasting yet, get ready for your next fasting or your first fasting"; picked "B · The words come and go"):
  # the Moon waits dark. Its words rise as the screen wakes, are gone a few seconds later, show again in the same place
  # after the unlock, go again, and come back on a tap on the Moon.
  # The words sit at 55%, on the Moon's face, clear of the fingerprint band (Tengbo, 2026-12-12: "on the lock screen,
  # it says something about 'Ready for your next fast' but its also covered by the fingerprint"). With a notification
  # up (note1 stays from step 2) Android keeps its clock small at the top, as on Tengbo's phone; the -day looks hide it,
  # so they show this emulator's big two-line clock, the one layout that sits over 55%.
  adb shell svc power stayon true
  size=$(adb shell wm size | tr -d '\r' | grep -o '[0-9]*x[0-9]*' | tail -1)
  W=${size%x*}
  H=${size#*x}
  wait_shots() { # $1 = the name the pictures end with
    adb shell input keyevent 26
    sleep 3
    adb shell input keyevent 224
    sleep 2
    shot "lock-waiting$1"
    # the words stay five seconds; Android's lock screen goes dark by itself after ten
    sleep 5
    shot "lock-waiting-later$1"
    adb shell wm dismiss-keyguard
    # the words rise again as the phone unlocks (the Moon itself no longer moves at home)
    sleep 4
    shot "home-waiting$1"
    sleep 7
    shot "home-waiting-later$1"
    # on the Moon's face, clear of the home screen's icons (the Moon stays low at home since 0.242.0)
    adb shell input tap $((W / 2)) $((H * 60 / 100))
    sleep 2
    shot "home-waiting-tap$1"
    sleep 6
  }
  waiting 0 '["Bluemoon","Ready for your first fast","First fast"]'
  adb shell "kill \$(pidof $PKG)" 2>/dev/null
  sleep 14
  wait_shots ""
  waiting 1 '["Bluemoon","Ready for your next fast","Ready"]'
  adb shell "kill \$(pidof $PKG)" 2>/dev/null
  sleep 14
  adb shell settings put secure lock_screen_show_notifications 0
  wait_shots "-day"
  adb shell settings put secure lock_screen_show_notifications 1
  waiting 0 '["轻伴","准备开始下一次断食","准备好了"]' zh
  adb shell "kill \$(pidof $PKG)" 2>/dev/null
  sleep 14
  wait_shots "-zh"
  # Two quick taps on the Moon at home open Bluemoon (Tengbo, 2026-12-12: "i double tap the moon on the home screen
  # ... doesn't open the app tho"). `cmd input` taps without starting a new process each time, so the two land well
  # inside the wallpaper's 350 ms.
  adb logcat -c 2>/dev/null || true
  adb shell "cmd input tap $((W / 2)) $((H * 60 / 100)); cmd input tap $((W / 2)) $((H * 60 / 100))"
  sleep 4
  top=$(adb shell dumpsys activity activities | tr -d '\r' | grep -m1 -i "resumedactivity" || true)
  echo "after a double tap: $top"
  adb logcat -d -s MoonWallpaper:I MoonWallpaper:W ActivityTaskManager:W 2>/dev/null | grep -i "double tap\|background activity" | tr -d '\r' | sed 's/^/  /' || true
  case "$top" in *"$PKG"*) echo opened > "$OUT/doubletap.txt" ;; *) echo "not opened: $top" > "$OUT/doubletap.txt" ;; esac
  shot "home-double-tap"
  adb shell input keyevent 3
  sleep 3

  # 3b. The line about the double tap (Tengbo asked "how do we let people know this", 2026-12-12, and picked "B · The
  # Moon tells you"): under the words, the first three times the home screen shows on the phone, then never again.
  # Measured on a Moon that waits without words (as on time off), where the line is the only bright thing at 55%.
  # A new settings file starts the count at 0; Android starting the wallpaper again may use one of the three.
  adb logcat -c 2>/dev/null || true
  waiting 0 null
  adb shell "kill \$(pidof $PKG)" 2>/dev/null
  sleep 14
  for i in 1 2 3 4 5; do
    adb shell am start -a android.settings.SETTINGS >/dev/null 2>&1
    sleep 3
    adb shell input keyevent 3
    sleep 2
    shot "home-tap-hint-$i"
    sleep 7
  done
  shot "home-tap-hint-later"
  adb logcat -d -s MoonWallpaper:I 2>/dev/null | grep -i "double tap hint" | tr -d '\r' | tee "$OUT/taphint.txt" | sed 's/^/  /' || true

  # 4. The lock screen with notifications piled up (Tengbo, 2026-12-11: "a lot of times that there are a lot of
  # notifications ... on the lock screen, they will probably cover the moon"). A wallpaper cannot know how many there
  # are, so these pictures are how we know what is left of the Moon under 1, 3 and 6 of them: lock-notes-1, -3, -6.
  state 0 540
  adb shell "kill \$(pidof $PKG)" 2>/dev/null
  sleep 14
  adb shell settings put secure lock_screen_show_notifications 1
  adb shell settings put secure lock_screen_allow_private_notifications 1
  # Android's own test command posts them. The first run's lock screens came out with none, and the command's answer
  # had been thrown away, so the cause is not known: now it is asked as the shell user (this script's adb is root),
  # its answer is printed, and the notifications Android holds are counted before each picture
  adb shell pm grant com.android.shell android.permission.POST_NOTIFICATIONS 2>&1 | tr -d '\r' | tail -1
  have=0
  for n in 1 3 6; do
    for i in $(seq $((have + 1)) "$n"); do
      adb shell "su shell cmd notification post -S bigtext -t 'Message $i' note$i 'Are we still on for dinner tonight'" 2>&1 | tr -d '\r' | tail -1
    done
    have=$n
    sleep 3
    there=$(adb shell dumpsys notification --noredact 2>/dev/null | grep -c 'NotificationRecord(.*pkg=com.android.shell')
    echo "notifications from the shell: $there of $n"
    [ "$there" -ge "$n" ] || echo "::warning::Only $there of $n test notifications are there: lock-notes-$n does not show what it says."
    adb shell input keyevent 26
    sleep 3
    adb shell input keyevent 224
    sleep 5
    shot "lock-notes-$n"
    adb shell wm dismiss-keyguard
    sleep 3
  done
  # 5. The waiting Moon's words under a pile of notifications from several apps (Tengbo: "most of the people, they
  # have all the notification piled up"). Android puts one app's notifications into one card (lock-notes-3 and -6
  # above, which stay up here), so each of these is posted as another app that came with the phone: its own card, as
  # on a real phone.
  waiting 0 '["Bluemoon","Ready for your first fast","First fast"]'
  adb shell "kill \$(pidof $PKG)" 2>/dev/null
  sleep 14
  n=0
  for app in com.android.dialer com.android.contacts com.android.messaging com.android.calendar com.android.deskclock com.android.gallery3d com.android.camera2 com.android.email com.android.music com.android.documentsui; do
    uid=$(adb shell pm list packages -U "$app" | tr -d '\r' | sed -n "s/^package:$app uid:\([0-9]*\)$/\1/p" | head -1)
    [ -n "$uid" ] || continue
    adb shell pm grant "$app" android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
    n=$((n + 1))
    echo "as $app ($uid): $(adb shell "su $uid cmd notification post -S bigtext -t 'Message $n' pile$n 'Are we still on for dinner tonight'" 2>&1 | tr -d '\r' | tail -1)"
    [ "$n" -ge 5 ] && break
  done
  sleep 3
  apps=$(adb shell dumpsys notification --noredact 2>/dev/null | grep -o 'NotificationRecord([^)]*' | grep -o 'pkg=[^ ]*' | sort -u | grep -c -v -E 'pkg=(android|com\.android\.systemui|com\.android\.shell)$')
  echo "notifications from other apps: $apps of $n"
  [ "$apps" -ge 3 ] || echo "::warning::Only $apps apps have a notification up: lock-waiting-pile does not show a real pile."
  adb shell input keyevent 26
  sleep 3
  adb shell input keyevent 224
  sleep 2
  shot lock-waiting-pile
  adb shell wm dismiss-keyguard
  sleep 3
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

# Is the Moon there, and lit as far as the fast has come? 9 hours into 16, the lit side fills the right of the screen
# below the middle, the left of the ball is still in the dark, and the sky above stays dark.
def mean(name, x0, y0, x1, y1, mode="L"):
    f = os.path.join(out, name + ".png")
    if not os.path.exists(f):
        return None
    im = Image.open(f).convert(mode)
    w, h = im.size
    return ImageStat.Stat(im.crop((int(w * x0), int(h * y0), int(w * x1), int(h * y1)))).mean
# points at least [by] brighter in [name] than in [base]: the waiting Moon's words, whatever grey Android's lock
# screen and the slow emulator leave them at (a fixed cut of 120 failed on words drawn at 140 on a 45 Moon, 2026-12-12)
def lifted(name, base, x0, y0, x1, y1, by=60):
    f, g = os.path.join(out, name + ".png"), os.path.join(out, base + ".png")
    if not (os.path.exists(f) and os.path.exists(g)):
        return None
    a, b = Image.open(f).convert("L"), Image.open(g).convert("L")
    w, h = a.size
    box = (int(w * x0), int(h * y0), int(w * x1), int(h * y1))
    a, b = a.crop(box).tobytes(), b.resize((w, h)).crop(box).tobytes()
    return sum(1 for u, v in zip(a, b) if u - v > by)
bad = False
moon, dark, sky = mean("preview-night", .62, .46, .92, .58)[0], mean("preview-night", .06, .50, .24, .60)[0], mean("preview-night", .1, .12, .9, .22)[0]
print("preview: the Moon's lit side %.0f, its dark side %.0f, the sky above it %.0f (of 255)" % (moon, dark, sky))
if moon < 50 or moon < sky + 25:
    print("::error::The preview shows no Moon where it should rise (lit side %.0f, sky %.0f): look at the pictures." % (moon, sky))
    bad = True
elif dark > moon * .5:
    print("::error::The preview's Moon is lit all over, 9 hours into a fast of 16 (lit side %.0f, dark side %.0f): the wallpaper did not read the fast." % (moon, dark))
    bad = True
# the lock screen for real: the same rising Moon as the preview. An emulator that shows no lock screen is only a warning.
lock = mean("lock-night", .62, .46, .92, .58)
if lock is not None and lock[0] < 50:
    print("::warning::The lock screen picture has no rising Moon (%.0f where its lit side should be): the emulator may have shown no lock screen." % lock[0])
# by day the rising disc is the Sun: warm, where the Moon at night is grey. Since 0.242.0 the home screen keeps the lock
# screen's rising Moon (Tengbo, 2026-12-12: "maybe we shall just keep it below as always?"), so it is measured where
# the lock screen's is
day, night = mean("home-day", .30, .48, .70, .58, "RGB"), mean("home-night", .30, .48, .70, .58, "RGB")
if day is not None and night is not None:
    print("home screen: the ball by night %.0f %.0f %.0f, by day %.0f %.0f %.0f (red green blue)" % (*night, *day))
    if day[0] - day[2] < 40:
        print("::error::By day the wallpaper did not turn to the Sun: it did not read the new sky after Android started it again.")
        bad = True
# at home the Moon stays as it rose on the lock screen (0.242.0): its lit side where the lock screen's is, and no small
# whole Moon in the sky above the apps any more
homelit, homesky = mean("home-night", .62, .46, .92, .58), mean("home-goal", .30, .20, .70, .34)
if homelit is not None:
    print("home screen: the rising Moon's lit side %.0f (the lock screen's test is over 50); the sky above it at the goal %s" % (homelit[0], "%.0f" % homesky[0] if homesky else "-"))
    if homelit[0] < 50:
        print("::error::The home screen has no rising Moon (%.0f where its lit side should be): it should stay as on the lock screen." % homelit[0])
        bad = True
    if homesky is not None and homesky[0] > 60:
        print("::error::Something bright sits in the sky above the apps at home (%.0f): the Moon should no longer pull back there." % homesky[0])
        bad = True
# before a fast starts the Moon waits dark, and its words come and go (Tengbo picked "B · The words come and go").
# The words are the only bright thing between Android's clock and the lock at the bottom: counted there as points
# brighter than the dark Moon can be.
def bright(name, x0, y0, x1, y1, over=120):
    f = os.path.join(out, name + ".png")
    if not os.path.exists(f):
        return None
    im = Image.open(f).convert("L")
    w, h = im.size
    return sum(im.crop((int(w * x0), int(h * y0), int(w * x1), int(h * y1))).point(lambda v: 1 if v > over else 0).tobytes())
# while a fast runs the lock screen says "4 h 12 m left" over "Ends at 02:00" under the clock (Tengbo picked "A · Time
# left, one quiet line", 0.217.0): counted on the new Moon, where the face under the words is dark. Since 0.219.x they
# sit at 55% of the height, out of the band where phones put the fingerprint reader (69% to 87%), which stays empty.
told = bright("lock-crescent", .15, .50, .85, .61)
if told is not None:
    low = bright("lock-crescent", .15, .69, .85, .87)
    print("running fast: %d bright points where its words sit on lock-crescent, %s on lock-night-zh, %d in the fingerprint band" % (told, bright("lock-night-zh", .15, .50, .85, .61), low))
    if told < 400:
        print("::error::The lock screen says nothing about the running fast (%d bright points under the clock on lock-crescent)." % told)
        bad = True
    if low > 150:
        print("::error::Something bright sits where phones put the fingerprint reader on lock-crescent (%d points): the time left must stay above it." % low)
        bad = True
face = mean("lock-waiting", .80, .50, .96, .62)
if face is not None:
    shone, later = bright("lock-waiting", .15, .50, .85, .61), bright("lock-waiting-later", .15, .50, .85, .61)
    said = lifted("lock-waiting", "lock-waiting-later", .15, .50, .85, .61)
    under = lifted("lock-waiting", "lock-waiting-later", .15, .69, .85, .87)
    if under is not None and under > 400:
        print("::error::The waiting Moon's words show in the fingerprint band on lock-waiting (%d points): they belong at 55%%." % under)
        bad = True
    said = shone if said is None else said
    print("waiting Moon: its face %.0f (a lit one is over 50), its words %d points brighter as the screen wakes than eight seconds later (%d over 120 then, %d after)" % (face[0], said, shone, later or 0))
    if face[0] > 45:
        print("::error::The waiting Moon is lit (%.0f): before a fast starts it should be dark." % face[0])
        bad = True
    if said < 400:
        print("::error::The waiting Moon said nothing as the screen woke (%d bright points where its words should be)." % said)
        bad = True
    dark = mean("lock-waiting-later", 0, 0, 1, 1)
    if dark is not None and dark[0] < 3:
        print("::warning::The screen had gone dark before lock-waiting-later was taken: it does not show whether the words went.")
    if later is not None and later > max(shone, 400) * .2:
        print("::error::The waiting Moon's words are still there eight seconds after the screen woke (%d bright points)." % later)
        bad = True
    # at home the words sit where the time left does, on the Moon's upper face at 55%, clear of the apps (0.242.0)
    for name in ("home-waiting", "home-waiting-tap"):
        got = lifted(name, "home-waiting-later", .15, .50, .85, .61)
        if got is not None:
            print("%s: %d points brighter where the words sit than once they have gone" % (name, got))
            apps = lifted(name, "home-waiting-later", .15, .72, .85, .80)
            if apps is not None and apps > 400:
                print("::error::%s has words down among the apps (%d points at 72%%-80%%): at home they belong at 55%%." % (name, apps))
                bad = True
            if got < 400:
                print("::warning::%s shows no words: look at the pictures." % name)
# the line about the double tap: there on the first home screens, gone on the later ones, three times in all
said = [lifted("home-tap-hint-%d" % i, "home-tap-hint-later", .15, .50, .85, .61) for i in range(1, 6)]
if said[0] is not None:
    told = open(os.path.join(out, "taphint.txt")).read().count("hint shown") if os.path.exists(os.path.join(out, "taphint.txt")) else -1
    print("double tap line at home, visits 1 to 5: %s points brighter than after it went; the wallpaper says it showed it %d times" % (said, told))
    if said[0] < 300:
        print("::error::The first home screen after setting says nothing about the double tap (%d points at 55%%)." % said[0])
        bad = True
    if max(said[3:]) > 150:
        print("::error::The line about the double tap is still there on the 4th or 5th home screen (%s): it shows three times only." % said[3:])
        bad = True
    if told != 3:
        print("::error::The wallpaper showed the line about the double tap %d times; it should be 3." % told)
        bad = True
tap = os.path.join(out, "doubletap.txt")
if os.path.exists(tap):
    said = open(tap).read().strip()
    print("double tap on the Moon at home: " + said)
    if said != "opened":
        print("::error::Two taps on the Moon at home did not open Bluemoon (%s)." % said)
        bad = True
sys.exit(1 if bad else 0)
PY
