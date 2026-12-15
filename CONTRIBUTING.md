# Contributing to Markraw

This guide covers setting up the project, how the code is organized, and how to send a change.

## Prerequisites

- **macOS 13.3+** (Ventura 13.3 or later)
- **Xcode 15+** (install from the Mac App Store)
- **Homebrew**, for the tools `make setup` installs: `xcodegen` (generates the Xcode project) and `create-dmg` (packages the DMG)
- Optional, only to build the website (`website/`): `hugo` (`brew install hugo`) and Tailwind's standalone `tailwindcss`; see `website/README.md`

[`AGENTS.md`](AGENTS.md) is the reference for how the code is now and the rules to follow (architecture, docs, commits); this guide is the walkthrough. Read the matching decision record in [`docs/decisions/`](docs/decisions/README.md) before changing what it covers.

## Getting started

1. **Clone the repo:**
   ```bash
   git clone https://github.com/carlosrberto/markraw.git
   cd markraw
   ```

2. **Run first-time setup** (installs xcodegen and create-dmg, sets up the git hooks, generates the Xcode project):
   ```bash
   make setup
   ```

3. **Open in Xcode:**
   ```bash
   make open
   ```

4. **Build and run:** Press `Cmd + R` in Xcode. Make sure the **Markraw** scheme is selected (not QuickLookExtension). Or run `make run` to build and launch from the terminal.

## Project overview

The codebase is organized into five directories under `Markraw/` (`Views/`, `Models/`, `Helpers/`, `Services/`, `Stores/`):

### Root files

| File | Purpose |
|---|---|
| `project.yml` | Xcode project definition (used by xcodegen) |
| `MarkrawApp.swift` | App entry point + `AppDelegate` (file/folder open events), `MarkrawCommands` menu commands and keyboard shortcuts |
| `WindowManager.swift` | App-level registry mapping windows ↔ per-window `AppState`, active (key) window tracking, queued file-opens, and session save/restore |
| `AppState.swift` | **Per-window coordinator** `ObservableObject`: owns the stores/services (Settings/Workspace/Tab + FileSystem/Dialog/FileWatcher seams), re-publishes their changes, and holds cross-cutting UI state + the unsaved-changes guard. Most methods are thin delegations. |
| `MainView.swift` | Always renders `BrowserView` (activity bar + sidebar + toolbar are always present); the welcome content shows in the detail area when no file is open. Hosts the Quick Open overlay. |
| `MarkdownWebView.swift` | `NSViewRepresentable` wrapping `WKWebView` for Markdown rendering, in-file search highlighting, link interception |
| `Preferences.swift` | `AppTheme`, `MarkdownTheme`, and `ExportTheme` enums with the `ThemeColors` struct |
| `SettingsView.swift` | Settings dialog with three tabs: Appearance (app/Markdown/export themes), Content (font-size and width sliders), General (language, startup, updates, ignored folders, CLI tool) |

### Views/ directory

