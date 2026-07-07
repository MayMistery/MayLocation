#!/bin/bash
set -e

POC_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$POC_DIR/build"
mkdir -p "$BUILD_DIR"

echo "🔨 Building POC components..."
echo ""

# 1. Build target app (with permissive entitlements for testing)
echo "📦 [1/3] Building target app..."
swiftc "$POC_DIR/target/main.swift" \
    -o "$BUILD_DIR/target" \
    -framework CoreLocation \
    -framework Foundation
codesign --force --sign - \
    --entitlements "$POC_DIR/target/target.entitlements" \
    "$BUILD_DIR/target"
echo "   ✅ target built"

# 2. Build hook dylib
echo "📦 [2/3] Building libMayHook.dylib..."
swiftc "$POC_DIR/hook/MayHook.swift" \
    -o "$BUILD_DIR/libMayHook.dylib" \
    -emit-library \
    -module-name MayHook \
    -framework CoreLocation \
    -framework Foundation
codesign --force --sign - "$BUILD_DIR/libMayHook.dylib"
echo "   ✅ libMayHook.dylib built"

# 3. Build injector
echo "📦 [3/3] Building injector..."
swiftc "$POC_DIR/injector/main.swift" \
    -o "$BUILD_DIR/injector" \
    -framework Foundation
codesign --force --sign - \
    --entitlements "$POC_DIR/injector/injector.entitlements" \
    "$BUILD_DIR/injector"
echo "   ✅ injector built"

echo ""
echo "✅ All components built in: $BUILD_DIR"
echo ""
echo "═══════════════════════════════════════════════════════"
echo "  VERIFICATION STEPS:"
echo "═══════════════════════════════════════════════════════"
echo ""
echo "  Step 1: Test hook via DYLD_INSERT_LIBRARIES"
echo "  ─────────────────────────────────────────────"
echo "  DYLD_INSERT_LIBRARIES=$BUILD_DIR/libMayHook.dylib $BUILD_DIR/target"
echo ""
echo "  Step 2: Test task_for_pid (requires DevToolsSecurity)"
echo "  ─────────────────────────────────────────────"
echo "  Terminal A: $BUILD_DIR/target"
echo "  Terminal B: $BUILD_DIR/injector <PID>"
echo ""
echo "  Step 3: Send fake coordinates"
echo "  ─────────────────────────────────────────────"
echo "  echo '35.6762,139.6503,40' | nc -U /tmp/maylocation.sock"
echo "═══════════════════════════════════════════════════════"
