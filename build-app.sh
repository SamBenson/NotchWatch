#!/bin/bash
# Build NotchWatch.app from source: release build -> bundle -> ad-hoc codesign.
# Usage: ./build-app.sh            (build into ~/Applications, native arch)
#        DEST=/Applications ./build-app.sh
#        UNIVERSAL=1 ./build-app.sh   (build a universal arm64 + x86_64 binary)
#        SIGN="Developer ID Application: …" ./build-app.sh   (sign with your dev identity)
set -euo pipefail

cd "$(dirname "$0")"
DEST="${DEST:-$HOME/Applications}"
APP="$DEST/NotchWatch.app"
SIGN="${SIGN:--}"   # codesign identity; defaults to ad-hoc ("-")

echo "▸ Building release binary…"
if [[ "${UNIVERSAL:-0}" == "1" ]]; then
    swift build -c release --arch arm64 --arch x86_64
    BIN=".build/apple/Products/Release/NotchWatch"
else
    swift build -c release
    BIN=".build/release/NotchWatch"
fi

echo "▸ Assembling bundle at $APP …"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/NotchWatch"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>             <string>NotchWatch</string>
    <key>CFBundleDisplayName</key>      <string>NotchWatch</string>
    <key>CFBundleIdentifier</key>       <string>com.sam.notchwatch</string>
    <key>CFBundleExecutable</key>       <string>NotchWatch</string>
    <key>CFBundlePackageType</key>      <string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key>          <string>1</string>
    <key>LSMinimumSystemVersion</key>   <string>14.0</string>
    <key>LSUIElement</key>              <true/>
    <key>NSHighResolutionCapable</key>  <true/>
</dict>
</plist>
PLIST

echo "▸ Codesigning ($SIGN)…"
if [[ "$SIGN" == "-" ]]; then
    codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true
else
    codesign --force --options runtime --timestamp --sign "$SIGN" "$APP"
fi

# If a copy is already running from this bundle, restart it.
if pgrep -f "NotchWatch.app/Contents/MacOS/NotchWatch" >/dev/null; then
    echo "▸ Restarting running instance…"
    pkill -f "NotchWatch.app/Contents/MacOS/NotchWatch" || true
    sleep 0.5
    open "$APP"
fi

echo "✓ Built $APP"
