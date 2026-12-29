APP_NAME := IPvFoo
SWIFT_MK_RELEASE_TAG := 26.12.29-pre.202612290005+4612d52
SWIFT_MK_BASE_URL := https://raw.githubusercontent.com/agoodkind/swift-makefile/agoodkind/engine-in-binary
SWIFT_XCODE_GENERATOR := tuist
SWIFT_XCODE_WORKSPACE := $(APP_NAME).xcworkspace
SWIFT_XCODE_SCHEME := $(APP_NAME)
SWIFT_XCODE_CONFIGURATION ?= Release
SWIFT_TEST_CMD = "$(SWIFT_MK_BIN)" toolchain test --scheme IPvFooTests --derived-data-path .derived-data
# Tuist generates only the test target during testing. Restore all targets for lint.
SWIFT_TEST_CMD += && "$(SWIFT_MK_BIN)" toolchain generate --generator $(SWIFT_XCODE_GENERATOR)
SWIFT_MK_REQUIRED_SETTINGS := DEVELOPMENT_TEAM
ifeq ($(TUIST_DISTRIBUTION_SIGNING),1)
export SWIFT_MK_SIGN_IDENTITY := Apple Distribution
export CODE_SIGN_STYLE := Manual
else ifeq ($(strip $(CODE_SIGN_IDENTITY)),)
SWIFT_MK_SIGN_IDENTITY ?= Apple Development
SWIFT_MK_SIGN_STYLE ?= Automatic
endif
SWIFT_MK_BUILD_INPUTS := $(wildcard ../src/*.js ../src/*.html ../src/*.png ../src/generated_icons/* Entitlements/* Scripts/*) ../src/manifest/safari-manifest.json
SWIFT_MK_BUILD_PRODUCTS := .derived-data/Build/Products/$(SWIFT_XCODE_CONFIGURATION)/$(APP_NAME).app
SWIFT_CLEAN_CMD := rm -rf Products Derived $(SWIFT_XCODE_WORKSPACE) $(APP_NAME).xcodeproj
SWIFT_MK_RELEASE_BUILD_CMD := $(MAKE) _SWIFT_MK_PROVISIONED=1 release-assets
SWIFT_MK_DIST_DIR := dist

include bootstrap.mk
.DEFAULT_GOAL := check

APP := Products/$(APP_NAME).app
DMG := Products/$(APP_NAME)-$(SWIFT_XCODE_CONFIGURATION).dmg
STAGE := .derived-data/dmg
VERSION := $(or $(RELEASE_TAG),$(CURRENT_PROJECT_VERSION),$(SWIFT_XCODE_CONFIGURATION))

.PHONY: ci-provision
ci-provision:
	cd .. && bundle install
	cd .. && bundle exec fastlane ios ci_provision

.PHONY: app app-bundle dmg release-assets
app: app-bundle

app-bundle: build
	mkdir -p Products
	rm -rf "$(APP)"
	ditto "$(SWIFT_MK_BUILD_PRODUCTS)" "$(APP)"
ifneq ($(strip $(CODE_SIGN_IDENTITY)),)
	"$(SWIFT_MK_BIN)" codesign-run --preserve-metadata identifier,entitlements,flags "$(APP)"
endif

dmg: app
	rm -rf "$(STAGE)"
	mkdir -p "$(STAGE)"
	ditto "$(APP)" "$(STAGE)/$(APP_NAME).app"
	ln -s /Applications "$(STAGE)/Applications"
	hdiutil create -volname "$(APP_NAME)" -srcfolder "$(STAGE)" -fs HFS+ -format UDZO -ov "$(DMG)"
ifneq ($(strip $(CODE_SIGN_IDENTITY)),)
	"$(SWIFT_MK_BIN)" codesign-run --mode dmg "$(DMG)"
endif

release-assets: dmg
	mkdir -p "$(SWIFT_MK_DIST_DIR)"
	cp "$(DMG)" "$(SWIFT_MK_DIST_DIR)/$(APP_NAME)-$(VERSION).dmg"
