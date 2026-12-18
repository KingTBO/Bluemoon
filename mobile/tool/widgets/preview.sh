#!/usr/bin/env bash
# Photographs the Home Screen and Lock Screen widgets (ios/LightlyLive/HomeWidgets.swift) in an iPhone simulator, on a
# Mac with Xcode. A script cannot place widgets on a simulator's Home Screen, so the small app in preview/ draws the
# widgets' own views at their real sizes on a wallpaper (CLAUDE.md: never call a screen outside the app done unseen).
#
#   tool/widgets/preview.sh [<folder for the pictures>]
#
# One picture per board: home (everyday: night, day, eating window, ready; medium fasting and eating window), home2
# (past the goal, time off, the first fast, medium ready and by day), spring (节后轻断季 on 元宵 night and by day) and
# lock (the Lock Screen's circular, rectangular and inline widgets); bm, bm2 and bmlock the same for Bluemoon;
# group and group2 the group's widget (faces of a group, 0.263.0);
# buttons and buttons2 轻伴's medium widget with 结束 and 「再点一下结束」 (and none for a Ramadan fast), and Start. It checks nothing by itself: someone looks.
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT="${1:-widget-shots}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
ID=app.bluemoon.fasting.widgetpreview
B="$(mktemp -d)"
APP="$B/WidgetPreview.app"
mkdir -p "$APP"

xcrun -sdk iphonesimulator swiftc -target "$(uname -m)-apple-ios17.0-simulator" -parse-as-library -O \
  ios/LightlyLive/LightlyFastAttributes.swift ios/LightlyLive/LightlyLiveViews.swift ios/LightlyLive/HomeWidgets.swift ios/LightlyLive/WidgetIntents.swift \
  tool/widgets/preview/WidgetPreview.swift -o "$APP/WidgetPreview"
xcrun actool ios/LightlyLive/Assets.xcassets --compile "$APP" --platform iphonesimulator --minimum-deployment-target 17.0 \
  --target-device iphone --output-partial-info-plist "$B/assets.plist" >/dev/null
cp tool/widgets/preview/Info.plist "$APP/Info.plist"
cp assets/fonts/QingbanSong-700.ttf assets/fonts/QingbanBrush.ttf assets/fonts/InstrumentSans-Medium.ttf assets/fonts/InstrumentSans-SemiBold.ttf "$APP/"
codesign --force --sign - "$APP" >/dev/null 2>&1 || true

# the newest iPhone Pro this Mac has (393 points wide: the widgets are 158 and 338 points there)
dev="$(xcrun simctl list devices available -j | python3 -c "import json, sys; d = json.load(sys.stdin)['devices']; c = sorted((r, x['name'], x['udid'], x['state']) for r, v in d.items() if 'iOS' in r for x in v if x['name'].startswith('iPhone') and x['name'].endswith(' Pro')); print(c[-1][2], c[-1][3]); print(c[-1][:2], file=sys.stderr)")"
was="${dev#* }"
dev="${dev%% *}"
[ "$was" = Booted ] || xcrun simctl boot "$dev"
xcrun simctl bootstatus "$dev" -b >/dev/null
xcrun simctl install "$dev" "$APP"
for look in home home2 spring lock bm bm2 bmlock buttons buttons2 group group2; do
  xcrun simctl terminate "$dev" "$ID" 2>/dev/null || true
  SIMCTL_CHILD_WIDGET_LOOK="$look" xcrun simctl launch "$dev" "$ID" >/dev/null
  sleep 6
  xcrun simctl io "$dev" screenshot "$OUT/widgets-$look.png" >/dev/null 2>&1
  echo "took widgets-$look"
done
# one small and one medium at the screen's own sharpness (3x): the top of the home board
w="$(sips -g pixelWidth "$OUT/widgets-home.png" | awk '/pixelWidth/ {print $2}')"
sips -c 760 "$w" --cropOffset 180 0 "$OUT/widgets-home.png" --out "$OUT/widgets-home-small-full.png" >/dev/null
sips -c 760 "$w" --cropOffset 180 0 "$OUT/widgets-spring.png" --out "$OUT/widgets-spring-small-full.png" >/dev/null
xcrun simctl terminate "$dev" "$ID" 2>/dev/null || true
xcrun simctl uninstall "$dev" "$ID" || true
# leave the Mac as it was: only a simulator this script started is shut down
[ "$was" = Booted ] || xcrun simctl shutdown "$dev" || true
rm -rf "$B"
