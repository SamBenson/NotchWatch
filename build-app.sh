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

# Build AppIcon.icns from the source PNGs in AppIcons/ and drop it into Resources.
ICONSRC="AppIcons/Assets.xcassets/AppIcon.appiconset"
if [[ -d "$ICONSRC" ]]; then
    echo "▸ Building app icon…"
    ICONSET="$(mktemp -d)/AppIcon.iconset"
    mkdir -p "$ICONSET"
    cp "$ICONSRC/16.png"   "$ICONSET/icon_16x16.png"
    cp "$ICONSRC/32.png"   "$ICONSET/icon_16x16@2x.png"
    cp "$ICONSRC/32.png"   "$ICONSET/icon_32x32.png"
    cp "$ICONSRC/64.png"   "$ICONSET/icon_32x32@2x.png"
    cp "$ICONSRC/128.png"  "$ICONSET/icon_128x128.png"
    cp "$ICONSRC/256.png"  "$ICONSET/icon_128x128@2x.png"
    cp "$ICONSRC/256.png"  "$ICONSET/icon_256x256.png"
    cp "$ICONSRC/512.png"  "$ICONSET/icon_256x256@2x.png"
    cp "$ICONSRC/512.png"  "$ICONSET/icon_512x512.png"
    cp "$ICONSRC/1024.png" "$ICONSET/icon_512x512@2x.png"
    iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
    rm -rf "$(dirname "$ICONSET")"
fi

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>             <string>NotchWatch</string>
    <key>CFBundleDisplayName</key>      <string>NotchWatch</string>
    <key>CFBundleIdentifier</key>       <string>com.sam.notchwatch</string>
    <key>CFBundleExecutable</key>       <string>NotchWatch</string>
    <key>CFBundleIconFile</key>         <string>AppIcon</string>
    <key>CFBundleIconName</key>         <string>AppIcon</string>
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
