#!/usr/bin/env bash
# Sends one app bundle to a Google Play track through the Android Publisher API (an "edit": open, upload, set the track,
# commit). Called by .github/workflows/android.yml with a short-lived access token from Workload Identity Federation, so
# no service account key exists anywhere. Usage: play_upload.sh <package> <file.aab> <track> <release name>
# with PLAY_TOKEN in the environment. Google's answers are printed on failure; they never contain the token.
set -euo pipefail
pkg="$1" aab="$2" track="$3" name="$4"
: "${PLAY_TOKEN:?PLAY_TOKEN is not set}"
api="https://androidpublisher.googleapis.com/androidpublisher/v3/applications/$pkg"
up="https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/$pkg"
out="$(mktemp)"
trap 'rm -f "$out"' EXIT

# call <what> <curl args...>: runs curl, keeps the answer in $out, and stops with Google's message if it isn't 2xx
call() {
  local what="$1"
  shift
  local code
  code="$(curl -sS -o "$out" -w '%{http_code}' -H "Authorization: Bearer $PLAY_TOKEN" "$@")"
  if [ "${code:0:1}" != 2 ]; then
    echo "::error::Google Play: $what failed (HTTP $code)"
    cat "$out"
    echo
    exit 1
  fi
}

call "opening an edit" -X POST "$api/edits"
edit="$(jq -r .id "$out")"
call "uploading the bundle" -X POST -H 'Content-Type: application/octet-stream' --data-binary @"$aab" "$up/edits/$edit/bundles?uploadType=media"
code="$(jq -r .versionCode "$out")"
body="$(jq -nc --arg t "$track" --arg n "$name" --arg c "$code" '{track: $t, releases: [{name: $n, versionCodes: [$c], status: "completed"}]}')"
call "putting it on the $track track" -X PUT -H 'Content-Type: application/json' -d "$body" "$api/edits/$edit/tracks/$track"
call "publishing the edit" -X POST "$api/edits/$edit:commit"
echo "Sent $name (build $code) to the $track track of $pkg."
