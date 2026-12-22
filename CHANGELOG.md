# Changelog

All notable changes to this project will be documented in this file.

## [1.15.0] - 2026-12-22

### Features

- **webview:** zoom into mermaid diagrams with buttons, a pinch or ⌘-scroll, and an expanded view
- **website:** count page views with self-hosted umami, respecting do not track
- **make:** follow the website run with make website-deploy WATCH=1
- **make:** add make website-deploy to run the website workflow from the terminal
- link the website from the about window

### Bug Fixes

- **tabs:** narrow the tabs to share the bar, then scroll it, instead of pushing the sidebar off screen
- **webview:** own one preview web view per window so replaced views can't keep web content processes alive
- **make:** print make website-deploy's run without gh's pager

### Internal improvements

- **tabs:** check in a ui test that many tabs narrow, then scroll, and keep the sidebar in the window
- the move's deploy and the old domain's redirect are done
- **website:** load the page-view counter from stats.carlosroberto.dev
- move the repo, the tap and the website to the maintainer's account and markraw.carlosroberto.dev
- plan moving the repo, the tap and the website to the maintainer's account
- **website:** plan the website in brazilian portuguese
- **website:** turn the terms page into a license page, with the gpl's conditions stated accurately; /terms/ redirects to it
- **website:** add privacy and terms pages, linked from the footer
- plainer line pointing the readme to the website
- **website:** say on the home page that markraw keeps itself up to date
- **plans:** delete the auto-updates plan after the first update, 1.14.0 to 1.14.1; its test moves to agents.md

## [1.14.1] - 2026-11-29

### Features

- **website:** link the repo from a github mark in the header

### Bug Fixes

- **updates:** keep the updater off in copies signed ad hoc, so sparkle never offers the official release to a self-built copy
- open the user guide and the changelog on the website from the help menu

### Internal improvements

- **make:** correct the signing note in makefile.local.example and list every ui test class in make help
- fix the guide's link to the signing section and one spelling of quicklook
- plain wording in the contributing guide
- bring the contributor docs and the auto-updates plan up to the 1.14.0 release
- correct stale and wrong facts in the readme, the user guide and the website's text
- lead the troubleshooting page with what signed versions do, and redownload a damaged signed app
- **plans:** delete the going-public and website-hosting plans now that markraw is public and the site is live

## [1.14.0] - 2026-11-28

The first public release of Markraw, and the first one signed by its developer and notarized by Apple.

### Features

