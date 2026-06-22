#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="ClashSpeedbar"
APP_DIR="$ROOT_DIR/dist/$APP_NAME.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RELEASE_BINARY="$ROOT_DIR/.build/release/$APP_NAME"

build_release() {
  if swift build -c release; then
    return 0
  fi

  echo "Plain swift build failed; retrying with local Command Line Tools workaround." >&2

  cp /Library/Developer/CommandLineTools/usr/bin/swift-build /tmp/swift-build
  cp /Library/Developer/CommandLineTools/usr/bin/swift-package /tmp/swift-package
  cp /Library/Developer/CommandLineTools/usr/lib/swift/pm/ManifestAPI/libPackageDescription.dylib /tmp/
  cp -R /Library/Developer/CommandLineTools/usr/lib/swift/pm/ManifestAPI/PackageDescription.swiftmodule /tmp/

  DYLD_FRAMEWORK_PATH="/Library/Developer/CommandLineTools/usr/lib/swift/pm:/Library/Developer/CommandLineTools/usr/lib/swift/pm/llbuild:/Library/Developer/CommandLineTools/usr/lib/swift/pm/SwiftBuild.framework/Versions/A/PlugIns/SWBBuildService.bundle/Contents/Frameworks:/Library/Developer/CommandLineTools/usr/lib/swift/pm/SwiftBuild.framework/Versions/A/PlugIns/SWBBuildSystem.bundle/Contents/Frameworks:/Library/Developer/CommandLineTools/Library/Developer/Frameworks" \
  DYLD_LIBRARY_PATH="/Library/Developer/CommandLineTools/usr/lib:/Library/Developer/CommandLineTools/usr/lib/swift/pm:/Library/Developer/CommandLineTools/Library/Developer/usr/lib:/tmp" \
  /tmp/swift-build --disable-sandbox -c release
}

cd "$ROOT_DIR"
build_release

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR"
cp "$RELEASE_BINARY" "$MACOS_DIR/$APP_NAME"

cat > "$CONTENTS_DIR/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>ClashSpeedbar</string>
    <key>CFBundleIdentifier</key>
    <string>local.wuyingheng.ClashSpeedbar</string>
    <key>CFBundleName</key>
    <string>ClashSpeedbar</string>
    <key>CFBundleDisplayName</key>
    <string>ClashSpeedbar</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

if command -v codesign >/dev/null 2>&1; then
  codesign --force --sign - "$APP_DIR" >/dev/null
fi

echo "Created $APP_DIR"
