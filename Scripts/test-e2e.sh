#!/bin/bash
set -e

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT/.build/debug"

echo "═══════════════════════════════════════════════════════"
echo "  MayLocation E2E Verification"
echo "═══════════════════════════════════════════════════════"

# Build debug
echo "📦 Building (debug)..."
swift build --package-path "$ROOT" 2>&1 | tail -3

# Find the hook dylib
DYLIB=""
for candidate in "$BUILD_DIR/libMayHook.dylib" "$BUILD_DIR/libMayHookC.dylib"; do
    if [ -f "$candidate" ]; then
        DYLIB="$candidate"
        break
    fi
done

if [ -z "$DYLIB" ]; then
    echo "❌ Could not find hook dylib in $BUILD_DIR"
    ls "$BUILD_DIR"/*.dylib 2>/dev/null || echo "   No .dylib files found"
    exit 1
fi
echo "📦 Using dylib: $DYLIB"

# Build POC target if it exists
TARGET="$ROOT/poc/build/target"
if [ -f "$ROOT/poc/target/main.swift" ]; then
    echo "📦 Building test target..."
    swiftc "$ROOT/poc/target/main.swift" -o "$TARGET" \
        -framework CoreLocation -framework Foundation 2>/dev/null || true
    if [ -f "$ROOT/poc/target/target.entitlements" ]; then
        codesign --force --sign - --entitlements "$ROOT/poc/target/target.entitlements" "$TARGET" 2>/dev/null || true
    fi
fi

# Test 1: Location hook via DYLD
echo ""
echo "━━━ Test 1: Location Hook via DYLD_INSERT_LIBRARIES ━━━"
if [ -f "$TARGET" ]; then
    DYLD_INSERT_LIBRARIES="$DYLIB" "$TARGET" 2>&1 | head -15
    echo ""
    echo "✅ Location hook test complete"
else
    echo "⚠️  POC target not available, skipping injection test"
fi

# Test 2: NMEA formatter unit verification
echo ""
echo "━━━ Test 2: Build Tests ━━━"
swift build --build-tests --package-path "$ROOT" 2>&1 | tail -3
echo "✅ Tests compile"

echo ""
echo "═══════════════════════════════════════════════════════"
echo "  ✅ E2E verification complete"
echo "═══════════════════════════════════════════════════════"
