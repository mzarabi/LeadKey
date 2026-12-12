export DEVELOPER_DIR ?= /Applications/Xcode.app/Contents/Developer
XCB = xcodebuild -scheme LeadKey -destination 'platform=macOS' -derivedDataPath build
APP = build/Build/Products/Debug/LeadKey.app

.PHONY: generate build test run clean

generate:
	@xcodegen generate -q

build: generate
	@$(XCB) build 2>&1 | grep -E "error:|warning:|\*\* BUILD" | grep -v -e SourcePackages -e iOSSimulator || true

test: generate
	@$(XCB) test 2>&1 | grep -E "error:|✔|✘|\*\* TEST" | grep -v -e SourcePackages -e iOSSimulator || true

run: build
	-pkill -x LeadKey
	open $(APP)

clean:
	rm -rf build LeadKey.xcodeproj
