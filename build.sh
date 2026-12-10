#!/bin/bash
set -e

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="MotionDrop"
BUILD_DIR="$PROJECT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES_DIR="$CONTENTS/Resources"

echo "===> Cleaning build directory..."
rm -rf "$BUILD_DIR"
mkdir -p "$MACOS_DIR"
mkdir -p "$RESOURCES_DIR"

echo "===> Compiling Swift sources..."
cd "$PROJECT_DIR"
swiftc -O -parse-as-library \
    -target arm64-apple-macos14.0 \
    MotionDrop/App/MotionDropApp.swift \
    MotionDrop/App/AppDelegate.swift \
    MotionDrop/Models/WallpaperItem.swift \
    MotionDrop/Managers/DesktopWallpaperController.swift \
    MotionDrop/Managers/ThumbnailCache.swift \
    MotionDrop/Managers/WallpaperManager.swift \
    MotionDrop/Views/VideoPreviewView.swift \
    MotionDrop/Views/WallpaperRow.swift \
    MotionDrop/Views/URLImportSheet.swift \
    MotionDrop/Views/SettingsView.swift \
    MotionDrop/Views/ContentView.swift \
    -o "$MACOS_DIR/$APP_NAME"

echo "===> Writing Info.plist..."
cat << 'EOF' > "$CONTENTS/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>MotionDrop</string>
    <key>CFBundleIdentifier</key>
    <string>com.motiondrop.app</string>
    <key>CFBundleName</key>
    <string>MotionDrop</string>
    <key>CFBundleDisplayName</key>
    <string>MotionDrop</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsArbitraryLoads</key>
        <true/>
    </dict>
</dict>
</plist>
EOF

echo "===> Writing PkgInfo..."
echo -n "APPL????" > "$CONTENTS/PkgInfo"

echo "===> Copying Resources..."
if [ -f "$PROJECT_DIR/MotionDrop/Resources/AppIcon.icns" ]; then
    cp "$PROJECT_DIR/MotionDrop/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
fi

echo "===> Code signing..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "===> Successfully built $APP_BUNDLE!"
