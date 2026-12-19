# ============================================================================
# Markraw — Makefile
# ============================================================================
#
# Run `make help` to see all available commands.
# Run `make` with no arguments to see the same help.
#
# GETTING STARTED (first time):
#   make setup          Install xcodegen and generate Xcode project
#   make open           Open in Xcode, then press Cmd+R to build & run
#
# DAILY DEVELOPMENT:
#   make open           Open project in Xcode (build & run with Cmd+R there)
#   make run            Build and launch the app from the terminal
#   make build          Build without launching
#   make clean          Unregister old builds, wipe this checkout's build cache
#                       (fixes stale icons, phantom errors)
#   make clean-build    Wipe cache + rebuild from scratch
#
# AFTER EDITING project.yml (targets, settings, build config):
#   make generate       Regenerate the Xcode project — required after any
#                       change to project.yml. Also run this after adding
#                       or removing .swift files.
#
# VERSIONING:
#   make version        Show current version and build number
#   make bump-patch     Bug fix release:      1.0.0 → 1.0.1 (build +1)
#   make bump-minor     New feature release:  1.0.0 → 1.1.0 (build +1)
#   make bump-major     Breaking change:      1.0.0 → 2.0.0 (build +1)
#                       Each bump updates project.yml and regenerates the
#                       Xcode project; make prepare writes CHANGELOG.md.
#
# RELEASING (run in order):
#   make bump-patch     1. Bump version (pick patch/minor/major)
#   make prepare        2. Update CHANGELOG, build (sign, notarize) release zip + dmg, commit
#   make release        3. Tag, push, create GitHub Release, update the Homebrew cask
#
#   make undo-release   Undo the last release (GitHub release, tag, zip, commit, cask)
#
# HOMEBREW CASK (docs/decisions/0029):
#   make release writes Casks/markraw.rb (scripts/cask.sh) into the tap's clone,
#   TAP (default ../homebrew-tap), commits "markraw <version>" there and pushes
#   it. Without a clone at TAP it skips that step and says so.
#   make release-cask   Only that step, for the version just released
#
# SIGNING & NOTARIZATION (docs/decisions/0021, 0022):
#   Set SIGN_IDENTITY, TEAM_ID and NOTARY_PROFILE in the gitignored
#   Makefile.local (see Makefile.local.example) and release builds are signed
#   with that Developer ID and notarized. Without them a release is signed ad
#   hoc and not notarized, and macOS blocks a downloaded copy on first launch.
#
# AUTO-UPDATES (Sparkle; docs/decisions/0024-0028):
#   The updater is on in release builds once SPARKLE_PUBLIC_ED_KEY in
#   project.yml is set. Then make dist, dmg, package and prepare refuse to run
#   without SIGN_IDENTITY and NOTARY_PROFILE, and make prepare writes
#   appcast.xml (the update feed), which make release uploads with the zip.
#   make sparkle-keys   Create the EdDSA update-signing key (once), or print it
#   make sparkle-export-key  Back up the private key to ./sparkle_private_key
#                       (gitignored: move it to a password manager, then delete it)
#   make appcast        Write appcast.xml for the current zip (run by prepare)
#
# DISTRIBUTING (without GitHub Release; none of these commits or publishes):
#   make dist           Build release + create Markraw-<version>.zip for sharing
#   make dmg            Build release + create a drag-to-Applications Markraw-<version>.dmg
#   make package        Build release once + create both (what make prepare runs)
#   make check-release  Ask Gatekeeper about the zip and dmg already built
#   make install        Build release + copy to /Applications
#
# ICON:
#   make icon           Regenerate app icon from scripts/generate-icon.swift
#   make icon-cache-clear  Force macOS to refresh the cached icon (needs sudo)
#
# SCREENSHOTS:
#   make screenshots    Regenerate docs/screenshots from the app (UI tests
#                       under separate bundle ids; first run asks to enable
#                       Automation Mode)
#   make screenshots-clean  Unregister Screenshots builds (killed run, or Xcode)
#   make ui-test TESTS=<class>  Run one MarkrawScreenshots class that isn't a
#                       docs shot (ThemeSwitchUITests, PDFExportUITests, TitleBarUITests, TabBarOverflowUITests); same
#                       isolation
#
# DOCS:
#   make decision TITLE="…"  New decision record in docs/decisions (+ index row)
#   make check-docs     Check decision records and plans (also run by make test)
#
# WEBSITE (website/; needs hugo and Tailwind's standalone tailwindcss):
#   make website        Build the site into website/public (SITE_URL=... where it's served)
#   make website-serve  Serve it at http://localhost:1414, rebuilt as you change it
#   make website-check  Build it failing on any warning; skipped without the tools
#
# VENDORED LIBRARIES:
#   make vendor         Re-download pinned Mermaid + KaTeX (sha256-checked)
#
# TROUBLESHOOTING:
#   make clean          Fix stale build artifacts, phantom errors, old icons
#   make ql-reset       Fix QuickLook spacebar preview not working
#   make ql-clean       Fix a QuickLook preview (or .md opening) coming from an
#                       old dev build: unregisters all but installed copies
#                       and resets QuickLook, without deleting any build
#   make icon-cache-clear  Fix Dock showing old icon after rebuild
#
# ============================================================================

