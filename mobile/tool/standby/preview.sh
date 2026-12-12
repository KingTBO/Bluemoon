#!/usr/bin/env bash
# Photographs StandBy's screen for a running fast (StandView in ios/LightlyLive/LightlyLiveViews.swift) in an iPhone
# simulator, on a Mac with Xcode. A simulator has no StandBy, so the small app in preview/ draws the same view the
# Live Activity ships, the way StandBy shows it (on black, at twice its size, the phone on its side). The first StandBy
# screen was shipped without anyone seeing it drawn (0.205.0: a grey box in a thin band; Tengbo: "extraordinary bad").
#
#   tool/standby/preview.sh [<folder for the pictures>]
#
# One picture per moment: moon (9 hours into 16), crescent, nearly, goal, sun, ended, zh, and the eating window's card
# (win, windue, winzh, winlight, winearly), the small Dynamic Island (island) and the Lock Screen card (lock,
# lockflame, lockzh, lockgoal). It checks nothing by itself:
# someone has to look at the pictures, and at StandBy on a real iPhone once the build is in TestFlight.
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT="${1:-standby-shots}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
ID=app.bluemoon.fasting.standpreview
B="$(mktemp -d)"
APP="$B/StandPreview.app"
mkdir -p "$APP"

xcrun -sdk iphonesimulator swiftc -target "$(uname -m)-apple-ios17.0-simulator" -parse-as-library -O \
  ios/LightlyLive/LightlyFastAttributes.swift ios/LightlyLive/LightlyLiveViews.swift tool/standby/preview/StandPreview.swift \
  -o "$APP/StandPreview"
xcrun actool ios/LightlyLive/Assets.xcassets --compile "$APP" --platform iphonesimulator --minimum-deployment-target 17.0 \
  --target-device iphone --output-partial-info-plist "$B/assets.plist" >/dev/null
cp tool/standby/preview/Info.plist "$APP/Info.plist"
codesign --force --sign - "$APP" >/dev/null 2>&1 || true

# the newest iPhone Pro this Mac has
dev="$(xcrun simctl list devices available -j | python3 -c "import json, sys; d = json.load(sys.stdin)['devices']; c = sorted((r, x['name'], x['udid'], x['state']) for r, v in d.items() if 'iOS' in r for x in v if x['name'].startswith('iPhone') and x['name'].endswith(' Pro')); print(c[-1][2], c[-1][3]); print(c[-1][:2], file=sys.stderr)")"
was="${dev#* }"
dev="${dev%% *}"
[ "$was" = Booted ] || xcrun simctl boot "$dev"
xcrun simctl bootstatus "$dev" -b >/dev/null
xcrun simctl install "$dev" "$APP"
# win*: the eating window's Lock Screen card (0.212.0); island and lock*: the running fast's small island and card (0.230.0)
for look in moon crescent nearly goal sun ended zh win windue winzh winlight winearly island lock lockflame lockzh lockgoal; do
  xcrun simctl terminate "$dev" "$ID" 2>/dev/null || true
  SIMCTL_CHILD_STAND_LOOK="$look" xcrun simctl launch "$dev" "$ID" >/dev/null
  sleep 6
  xcrun simctl io "$dev" screenshot "$OUT/standby-$look.png" >/dev/null 2>&1
  # the app draws the screen turned a quarter clockwise: turn the picture back
  sips -r 270 "$OUT/standby-$look.png" >/dev/null
  echo "took standby-$look"
done
# the Moon alone at the screen's own sharpness (the card's 336 points sit in the middle, the ball 142 of them, all doubled)
for look in moon crescent; do
  w="$(sips -g pixelWidth "$OUT/standby-$look.png" | awk '/pixelWidth/ {print $2}')"
  h="$(sips -g pixelHeight "$OUT/standby-$look.png" | awk '/pixelHeight/ {print $2}')"
  sips -c 852 852 --cropOffset $(((h - 852) / 2)) $(((w - 2016) / 2)) "$OUT/standby-$look.png" --out "$OUT/standby-$look-ball-full.png" >/dev/null
done
# iPhone's own progress bar on white, which the Moon's shadow is made of (Lab in preview/StandPreview.swift)
xcrun simctl terminate "$dev" "$ID" 2>/dev/null || true
SIMCTL_CHILD_STAND_LOOK=lab xcrun simctl launch "$dev" "$ID" >/dev/null
sleep 6
xcrun simctl io "$dev" screenshot "$OUT/standby-lab.png" >/dev/null 2>&1
sips -c 600 400 "$OUT/standby-lab.png" --out "$OUT/standby-lab-full.png" >/dev/null
rm "$OUT/standby-lab.png"
echo "took the lab"
xcrun simctl terminate "$dev" "$ID" 2>/dev/null || true
xcrun simctl uninstall "$dev" "$ID" || true
# leave the Mac as it was: only a simulator this script started is shut down
[ "$was" = Booted ] || xcrun simctl shutdown "$dev" || true
rm -rf "$B"
