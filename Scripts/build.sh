#!/bin/bash
set -e

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT/.build/release"
APP_DIR="$ROOT/MayLocation.app"
CONTENTS="$APP_DIR/Contents"

echo "🔨 Building MayLocation..."

# Build release
swift build -c release --package-path "$ROOT" 2>&1

# Create app bundle
rm -rf "$APP_DIR"
mkdir -p "$CONTENTS/MacOS"
mkdir -p "$CONTENTS/Frameworks"
mkdir -p "$CONTENTS/Resources"

# Copy binaries
cp "$BUILD_DIR/MayLocation" "$CONTENTS/MacOS/"

# Find and copy the hook dylib (could be libMayHook.dylib or libMayHookC.dylib)
if [ -f "$BUILD_DIR/libMayHook.dylib" ]; then
    cp "$BUILD_DIR/libMayHook.dylib" "$CONTENTS/Frameworks/"
fi
# Also copy C hooks library if separate
if [ -f "$BUILD_DIR/libMayHookC.dylib" ]; then
    cp "$BUILD_DIR/libMayHookC.dylib" "$CONTENTS/Frameworks/"
fi

# Copy resources
cp "$ROOT/Resources/Info.plist" "$CONTENTS/"

# Sign
codesign --force --sign - --entitlements "$ROOT/Resources/MayLocation.entitlements" \
    "$CONTENTS/Frameworks/"*.dylib 2>/dev/null || true
codesign --force --sign - --entitlements "$ROOT/Resources/MayLocation.entitlements" \
    "$APP_DIR"

echo "✅ Built: $APP_DIR"
echo "   Run: open $APP_DIR"