PROJECT = Markraw.xcodeproj
SCHEME = Markraw
APP_NAME = Markraw
ICON_DEST = Markraw/Assets.xcassets/AppIcon.appiconset

# This checkout's build folders, from Xcode's own settings. Each worktree gets
# its own DerivedData/Markraw-<hash>, so a Markraw-* glob could pick another
# worktree's build. Shell text for a recipe: $(call build_setting,Release,BUILT_PRODUCTS_DIR).
build_setting = $$(xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration $(1) -showBuildSettings 2>/dev/null | awk -F' = ' '/^ *$(2) =/ {print $$2; exit}')
# Sets APP to this checkout's built $(1) app; fails if it hasn't been built.
define find_app
PRODUCTS="$(call build_setting,$(1),BUILT_PRODUCTS_DIR)"; \
[ -n "$$PRODUCTS" ] || { echo "Couldn't read the $(1) build folder from xcodebuild -showBuildSettings (run make generate?)" >&2; exit 1; }; \
APP="$$PRODUCTS/$(APP_NAME).app"; \
[ -d "$$APP" ] || { echo "No $(1) build at $$APP" >&2; exit 1; }
endef
# Sets DD to this checkout's DerivedData folder, or to nothing. A folder
# counts only if Xcode's own info.plist in it names this checkout's project:
# with a custom build location ("Relative to Workspace"), stripping
# /Build/Products could otherwise land on the checkout itself.
define find_derived_data
BD="$(call build_setting,Debug,BUILD_DIR)"; DD=$${BD%/Build/Products}; \
[ -n "$$BD" ] && [ "$$DD" != "$$BD" ] && \
[ "$$(plutil -extract WorkspacePath raw "$$DD/info.plist" 2>/dev/null)" = "$(CURDIR)/$(PROJECT)" ] || DD=
endef

# Machine-specific settings, gitignored: e.g. GH for an account other than
# gh's active one. See Makefile.local.example.
-include Makefile.local

# GitHub CLI invocation used by `make release` / `make undo-release`. Make's
# shell doesn't load shell functions or aliases, so to release from another gh
# account set it in Makefile.local, e.g.
#   GH = GH_TOKEN=$$(gh auth token --user <account>) gh
GH ?= gh

# The clone of the Homebrew tap (github.com/carlosrberto/homebrew-tap) that
# make release writes the cask into. Without one there, the step is skipped.
TAP ?= ../homebrew-tap
CASK_FILE = $(TAP)/Casks/markraw.rb