- **Updates:** Markraw checks for a new version once a day and asks before installing it. You can also check any time with Markraw > Check for Updates…, and turn off the daily check in Settings > General > Updates.
- **Signed and notarized:** macOS opens Markraw without the extra steps older versions needed.
- **Homebrew:** install Markraw with `brew install --cask makeinstall-dev/tap/markraw`.
- **Website:** the user guide, a gallery of what Markraw renders, and the download are at [markraw.makeinstall.dev](https://markraw.makeinstall.dev).

### Bug Fixes

- On macOS 26, the sidebar's color no longer shows through the title bar after you resize the window.

### Upgrading

This is the first version signed by its developer and checked by Apple, so macOS opens it without the steps older versions needed. Versions 1.13.0 and earlier can't update themselves to it: download it once by hand and replace the copy in Applications. From then on, updates arrive through the app.

If you're upgrading from 1.9.1 or earlier:

- macOS 13.3 or later is required. On macOS 13.0 to 13.2, update macOS first.
- The app is about 8 MB larger: it now includes what it needs to show diagrams and math, in the app and in its Finder preview.
- Your settings and favorites carry over. A language you chose in Settings may apply only from the second time you open Markraw.
- Markraw now reopens your windows, folders and tabs at launch. To turn this off: Settings > General > Reopen windows and documents at launch.
- If double-clicking a Markdown file opens another app, or pressing Space in Finder shows plain text or an older look, follow [QuickLook preview doesn't work](https://markraw.makeinstall.dev/docs/troubleshooting/#quicklook-preview-doesnt-work).

More in [Upgrading from an earlier version](https://markraw.makeinstall.dev/docs/installation/#upgrading-from-an-earlier-version).

### Internal improvements

- Release builds are signed, notarized and checked with Gatekeeper, and publishing a release also updates the update feed, the Homebrew cask and the website.

## [1.13.0] - 2026-11-20

### Features

- **website:** give each screenshot a light and dark switch
- **webview:** show or hide front matter from settings and the view menu

### Bug Fixes

- **settings:** correct the japanese translations
- **settings:** correct the traditional chinese translations
- **settings:** correct the simplified chinese translations
- **settings:** correct the ukrainian translations
- **settings:** correct the russian translations
- **settings:** correct the polish translations
- **settings:** correct the norwegian translations
- **settings:** correct the swedish translations
- **settings:** correct the european portuguese translations
- **settings:** correct the brazilian portuguese translations
- **settings:** correct the italian translations
- **settings:** correct the spanish translations
- **settings:** correct the french translations
- **settings:** correct the german translations
- translate the copyright line into the six missing languages

### Internal improvements

- use sentence-case headings and plainer wording in the guide and website
- retake the screenshots with a dark one of each sample
- **plans:** record the translations review
- **plans:** record that pdf export doesn't repeat table headers

## [1.12.0] - 2026-11-14

### Features

- **webview:** export pdf on real pages with page breaks and options

### Bug Fixes

- **tabs:** close settings, help or about with cmd-w instead of the document's tab
- **settings:** follow app theme changes in settings, help and about
- **editor:** recolor the loaded text when the app theme changes

### Internal improvements

- **make:** short report for the website build and check
- **plans:** delete the finished roadmap plan
- **screenshots:** retake the screenshots and add the page breaks sample to the gallery
- **plans:** record the first pdf export ui test run
- check the editor stays open while switching themes in its ui test
- add ui tests for app theme switches in settings and the editor
- **make:** print a short build report like make test
- add bug report and feature request issue forms
- **website:** rewrite the readme as a technical reference
- **plans:** record the repo description and topics as set

## [1.11.0] - 2026-11-12

### Features

- **website:** add a light and dark theme toggle to the header
- **website:** add a copy button to code blocks
- **website:** open screenshots full size in a lightbox
- **website:** add a hugo site built from the repo's docs
- **screenshots:** generate the full screenshot set from the app
- **screenshots:** add an isolated UI-test mode and make screenshots

### Bug Fixes

- **website:** soften the dark theme's screenshot outline
- **website:** keep mermaid redraws going after an error, without error graphics
- **screenshots:** make the area outside the window's rounded corners transparent
- **website:** draw mermaid diagrams one run at a time, without flashing the source
- **website:** redraw mermaid diagrams when the system appearance changes
- **make:** delete only a DerivedData folder xcode made for this checkout
- **make:** address review findings in the make targets, test report and hooks
- **website:** fail the build on a markdown link to a script url
- **sidebar:** close a file's tab when it's removed from the files section
- **make:** package and run this checkout's build, not the newest worktree's
- hold the original window delegate until the window closes
- ask before closing a window with unsaved tabs
- **make:** delete the screenshot app's defaults domain on cleanup
- **tabs:** name the unsaved files in the close-tab prompt
- **tabs:** ask before closing any tab with unsaved edits
- **sidebar:** open a favorite when the active tab has unsaved edits
- **make:** unregister screenshots builds xcode made in deriveddata too
- list new window and export as pdf in the keyboard shortcuts window
- **app:** build on xcode 15.0 again and note make screenshots needs xcode 16
- **website:** keep the dollar check's code spans within a paragraph
- **website:** follow github's alert rules and guard dollar signs
- **make:** stop the tailwind watcher when website-serve exits
- **screenshots:** expose the render state through an AppKit view
- **screenshots:** refuse UI-test mode under the real bundle id

### Internal improvements

- fix review findings in CONTRIBUTING.md
- bring CONTRIBUTING.md in line with AGENTS.md
- add SECURITY.md and close the secrets-scan, stranger-read and window-close checks
- **make:** default make release to plain gh, machine settings in Makefile.local
- **plans:** publish the website from the release tag, not main
- **make:** short test report and pre-push checks that match the push
- **make:** unregister old builds in make clean
- **plans:** note what's still unchecked about the window-close guard
- **tabs:** remove TabStore's unused close-others and close-all
- **plans:** close the open items fixed since tasks A-E
- **screenshots:** retake the screenshots at 2x on a Retina display
- **samples:** load the parent-folder image example from the app icon
- drop stale navigation history mentions from AppState and SessionStore comments
- **guide:** list undo and redo in the keyboard shortcuts
- show agents.md, plans, screenshots.md and the website readme in xcode
- note that all four targets share the 13.3 deployment target
- drop stale navigation-history notes about sidebar selection
- **guide:** cover reveal in finder, the files section, changes on disk and reset buttons
- **plans:** note a possible favorites bug and guide gaps found in the guide rewrite
- **guide:** rewrite the user guide for general readers
- **website:** rewrite the home page sections for general readers
- add writing rules for user and contributor docs, checked by make test
- fix contradictions found in the whole-branch review
- **make:** serve the website on port 1414 by default
- **plans:** finish tasks A-E of the roadmap to a public release
- **project:** regenerate the xcode project for decision record 0014
- **plans:** mark task D integrated and start wave 3
- **plans:** mark task B done and fold finished roadmap sections
- **plans:** add the screenshot, website and going-public plans
- tidy check-docs fences, the localization comment rule and 0001
- **plans:** mark task A done and start wave 2
- correct the decision records and make decision after review
- trim AGENTS.md to the current state, linking decision records
- add decision records for the choices that shape the code
- **plans:** mark task C done
- **guide:** split the user guide into one page per topic
- **plans:** mark the roadmap in progress
- add the signing, notarization and auto-updates plan
- add a plans folder with the roadmap to a public release
- add sample documents covering every kind of content markraw renders

## [1.10.0] - 2026-11-10

### Features

- **workspace:** reopen the last session's windows and documents at launch
- **webview:** render github alert blockquotes
- **quicklook:** render mermaid diagrams and math
- **webview:** render mermaid diagrams and math
- **webview:** serve bundled libraries from the assets host

### Bug Fixes

- **app:** stop the unsaved-changes quit alert from crashing
- **webview:** keep the preview scroll position on live re-render
- **webview:** refresh in-file search after a live re-render
- **app:** set the bundle identifier and migrate preferences

### Internal improvements

- note positional arguments for plural strings with extra args
- keep the suite off the real preferences domain
- document session restore
- note live search refresh and scroll keeping in split mode
- note the preferences domain and its migration
- keep AppStateBehaviorTests off the real preferences
- **webview:** cover alert link-definition fallback and raw html bodies
- document github alerts
- sync agent notes with mermaid/math review fixes and the 13.3 minimum
- **make:** add run-bg and hooks to .PHONY
- require macOS 13.3 for the bundled mermaid
- document mermaid and math rendering
- **make:** vendor mermaid and katex

## [1.9.1] - 2026-11-04

### Bug Fixes

- **webview:** load parent-relative images within the open folder

## [1.9.0] - 2026-10-27

### Features

- **webview:** render yaml front matter as a metadata table

## [1.8.3] - 2026-10-15

### Bug Fixes

- **webview:** serve the preview from memory instead of temp files

## [1.8.2] - 2026-10-14

### Bug Fixes

- **quicklook:** restore network.client so WKWebView can launch

## [1.8.1] - 2026-08-21

### Bug Fixes

- **window:** pin the titlebar separator so the sidebar stops blending in
- **changelog:** escape at-mentions in generated release notes

## [1.8.0] - 2026-08-19

### Features

- **search:** match ignoring diacritics across every search surface

### Bug Fixes

- **search:** in-file search no longer dies on a match at the start of a text node
- **search:** valid Unicode match ranges and deterministic tests
- **quicklook:** render previews fully offline; block plaintext-http images app-wide
- **webview:** replace private drawsBackground KVC with public API
- **webview:** unique temp preview pages with full cleanup
- **webview:** escape every string interpolated into JavaScript
- **appstate:** stop leaking the didBecomeActive observer

### Performance

- **workspace:** move folder rescans off the main thread

### Internal improvements

- sync guides with the hardening changes; document sandbox stance
- **concurrency:** adopt `@MainActor` and targeted strict checking
- **favorites:** store paths as a string array with legacy migration
- remove dead code and hoist editor syntax regexes

## [1.7.0] - 2026-08-04

### Features

- **search:** unify in-file search across preview and edit with next/prev navigation

## [1.6.0] - 2026-07-30

### Features

- **sidebar:** permanently delete files and folders from the file tree
- **sidebar:** rename files and folders from the file tree context menu

### Bug Fixes

- **webview:** match GitHub slug algorithm so TOC and anchor links resolve

### Internal improvements

- sync guides and shortcuts with the removed back/forward/refresh
- **i18n:** remove orphaned Back/Forward/Refresh string-catalog keys
- **tab:** drop the back/forward/navigation test cases
- remove unused toolbar back/forward/refresh + dead per-tab navigation
- sync user guide, contributing, and readme with current code
- rename CLAUDE.md to AGENTS.md and symlink the original path
- **dialogs:** unify rename/delete on the NSAlert-based seam
- document root folder reordering in README and user guide

## [1.5.0] - 2026-07-18

### Features

- **sidebar:** reorder root folders via context menu and reorder sheet

### Bug Fixes

- **sidebar:** honor current sort order when picking the initial file

## [1.4.1] - 2026-07-14

### Bug Fixes

- fix issue with theme switching not propagating correctly

## [1.4.0] - 2026-07-08

### Features

- **search:** scroll to the matched line when a search result is clicked

### Internal improvements

- sync README, guides, and CLAUDE.md with current code

## [1.3.0] - 2026-06-29

### Features

- **theme:** match macOS dark mode and add popular themes
- **window:** support multiple independent windows
- **i18n:** add Japanese (ja) translation
- **dialogs:** remember last open and save directories separately
- **export:** add self-contained Export as HTML
- **export:** add a separate PDF export theme setting
- **export:** add Export as PDF for the active document

### Bug Fixes

- **export:** pin export web view appearance to the theme

### Internal improvements

- **export:** rename PDFExportTheme to ExportTheme
- docs,i18n: localize PDF export strings and sync CLAUDE.md
- **webview:** extract shared HTMLRenderer from MarkdownWebView

## [1.2.0] - 2026-06-23

### Features

- localize the UI and ship 14 languages
- font-size controls, zoom shortcuts, and Help/sidebar discoverability

### Internal improvements

- document font-size and show-all features, rename guide title
- **help:** group keyboard shortcuts into a two-column layout
- move user guide to docs/USER_GUIDE.md and link screenshots

## [1.1.0] - 2026-06-23

### Features

- **webview:** reconcile open tabs when files change on disk
- **make:** add a styled drag-to-Applications DMG to the release flow

### Bug Fixes

- **make:** stop changelog.sh exiting 1 and dropping sections

### Internal improvements

- add more app screenshots and docs/screenshots.md
- update screenshot
- update .gitignore
- explain the Gatekeeper first-launch block (Privacy & Security / xattr)

## [1.0.0] - 2026-06-22

### Features

- **about:** show copyright and GPLv3 license in the About window
- **ui:** always show workspace chrome instead of a separate welcome screen
- **favorites:** panel-only favorites with tab menu, ⌘D, full-row hit target
- **shortcuts:** show key symbols and fix find/filter focus
- **search:** add working focus shortcuts + placeholder hints for all three search fields
- **make:** group changelog by conventional commit type
- add show-all-files toggle and VS Code-style Quick Open
- add real-time file watching; fix sort, unsaved state, sidebar animation
- add tooltips to interactive controls
- remove recents, improve TOC/sidebar/welcome UX
- add 8 themes; fix TOC navigation; improve sidebar
- improve save UI with unsaved dot and tab indicator
- add tabs, editor, search, favorites, activity bar, tests
- redesign welcome screen, organize settings into tabs
- prefer README when opening a folder
- add TOC sidebar, help menu, fullscreen shortcut
- add about screen, subfolder counts, search shortcuts; fix CLI
- add navigation, search, link handling, CLI tool, sidebar improvements
- add settings, themes, tree sidebar, drag-and-drop
- initial macOS Markdown viewer app

### Bug Fixes

- **webview:** reload on file switch so images render after changing tabs
- point GitHub repo and issue links at the markraw-app repository
- **make:** launch the freshly-built app, not a stale DerivedData build
- address branch-review follow-ups
- **security:** add CSP to rendered HTML and shell-escape CLI installer paths
- make Markraw the owner handler for .md so QuickLook works by default
- don't claim public.plain-text in the QuickLook extension
- open local non-markdown links and consolidate link routing
- don't drop a folder's files when a sibling has an excluded file
- open local markdown links when clicked
- command palette filtering, duplicates, toolbar layout
- anchor link scrolling and JS click interceptor
- editor typing attributes inheriting heading/bold styles
- command palette filtering, duplicates, make run
- command palette filtering, duplicates, make run
- tab bar click handling and Cmd+W closing tabs first
- command palette background, tab switching/closing, undo menu
- tabs, favorites, menus, search, editor, UI consistency
- local image rendering and folder refresh
- anchor links via heading IDs and smooth scroll

### Performance

- optimize tab switching with JS content update

### Internal improvements

- add an always-latest download link to the README
- **make:** improve the release flow
- **make:** make `make release` use the personal gh account non-interactively
- update README screenshot to current Markraw UI
- add SPDX GPL-3.0-or-later headers to source files
- license under GPLv3
- sync with favorites, shortcuts, cold-start, and hook changes
- run tests on pre-push via a tracked git hook
- sync with current app state
- document commit and branch conventions
- sync documentation with the AppState decomposition
- cover closeTab standalone-cleanup branch
- slim AppState to a coordinator + split MarkrawApp
- extract FileWatcherService for FSEvents
- extract TabStore for tab lifecycle
- extract WorkspaceStore for folders/standalone files + scanning
- extract SettingsStore for typed, injectable settings
- move AppKit modals behind a DialogService seam
- introduce FileSystemClient seam for file IO
- add AppState characterization tests (refactor safety net)
- remove unused SessionStore
- default 'make release' to 'gh p'
- fix stale per-line match expectation in FileSearchService
- sync documentation with current code
- make Makefile portable for all contributors
- add make ql-clean to remove stale QuickLook extensions
- rename app to Markraw with new icon
- add make run-bg for non-blocking launch
- fix content size
- move clean-install testing to its own section
- move clean-install testing guide to CONTRIBUTING
- add CLAUDE.md
- add clean-install testing guide to GETTING_STARTED
- add screenshot, fix placeholder URLs, update license and build config
- add Makefile, icon, changelog, release workflow
- add new documentation

