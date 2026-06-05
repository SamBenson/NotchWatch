#!/bin/bash
# Build a universal NotchWatch.app, sign it with your Developer ID, notarize it
# with Apple, staple the ticket, and produce a distributable NotchWatch.zip.
#
# One-time setup (creates a keychain profile named "notarytool"):
#   xcrun notarytool store-credentials notarytool \
#       --apple-id "you@example.com" --team-id "TEAMID"
#   (paste an app-specific password from https://account.apple.com → Sign-In & Security)
#
# Usage:
#   SIGN="Developer ID Application: Your Name (TEAMID)" ./release.sh
#
# Env:
#   SIGN     required — your Developer ID Application identity
#   PROFILE  notarytool keychain profile name (default: notarytool)
#   OUT      output zip path (default: ./NotchWatch.zip)
set -euo pipefail
cd "$(dirname "$0")"

: "${SIGN:?Set SIGN to your Developer ID Application identity, e.g. SIGN=\"Developer ID Application: Name (TEAMID)\"}"
PROFILE="${PROFILE:-notarytool}"
OUT="${OUT:-$PWD/NotchWatch.zip}"

# 1. Build a universal, Developer-ID-signed bundle into a temp dir.
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
echo "▸ Building universal signed bundle…"
UNIVERSAL=1 DEST="$TMP" SIGN="$SIGN" ./build-app.sh
APP="$TMP/NotchWatch.app"

# 2. Zip for submission (ditto preserves the bundle + signature).
echo "▸ Zipping for notarization…"
ditto -c -k --keepParent "$APP" "$OUT"

# 3. Submit to Apple and wait for the verdict.
echo "▸ Submitting to Apple notary service (this can take a few minutes)…"
xcrun notarytool submit "$OUT" --keychain-profile "$PROFILE" --wait

# 4. Staple the ticket onto the .app, then re-zip the stapled bundle.
echo "▸ Stapling ticket…"
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"
spctl --assess --type execute --verbose "$APP"

rm -f "$OUT"
ditto -c -k --keepParent "$APP" "$OUT"

echo "✓ Notarized, stapled release ready: $OUT"