# Code signing for release builds, from Makefile.local. Without SIGN_IDENTITY a
# release is signed ad hoc, like a debug build. With it, every target of the
# release (the app and the QuickLook extension) is signed with that identity,
# a secure timestamp and the hardened runtime, which is what notarization
# requires. It also leaves out the get-task-allow debugging entitlement Xcode
# adds to a plain build, which notarization rejects. Debug builds, the tests
# and the UI tests stay ad hoc.
SIGN_ARGS = $(if $(SIGN_IDENTITY),CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$(SIGN_IDENTITY)" DEVELOPMENT_TEAM="$(TEAM_ID)" ENABLE_HARDENED_RUNTIME=YES OTHER_CODE_SIGN_FLAGS=--timestamp CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO)

# Sparkle (auto-updates): the public key from project.yml (empty = updater
# off), and its command-line tools, which ship in the Swift package's artifact.
SPARKLE_KEY = $(shell awk '/SPARKLE_PUBLIC_ED_KEY:/ { gsub(/"/, "", $$2); print $$2; exit }' project.yml)
# Sets BIN to Sparkle's tools in this checkout's DerivedData; fails if the
# package hasn't been fetched yet.
define find_sparkle
$(find_derived_data); BIN="$$DD/SourcePackages/artifacts/sparkle/Sparkle/bin"; \
[ -n "$$DD" ] && [ -d "$$BIN" ] || { echo "Sparkle's tools not found: run make build once to fetch the package" >&2; exit 1; }
endef

# --- Build ---

generate: ## Generate Xcode project from project.yml
	xcodegen generate

# Short report: errors, warnings, the result and the app's path
# (scripts/build.sh); xcodebuild's full output goes to build/build-*.log,
# or to the terminal with VERBOSE=1.
build: ## Build debug version (short report; VERBOSE=1 for xcodebuild's output)
	@scripts/build.sh Debug

build-release: ## Build universal release (ARM + Intel; signed with SIGN_IDENTITY if set; short report, VERBOSE=1 for xcodebuild's output)
	@if [ -n "$(NOTARY_PROFILE)" ] && [ -z "$(SIGN_IDENTITY)" ]; then echo "NOTARY_PROFILE is set but SIGN_IDENTITY is not: Apple notarizes only a build signed with a Developer ID (see Makefile.local.example)" >&2; exit 1; fi
	@if [ -z "$(SIGN_IDENTITY)" ]; then echo "Signing ad hoc: SIGN_IDENTITY is not set (see Makefile.local.example)"; fi
	@scripts/build.sh Release ARCHS="arm64 x86_64" $(SIGN_ARGS)

# Quits only builds running from this checkout's DerivedData (an installed
# copy keeps running), unregisters every Markraw build (all worktrees'), then
# deletes this checkout's DerivedData; other worktrees keep their caches.
# Without a generated project there's nothing of this checkout's to delete.
clean: ## Quit this checkout's running builds, unregister every Markraw build but installed ones, delete this checkout's DerivedData
	@$(find_derived_data); \
	if [ -n "$$DD" ]; then \
		for pid in $$(pgrep -x $(APP_NAME)); do \
			case "$$(ps -o comm= -p $$pid)" in "$$DD"/*) kill $$pid 2>/dev/null || true;; esac; \
		done; \
	fi
	@scripts/unregister-builds.sh
	@$(find_derived_data); \
	if [ -n "$$DD" ]; then echo "rm -rf $$DD"; rm -rf "$$DD"; \
	else echo "clean: found no DerivedData for this checkout (not built yet, or a custom build location); nothing deleted"; fi

clean-build: clean build ## Clean and rebuild

test: check-docs ## Run the docs checks, then the unit tests (short report; VERBOSE=1 for xcodebuild's output)
	@scripts/test.sh

check-docs: ## Check decision records and plans (numbering, status lines, indexes)
	@scripts/check-docs.sh

# --- Website ---
# website/: Hugo, its CSS from Tailwind's standalone CLI (not npm). Optional
# for contributors: make test and the pre-push hook don't build it. See
# website/README.md.
SITE_URL ?= http://localhost:1414/
SITE_PORT ?= 1414
TAILWIND = cd website && tailwindcss -i assets/css/main.css -o assets/css/tailwind.css
WEBSITE_TOOLS_MISSING = $(if $(shell command -v hugo),,hugo )$(if $(shell command -v tailwindcss),,tailwindcss)
WEBSITE_TOOLS_HINT = needs hugo (brew install hugo) and Tailwind's standalone tailwindcss on PATH (github.com/tailwindlabs/tailwindcss/releases); see website/README.md

website: ## Build the website into website/public (SITE_URL=... where it's served; short report, VERBOSE=1 for the tools' output)
	@if [ -n "$(WEBSITE_TOOLS_MISSING)" ]; then echo "website: missing $(WEBSITE_TOOLS_MISSING): $(WEBSITE_TOOLS_HINT)" >&2; exit 1; fi
	@SITE_URL=$(SITE_URL) scripts/website.sh build

website-serve: ## Serve the website, rebuilt as you change it (SITE_PORT=...)
	@if [ -n "$(WEBSITE_TOOLS_MISSING)" ]; then echo "website: missing $(WEBSITE_TOOLS_MISSING): $(WEBSITE_TOOLS_HINT)" >&2; exit 1; fi
	$(TAILWIND)
	@# exec: $$! is tailwindcss itself, not a subshell, so the trap stops it on Ctrl-C
	(cd website && exec tailwindcss -i assets/css/main.css -o assets/css/tailwind.css --watch=always) & pid=$$!; trap 'kill $$pid 2>/dev/null' EXIT INT TERM; cd website && hugo server --port $(SITE_PORT) --baseURL http://localhost:$(SITE_PORT)/

# A warning (a broken link fails the build anyway) fails it. Built into a
# temporary folder, so website/public is left alone.
website-check: ## Build the website failing on any warning (skipped without hugo/tailwindcss; short report, VERBOSE=1 for the tools' output)
	@if [ -n "$(WEBSITE_TOOLS_MISSING)" ]; then echo "website-check: skipped, missing $(WEBSITE_TOOLS_MISSING): $(WEBSITE_TOOLS_HINT)"; exit 0; fi
	@scripts/website.sh check

# The deploy itself runs on GitHub (.github/workflows/website.yml); this only
# starts it, with the account GH uses. Never echo $(GH): it can hold a token
# command.
website-deploy: ## Publish the website now: run the Website workflow on GitHub for REF (default main; a release tag like REF=v1.14.1 puts that release's site back; WATCH=1 follows it until it ends)
	@export GH_PAGER=cat; \
	REF="$(REF)"; [ -n "$$REF" ] || REF=main; \
	remote=$$(git ls-remote origin "refs/heads/$$REF" "refs/tags/$$REF^{}" "refs/tags/$$REF" | head -1 | cut -f1); \
	[ -n "$$remote" ] || { echo "website-deploy: $$REF isn't on GitHub yet; send it there first" >&2; exit 1; }; \
	if [ "$$REF" = main ] && [ "$$(git rev-parse main)" != "$$remote" ]; then \
		echo "website-deploy: your local main differs from GitHub's; the site is built from GitHub's ($$(git rev-parse --short "$$remote" 2>/dev/null || echo "$$remote"))."; \
	fi; \
	$(GH) workflow run website.yml --ref "$$REF" >/dev/null && \
	echo "Started the Website workflow on $$REF; it takes about a minute and a half." && \
	sleep 4 && $(GH) run list --workflow website.yml -L 1 && \
	if [ -n "$(WATCH)" ]; then \
		id=$$($(GH) run list --workflow website.yml -L 1 --json databaseId --jq '.[0].databaseId') && \
		$(GH) run watch "$$id" --exit-status; \
	fi

social-preview: ## Write build/social-preview.png, the GitHub repo's social preview (the website's link-preview image)
	@if [ -n "$(WEBSITE_TOOLS_MISSING)" ]; then echo "social-preview: missing $(WEBSITE_TOOLS_MISSING): $(WEBSITE_TOOLS_HINT)" >&2; exit 1; fi
	@scripts/social-preview.sh

# --- Run ---

open: ## Open project in Xcode
	open $(PROJECT)

# Both quit every running Markraw, /Applications' too: a dev build has the
# same bundle id, so the two would share settings and open could just bring
# the installed one forward.
run: build ## Build and launch the app (logs visible in terminal)
	@$(call find_app,Debug); \
	pkill -x $(APP_NAME) 2>/dev/null; sleep 0.3; \
	"$$APP/Contents/MacOS/$(APP_NAME)"

run-bg: build ## Build and launch the app (non-blocking)
	@$(call find_app,Debug); \
	pkill -x $(APP_NAME) 2>/dev/null; sleep 0.3; \
	open "$$APP"

# --- Vendored libraries ---

vendor: ## Re-download the pinned Mermaid + KaTeX into Markraw/Resources/vendor (sha256-checked)
	scripts/vendor-libs.sh

# --- Icon ---

icon: ## Regenerate app icon
	swift scripts/generate-icon.swift
	cp AppIcon.iconset/icon_256x256.png $(ICON_DEST)/icon_256.png
	cp AppIcon.iconset/icon_512x512.png $(ICON_DEST)/icon_512.png
	cp AppIcon.iconset/icon_512x512@2x.png $(ICON_DEST)/icon_1024.png
	rm -rf AppIcon.iconset
	@echo "Icon updated. Rebuild to see changes."

icon-cache-clear: ## Clear macOS icon cache
	sudo rm -rf /Library/Caches/com.apple.iconservices.store
	sudo find /private/var/folders -name "com.apple.iconservices" -exec rm -rf {} + 2>/dev/null
	killall Dock 2>/dev/null || true
	@echo "Icon cache cleared."

# --- Distribution ---

dist: check-update-signing build-release ## Build release (notarized if NOTARY_PROFILE is set) and create a version-stamped distributable zip
	@$(MAKE) --no-print-directory sign-sparkle notarize-app package-zip

dmg-background: ## Regenerate the DMG background image (scripts/dmg-background.png)
	swift scripts/generate-dmg-background.swift

dmg: check-update-signing build-release ## Build release (notarized if NOTARY_PROFILE is set) and create a styled drag-to-Applications DMG
	@$(MAKE) --no-print-directory sign-sparkle notarize-app package-dmg

# What make prepare builds, without the changelog and the commit: one build,
# both files, then Gatekeeper's verdict on them when they were notarized.
package: check-update-signing build-release ## Build release once (notarized if NOTARY_PROFILE is set) and create the zip and the DMG; commits nothing
	@$(MAKE) --no-print-directory sign-sparkle notarize-app package-zip package-dmg
	@if [ -n "$(NOTARY_PROFILE)" ]; then $(MAKE) --no-print-directory check-release; fi

check-release: ## Check the built zip and DMG as a downloader's Mac would (Gatekeeper, notarization ticket, signatures); launches nothing
	@scripts/check-release.sh $(APP_NAME)-$(CUR_VERSION).zip $(APP_NAME)-$(CUR_VERSION).dmg

# Notarizes the Release build in place and staples its ticket, so the zip and
# the DMG made from it both carry a notarized app. Skipped without
# NOTARY_PROFILE (Makefile.local); needs SIGN_IDENTITY to be a Developer ID.
# A build with the updater on (SPARKLE_PUBLIC_ED_KEY set) ships only signed
# with a Developer ID and notarized: Sparkle installs an update only when its
# signature matches the installed copy's, and an ad hoc release couldn't move
# to a signed one by itself. Runs before the build, so it fails at once.
check-update-signing:
	@if [ -n "$(SPARKLE_KEY)" ] && { [ -z "$(SIGN_IDENTITY)" ] || [ -z "$(NOTARY_PROFILE)" ]; }; then \
		echo "SPARKLE_PUBLIC_ED_KEY is set in project.yml, so a release must be signed with a Developer ID and notarized: set SIGN_IDENTITY, TEAM_ID and NOTARY_PROFILE in Makefile.local (see Makefile.local.example)" >&2; exit 1; \
	fi

# Xcode leaves the helpers inside Sparkle.framework with Sparkle's own ad hoc
# signature, which notarization rejects: scripts/sign-sparkle.sh re-signs them
# with SIGN_IDENTITY and re-seals the app. Skipped for an ad hoc build.
sign-sparkle:
	@if [ -z "$(SIGN_IDENTITY)" ]; then exit 0; fi; \
	$(call find_app,Release); \
	scripts/sign-sparkle.sh "$$APP" "$(SIGN_IDENTITY)"

notarize-app:
	@if [ -z "$(NOTARY_PROFILE)" ]; then echo "Not notarizing: NOTARY_PROFILE is not set (see Makefile.local.example)"; exit 0; fi; \
	$(call find_app,Release); \
	scripts/notarize.sh "$$APP" "$(NOTARY_PROFILE)"

# Packaging only, from the Release build already there: dist, dmg and package
# build and notarize first. ditto keeps what the signature covers (symbolic
# links, extended attributes), which zip and cp -R can drop.
package-zip:
	@$(call find_app,Release); \
	rm -f $(APP_NAME)-$(CUR_VERSION).zip && \
	ditto -c -k --sequesterRsrc --keepParent "$$APP" "$(APP_NAME)-$(CUR_VERSION).zip" && \
	echo "Created $(APP_NAME)-$(CUR_VERSION).zip"

package-dmg:
	@command -v create-dmg >/dev/null || { echo "create-dmg not found — run: brew install create-dmg" >&2; exit 1; }
	@$(call find_app,Release); \
	rm -f $(APP_NAME)-$(CUR_VERSION).dmg && \
	STAGE=$$(mktemp -d) && ditto "$$APP" "$$STAGE/$(APP_NAME).app" && \
	create-dmg \
		--volname "$(APP_NAME) $(CUR_VERSION)" \
		--background scripts/dmg-background.png \
		--window-pos 200 120 \
		--window-size 660 420 \
		--icon-size 120 \
		--icon "$(APP_NAME).app" 165 210 \
		--hide-extension "$(APP_NAME).app" \
		--app-drop-link 495 210 \
		--no-internet-enable \
		"$(APP_NAME)-$(CUR_VERSION).dmg" "$$STAGE"; \
	status=$$?; rm -rf "$$STAGE"; \
	[ $$status -eq 0 ] && echo "Created $(APP_NAME)-$(CUR_VERSION).dmg" || exit $$status
	@# The disk image is what gets downloaded, so it is signed and notarized too.
	@if [ -n "$(SIGN_IDENTITY)" ]; then codesign --sign "$(SIGN_IDENTITY)" --timestamp "$(APP_NAME)-$(CUR_VERSION).dmg"; fi
	@if [ -n "$(NOTARY_PROFILE)" ]; then scripts/notarize.sh "$(APP_NAME)-$(CUR_VERSION).dmg" "$(NOTARY_PROFILE)"; fi

sparkle-keys: ## Create (first run) or print the EdDSA update-signing key; the private half stays in your login keychain
	@$(call find_sparkle); \
	"$$BIN/generate_keys" && \
	echo "Put the public key above in project.yml (SPARKLE_PUBLIC_ED_KEY), then run make generate." && \
	echo "Back up the private key with make sparkle-export-key."

sparkle-export-key: ## Export the update-signing private key to ./sparkle_private_key (gitignored) for backup
	@$(call find_sparkle); \
	"$$BIN/generate_keys" -x sparkle_private_key && \
	echo "Exported to ./sparkle_private_key: store it in your password manager, then delete it here. Never commit it."

# The feed for the zip already built (from the stapled app): signs the zip
# with the keychain's EdDSA key and writes appcast.xml (scripts/appcast.sh).
appcast: ## Write appcast.xml (the Sparkle update feed) for the current version's zip
	@[ -n "$(SPARKLE_KEY)" ] || { echo "SPARKLE_PUBLIC_ED_KEY is empty in project.yml: run make sparkle-keys first" >&2; exit 1; }
	@[ -f $(APP_NAME)-$(CUR_VERSION).zip ] || { echo "$(APP_NAME)-$(CUR_VERSION).zip not found: run make package first" >&2; exit 1; }
	@$(call find_sparkle); \
	scripts/appcast.sh $(CUR_VERSION) $(CUR_BUILD) $(APP_NAME)-$(CUR_VERSION).zip "$$BIN/sign_update" > appcast.xml.tmp && \
	xmllint --noout appcast.xml.tmp && mv appcast.xml.tmp appcast.xml || { rm -f appcast.xml.tmp; exit 1; }
	@echo "Created appcast.xml"

release-notes: ## Generate grouped release notes from commits since last tag
	@echo "## What's New in v$(CUR_VERSION)"; echo ""; \
	LAST_TAG=$$(git describe --tags --abbrev=0 2>/dev/null || echo ""); \
	if [ -n "$$LAST_TAG" ]; then echo "**Full Changelog**: $$LAST_TAG...v$(CUR_VERSION)"; echo ""; fi; \
	bash scripts/changelog.sh

prepare: check-update-signing ## Update changelog, build the release zip + dmg (signed and notarized if set up), and commit
	@DATE=$$(date +%Y-%m-%d) && \
	BODY="$$(bash scripts/changelog.sh)" && \
	{ echo "# Changelog"; echo ""; echo "All notable changes to this project will be documented in this file."; echo ""; \
	  echo "## [$(CUR_VERSION)] - $$DATE"; echo ""; printf '%s\n' "$$BODY"; echo ""; \
	  tail -n +5 CHANGELOG.md; } > CHANGELOG.tmp && \
	mv CHANGELOG.tmp CHANGELOG.md && \
	echo "CHANGELOG.md updated"
	@rm -f appcast.xml
	$(MAKE) package
	$(if $(SPARKLE_KEY),$(MAKE) --no-print-directory appcast)
	git add project.yml CHANGELOG.md Markraw.xcodeproj
	git commit -m "chore(release): v$(CUR_VERSION)"
	@echo "Ready. Run 'make release' to tag and publish to GitHub."

release: ## Tag, push, create the GitHub release (notes from CHANGELOG; one push so tests run once), then update the Homebrew cask in $(TAP)
	@NOTES=$$(awk '/^## \[$(CUR_VERSION)\]/{f=1;next} /^## \[/{f=0} f' CHANGELOG.md); \
	if [ -z "$$NOTES" ]; then \
		echo "No CHANGELOG section for $(CUR_VERSION) — run 'make prepare' first." >&2; exit 1; \
	fi; \
	$(if $(SPARKLE_KEY),if ! grep -q "<sparkle:shortVersionString>$(CUR_VERSION)</sparkle:shortVersionString>" appcast.xml 2>/dev/null; then echo "No appcast.xml for $(CUR_VERSION): SPARKLE_PUBLIC_ED_KEY is set: run make prepare (or make appcast) first" >&2; exit 1; fi;) \
	if [ -e "$(TAP)/.git" ]; then \
		[ -z "$$(git -C "$(TAP)" status --porcelain)" ] || { echo "$(TAP) has uncommitted changes: commit or discard them first, since make release commits the cask there" >&2; exit 1; }; \
		git -C "$(TAP)" pull -q --ff-only || { echo "Couldn't update $(TAP) (git pull --ff-only); nothing was released" >&2; exit 1; }; \
	fi; \
	git tag -a "v$(CUR_VERSION)" -m "Release v$(CUR_VERSION)" && \
	{ git push --atomic --follow-tags || { git tag -d "v$(CUR_VERSION)" >/dev/null; echo "Push failed (tests?); nothing was pushed (--atomic) and the local tag v$(CUR_VERSION) is deleted, so make release can run again." >&2; exit 1; }; } && \
	$(GH) release create "v$(CUR_VERSION)" $(APP_NAME)-$(CUR_VERSION).zip $(APP_NAME)-$(CUR_VERSION).dmg $(if $(SPARKLE_KEY),appcast.xml) \
		--title "v$(CUR_VERSION)" \
		--notes "$$NOTES" && \
	echo "Published v$(CUR_VERSION) to GitHub Releases (notes from CHANGELOG)" && \
	{ ( $(update_cask) ) || { echo "v$(CUR_VERSION) is published, but the cask wasn't updated: fix the error above, then run make release-cask (the local zip is kept for it)" >&2; exit 1; }; } && \
	rm -f $(APP_NAME)-$(CUR_VERSION).zip $(APP_NAME)-$(CUR_VERSION).dmg appcast.xml && \
	echo "Removed the local zip, dmg and appcast.xml"

# Shell text for a recipe: writes the cask for the current version into $(TAP)
# (sha256 of the local zip, the file make release uploads), commits
# "markraw <version>" there and pushes it; without a clone at $(TAP), says so
# and does nothing. A macro rather than a recursive make, so make -n release
# stays a dry run.
define update_cask
if [ ! -e "$(TAP)/.git" ]; then echo "No Homebrew tap clone at $(TAP) (TAP=... to point at one): skipped the cask"; \
else \
	[ -f $(APP_NAME)-$(CUR_VERSION).zip ] || { echo "$(APP_NAME)-$(CUR_VERSION).zip not found: the cask is made from the zip make release uploads" >&2; exit 1; }; \
	mkdir -p "$(TAP)/Casks" && \
	scripts/cask.sh v$(CUR_VERSION) $(APP_NAME)-$(CUR_VERSION).zip > "$(CASK_FILE).tmp" && \
	mv "$(CASK_FILE).tmp" "$(CASK_FILE)" || { rm -f "$(CASK_FILE).tmp"; exit 1; }; \
	git -C "$(TAP)" add Casks/markraw.rb || exit 1; \
	if git -C "$(TAP)" diff --cached --quiet; then echo "$(CASK_FILE) is already the cask for $(CUR_VERSION)"; \
	else \
		git -C "$(TAP)" commit -q -m "markraw $(CUR_VERSION)" && \
		git -C "$(TAP)" push -q && \
		echo "Pushed the cask for $(CUR_VERSION) to $(TAP): brew install --cask carlosrberto/tap/markraw" || exit 1; \
	fi; \
fi
endef

release-cask: ## Write the Homebrew cask for the current version into $(TAP), commit "markraw <version>" there and push it (run by make release)
	@$(update_cask)

undo-release: ## Undo the last release: delete the GitHub release, tag (local+remote), zip, the release commit, and the cask commit in $(TAP)
	@echo "Undoing release v$(CUR_VERSION)…"
	-@$(GH) release delete "v$(CUR_VERSION)" --yes --cleanup-tag
	-@git tag -d "v$(CUR_VERSION)" 2>/dev/null
	-@rm -f $(APP_NAME)-$(CUR_VERSION).zip $(APP_NAME)-$(CUR_VERSION).dmg appcast.xml
	@if [ "$$(git log -1 --format=%s)" = "chore(release): v$(CUR_VERSION)" ]; then \
		echo "Dropping the 'chore(release): v$(CUR_VERSION)' commit and rewinding origin…"; \
		git reset --hard HEAD~1 && \
		git push --no-verify --force-with-lease origin "$$(git rev-parse --abbrev-ref HEAD)"; \
	else \
		echo "HEAD is not 'chore(release): v$(CUR_VERSION)' — left git history untouched."; \
	fi
	@if [ ! -e "$(TAP)/.git" ]; then \
		echo "No Homebrew tap clone at $(TAP): left the cask alone."; \
	elif ! git -C "$(TAP)" pull -q --ff-only; then \
		echo "Couldn't update $(TAP) (git pull --ff-only): left the cask alone; revert its 'markraw $(CUR_VERSION)' commit by hand." >&2; \
	elif [ "$$(git -C "$(TAP)" log -1 --format=%s)" = "markraw $(CUR_VERSION)" ]; then \
		echo "Reverting the cask in $(TAP)…"; \
		git -C "$(TAP)" revert --no-edit HEAD && git -C "$(TAP)" push -q; \
	else \
		echo "$(TAP)'s last commit is not 'markraw $(CUR_VERSION)' — left the tap untouched."; \
	fi
	@echo "Undone v$(CUR_VERSION)."

install: build-release ## Build release and copy to /Applications (signed with SIGN_IDENTITY if set; not notarized, a local copy isn't quarantined)
	@$(call find_app,Release); \
	rm -rf "/Applications/$(APP_NAME).app" && \
	ditto "$$APP" "/Applications/$(APP_NAME).app" && \
	echo "Installed to /Applications/$(APP_NAME).app"

# --- Version ---

CUR_VERSION = $(shell grep 'MARKETING_VERSION' project.yml | head -1 | sed 's/.*"\(.*\)"/\1/')
CUR_BUILD = $(shell grep 'CURRENT_PROJECT_VERSION' project.yml | head -1 | sed 's/.*"\(.*\)"/\1/')

bump-patch: ## Bump patch version (1.0.0 → 1.0.1)
	@NEW=$$(echo $(CUR_VERSION) | awk -F. '{printf "%d.%d.%d", $$1, $$2, $$3+1}') && \
	BUILD=$$(($(CUR_BUILD) + 1)) && \
	$(call do-bump,$$NEW,$$BUILD)
	@xcodegen generate --quiet

bump-minor: ## Bump minor version (1.0.x → 1.1.0)
	@NEW=$$(echo $(CUR_VERSION) | awk -F. '{printf "%d.%d.0", $$1, $$2+1}') && \
	BUILD=$$(($(CUR_BUILD) + 1)) && \
	$(call do-bump,$$NEW,$$BUILD)
	@xcodegen generate --quiet

bump-major: ## Bump major version (1.x.x → 2.0.0)
	@NEW=$$(echo $(CUR_VERSION) | awk -F. '{printf "%d.0.0", $$1+1}') && \
	BUILD=$$(($(CUR_BUILD) + 1)) && \
	$(call do-bump,$$NEW,$$BUILD)
	@xcodegen generate --quiet

# Shared bump logic: updates project.yml version and build number
define do-bump
	sed -i '' 's/MARKETING_VERSION: "$(CUR_VERSION)"/MARKETING_VERSION: "'$(1)'"/' project.yml && \
	sed -i '' 's/CURRENT_PROJECT_VERSION: "$(CUR_BUILD)"/CURRENT_PROJECT_VERSION: "'$(2)'"/' project.yml && \
	echo "$(1) (build $(2))"
endef

version: ## Show current version
	@echo "$(CUR_VERSION) (build $(CUR_BUILD))"


# --- Utilities ---

setup: hooks ## Install dependencies (xcodegen, create-dmg), git hooks, and generate project
	brew install xcodegen create-dmg
	xcodegen generate
	@echo "Ready. Run 'make open' to open in Xcode."

hooks: ## Install git hooks (commit-msg checks the message; pre-push tests what you push)
	@git config core.hooksPath .githooks
	@echo "Git hooks installed (core.hooksPath = .githooks): commit-msg checks the message format, pre-push runs the checks for what you push."

ql-reset: ## Reset QuickLook daemon
	qlmanage -r
	@echo "QuickLook cache reset."

ql-clean: ## Unregister old Markraw builds and their QuickLook extensions, then reset QuickLook
	@scripts/unregister-builds.sh
	@qlmanage -r >/dev/null 2>&1 || true
	@echo "Done. The current dev build registers again the next time you build or run it."

# --- Screenshots ---

screenshots: ## Regenerate docs/screenshots from the app (UI tests, isolated bundle id)
	scripts/screenshots.sh

# The exit trap of scripts/screenshots.sh does this; a killed run (SIGKILL)
# leaves the screenshot app registered, and it claims .md (LSHandlerRank Owner).
# Running the MarkrawScreenshots scheme from Xcode leaves the same registration
# behind for a Screenshots build in Xcode's DerivedData (default location, or
# the custom absolute one set in Xcode), so those are unregistered too.
ui-test: ## Run one MarkrawScreenshots test class, not docs shots (TESTS=ThemeSwitchUITests, PDFExportUITests, FrontMatterUITests, TitleBarUITests or TabBarOverflowUITests; isolated bundle id; takes over the screen; attachments in build/screenshots/attachments)
	@test -n "$(TESTS)" || { echo "usage: make ui-test TESTS=<test class>" >&2; exit 1; }
	UI_TESTS="$(TESTS)" scripts/screenshots.sh

screenshots-clean: ## Unregister Screenshots builds (make screenshots, or Xcode's DerivedData) + QuickLook extension
	@CUSTOM=$$(defaults read com.apple.dt.Xcode IDECustomDerivedDataLocation 2>/dev/null || true); \
	set -- build/screenshots/dd/Build/Products/Screenshots/*.app "$(HOME)/Library/Developer/Xcode/DerivedData"/Markraw-*/Build/Products/Screenshots/*.app; \
	case "$$CUSTOM" in /*) set -- "$$@" "$$CUSTOM"/Markraw-*/Build/Products/Screenshots/*.app;; esac; \
	for app in "$$@"; do \
		[ -d "$$app" ] || continue; \
		for appex in "$$app"/Contents/PlugIns/*.appex; do \
			[ -d "$$appex" ] && { echo "  pluginkit -r $$appex"; pluginkit -r "$$appex" 2>/dev/null || true; }; \
		done; \
		echo "  lsregister -u $$app"; \
		/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$$app" 2>/dev/null || true; \
	done
	@defaults delete com.carlosroberto.markraw.uitest >/dev/null 2>&1 || true
	@rm -f "$(HOME)/Library/Preferences/com.carlosroberto.markraw.uitest.plist"
	@defaults delete com.carlosroberto.markraw.screenshots >/dev/null 2>&1 || true
	@rm -f "$(HOME)/Library/Preferences/com.carlosroberto.markraw.screenshots.plist"
	@echo "Done."

# --- Docs ---

decision: ## New decision record: make decision TITLE="What was decided" (docs/decisions)
	@T=$$(printf '%s' "$$TITLE" | tr -s '[:space:]' ' ' | sed -E 's/^ +//; s/ +$$//'); \
	[ -n "$$T" ] || { echo 'Usage: make decision TITLE="What was decided"' >&2; exit 1; }; \
	case "$$T" in *'|'*) echo 'make decision: TITLE cannot contain "|" (it breaks the index table)' >&2; exit 1;; esac; \
	SLUG=$$(printf '%s' "$$T" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed -E 's/^-+//; s/-+$$//'); \
	[ -n "$$SLUG" ] || { echo 'make decision: TITLE needs letters or digits for the file name' >&2; exit 1; }; \
	LAST=$$(ls docs/decisions | sed -n -E 's/^([0-9]{4})-.*\.md$$/\1/p' | sort | tail -1); \
	N=$$(printf '%04d' $$(( 10#$${LAST:-0} + 1 ))); \
	F=docs/decisions/$$N-$$SLUG.md; \
	TITLE=$$T; \
	printf '# %s. %s\n\n- Status: accepted\n- Date: %s\n\n## Context\n\n## Decision\n\n## Alternatives\n\n## Consequences\n' \
	  "$$N" "$$TITLE" "$$(date +%Y-%m-%d)" > "$$F" && \
	printf '| [%s](%s) | %s |\n' "$$N" "$$N-$$SLUG.md" "$$TITLE" >> docs/decisions/README.md && \
	echo "Created $$F and added it to the index in docs/decisions/README.md. Commit it with the change it records."

# --- Help ---

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(firstword $(MAKEFILE_LIST)) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-18s\033[0m %s\n", $$1, $$2}'

.PHONY: website website-serve website-check social-preview screenshots screenshots-clean ui-test vendor generate build build-release clean clean-build test check-docs decision open run run-bg hooks icon icon-cache-clear dist dmg package check-release check-update-signing sign-sparkle notarize-app package-zip package-dmg dmg-background sparkle-keys sparkle-export-key appcast install release-notes prepare release release-cask undo-release bump-patch bump-minor bump-major version setup ql-reset ql-clean help
.DEFAULT_GOAL := help
