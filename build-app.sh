#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/StageCam.app"
VERSION="${VERSION:-1.0.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
PACKAGE=false

for arg in "$@"; do
  case "$arg" in
    --package) PACKAGE=true ;;
    *) echo "Unknown argument: $arg" >&2; exit 1 ;;
  esac
done

cd "$ROOT"
swift build -c release

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp ".build/release/StageCam" "$APP/Contents/MacOS/StageCam"
if [ -f "$ROOT/Resources/AppIcon.icns" ]; then
  cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>StageCam</string>
    <key>CFBundleExecutable</key>
    <string>StageCam</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>host.benign.StageCam</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>StageCam</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSCameraUsageDescription</key>
    <string>StageCam requires camera access to display your Mac camera and iPhone Continuity Camera in a floating demo window.</string>
    <key>NSCameraUseContinuityCameraDeviceType</key>
    <true/>
    <key>NSCameraUseExternalDeviceType</key>
    <true/>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP"
echo "Built and signed: $APP (v${VERSION})"

if [ "$PACKAGE" = true ]; then
  ARCH="$(uname -m)"
  DIST="$ROOT/dist"
  mkdir -p "$DIST"

  ZIP_PATH="$DIST/StageCam-v${VERSION}-macos-${ARCH}.zip"
  rm -f "$ZIP_PATH"
  ditto -c -k --keepParent "$APP" "$ZIP_PATH"

  DMG_STAGE="$DIST/dmg-stage"
  DMG_PATH="$DIST/StageCam-v${VERSION}-macos-${ARCH}.dmg"
  rm -rf "$DMG_STAGE" "$DMG_PATH"
  mkdir -p "$DMG_STAGE"
  cp -R "$APP" "$DMG_STAGE/StageCam.app"
  ln -s /Applications "$DMG_STAGE/Applications"
  hdiutil create -volname "StageCam" -srcfolder "$DMG_STAGE" -ov -format UDZO "$DMG_PATH" >/dev/null
  rm -rf "$DMG_STAGE"

  (cd "$DIST" && shasum -a 256 "$(basename "$ZIP_PATH")" "$(basename "$DMG_PATH")" > SHA256SUMS.txt)
  echo "Packaged release artifacts in $DIST"
fi
