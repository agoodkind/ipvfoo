################################################################################
# Xcode project
################################################################################

APP_NAME := IPvFoo

-include Config/local.xcconfig

SWIFT_MK_MODULES          := swift-build.mk swift-app.mk
SWIFT_XCODE_GENERATOR     := tuist
SWIFT_XCODE_WORKSPACE     := $(APP_NAME).xcworkspace
SWIFT_XCODE_SCHEME        := $(APP_NAME)
SWIFT_XCODE_CONFIGURATION ?= Release

################################################################################
# App packaging
################################################################################

SWIFT_APP_NAME          := $(APP_NAME)
SWIFT_APP_CONFIGURATION := $(SWIFT_XCODE_CONFIGURATION)
SWIFT_APP_BUILD_DIR     := .derived-data
SWIFT_APP_PRODUCTS_DIR  := Products

################################################################################
# Lint scope
################################################################################

SWIFT_SOURCE_DIRS        := App Extension Mobile Proxy Shared Tests
SWIFT_FORMAT_TARGETS     := $(SWIFT_SOURCE_DIRS) Project.swift Tuist.swift
SWIFTLINT_TARGETS        := $(SWIFT_FORMAT_TARGETS)
SWIFTCHECK_EXTRA_TARGETS := $(SWIFT_FORMAT_TARGETS)

################################################################################
# Clean
################################################################################

SWIFT_CLEAN_CMD := rm -rf $(SWIFT_APP_BUILD_DIR) $(SWIFT_APP_PRODUCTS_DIR) Derived \
	$(SWIFT_XCODE_WORKSPACE) $(APP_NAME).xcodeproj

include bootstrap.mk

.DEFAULT_GOAL := check
