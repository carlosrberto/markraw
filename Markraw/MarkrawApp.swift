// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

@main
struct MarkrawApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    // Shared across all windows so favorites stay in sync everywhere.
    @StateObject private var favoritesStore = FavoritesStore(defaults: LaunchMode.defaults)

    init() {
        // A UI test under the real bundle id stops here, before any window
        // or store touches the user's domain (see LaunchMode).
        LaunchMode.refuseUnsafeLaunch()
        // Before any store/@AppStorage reads preferences. (Not in a UI test:
        // see LaunchMode.)
        PreferencesMigration.runAtLaunch()
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            WindowRootView(favoritesStore: favoritesStore)
        }
        .windowStyle(.titleBar)
        .commands {
            MarkrawCommands()
        }

        // Windows opened by session restore (same content). A separate group
        // so each one registers as requested by the restore — see
        // WindowManager.openWindow. Never the target of external events
        // (file opens go to the "main" group, as before).
        WindowGroup(id: "restore") {
            WindowRootView(favoritesStore: favoritesStore, isRestoreWindow: true)
        }
        .windowStyle(.titleBar)
        .handlesExternalEvents(matching: [])

        Settings {
            SettingsView()
                .defaultAppStorage(LaunchMode.defaults)
        }
    }
}

// MARK: - Per-window root

/// The content of each window. Each window owns its own ``AppState`` (an
/// independent workspace: folders, tabs, selection, view mode) while sharing the
/// app-wide ``FavoritesStore``. Registers with the ``WindowManager`` so global
/// handlers can find the active window, and publishes its state to the menu
/// commands via `focusedSceneObject`.
struct WindowRootView: View {
    @StateObject private var appState: AppState
    private let favoritesStore: FavoritesStore
    @Environment(\.openWindow) private var openWindow
    private let isRestoreWindow: Bool

    init(favoritesStore: FavoritesStore, isRestoreWindow: Bool = false) {
        self.favoritesStore = favoritesStore
        self.isRestoreWindow = isRestoreWindow
        _appState = StateObject(wrappedValue: AppState(
            dialogs: LiveDialogService(defaults: LaunchMode.defaults),
            settings: SettingsStore(defaults: LaunchMode.defaults),
            favorites: favoritesStore))
    }

    var body: some View {
        MainView()
            .environmentObject(appState)
            .environmentObject(favoritesStore)
            .focusedSceneObject(appState)
            .defaultAppStorage(LaunchMode.defaults)
            .background(WindowActivationObserver(
                onActivate: { WindowManager.shared.setActive(appState) },
                onAttach: { window in
                    // Markraw restores its own session; keep macOS's window
                    // restoration from reopening the same windows again.
                    // A UI test never leaves window state behind either.
                    if WindowManager.shared.restoresSession || LaunchMode.isUITest {
                        window.isRestorable = false
                    }
                    appState.hostWindow = window
                    // Ask before a window with unsaved tabs closes (0015).
                    WindowCloseGuard.install(on: window) { [weak appState, weak window] in
                        appState?.windowShouldClose(
                            isTerminating: WindowManager.shared.isTerminating,
                            closeWindow: { window?.close() }
                        ) ?? true
                    }
                    if LaunchMode.isUITest { UITestScene.attach(window, state: appState) }
                    if appState.closeWindowRequested { window.close() }
                }))
            .onAppear {
                // Restoring the last session opens its other windows from here.
                WindowManager.shared.openWindow = { openWindow(id: "restore") }
                WindowManager.shared.register(appState, requested: isRestoreWindow)
                if LaunchMode.isUITest { UITestScene.apply(to: appState) }
                appState.startWatching()
            }
            .onDisappear {
                WindowManager.shared.unregister(appState)
                appState.stopFileWatchers()
                appState.windowDidClose()
            }
    }
}

// MARK: - Menu commands

/// All menu commands, targeting the focused window's ``AppState`` via
/// `@FocusedObject` so they act on (and reflect the state of) the key window.
/// When no window is focused the commands are disabled.
struct MarkrawCommands: Commands {
    @FocusedObject private var appState: AppState?
    @Environment(\.openWindow) private var openWindow
    /// View > Show Front Matter. Read here rather than through `AppState`, so
    /// the checkmark follows the Settings toggle, which writes the key directly.
    @AppStorage(SettingsStore.showFrontMatterKey, store: LaunchMode.defaults) private var showFrontMatter = true
    @ObservedObject private var updates = UpdateService.shared

    private var hasFile: Bool { appState?.selectedFileURL != nil }

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Window") { openWindow(id: "main") }
                .keyboardShortcut("n", modifiers: [.command, .shift])

            Divider()

            Button("New File...") { appState?.newFile() }
                .keyboardShortcut("n")
                .disabled(appState == nil)
            Button("Open File...") { appState?.openFilePanel() }
                .keyboardShortcut("o")
                .disabled(appState == nil)
            Button("Open Folder...") { appState?.openFolderPanel() }
                .keyboardShortcut("o", modifiers: [.command, .shift])
                .disabled(appState == nil)