| File | Purpose |
|---|---|
| `BrowserView.swift` | Main workspace layout: activity bar + sidebar + tab bar + detail area, toolbar (view mode picker, Save button, TOC toggle, in-file search) |
| `SidebarView.swift` | File filter (`Cmd + Option + F`), sort menu, standalone Files section, folder trees with drag-and-drop support (no Favorites section: favorites are listed only in the Favorites panel) |
| `HelpWindow.swift` | `HelpWindow` (window controller) + `ShortcutsView` (keyboard shortcuts reference) |
| `AboutWindow.swift` | `AboutWindow` (window controller) + `AboutView` (About Markraw) |
| `TabBarView.swift` | Horizontal tab bar with file tabs, close buttons, hover states, context menu (Close/Close Others/Close All) |
| `ActivityBarView.swift` | Vertical icon strip (Explorer, Search, Favorites) that switches the sidebar panel |
| `QuickOpenView.swift` | Cmd+P "Quick Open" overlay: fuzzy file search with keyboard navigation (up/down/enter/escape) |
| `GlobalSearchView.swift` | Cross-file text search panel: search field, debounced async search, results grouped by file with line-number previews |
| `FavoritesPanelView.swift` | Favorites sidebar panel (the only place favorites are listed): shows starred files with parent folder context, including favorites whose folder isn't currently open |
| `MarkdownEditorView.swift` | `NSViewRepresentable` wrapping `NSTextView` for editing, with debounced syntax highlighting, in-file search highlighting + next/prev, and undo support |
| `MarkdownPreviewView.swift` | Wrapper around `MarkdownWebView` with TOC scroll anchor binding |
| `FolderTreeView.swift` | `DisclosureGroup`-based folder/subfolder trees with recursive file counts and context menus |
| `WelcomeView.swift` | Welcome screen with Open File/Folder cards and drag-drop zone |
| `FolderReorderView.swift` | Sheet for reordering the root folders (**Reorder Folders...** in a folder's context menu) |
| `TOCView.swift` | Table of contents panel (right sidebar) |
| `PDFExportOptionsView.swift` | AppKit accessory view of the Export as PDF save panel: theme (light themes only), paper size, margins, text size, page numbers |
| `SearchInFileField.swift` | Toolbar search field for in-file text search, with prev/next chevron buttons, Enter/Shift+Enter navigation, and a `x / N` match counter |

### Stores/ directory

| File | Purpose |
|---|---|
| `WorkspaceStore.swift` | `ObservableObject` owning open folders + standalone files and folder scanning |
| `TabStore.swift` | `ObservableObject` owning the tabs array, active selection, open/close/cycle, per-tab observation |
| `SessionStore.swift` | Saves and loads the session (windows, folders, tabs) as JSON in `UserDefaults`, for session restore ([0010](docs/decisions/0010-session-restore-on-by-default-in-a-separate-restore-window-group.md)) |

### Models/ directory

| File | Purpose |
|---|---|
| `MarkdownFileItem.swift` | `MarkdownFileItem` and `OpenFolder` value types |
| `TOCItem.swift` | TOC entry + heading `extract`/`slugify` (matches the marked.js slugs) |
| `TabState.swift` | Per-tab `ObservableObject`: fileURL, content, contentOnDisk, TOC, weak WKWebView reference |
| `SettingsStore.swift` | Typed, injectable `UserDefaults`-backed settings (excludedFolders / sortOrder / showAllFiles / editorFontSize / previewFontSize / exportTheme / pdfExportOptions / reopenWindowsAtLaunch / showFrontMatter + read-only appTheme / markdownTheme / contentMaxWidth / imageMaxWidth) |
| `PDFExportOptions.swift` | The Export as PDF options: theme, `PaperSize`, `Margins`, text size, page numbers; `lightThemes` is the list PDF export offers |
| `FavoritesStore.swift` | `ObservableObject` persisting favorite file paths as a string array in UserDefaults (injectable `init(defaults:)`, standardized paths, migrates the legacy comma-joined format) |
| `FileTreeNode.swift` | Tree data model built from flat `[MarkdownFileItem]`, includes recursive `fileCount` |
| `SidebarPanel.swift` | Enum: `explorer`, `search`, `favorites` (activity bar panels) |
| `SortOrder.swift` | Enum: `nameAscending`, `nameDescending`, `dateNewest`, `dateOldest` |
| `ViewMode.swift` | Enum: `preview`, `edit`, `split` (cycles via `.next`) |
| `SearchNavigation.swift` | Next/prev in-file search match request (direction + monotonic token) |
| `AppLanguage.swift` | Enum: in-app language override (System + 15 languages) via `AppleLanguages` in `UserDefaults` |
| `SearchResult.swift` | `SearchResult` and `SearchMatch` structs for global search |

### Helpers/ directory

| File | Purpose |
|---|---|
| `HTMLRenderer.swift` | Builds the rendered-markdown HTML page (marked.js + highlight.js + GitHub CSS); shared by `MarkdownWebView`, PDF export, and HTML export |
| `ImageInliner.swift` | Rewrites local markdown/HTML images to base64 `data:` URIs so exported HTML is self-contained |
| `FileSystemClient.swift` | File IO seam: protocol + `LiveFileSystem` + `InMemoryFileSystem` (test fake) |
| `CLIInstaller.swift` | Installs/uninstalls the `markraw` CLI (privileged via `NSAppleScript`) |
| `DropHandler.swift` | `handleFileDrop()` function for drag-and-drop, `View.if_available_selectionDisabled()` extension |
| `FuzzyMatch.swift` | Token-based fuzzy matching for Quick Open (scoring: exact > prefix > contains) |
| `JSEscape.swift` | Escaping for strings interpolated into JavaScript (shared with QuickLook) |
| `FrontMatter.swift` | YAML front matter → metadata table (shared with QuickLook) |
| `QuickLookHTML.swift` | The QuickLook preview page (compiled into both targets so tests can render it) |
| `StandaloneLibraries.swift` | HTML export: inlines KaTeX and Mermaid only when the document uses them |
| `SearchFolding.swift` | Case- and diacritic-insensitive matching helpers |
| `PreferencesMigration.swift` | One-time copy of the legacy `Markraw` preferences domain ([0009](docs/decisions/0009-a-bundle-identifier-and-a-preferences-migration-where-the-legacy-domain-wins.md)) |
| `WindowCloseGuard.swift` | Asks before a window with unsaved tabs closes ([0015](docs/decisions/0015-a-forwarding-window-delegate-asks-before-a-window-with-unsaved-tabs-closes.md)) |
| `LaunchMode.swift` | UI-test mode (`MARKRAW_UI_TEST`): isolated preferences and scene arguments |
| `WindowAppearance.swift` | Applies the app theme to every window (`.themedWindowContent()`), and draws the main windows' title bar background (`.titleBarBackground()`) ([0017](docs/decisions/0017-every-window-applies-the-app-theme-through-its-nswindow-appearance-and-a-rebuild.md), [0020](docs/decisions/0020-the-main-window-draws-its-own-title-bar-background.md)) |

### Services/ directory

| File | Purpose |
|---|---|
| `DialogService.swift` | Protocol + `LiveDialogService` (NSOpenPanel/NSSavePanel/NSAlert), which keeps modals out of `AppState`. The PDF save panel returns the chosen `PDFExportOptions` with the URL |
| `FileWatcherService.swift` | FSEvents folder watcher with a debounced `onChange` closure (deinit-safe) |
| `FileSearchService.swift` | Async file content search across all open folders using cancellable `Task` |
| `PDFRenderer.swift` | PDF export seam: protocol + `LiveWebViewPDFRenderer` (off-screen `WKWebView` print operation, paginated onto A4 or Letter pages) + `PDFPageNumbers` |
| `PreviewSchemeHandler.swift` | Serves the preview page from memory on the `markraw-preview:` scheme, plus files inside the readable root and the allowlisted vendor files |
| `FileScanner.swift` | Scans folders for Markdown files with modification dates, respects excluded folder list |
| `UpdateService.swift` | Sparkle wrapper behind **Check for Updates…** and the Updates section of Settings; on only in release builds with an https feed and a public key, signed by a team (a Developer ID; not an ad hoc `make install` copy) ([0030](docs/decisions/0030-sparkle-updates-the-app-only-in-release-builds-signed-by-a-team-with-a-key-and-an-https-feed.md)) |

(Editor syntax highlighting is implemented inline in `Views/MarkdownEditorView.swift`, not a separate service.)

### Other directories

| Directory | Purpose |
|---|---|
| `QuickLookExtension/` | Finder spacebar preview extension; its page is `Helpers/QuickLookHTML.swift` |
| `MarkrawTests/` | Unit tests, one file per store, seam or feature (see Running tests) |
| `MarkrawScreenshots/` | UI tests: `ScreenshotTests` takes the screenshots in `docs/screenshots/` (`make screenshots`); the other classes run one at a time with `make ui-test TESTS=<class>` |
| `docs/` | The user guide (`guide/`, also the website's source), decision records (`decisions/`), plans (`plans/`), screenshots |
| `samples/` | A tour of what Markraw renders, one kind of content per file |
| `website/` | The Hugo website, built from `docs/guide`, `samples`, the changelog and the screenshots (`website/README.md`) |
| `scripts/` | The scripts behind the make targets: builds (`build.sh`), tests (`test.sh`), the website build (`website.sh`) and its deploy helpers (`install-website-tools.sh`, `check-website-output.sh`), docs checks (`check-docs.sh`, `check-tone.pl`), changelog, vendored libraries, screenshots (with `round-corners.swift` and `frame-screenshot.swift`), build unregistering, release steps (`notarize.sh`, `sign-sparkle.sh`, `check-release.sh`, `appcast.sh`, `cask.sh`), icon and DMG background generators |

## How it works

1. User opens a `.md` file or folder
2. `WorkspaceStore` scans for Markdown files (respecting the excluded folders list via `SettingsStore`) using `FileScanner`
3. Files are displayed in a tree-structured sidebar (`DisclosureGroup`-based)
4. When a file is selected, `TabStore` opens it in a tab (`TabState`). If a tab for that file already exists, it is selected instead of creating a new one.
5. `TabState` reads the file content and extracts the table of contents
6. `MarkdownWebView` builds the page with `HTMLRenderer`: `marked.js` (Markdown parser) + `highlight.js` (syntax highlighting) + GitHub CSS
7. The page is served from memory by `PreviewSchemeHandler` on the `markraw-preview:` scheme, at a URL that mirrors the file's path, so relative image paths resolve while nothing is written to disk ([0003](docs/decisions/0003-previews-are-served-from-memory-never-written-to-disk.md))
8. A JavaScript click handler in the page intercepts link clicks: in-page anchors scroll within the page, and every other link is posted to the `linkClick` `WKScriptMessageHandler`. The `Coordinator.routeLinkClick` then routes it: local `.md` files open in the app (resolved against the page's base URL, preserving subdirectories), and other local files plus web/mail/tel links open in the default app via `NSWorkspace`. The `WKNavigationDelegate` reuses the same routing as a fallback.
9. In-file search runs in the page: Swift calls `requestSearch(q)` through `callAsyncJavaScript`, which waits for the render to finish, then walks the DOM text nodes and wraps matches in `<mark>` elements
10. `FileWatcherService` (FSEvents) and app re-activation trigger a rescan, so the sidebar and open tabs follow changes on disk
11. Windows, folders and tabs are restored at launch when **Reopen windows and documents at launch** is on (the default); see [0010](docs/decisions/0010-session-restore-on-by-default-in-a-separate-restore-window-group.md).

## Running tests

```bash
make test
```

This runs `scripts/check-docs.sh` (decision records, plans and the wording list), then the full XCTest suite through `scripts/test.sh`, which prints one line per test class, each failure with its file, line and message, and the total (the count drifts; `make test` output is authoritative). xcodebuild's full output goes to `build/test.log`; `make test VERBOSE=1` prints it instead.

- There's one test file per store, seam or feature (`TabStoreTests`, `SessionRestoreTests`, `WindowCloseGuardTests`, …). `AppState` is tested through in-memory and scripted fakes (`InMemoryFileSystem`, `FakeDialogService`): no disk, no modal dialogs.
- Some suites render in a real `WKWebView` inside the test host: `SplitSearchRefreshTests`, `PreviewSchemeRenderTests`, `MermaidMathRenderTests`, `AlertRenderTests`, `QuickLookHTMLTests`.
- The test host runs inside the app's real preferences domain, so every test that builds an `AppState` passes `settings: isolatedSettings()` and `favorites: isolatedFavorites()` (`TestSupport.swift`), and no test reads or writes `UserDefaults.standard`.
- The UI tests (`make screenshots`, `make ui-test TESTS=<class>`) aren't part of `make test`. They run under their own bundle id, never `com.carlosroberto.markraw`, so they can't touch your settings ([0013](docs/decisions/0013-ui-tests-run-markraw-isolated-under-its-own-bundle-id.md)).

## Making changes

### Adding a new Markdown theme

1. Add a new case to the `MarkdownTheme` enum in `Preferences.swift`
2. Define its `label` and its `colors` (background, foreground, code background, etc., with `colorMode` `light` or `dark`); add a light theme to the light cases of `isDark` too
3. It then appears in Settings and, when its `colorMode` is `light`, in the Export as PDF options (`PDFExportOptions.lightThemes`)

### Modifying the sidebar

The sidebar views are in `Views/SidebarView.swift`:
- `SidebarView`: contains the file filter search field (focused by `Cmd + Option + F` via `appState.focusFileSearch`) and sort menu at the top, followed by the standalone **Files** section and folder trees; supports drag and drop via `.onDrop`. There's no Favorites section here: favorites are listed only in `FavoritesPanelView`.
- `SectionHeader`: reusable header with icon, title, and count badge
- `FileRow`: row view for files in the sidebar

Favorites are listed in `Views/FavoritesPanelView.swift` (`FavoritesPanelView` + `FavoritePanelRow`), the Favorites activity-bar panel. Add a favorite by right-clicking a file row (folder tree / Files list), right-clicking a tab, or pressing `Cmd + D`; persistence is in `Models/FavoritesStore.swift`.

Folder tree views are in `Views/FolderTreeView.swift`:
- `FolderTreeView`: expandable top-level folder with `DisclosureGroup`; folder label click toggles expand/collapse; right-click context menu with New File..., New Folder..., Rename Folder..., Move Up, Move Down, Reorder Folders..., Refresh, Close Folder and Delete Folder... (only root folders reorder)
- `RecursiveTreeView` / `SubfolderTreeView`: render nested folder trees with clickable expand/collapse at every level; right-click a file for Rename..., Add to/Remove from Favorites, Reveal in Finder and Delete...; a subfolder's menu has New File..., New Folder..., Rename Folder... and Delete Folder...
- `FileTreeNode` (in `Models/FileTreeNode.swift`): tree data model built from flat file lists; includes a `fileCount` computed property for recursive file counts displayed as badges on subfolders

### Modifying the toolbar

The toolbar is defined in `BrowserView` (in `Views/BrowserView.swift`):
- All items use the `.automatic` placement: the view mode picker (segmented control for Preview/Edit/Split), the Save button (with an orange dot when the file has unsaved changes), the TOC toggle button and `SearchInFileField` for in-file search
- Keyboard shortcuts for files, tabs, edit mode, search and save are registered in `MarkrawApp.swift`, in the `CommandGroup` blocks of `MarkrawCommands`

### Modifying the tab bar

The tab bar is in `Views/TabBarView.swift`:
- `TabBarView`: horizontal scroll view of tab items, shown when tabs are non-empty
- `TabItemView`: individual tab with file name, close button (visible on hover/active), accent underline for active tab, context menu

Tab state management is in `Models/TabState.swift` (per-tab) and `Stores/TabStore.swift` (the tab array + active selection); `AppState` delegates to the store.

### Modifying the activity bar

The activity bar is in `Views/ActivityBarView.swift`:
- `ActivityBarView`: vertical stack of `ActivityBarButton` items, one per `SidebarPanel` case
- `ActivityBarButton`: icon button with active indicator (accent bar on left edge), hover state
- Clicking the active panel toggles sidebar visibility; clicking a different panel switches to it

### Modifying Quick Open (Cmd+P)

The Quick Open overlay is in `Views/QuickOpenView.swift`:
- `QuickOpenView`: modal overlay with search field, filtered results list, keyboard navigation
- `QuickOpenRow`: row displaying file name and relative path
- Fuzzy matching logic is in `Helpers/FuzzyMatch.swift`

### Modifying global search

The global search panel is in `Views/GlobalSearchView.swift`:
- `GlobalSearchView`: search field with debounced query, result list
- `SearchResultFileSection`: expandable file group header with match count
- `SearchMatchRow`: individual match with line number and highlighted text
- Search logic is in `Services/FileSearchService.swift`

### Modifying the editor

The Markdown editor is in `Views/MarkdownEditorView.swift`:
- `MarkdownEditorView`: `NSViewRepresentable` wrapping `NSTextView` with monospaced font, line wrapping, padding
- `Coordinator`: handles `textDidChange` with debounced binding update (300ms) and syntax highlighting (200ms)
- Syntax highlighting rules live inline in `MarkdownEditorView.swift` (no separate highlighter class): regex patterns for headings, bold, italic, code fences, inline code, links, list markers, blockquotes, horizontal rules

### Modifying the sidebar file filter

The file filter search field is at the top of `SidebarView` (in `Views/SidebarView.swift`), placed above the file list. It filters both standalone files and folder contents using a `searchText` state variable. The sort menu is adjacent to the filter field.

### Modifying link handling

Link interception lives in `MarkdownWebView.Coordinator`:
- A JavaScript click handler intercepts every link: in-page anchors scroll within the page, and every other link is posted to the `linkClick` `WKScriptMessageHandler`, which calls `routeLinkClick(_:)`
- `routeLinkClick(_:)` routes a URL: local `.md` files open in the app via `AppState.navigateToLocalMdFile()`; other local files plus `http`/`https`/`mailto`/`tel` open in the default app via `NSWorkspace`
- `decidePolicyFor navigationAction` reuses `routeLinkClick` as a fallback for navigations the JS handler doesn't catch
- Local link resolution: the relative path is resolved against the directory of the currently viewed file

### Concurrency

The project builds with `SWIFT_STRICT_CONCURRENCY: targeted` (set in `project.yml` for every target). Every `ObservableObject` that feeds SwiftUI is annotated `@MainActor`; pure helpers (`FileScanner`, `HTMLRenderer`, `JSEscape`, …) stay nonisolated so background work (the detached folder rescans in `WorkspaceStore` and the search engine in `FileSearchService`) stays legal. For new code: annotate any new SwiftUI-facing store/service `@MainActor`, keep blocking work in `Task.detached` over value-type snapshots, and keep the build warning-free under targeted checking.

### Rendered-HTML security (CSP)

Both pages carry a `<meta http-equiv="Content-Security-Policy">` tag with `connect-src 'none'`, `base-uri 'none'` and no remote script sources: the app's, built by `Helpers/HTMLRenderer.swift`, and QuickLook's, built by `Helpers/QuickLookHTML.swift` ([0006](docs/decisions/0006-csp-inline-scripts-and-the-assets-host-never-unsafe-eval.md)). The two CSPs differ on purpose: the app allows `img-src https:` (remote images are a feature; plaintext `http:` is blocked), while the QuickLook extension allows only `img-src file: data:`, so a Finder preview makes no network request (no tracking pixels). The extension still needs the `network.client` entitlement, because a sandboxed `WKWebView` can't launch its web content process without it (previews render blank); the CSP is what keeps it offline, so don't loosen it. If you change the bundled JS/CSS loading strategy, update the CSP `script-src`/`style-src`/`img-src`/`font-src` directives in both files to match. The `markraw` CLI installer (`Helpers/CLIInstaller.swift`) shell-quotes every path it passes into the privileged `do shell script` via `shellQuote()`; keep paths quoted when editing the install/uninstall commands.

**Every string interpolated into JavaScript must go through `Helpers/JSEscape.swift`** (shared with the QuickLook extension). Use `JSEscape.templateLiteral(_:)` for text placed inside a `` `...` `` template literal in the generated page (markdown content, file directory paths) and `JSEscape.singleQuoted(_:)` for `'...'` string arguments passed to `evaluateJavaScript` (search queries, anchor ids, scroll targets). Raw interpolation is script injection: a folder named `` doc`+alert(1)+`s `` would execute.

### Modifying the About screen

The About window is defined in `Views/AboutWindow.swift` as `AboutWindow` (static helper) and `AboutView` (SwiftUI view). It is shown from the **Markraw > About Markraw** menu item via `CommandGroup(replacing: .appInfo)`. The view displays the app icon, name, version, build number, author link, website link, GitHub repository link, copyright and license link.

### Modifying the CLI tool (markraw)

The CLI script is generated inline in `CLIInstaller.scriptContent` (in `Helpers/CLIInstaller.swift`). It uses `open -a "Markraw"` to launch the app. The script validates file existence before opening and prints error messages to stderr. The Settings view (`SettingsView.swift`) uses a `cliToggle` state variable to force an immediate UI update after install or uninstall.

### Updating bundled resources

The CSS and JS libraries are in `Markraw/Resources/`. To update:
- `marked.min.js`: download from [marked on npm](https://www.npmjs.com/package/marked)
- `highlight.min.js`: download from [highlight.js](https://highlightjs.org/)
- `github-markdown.css`: download from [github-markdown-css](https://github.com/sindresorhus/github-markdown-css)

Mermaid and KaTeX live in `Markraw/Resources/vendor/`, which `make vendor` regenerates (pinned versions, sha256-checked, `scripts/vendor-libs.sh`); never edit it by hand. Their versions are in the script.

Sparkle, the updater, is the only Swift package; its exact version is under `packages` in `project.yml`. After an upgrade, `make package` must still pass `check-release` (see Sparkle's helpers in `AGENTS.md`).

### Regenerating the app icon

```bash
make icon              # runs scripts/generate-icon.swift and copies the PNGs into Assets.xcassets
make icon-cache-clear  # if Finder or the Dock keeps showing the old icon (needs sudo)
```

### After adding or removing Swift files

Whenever you add, rename, or delete a `.swift` file, regenerate the Xcode project:

```bash
make generate
```

Then reopen the project in Xcode.

## Make commands

The Makefile has the common tasks. `make help` lists every target.

### Daily development

```bash
make setup          # First time: install xcodegen + create-dmg, set git hooks, generate project
make open           # Open in Xcode
make run            # Build and launch from the terminal
make build          # Build without launching (short report; full log in build/build-debug.log, VERBOSE=1 for all of it)
make test           # Check the docs, then run the unit tests (VERBOSE=1 for xcodebuild's output)
make clean          # Unregister old builds from macOS (all but installed copies), wipe this checkout's build cache (DerivedData)
make clean-build    # Clean + rebuild
make check-docs     # The docs checks alone (decision records, plans, wording)
make screenshots    # Regenerate docs/screenshots (UI tests, isolated bundle id)
```

### Docs and website

```bash
make decision TITLE="…"  # Next decision record + its index row
make website-serve       # Serve the website at localhost:1414, rebuilt on change
make website-check       # Build the website, failing on any warning (short report; VERBOSE=1 for the tools' output)
```

### Versioning

```bash
make version        # Show current version and build number
make bump-patch     # Bug fix:      1.0.0 → 1.0.1
make bump-minor     # New feature:  1.0.0 → 1.1.0
make bump-major     # Breaking:     1.0.0 → 2.0.0
```

Each bump command updates the version and build number in `project.yml`, then regenerates the Xcode project.

### Releasing

```bash
make bump-minor     # 1. Pick patch/minor/major
make prepare        # 2. Update CHANGELOG, build release zip + DMG (signed and notarized), write appcast.xml, commit
make release        # 3. Tag, push, create GitHub Release (zip + DMG + appcast.xml), update the Homebrew cask
```

`make prepare` generates the CHANGELOG from git commits since the last tag, builds the release zip and DMG (`make package`), writes `appcast.xml`, the update feed for that zip (`make appcast`), and commits `CHANGELOG.md` and the version files; the zip, the DMG and `appcast.xml` are gitignored. `make release` creates the git tag, pushes commits and tag together (the pre-push hook runs the tests once; if the push fails, the local tag is deleted), and creates a GitHub Release with the zip, the DMG and `appcast.xml` attached. Installed copies read that `appcast.xml` to find the update, and the pushed tag starts the workflow that publishes the website (`website/README.md`). `make prepare` needs the signing setup below, because the updater is on in release builds; the Version & Release and Auto-updates sections of `AGENTS.md` have the details. `make release` runs `gh`; to use another account's token, set `GH` in a gitignored `Makefile.local` (see `Makefile.local.example`).

### Homebrew cask

`make release` also publishes the Homebrew cask, `Casks/markraw.rb` in [carlosrberto/homebrew-tap](https://github.com/carlosrberto/homebrew-tap), so `brew install --cask carlosrberto/tap/markraw` installs the new version. After the GitHub Release is created, it writes the cask with `scripts/cask.sh` (version and sha256 of the zip it uploaded) into a clone of the tap at `TAP` (default `../homebrew-tap`, next to this checkout; `make release TAP=path/to/clone` for another place), commits `markraw <version>` there and pushes it. Before tagging, it stops if that clone has uncommitted changes or can't be fast-forwarded. Without a clone at `TAP`, it skips the cask and says so, and the rest of the release works as before. If the cask step fails after the release is published, the zip is kept: fix the error and run `make release-cask`. `make undo-release` reverts the tap's last commit when it is `markraw <version>`.

`scripts/cask.sh v<version>` prints the cask for a published release without writing anything (it downloads the zip with `gh`). To check a change to the cask, copy its output into a throwaway tap (`brew tap-new <user>/<name>`, then `Casks/markraw.rb` in it), run `brew trust --cask <user>/<name>/markraw`, `brew style --cask` and `brew audit --cask --strict` on `<user>/<name>/markraw`, then `brew untrust` and `brew untap` it. The reasons for each stanza are in [0029](docs/decisions/0029-the-homebrew-cask-lives-in-the-maintainer-s-tap-and-make-release-updates-it.md).

### Signing and notarization

A release that isn't signed with a Developer ID and notarized by Apple is blocked by Gatekeeper the first time a downloaded copy is opened. Signing needs a paid Apple Developer account, a **Developer ID Application** certificate in your login keychain, and a `notarytool` profile made once with an app-specific password from account.apple.com:

```bash
xcrun notarytool store-credentials <profile> --apple-id <email> --team-id <team>
```

Then set three variables in a gitignored `Makefile.local` (copy `Makefile.local.example`):

```make
SIGN_IDENTITY = Developer ID Application: Your Name (TEAMID1234)
TEAM_ID = TEAMID1234
NOTARY_PROFILE = <profile>
```

`security find-identity -v -p codesigning` prints the identity; the team ID is the code in parentheses at its end. Keep both out of tracked files.

With those set, `make dist`, `make dmg`, `make package` and `make prepare` sign the app and the QuickLook extension with the hardened runtime, send the build to Apple, wait for the verdict (a few minutes, over the network) and staple the ticket to the app and to the DMG. `make package` then runs `make check-release`, which asks Gatekeeper (`spctl`) about the app in the zip, the DMG and the app in it, and fails if any of them isn't accepted as `Notarized Developer ID`. The first signed build asks to use the key in your keychain: enter your Mac login password and choose **Always Allow**.

Without those variables, `make build-release` and `make install` still work: the build is signed ad hoc, and a copy of it needs the [Open Anyway steps](docs/guide/troubleshooting.md#macos-blocks-the-app) on another Mac. `make dist`, `make dmg`, `make package` and `make prepare` stop before building, because `project.yml` sets the update-signing key and a build with the updater on ships only signed and notarized ([0026](docs/decisions/0026-a-build-with-the-updater-on-ships-only-signed-with-a-developer-id-and-notarized.md)). The reasons for signing and notarizing are in decision records [0021](docs/decisions/0021-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md) and [0022](docs/decisions/0022-releases-are-notarized-and-checked-with-gatekeeper-before-they-ship.md).

### Other useful commands

```bash
make dist              # Build release + create the zip (needs the signing setup)
make dmg               # Build release + create a drag-to-Applications DMG (needs the signing setup)
make package           # Build release once + create both, commit nothing (what make prepare runs)
make check-release     # Ask Gatekeeper about the zip and DMG already built
make install           # Build release + copy to /Applications
make icon              # Regenerate app icon
make icon-cache-clear  # Fix macOS showing old icon
make ql-reset          # Fix QuickLook not working
make ql-clean          # Unregister old builds and their QuickLook extensions, then reset QuickLook
make vendor            # Re-download the pinned Mermaid + KaTeX
make release-notes     # Preview auto-generated release notes
```

## Code style

- Follow standard Swift naming and formatting, and section code within a file with `// MARK: -`.
- Sparkle, for updates, is the only Swift package. Everything else is system frameworks (SwiftUI, WebKit, AppKit, Quartz) and bundled JS/CSS; a new dependency comes with a decision record.
- Put views in `Views/`, models in `Models/`, helpers in `Helpers/`, services in `Services/` and stores in `Stores/`, one responsibility per file.
- Add unit tests in `MarkrawTests/` for new models, stores, services and helpers.
- Localize every UI string. Strings live in `Markraw/Localizable.xcstrings` (English + 14 languages), each with a `comment:` saying where it appears; see Localization in `AGENTS.md`.
- Read and write preferences through `LaunchMode.defaults`, never `UserDefaults.standard` (`LaunchModeTests` fails on a new one).

## Docs

- A significant change (a security boundary, a platform requirement, a dependency, a persistence format, a cross-cutting pattern) comes with a decision record in the same commit: `make decision TITLE="…"`. An accepted record is never edited; a change of mind is a new record that supersedes it.
- User-facing changes update the matching page in `docs/guide/`, which is also the website's source.
- `make test` starts with the docs checks, including a list of words and phrases to leave out (`scripts/check-tone.pl`). The writing rules for user and contributor docs are under Docs rules in `AGENTS.md`.

## Submitting changes

1. Create a branch from `main`, named `<type>/<short-description>` in kebab-case, with a Conventional Commits type (`feat`, `fix`, `chore`, `refactor`, `docs`, `test`, `perf`):
   ```bash
   git checkout -b feat/your-feature-name
   ```

2. Make your changes and test by building and running in Xcode (`Cmd + R`)

3. Run the test suite:
   ```bash
   make test
   ```

4. Commit with a [Conventional Commits](https://www.conventionalcommits.org/) message: `<type>(<scope>): <subject>`, imperative, lowercase, no trailing period. The `commit-msg` hook rejects other subjects, and AI-attribution lines (`Co-Authored-By` an AI model, "Generated with …").
   ```bash
   git commit -m "fix(scanner): skip excluded files without dropping sibling folders"
   ```

5. Keep history linear: rebase on `main` instead of merging it in. Push and open a Pull Request; the `pre-push` hook runs `make test` (or only the docs checks, for a docs-only change), and `make website-check` when the commits touch what the website is built from:
   ```bash
   git push origin feat/your-feature-name
   ```

6. Describe what you changed and why in the PR description

## Testing a clean install

Before a release, check the install as a new user would see it. A development Mac can't reproduce that exactly, because macOS caches app registrations, icons and QuickLook extensions. There are three ways to test:

**Option 1: Test on another Mac (best)**

This is the most reliable test. Send the zip to another Mac and go through the install:

1. Build the release zip: `make dist` (it needs the [signing setup](#signing-and-notarization); without it, zip the app `make build-release` reports)
2. Send `Markraw-<version>.zip` to the other Mac
3. Verify: unzip and open the app (a notarized build opens after macOS asks once to confirm; an ad hoc build needs the steps in [macOS blocks the app](docs/guide/troubleshooting.md#macos-blocks-the-app)), app icon, QuickLook (press Space on a `.md` file), drag and drop, CLI install from Settings

The release zip is a Universal binary (ARM + Intel), so it works on both Apple silicon and Intel Macs.

**Option 2: Test locally with cache clearing**

1. Uninstall the CLI tool (Settings > General > Command Line Tool > Uninstall)
2. Remove the app from `/Applications` if previously copied there
3. Clear caches:
   ```bash
   make clean
   make icon-cache-clear
   make ql-reset
   ```
4. Test from the release zip:
   ```bash
   make dist
   unzip -o Markraw-*.zip -d /tmp
   open /tmp/Markraw.app
   ```

**Option 3: Use a macOS virtual machine**

A virtual machine gives a clean macOS without a second Mac. VirtualBuddy and UTM are free and run macOS VMs on Apple silicon.

**Verification checklist:**

- [ ] A notarized build opens after the "downloaded from the internet" confirmation, with no Gatekeeper block (an ad hoc build: after System Settings > Privacy & Security > Open Anyway)
- [ ] The preview renders, with a diagram and a formula (the web view under the hardened runtime)
- [ ] App icon shows correctly in Dock and Finder
- [ ] Opening a `.md` file works (drag and drop or File > Open)
- [ ] Opening a folder shows the sidebar tree
- [ ] Tabs work (open multiple files, close tabs), and they reopen at the next launch (Settings > General > Reopen windows and documents at launch, on by default)
- [ ] Favorites work (right-click a file or tab / `Cmd + D` to star, check the Favorites panel)
- [ ] Edit mode works (Cmd+E to toggle, Cmd+S to save)
- [ ] Go to File works (Cmd+P to open, fuzzy search)
- [ ] Markraw > Check for Updates… is in the menu (release builds only)
- [ ] Global search works (search panel in activity bar)
- [ ] QuickLook works (select `.md` in Finder, press Space), after the app has been opened once
- [ ] Dark mode and theme switching work
- [ ] CLI tool installs from Settings and `markraw` command works

## Reporting issues

Open an issue at [GitHub Issues](https://github.com/carlosrberto/markraw/issues) and pick a form (`.github/ISSUE_TEMPLATE/`):

- **Bug report** (`bug_report.yml`, label `bug`): Markraw and macOS versions, steps to reproduce, expected and actual result, and optionally the Markdown that shows the problem.
- **Feature request** (`feature_request.yml`, label `enhancement`): what you're trying to do and what Markraw could do about it.

Blank issues are allowed (`config.yml`). Security problems go through private vulnerability reporting, never an issue ([SECURITY.md](SECURITY.md)); the issue chooser links to it.
