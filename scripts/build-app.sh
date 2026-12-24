#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="CleaningTime"
BUNDLE_ID="com.cleaningtime.app"
VERSION="1.0.0"
BUILD_NUMBER="1"

DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/${APP_NAME}.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

cd "$ROOT_DIR"

echo "==> Building ${APP_NAME} (release)..."
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
EXECUTABLE_PATH="$BIN_DIR/${APP_NAME}"
RESOURCE_BUNDLE_NAME="${APP_NAME}_${APP_NAME}.bundle"
RESOURCE_BUNDLE_PATH="$BIN_DIR/${RESOURCE_BUNDLE_NAME}"
ICON_SOURCE_PATH="$ROOT_DIR/Sources/CleaningTimeApp/Resources/Assets/AppIcon.icns"

if [[ ! -x "$EXECUTABLE_PATH" ]]; then
    echo "Error: Release executable not found at $EXECUTABLE_PATH" >&2
    exit 1
fi

if [[ ! -d "$RESOURCE_BUNDLE_PATH" ]]; then
    echo "Error: SwiftPM resource bundle not found at $RESOURCE_BUNDLE_PATH" >&2
    exit 1
fi

echo "==> Assembling ${APP_BUNDLE}..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$EXECUTABLE_PATH" "$MACOS_DIR/${APP_NAME}"
chmod +x "$MACOS_DIR/${APP_NAME}"

cp -R "$RESOURCE_BUNDLE_PATH" "$RESOURCES_DIR/${RESOURCE_BUNDLE_NAME}"

if [[ -f "$ICON_SOURCE_PATH" ]]; then
    cp "$ICON_SOURCE_PATH" "$RESOURCES_DIR/AppIcon.icns"
else
    echo "Warning: AppIcon.icns not found at $ICON_SOURCE_PATH" >&2
fi

printf 'APPL????' > "$CONTENTS_DIR/PkgInfo"

cat > "$CONTENTS_DIR/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSAccessibilityUsageDescription</key>
    <string>CleaningTime needs Accessibility permission to safely lock keyboard, trackpad, and mouse input while you clean your Mac.</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 CleaningTime. All rights reserved.</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
PLIST

plutil -lint "$CONTENTS_DIR/Info.plist" >/dev/null

# Remove extended attributes (e.g., Finder info / quarantine) before codesigning
xattr -cr "$APP_BUNDLE" 2>/dev/null || true

echo "==> Ad-hoc codesigning ${APP_BUNDLE}..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "==> Verifying code signature..."
codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

APP_SIZE="$(du -sh "$APP_BUNDLE" | awk '{print $1}')"
echo "==> Done! Created ${APP_BUNDLE} (${APP_SIZE})"
