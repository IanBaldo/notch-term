APP_NAME := NotchTerminal
BUILD_DIR := .build/release
APP_BUNDLE := build/$(APP_NAME).app

.PHONY: build test app run clean

build:
	swift build

test:
	swift test

app:
	swift build -c release
	rm -rf $(APP_BUNDLE)
	mkdir -p $(APP_BUNDLE)/Contents/MacOS
	mkdir -p $(APP_BUNDLE)/Contents/Resources
	cp $(BUILD_DIR)/$(APP_NAME) $(APP_BUNDLE)/Contents/MacOS/$(APP_NAME)
	cp Support/Info.plist $(APP_BUNDLE)/Contents/Info.plist
	swift Support/generate-icon.swift $(APP_BUNDLE)/Contents/Resources/AppIcon.icns
	codesign --force --sign - $(APP_BUNDLE)

run: app
	open $(APP_BUNDLE)

clean:
	rm -rf .build build
