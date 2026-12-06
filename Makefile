# Nocturne — build, bundle and run without Xcode's GUI.

APP_NAME    := Nocturne
BUNDLE_NAME := Nocturne
BUNDLE_ID   := io.github.bcollard.Nocturne
VERSION     ?= 1.0.0
BUILD       ?= $(shell git rev-list --count HEAD 2>/dev/null || echo 1)
CONFIG      := release

# Sign with a Developer ID certificate when the keychain has one, falling back
# to an ad-hoc signature. Nocturne needs no TCC permission, so an ad-hoc build
# runs fine locally; only distribution needs Developer ID and notarization.
#
# Override with:  make app SIGN_IDENTITY="Developer ID Application: ..."
SIGN_IDENTITY ?= $(shell security find-identity -p codesigning -v 2>/dev/null \
                   | grep "Developer ID Application" | head -1 \
                   | sed -E 's/.*"(.*)"/\1/')
ifeq ($(strip $(SIGN_IDENTITY)),)
SIGN_IDENTITY := -
endif

# UNIVERSAL=1 builds arm64 + x86_64 in one binary (releases do this). By default
# `make` builds only for the Mac it runs on, which is faster for development.
UNIVERSAL   ?= 0
ifeq ($(UNIVERSAL),1)
SWIFT_ARCHS := --arch arm64 --arch x86_64
BUILD_DIR   := .build/apple/Products/Release
else
SWIFT_ARCHS :=
BUILD_DIR   := .build/$(CONFIG)
endif
DIST_DIR    := dist
APP_BUNDLE  := $(DIST_DIR)/$(BUNDLE_NAME).app
CONTENTS    := $(APP_BUNDLE)/Contents
MACOS_DIR   := $(CONTENTS)/MacOS
RES_DIR     := $(CONTENTS)/Resources
ICONSET     := $(DIST_DIR)/AppIcon.iconset
HELPER_NAME := NocturneHelper
HELPER_ID   := $(BUNDLE_ID).helper
HELPER_PLIST := $(BUNDLE_ID).helper.plist
DAEMONS_DIR := $(CONTENTS)/Library/LaunchDaemons

# Sign the helper first, then the app (codesign is not --deep). $(1) is the
# timestamp flag: none for local builds, a secure one for notarization.
define sign_bundle
	codesign --force $(1) --sign "$(SIGN_IDENTITY)" \
		--identifier $(HELPER_ID) \
		--options runtime \
		"$(MACOS_DIR)/$(HELPER_NAME)"
	codesign --force $(1) --sign "$(SIGN_IDENTITY)" \
		--identifier $(BUNDLE_ID) \
		--entitlements Resources/$(APP_NAME).entitlements \
		--options runtime \
		"$(APP_BUNDLE)"
endef

.PHONY: all build test app icon run install uninstall clean relaunch requirement notarize package release

all: app

## Compile the executable only.
build:
	swift build -c $(CONFIG) $(SWIFT_ARCHS)

## Run the unit tests.
test:
	swift test

## Render AppIcon.icns from Tools/make_icon.swift.
icon: $(DIST_DIR)/AppIcon.icns

$(DIST_DIR)/AppIcon.icns: Tools/make_icon.swift
	@mkdir -p $(DIST_DIR)
	@rm -rf $(ICONSET)
	swift Tools/make_icon.swift $(ICONSET)
	iconutil -c icns -o $@ $(ICONSET)
	@rm -rf $(ICONSET)