            Divider()

            Button("Save") { appState?.saveCurrentFile() }
                .keyboardShortcut("s")
                .disabled(!hasFile || !(appState?.hasUnsavedChanges ?? false))

            Button("Save As...") { appState?.saveAsFile() }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(!hasFile)

            Divider()

            Button("Export as PDF...") { appState?.exportToPDF() }
                .keyboardShortcut("p", modifiers: [.command, .option])
                .disabled(!hasFile)

            Button("Export as HTML...") { appState?.exportToHTML() }
                .disabled(!hasFile)

            Divider()

            Button(appState?.activeFileIsFavorite == true ? "Remove from Favorites" : "Add to Favorites") {
                appState?.toggleActiveFavorite()
            }
            .keyboardShortcut("d")
            .disabled(!hasFile)
        }

        // Undo/Redo: provided automatically by macOS in the Edit menu via the
        // responder chain (NSTextView handles Cmd+Z / Cmd+Shift+Z).
        CommandGroup(after: .textEditing) {
            Button("Go to File...") { appState?.showCommandPalette = true }
                .keyboardShortcut("p")
                .disabled(appState == nil)

            Button("Find in File...") { appState?.focusInFileSearch = true }
                .keyboardShortcut("f")
                .disabled(!hasFile)

            Button("Find in All Files...") {
                appState?.isSidebarVisible = true
                appState?.activeSidebarPanel = .search
                appState?.focusGlobalSearch = true
            }
            .keyboardShortcut("f", modifiers: [.command, .shift])
            .disabled(appState == nil)

            Button("Filter Files in Sidebar...") {
                appState?.isSidebarVisible = true
                appState?.activeSidebarPanel = .explorer
                appState?.focusFileSearch = true
            }
            .keyboardShortcut("f", modifiers: [.command, .option])
            .disabled(appState == nil)

            Divider()

            Button("Toggle Edit Mode") {
                if let appState { appState.viewMode = appState.viewMode.next }
            }
            .keyboardShortcut("e")
            .disabled(!hasFile)
        }

        CommandGroup(before: .windowArrangement) {
            Button("Next Tab") { appState?.selectNextTab() }
                .keyboardShortcut(.tab, modifiers: [.control])
                .disabled((appState?.tabs.count ?? 0) <= 1)

            Button("Previous Tab") { appState?.selectPreviousTab() }
                .keyboardShortcut(.tab, modifiers: [.control, .shift])
                .disabled((appState?.tabs.count ?? 0) <= 1)

            Divider()
        }

        CommandGroup(after: .sidebar) {
            Button("Toggle Sidebar") { appState?.isSidebarVisible.toggle() }
                .keyboardShortcut("b", modifiers: [.command])
                .disabled(appState == nil)

            Toggle("Show All Files", isOn: Binding(
                get: { appState?.showAllFiles ?? false },
                set: { appState?.setShowAllFiles($0) }
            ))
            .keyboardShortcut(".", modifiers: [.command, .shift])
            .disabled(appState == nil)

            Button("Toggle Table of Contents") {
                LaunchMode.defaults.set(
                    !LaunchMode.defaults.bool(forKey: "showTOC"),
                    forKey: "showTOC"
                )
            }
            .keyboardShortcut("t", modifiers: [.command, .shift])

            Toggle("Show Front Matter", isOn: $showFrontMatter)

            Divider()

            // Font size — acts on the active surface (preview in preview mode,
            // otherwise the editor).
            Button("Increase Font Size") { appState?.increaseActiveFontSize() }
                .keyboardShortcut("+", modifiers: [.command])
                .disabled(appState?.activeTab == nil)
            Button("Decrease Font Size") { appState?.decreaseActiveFontSize() }
                .keyboardShortcut("-", modifiers: [.command])
                .disabled(appState?.activeTab == nil)
            Button("Reset Zoom") { appState?.resetActiveFontSize() }
                .keyboardShortcut("0", modifiers: [.command])
                .disabled(appState?.activeTab == nil)

            Divider()

            Button("Toggle Full Screen") {
                NSApp.keyWindow?.toggleFullScreen(nil)
            }
            .keyboardShortcut(.return, modifiers: [.command, .shift])
        }

        CommandGroup(replacing: .help) {
            Link("User Guide", destination: URL(string: "https://markraw.makeinstall.dev/docs/")!)
            Button("Keyboard Shortcuts") {
                HelpWindow.showShortcuts()
            }
            Divider()
            Link("Changelog", destination: URL(string: "https://markraw.makeinstall.dev/changelog/")!)
            Link("Report an Issue", destination: URL(string: "https://github.com/makeinstall-dev/markraw/issues")!)
            Link("GitHub Repository", destination: URL(string: "https://github.com/makeinstall-dev/markraw")!)
        }

        CommandGroup(replacing: .appInfo) {
            Button("About Markraw") {
                AboutWindow.show()
            }
            if updates.isEnabled {
                Button("Check for Updates…") {
                    updates.checkForUpdates()
                }
                .disabled(!updates.canCheckForUpdates)
            }
            Divider()
            Button("Install Command Line Tool...") {
                CLIInstaller.install()
            }
        }
    }
}

