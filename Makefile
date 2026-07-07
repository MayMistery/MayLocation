.PHONY: all clean run debug release

SHELL := /bin/bash
ROOT := $(shell pwd)
APP := $(ROOT)/MayLocation.app
CONTENTS := $(APP)/Contents
BUILD_DEBUG := $(ROOT)/.build/debug
BUILD_RELEASE := $(ROOT)/.build/release

all: debug

debug:
	@echo "🔨 Building MayLocation (debug)..."
	@swift build --package-path "$(ROOT)"
	@$(MAKE) --no-print-directory bundle BUILD_DIR="$(BUILD_DEBUG)"
	@echo "✅ $(APP)"

release:
	@echo "🔨 Building MayLocation (release)..."
	@swift build -c release --package-path "$(ROOT)"
	@$(MAKE) --no-print-directory bundle BUILD_DIR="$(BUILD_RELEASE)"
	@echo "✅ $(APP)"

bundle:
	@rm -rf "$(APP)"
	@mkdir -p "$(CONTENTS)/MacOS" "$(CONTENTS)/Frameworks" "$(CONTENTS)/Resources"
	@cp "$(BUILD_DIR)/MayLocation" "$(CONTENTS)/MacOS/"
	@cp "$(BUILD_DIR)/libMayHook.dylib" "$(CONTENTS)/Frameworks/"
	@cp "$(ROOT)/Resources/Info.plist" "$(CONTENTS)/"
	@cp "$(ROOT)/Resources/AppIcon.icns" "$(CONTENTS)/Resources/" 2>/dev/null || true
	@codesign --force --sign - --entitlements "$(ROOT)/Resources/MayLocation.entitlements" "$(CONTENTS)/Frameworks/libMayHook.dylib"
	@codesign --force --sign - --entitlements "$(ROOT)/Resources/MayLocation.entitlements" "$(APP)"

run: debug
	@open "$(APP)"

clean:
	@rm -rf "$(APP)" .build
	@echo "🧹 Clean"

inject-test: debug
	@echo "━━━ Injection Test ━━━"
	@swiftc poc/target/main.swift -o poc/build/target -framework CoreLocation -framework Foundation 2>/dev/null
	@codesign --force --sign - --entitlements poc/target/target.entitlements poc/build/target 2>/dev/null
	@DYLD_INSERT_LIBRARIES="$(BUILD_DEBUG)/libMayHook.dylib" poc/build/target