## Assemble a runnable .app bundle in dist/.
app: build $(DIST_DIR)/AppIcon.icns
	@rm -rf "$(APP_BUNDLE)"
	@mkdir -p "$(MACOS_DIR)" "$(RES_DIR)"
	@mkdir -p "$(DAEMONS_DIR)"
	cp "$(BUILD_DIR)/$(APP_NAME)" "$(MACOS_DIR)/$(APP_NAME)"
	cp "$(BUILD_DIR)/$(HELPER_NAME)" "$(MACOS_DIR)/$(HELPER_NAME)"
	cp "Resources/$(HELPER_PLIST)" "$(DAEMONS_DIR)/$(HELPER_PLIST)"
	cp "$(DIST_DIR)/AppIcon.icns" "$(RES_DIR)/AppIcon.icns"
	sed -e 's/__VERSION__/$(VERSION)/' -e 's/__BUILD__/$(BUILD)/' \
		Resources/Info.plist > "$(CONTENTS)/Info.plist"
	$(call sign_bundle,--timestamp=none)
	@echo "Built $(APP_BUNDLE)"
	@if [ "$(SIGN_IDENTITY)" = "-" ]; then \
		echo "  Signed ad-hoc (no Developer ID certificate found)."; \
	else \
		echo "  Signed with: $(SIGN_IDENTITY)"; \
	fi

## Print what macOS will match this app against for Gatekeeper purposes.
requirement: app
	@codesign -d -r- "$(APP_BUNDLE)" 2>&1 | sed 's/^/  /'

## Notarize for distribution outside the App Store. Needs a stored keychain
## profile:  xcrun notarytool store-credentials NOTARY --apple-id <id> \
##             --team-id <team> --password <app-specific-password>
NOTARY_PROFILE ?= NOTARY
# CI has no keychain profile; it passes --apple-id, --team-id and --password.
NOTARY_ARGS    ?= --keychain-profile "$(NOTARY_PROFILE)"
notarize: app
	@test "$(SIGN_IDENTITY)" != "-" || { echo "notarization needs a Developer ID certificate"; exit 1; }
	# `make app` signs with --timestamp=none so local builds work offline, but
	# the notary service rejects anything without a secure timestamp.
	$(call sign_bundle,--timestamp)
	ditto -c -k --keepParent "$(APP_BUNDLE)" "$(DIST_DIR)/$(APP_NAME).zip"
	xcrun notarytool submit "$(DIST_DIR)/$(APP_NAME).zip" $(NOTARY_ARGS) --wait
	xcrun stapler staple "$(APP_BUNDLE)"
	@echo "Notarized and stapled $(APP_BUNDLE)"

## The file Homebrew and the GitHub release ship: the built app, zipped the way
## macOS expects (ditto keeps signatures and extended attributes intact), plus a
## checksum. Run after `notarize` so the stapled app is what gets zipped.
RELEASE_ZIP := $(DIST_DIR)/$(BUNDLE_NAME)-$(VERSION).zip
package:
	@test -d "$(APP_BUNDLE)" || { echo "no $(APP_BUNDLE): run make app (or make release) first"; exit 1; }
	rm -f "$(RELEASE_ZIP)" "$(RELEASE_ZIP).sha256"
	ditto -c -k --keepParent "$(APP_BUNDLE)" "$(RELEASE_ZIP)"
	cd "$(DIST_DIR)" && shasum -a 256 "$(notdir $(RELEASE_ZIP))" > "$(notdir $(RELEASE_ZIP)).sha256"
	@echo "Packaged $(RELEASE_ZIP)"; cat "$(RELEASE_ZIP).sha256"

## Everything a release needs: universal, signed, notarized, stapled, zipped.
##   make release VERSION=1.2.3
release:
	$(MAKE) UNIVERSAL=1 notarize
	$(MAKE) package

## Build and launch, replacing any running copy.
run: relaunch

relaunch: app
	@pkill -f "$(BUNDLE_NAME).app" 2>/dev/null || true
	open "$(APP_BUNDLE)"

## Copy into /Applications.
install: app
	@rm -rf "/Applications/$(BUNDLE_NAME).app"
	cp -R "$(APP_BUNDLE)" "/Applications/$(BUNDLE_NAME).app"
	@echo "Installed to /Applications/$(BUNDLE_NAME).app"

uninstall:
	@pkill -f "$(BUNDLE_NAME).app" 2>/dev/null || true
	rm -rf "/Applications/$(BUNDLE_NAME).app"

clean:
	rm -rf .build $(DIST_DIR)