// MARK: - AppDelegate handles "open -a", double-click, and launch events

class AppDelegate: NSObject, NSApplicationDelegate {
    private var keyMonitor: Any?

    func applicationWillFinishLaunching(_ notification: Notification) {
        // With session restore on, Markraw reopens the last session's windows
        // itself. Ignore any window state macOS saved (when "Close windows
        // when quitting an application" is off, or from a version without
        // this setting), so those windows aren't reopened twice. Registered,
        // not persisted: with the setting off, launches behave as before.
        // A UI test never restores macOS's window state either.
        if WindowManager.shared.restoresSession || LaunchMode.isUITest {
            UserDefaults.standard.register(defaults: ["ApplePersistenceIgnoreState": true])
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Start Sparkle's scheduled update checks (no-op in builds without an
        // update key — see UpdateService).
        _ = UpdateService.shared

        // A file path passed directly on the command line (e.g. launching the
        // binary with an argument). `open -a` / double-clicks come through
        // application(_:open:) instead.
        let args = CommandLine.arguments
        if args.count > 1 {
            WindowManager.shared.open(URL(fileURLWithPath: args[1]))
        }

        // Intercept Cmd+W: close the active tab in the key window first; close
        // the window only when that window has no tabs left.
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.modifierFlags.contains(.command),
                  !event.modifierFlags.contains(.shift),
                  event.charactersIgnoringModifiers == "w" else { return event }

            guard let appState = AppDelegate.tabOwnerForCloseCommand(
                keyWindow: NSApp.keyWindow, activeState: WindowManager.shared.activeState
            ) else { return event }

            appState.closeActiveTab()
            return nil // consume — don't close the window
        }
    }

    /// The window whose active tab ⌘W closes: the active document window,
    /// only while it's the key window and has a tab open. Otherwise nil, and
    /// ⌘W goes to the key window as usual: it closes Settings, Help or About
    /// when one of them is in front (not a tab of the document window behind
    /// it), and a document window with no tabs left.
    @MainActor
    static func tabOwnerForCloseCommand(keyWindow: NSWindow?, activeState: AppState?) -> AppState? {
        guard let activeState, let keyWindow, activeState.hostWindow === keyWindow,
              activeState.activeTab != nil else { return nil }
        return activeState
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            WindowManager.shared.open(url)
        }
    }

    /// Only let AppKit spawn a window on reactivation when none are visible
    /// (e.g. all windows closed, then the Dock icon is clicked or a file is
    /// opened). When windows already exist, return false so reactivation does
    /// NOT create an extra window — opened files route into the front window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        !flag
    }

    /// Body of the quit-with-unsaved-changes alert. Plural-varied in the
    /// String Catalog on the file count (%lld); %@ is the comma-separated list
    /// of file names (user data — never translated). The catalog value must
    /// reference the names positionally (`%#@arg1@: %2$@`): the plural
    /// substitution consumes argument 1, so a bare `%@` would read the count
    /// as an object and crash. `bundle` lets tests check every localization.
    static func unsavedChangesMessage(count: Int, fileNames: String, bundle: Bundle = .main) -> String {
        String(
            localized: "\(count) files have unsaved changes: \(fileNames)",
            bundle: bundle,
            comment: "Alert body when quitting with unsaved files. Vary by plural on the count."
        )
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // Aggregate unsaved tabs across every open window.
        let unsavedTabs = WindowManager.shared.states.flatMap { state in
            state.tabs.filter { $0.content != $0.contentOnDisk }
        }
        guard !unsavedTabs.isEmpty else {
            WindowManager.shared.prepareForTermination()
            return .terminateNow
        }

        let count = unsavedTabs.count
        let fileNames = unsavedTabs.map { $0.fileURL.lastPathComponent }.joined(separator: ", ")

        let alert = NSAlert()
        alert.window.appearance = AppTheme.stored(in: LaunchMode.defaults).nsAppearance
        alert.messageText = String(localized: "Unsaved Changes", comment: "Title of the alert shown when quitting with unsaved files")
        alert.informativeText = Self.unsavedChangesMessage(count: count, fileNames: fileNames)
        alert.addButton(withTitle: String(localized: "Save All and Quit", comment: "Alert button: save every unsaved file, then quit"))
        alert.addButton(withTitle: String(localized: "Discard and Quit", comment: "Alert button: quit without saving changes"))
        alert.addButton(withTitle: String(localized: "Cancel", comment: "Alert button: cancel quitting"))
        alert.alertStyle = .warning

        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            for tab in unsavedTabs {
                try? tab.content.write(to: tab.fileURL, atomically: true, encoding: .utf8)
            }
            WindowManager.shared.prepareForTermination()
            return .terminateNow
        case .alertSecondButtonReturn:
            // Unsaved edits aren't part of the session: their tabs reopen
            // with the file as it is on disk.
            WindowManager.shared.prepareForTermination()
            return .terminateNow
        default:
            return .terminateCancel
        }
    }
}
