export DEVELOPER_DIR ?= /Applications/Xcode.app/Contents/Developer

# Ad-hoc signing by default, so anyone can build. A stable identity keeps macOS permissions across
# builds, and `make release` requires a Developer ID one. Set it in Local.mk (gitignored):
#   SIGN_IDENTITY = Developer ID Application: Your Name (TEAMID)
SIGN_IDENTITY ?= -
-include Local.mk

XCB = xcodebuild -scheme LeadKey -destination 'platform=macOS' -derivedDataPath build.noindex \
	CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$(SIGN_IDENTITY)"
APP = build.noindex/Build/Products/Debug/LeadKey.app

# Run xcodebuild, show only the lines matching $(2), and exit with xcodebuild's own status so a
# failed build stops make (a plain pipe into grep would hide the failure).
define run_xcb
log=$$(mktemp); $(XCB) $(1) >$$log 2>&1; status=$$?; \
grep -E "$(2)" $$log | grep -v -e SourcePackages -e iOSSimulator; rm -f $$log; exit $$status
endef

.PHONY: generate build test lint run install clean release

generate:
	@xcodegen generate -q

build: generate
	@$(call run_xcb,build,error:|warning:|\*\* BUILD)

test: generate
	@$(call run_xcb,test,error:|✔|✘|\*\* TEST)

# Style and correctness checks. Needs SwiftLint: brew install swiftlint
lint:
	@swiftlint lint --quiet --strict

# The debug build is its own app (LeadKey Dev, bundle ID dev.zarabi.LeadKey.dev) with its own
# settings. Two copies would both answer the leader key, so an installed LeadKey is quit first
# (open it again afterwards) and only the debug copy is restarted.
run: build
	@pkill -f "^/Applications/LeadKey.app/Contents/MacOS/" || true
	@pkill -f "$(CURDIR)/$(APP)/Contents/MacOS/" || true
	@open $(APP)

# Release build copied to /Applications, replacing (and relaunching) any running copy.
install: generate
	@$(call run_xcb,-configuration Release build,error:|\*\* BUILD)
	@osascript -e 'quit app "LeadKey"' 2>/dev/null || true
	@while pgrep -xq LeadKey; do sleep 0.2; done
	@rm -rf /Applications/LeadKey.app
	@ditto build.noindex/Build/Products/Release/LeadKey.app /Applications/LeadKey.app
	@echo "Installed to /Applications/LeadKey.app"
	@open /Applications/LeadKey.app

# Publish a GitHub release and update the Homebrew cask. DRY_RUN=1 only builds the zip.
release: generate
	@SIGN_IDENTITY="$(SIGN_IDENTITY)" $${TAP_DIR:-../homebrew-tap}/scripts/release.sh LeadKey "arm64 x86_64"

clean:
	rm -rf build.noindex LeadKey.xcodeproj
