#!/usr/bin/env bash
# Sends one app bundle to a Google Play track through the Android Publisher API (an "edit": open, upload, set the track,
# commit). Called by .github/workflows/android.yml with a short-lived access token from Workload Identity Federation, so
# no service account key exists anywhere. Usage: play_upload.sh <package> <file.aab> <track> <release name>
# with PLAY_TOKEN in the environment. Google's answers are printed on failure; they never contain the token.
#
# Several pull requests often upload at once, which Play answers in two ways (0.236.4):
# - "This edit has expired": another upload's edit replaced ours while the bundle was going up. The whole edit is tried
#   again, up to three times.
# - "does not allow any existing users to upgrade": a build with a higher number (a newer run, since the build number
#   is the run number) is already on the track, so this one would be a step back. With PLAY_NEWER_OK=1 (pull request
#   runs) that is a notice, not a failure: the newer build is what testers get anyway.
set -euo pipefail
pkg="$1" aab="$2" track="$3" name="$4"
: "${PLAY_TOKEN:?PLAY_TOKEN is not set}"
api="https://androidpublisher.googleapis.com/androidpublisher/v3/applications/$pkg"
up="https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/$pkg"
out="$(mktemp)"
trap 'rm -f "$out"' EXIT

# call <what> <curl args...>: runs curl and keeps the answer in $out; returns 0 for a 2xx answer, otherwise prints
# Google's message and returns 1 (the caller decides what to do)
call() {
  local what="$1"
  shift
  local code
  code="$(curl -sS -o "$out" -w '%{http_code}' -H "Authorization: Bearer $PLAY_TOKEN" "$@")"
  if [ "${code:0:1}" != 2 ]; then
    echo "Google Play: $what failed (HTTP $code)"
    cat "$out"
    echo
    return 1
  fi
}

said() { grep -q "$1" "$out"; }

# one whole edit; returns 0 when sent, 2 when the edit expired, 3 when a newer build is already there, 1 otherwise
send() {
  call "opening an edit" -X POST "$api/edits" || return 1
  local edit code body
  edit="$(jq -r .id "$out")"
  if ! call "uploading the bundle" -X POST -H 'Content-Type: application/octet-stream' --data-binary @"$aab" "$up/edits/$edit/bundles?uploadType=media"; then
    said 'edit has expired' && return 2
    return 1
  fi
  code="$(jq -r .versionCode "$out")"
  body="$(jq -nc --arg t "$track" --arg n "$name" --arg c "$code" '{track: $t, releases: [{name: $n, versionCodes: [$c], status: "completed"}]}')"
  if ! call "putting it on the $track track" -X PUT -H 'Content-Type: application/json' -d "$body" "$api/edits/$edit/tracks/$track"; then
    said 'edit has expired' && return 2
    return 1
  fi
  if ! call "publishing the edit" -X POST "$api/edits/$edit:commit"; then
    said 'edit has expired' && return 2
    said 'does not allow any existing users to upgrade' && return 3
    return 1
  fi
  echo "Sent $name (build $code) to the $track track of $pkg."
}

for try in 1 2 3; do
  set +e
  send
  r=$?
  set -e
  case $r in
    0) exit 0 ;;
    2) echo "Another upload replaced this edit (try $try of 3)."; sleep $((try * 45)) ;;
    3)
      if [ "${PLAY_NEWER_OK:-0}" = 1 ]; then
        echo "::notice::Google Play already has a newer build on the $track track (from a later run), so $name is not published; testers get the newer one."
        exit 0
      fi
      echo "::error::Google Play: a newer build is already on the $track track."
      exit 1 ;;
    *) echo "::error::Google Play: sending $name failed (see above)."; exit 1 ;;
  esac
done
echo "::error::Google Play: the edit expired three times while other uploads ran."
exit 1
