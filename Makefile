export DEVELOPER_DIR ?= /Applications/Xcode.app/Contents/Developer

# Ad-hoc signing by default. macOS ties permissions like Input Monitoring to the signature,
# and an ad-hoc signature changes on every build, so you'd have to grant access again each
# time. Set SIGN_IDENTITY to a stable certificate in Local.mk (gitignored) to avoid that:
#   SIGN_IDENTITY = My Self-Signed Cert
SIGN_IDENTITY ?= -
-include Local.mk

XCB = xcodebuild -scheme LeadKey -destination 'platform=macOS' -derivedDataPath build \
	CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$(SIGN_IDENTITY)"
APP = build/Build/Products/Debug/LeadKey.app
FILTER = grep -v -e SourcePackages -e iOSSimulator || true

.PHONY: generate build test run install clean

generate:
	@xcodegen generate -q

build: generate
	@$(XCB) build 2>&1 | grep -E "error:|warning:|\*\* BUILD" | $(FILTER)

test: generate
	@$(XCB) test 2>&1 | grep -E "error:|✔|✘|\*\* TEST" | $(FILTER)

run: build
	@pkill -x LeadKey || true
	@open $(APP)

# Release build copied to /Applications, replacing (and relaunching) any running copy.
install: generate
	@$(XCB) -configuration Release build 2>&1 | grep -E "error:|\*\* BUILD" | $(FILTER)
	@osascript -e 'quit app "LeadKey"' 2>/dev/null || true
	@while pgrep -xq LeadKey; do sleep 0.2; done
	@rm -rf /Applications/LeadKey.app
	@ditto build/Build/Products/Release/LeadKey.app /Applications/LeadKey.app
	@echo "Installed to /Applications/LeadKey.app"
	@open /Applications/LeadKey.app

clean:
	rm -rf build LeadKey.xcodeproj
