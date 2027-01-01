#!/usr/bin/env bash
# One-time setup for Cheer notifications, on a Mac with gcloud or in Google Cloud Shell (shell.cloud.google.com, which
# has gcloud and is already signed in), ("Maya is cheering for you ✨"), with NO service account key anywhere
# (the Google Cloud organisation blocks those keys). Run it once, after the Firebase project bluemoon-fasting was made
# (docs/push.md, step 1):
#
#   bash mobile/tool/push_setup.sh
#
# What it does, in the project bluemoon-fasting:
#  1. makes a new signing key pair on this Mac (RSA 2048). The private half only goes to the clipboard, for one paste into
#     Supabase (Edge Function secret PUSH_SIGNING_KEY); it is never written anywhere else and is deleted at the end.
#  2. a workload identity pool "push" with a provider "supabase" that trusts ONLY tokens signed by that key (the public
#     half is uploaded to Google; Google never fetches anything from bluemoonfast.com).
#  3. a service account "bluemoon-push" that may only send Firebase Cloud Messaging messages, which the provider's single
#     subject "cheer-push" may act as for one hour at a time.
# Supabase's function cheer-push (supabase/functions/cheer-push) signs a 5-minute token with the private half, trades it
# at Google's STS for a short-lived access token of bluemoon-push, and sends the notification. Running the script again
# makes a NEW key pair and replaces the uploaded one (paste the new secret into Supabase again).
set -euo pipefail

P=bluemoon-fasting
N=192911569284
POOL=push
PROV=supabase
SA=bluemoon-push
SUBJECT=cheer-push
ISSUER=https://bluemoonfast.com/push
AUD=bluemoon-push
KID=push-1

# the gcloud installed in November (~/google-cloud-sdk) needs this Python
if ! command -v gcloud >/dev/null 2>&1 && [ -x "$HOME/google-cloud-sdk/bin/gcloud" ]; then
  export PATH="$HOME/google-cloud-sdk/bin:$PATH"
fi
py=/Library/Frameworks/Python.framework/Versions/3.14/bin/python3
if [ -z "${CLOUDSDK_PYTHON:-}" ] && [ -x "$py" ]; then export CLOUDSDK_PYTHON="$py"; fi
PY="${CLOUDSDK_PYTHON:-python3}"
command -v gcloud >/dev/null || { echo "gcloud is not installed (see docs/android-app.md)"; exit 1; }
command -v openssl >/dev/null || { echo "openssl is missing"; exit 1; }

acct="$(gcloud config get-value account 2>/dev/null || true)"
if [ -z "$acct" ]; then
  echo "Sign in to Google Cloud first (a browser opens):"
  gcloud auth login
fi
gcloud config set project "$P" >/dev/null

echo "1/6  Turning on the APIs (Cloud Messaging, STS, IAM credentials)..."
gcloud services enable fcm.googleapis.com sts.googleapis.com iamcredentials.googleapis.com iam.googleapis.com --project "$P"

dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT
echo "2/6  Making the signing key pair..."
openssl genrsa -out "$dir/rsa.pem" 2048 2>/dev/null
openssl pkcs8 -topk8 -nocrypt -in "$dir/rsa.pem" -out "$dir/key.pem"
mod="$(openssl rsa -in "$dir/rsa.pem" -noout -modulus | sed 's/^Modulus=//')"
"$PY" - "$mod" "$KID" > "$dir/jwks.json" <<'PYEOF'
import base64, json, sys
n = bytes.fromhex(sys.argv[1])
b = lambda x: base64.urlsafe_b64encode(x).rstrip(b'=').decode()
print(json.dumps({"keys": [{"kty": "RSA", "alg": "RS256", "use": "sig", "kid": sys.argv[2], "n": b(n), "e": "AQAB"}]}))
PYEOF

echo "3/6  The workload identity pool '$POOL' and its provider '$PROV'..."
if ! gcloud iam workload-identity-pools describe "$POOL" --location=global --project "$P" >/dev/null 2>&1; then
  gcloud iam workload-identity-pools create "$POOL" --location=global --project "$P" \
    --display-name="Bluemoon push" --description="Supabase cheer-push function sends Cheer notifications"
fi
args=(--location=global --project "$P" --workload-identity-pool="$POOL" --issuer-uri="$ISSUER" \
  --allowed-audiences="$AUD" --attribute-mapping="google.subject=assertion.sub" \
  --attribute-condition="assertion.sub == '$SUBJECT'" --jwk-json-path="$dir/jwks.json")
if gcloud iam workload-identity-pools providers describe "$PROV" --location=global --project "$P" --workload-identity-pool="$POOL" >/dev/null 2>&1; then
  gcloud iam workload-identity-pools providers update-oidc "$PROV" "${args[@]}"
else
  gcloud iam workload-identity-pools providers create-oidc "$PROV" "${args[@]}" --display-name="Supabase cheer-push"
fi

echo "4/6  The service account '$SA' (sends Cloud Messaging only)..."
email="$SA@$P.iam.gserviceaccount.com"
if ! gcloud iam service-accounts describe "$email" --project "$P" >/dev/null 2>&1; then
  gcloud iam service-accounts create "$SA" --project "$P" --display-name="Bluemoon push" \
    --description="Sends Cheer notifications through Firebase Cloud Messaging; no keys"
  sleep 5
fi
gcloud projects add-iam-policy-binding "$P" --member="serviceAccount:$email" \
  --role=roles/firebasecloudmessaging.admin --condition=None >/dev/null

echo "5/6  Letting only the Supabase function act as it..."
gcloud iam service-accounts add-iam-policy-binding "$email" --project "$P" --role=roles/iam.workloadIdentityUser \
  --member="principal://iam.googleapis.com/projects/$N/locations/global/workloadIdentityPools/$POOL/subject/$SUBJECT" >/dev/null

echo "6/6  The private key for Supabase..."
# one line (base64 of the key file), so it pastes cleanly into Supabase's secret field
line="$(base64 < "$dir/key.pem" | tr -d '\n')"
echo
if command -v pbcopy >/dev/null 2>&1; then
  printf '%s' "$line" | pbcopy
  echo "Done. The private key is now on your clipboard (it is not saved anywhere on this Mac)."
else
  # Google Cloud Shell (in the browser) has no clipboard command: show it once, to select and copy
  echo "Done. Copy the private key: the ONE long line between the two lines of dashes (it is saved nowhere)."
  echo "----------------------------------------------------------------"
  echo "$line"
  echo "----------------------------------------------------------------"
fi
echo "Paste it in Supabase: Dashboard > Edge Functions > Secrets > Add new secret"
echo "   Name:  PUSH_SIGNING_KEY"
echo "   Value: (paste)"
