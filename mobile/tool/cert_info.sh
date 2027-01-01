#!/usr/bin/env bash
# Prints what China's APP filing (APP备案, iOS) asks about a signed iPhone app: its Bundle ID, and the public key and
# SHA-1 / MD5 fingerprints of the certificate that signed it. All of it is public (anyone with the .ipa can read it).
# Usage: bash cert_info.sh path/to/App.ipa     (macOS: needs codesign; elsewhere pass an extracted DER cert with --cert)
set -euo pipefail
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
if [ "${1:-}" = --cert ]; then cp "$2" "$T/cert0"; BID=${3:-?}
else
  unzip -q "$1" -d "$T"
  APP=$(ls -d "$T"/Payload/*.app | head -1)
  BID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")
  # --extract-certificates=<prefix> writes <prefix>0 (the signing certificate), <prefix>1, ... into the current folder
  (cd "$T" && codesign -d --extract-certificates=cert "$APP" 2>/dev/null)
fi
C="$T/cert0"
[ -s "$C" ] || { echo "Could not read the signing certificate from the app."; ls "$T" >&2; exit 1; }
fp() { openssl x509 -inform DER -in "$C" -noout -fingerprint "-$1" | sed 's/.*=//; s/://g'; }
echo "## 备案 (APP filing): iPhone certificate facts"
echo
echo "- Bundle ID: \`$BID\`"
echo "- Certificate: $(openssl x509 -inform DER -in "$C" -noout -subject | sed 's/^subject= *//')"
echo "- Valid until: $(openssl x509 -inform DER -in "$C" -noout -enddate | sed 's/notAfter=//')"
echo "- SHA-1 fingerprint (证书SHA-1指纹): \`$(fp sha1)\`"
echo "- MD5 fingerprint (证书MD5指纹): \`$(fp md5)\`"
echo "- Public key modulus (公钥, hex):"
echo
echo '```'
openssl x509 -inform DER -in "$C" -noout -modulus | sed 's/^Modulus=//'
echo '```'
echo
echo "- Public key (PEM):"
echo
echo '```'
openssl x509 -inform DER -in "$C" -noout -pubkey
echo '```'
