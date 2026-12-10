#!/bin/bash
set -e

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$PROJECT_DIR/build"
APP_BUNDLE="$BUILD_DIR/MotionDrop.app"
DMG_NAME="MotionDrop.dmg"
DMG_PATH="$PROJECT_DIR/$DMG_NAME"
DMG_TEMP_DIR="$PROJECT_DIR/dmg_temp"

echo "===> Step 1: Building MotionDrop.app..."
"$PROJECT_DIR/build.sh"

echo "===> Step 2: Preparing DMG contents..."
rm -rf "$DMG_TEMP_DIR" "$DMG_PATH"
mkdir -p "$DMG_TEMP_DIR"

# Copy App Bundle
cp -R "$APP_BUNDLE" "$DMG_TEMP_DIR/"

# Create Applications symlink
ln -s /Applications "$DMG_TEMP_DIR/Applications"

echo "===> Step 3: Generating DMG with hdiutil..."
hdiutil create \
    -volname "MotionDrop" \
    -srcfolder "$DMG_TEMP_DIR" \
    -ov \
    -format UDZO \
    "$DMG_PATH"

rm -rf "$DMG_TEMP_DIR"

echo "===> Step 4: Verifying DMG..."
hdiutil verify "$DMG_PATH"

echo "===> SUCCESS! MotionDrop.dmg created at: $DMG_PATH"
ls -lh "$DMG_PATH"
