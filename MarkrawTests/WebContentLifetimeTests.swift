// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
import SwiftUI
import WebKit
@testable import Markraw

/// A window keeps one preview web view, so one Web Content process, whatever
/// holds on to the views SwiftUI replaces (docs/decisions/0032). Each
/// WKWebView runs its page in a process of its own, alive as long as the web
/// view, so a live WKWebView here is a live process in the app.
@MainActor
final class WebContentLifetimeTests: XCTestCase {
    private var window: NSWindow?
    private var seen: [() -> WKWebView?] = []

    override func tearDown() {
        window?.contentView = nil
        window?.close()
        window = nil
        seen = []
        super.tearDown()
    }

    /// `MainView` with three files open in preview mode, in a window of its
    /// own, reading and writing only a throwaway defaults suite.
    private func makeWindow() async throws -> (AppState, UserDefaults) {
        let suiteName = "WebContentLifetimeTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        addTeardownBlock { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(AppTheme.light.rawValue, forKey: "appTheme")
        let dir = URL(fileURLWithPath: "/virtual/WebContentLifetimeTests")
        var files: [URL: String] = [:]
        for i in 0..<3 { files[dir.appendingPathComponent("\(i).md")] = "# File \(i)\n\nText.\n" }
        let favorites = isolatedFavorites()
        let app = AppState(fileSystem: InMemoryFileSystem(files: files),
                           settings: SettingsStore(defaults: defaults), favorites: favorites)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 700),
                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: MainView()
            .environmentObject(app)
            .environmentObject(favorites)
            .defaultAppStorage(defaults))
        self.window = window
        for i in 0..<3 { app.openFile(dir.appendingPathComponent("\(i).md")) }
        try await settle { app.webView != nil }
        note(app.webView)
        return (app, defaults)
    }

    /// Runs the run loop until `condition` holds (or 5 s pass), then a little
    /// longer so SwiftUI finishes the update.
    private func settle(_ condition: () -> Bool = { true }) async throws {
        for _ in 0..<100 where !condition() {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        try await Task.sleep(nanoseconds: 300_000_000)
    }

    private func note(_ webView: WKWebView?) {
        seen.append { [weak webView] in webView }
    }

    private var liveWebViews: Int {
        Set(seen.compactMap { $0().map(ObjectIdentifier.init) }).count
    }

    /// The view SwiftUI made for the preview on screen: the web view's
    /// container (or, without one, the web view itself).
    private func previewPlatformView(_ app: AppState) throws -> NSView {
        let webView = try XCTUnwrap(app.webView)
        XCTAssertNotNil(webView.window, "no preview on screen")
        if let container = webView.superview as? PreviewContainerView { return container }
        return webView
    }

    // The installed app's log showed preview web views alive outside any
    // window, never closed: something kept views SwiftUI had replaced.
    // Holding on to each replaced view here does the same; the window must
    // still have one web view, in the current preview.
    func testReplacedPreviewViewsHoldNoWebView() async throws {
        let (app, defaults) = try await makeWindow()
        var kept: [NSView] = []

        for mode in [ViewMode.edit, .preview, .split, .preview] {
            if app.viewMode != .edit { kept.append(try previewPlatformView(app)) }
            app.viewMode = mode
            try await settle { mode == .edit || app.webView?.window != nil }
            note(app.webView)
        }
        for theme in [AppTheme.dark, .light] {
            kept.append(try previewPlatformView(app))
            defaults.set(theme.rawValue, forKey: "appTheme")
            try await settle { app.webView?.window != nil }
            note(app.webView)
        }

        XCTAssertEqual(liveWebViews, 1, "one preview web view per window")
        XCTAssertNotNil(app.webView?.window, "the preview shows the web view")
        let current = app.webView?.superview
        let stale = kept.filter { $0 !== current }
        XCTAssertFalse(stale.isEmpty)
        for view in stale {
            XCTAssertFalse(view is WKWebView, "a replaced view is a web view")
            XCTAssertTrue(view.subviews.isEmpty, "a replaced view still holds the web view")
        }
        withExtendedLifetime(kept) {}
    }

    // Switching tabs loads each file into the same web view.
    func testTabSwitchesReuseTheWebView() async throws {
        let (app, _) = try await makeWindow()
        let first = app.webView
        for tab in app.tabs {
            app.selectFile(tab.fileURL)
            try await settle()
            note(app.webView)
        }
        XCTAssertTrue(app.webView === first)
        XCTAssertEqual(liveWebViews, 1)
    }

    // Closing the window lets its web view go even if something still holds
    // the window's views (AppKit was seen holding closed windows).
    func testClosingTheWindowReleasesTheWebView() async throws {
        let (app, _) = try await makeWindow()
        let kept = try previewPlatformView(app)
        let contentView = window?.contentView

        app.windowDidClose()
        window?.contentView = nil
        window?.close()
        try await settle()

        XCTAssertEqual(liveWebViews, 0, "a web view (and its Web Content process) outlives the window")
        XCTAssertNil(app.previewHost.webView)
        withExtendedLifetime((kept, contentView)) {}
    }

    // If the host let its web view go while the window still shows a
    // preview, the next update puts a new one in rather than show nothing.
    func testPreviewStillShowingAfterTearDownGetsANewWebView() async throws {
        let (app, _) = try await makeWindow()
        app.windowDidClose()
        app.selectFile(try XCTUnwrap(app.tabs.first).fileURL)
        try await settle { app.webView?.window != nil }
        XCTAssertNotNil(app.previewHost.webView)
        XCTAssertTrue(app.webView === app.previewHost.webView)
        XCTAssertNotNil(app.webView?.window)
    }

    // A `MarkdownWebView` given no host makes its own web view and releases
    // it with the view.
    func testViewWithoutHostReleasesItsWebView() async throws {
        weak var weakWebView: WKWebView?
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        self.window = window
        window.contentView = NSHostingView(rootView: MarkdownWebView(
            markdown: "# Hello", themeColors: MarkdownTheme.githubLight.colors, searchQuery: "",
            currentFileURL: URL(fileURLWithPath: "/virtual/a.md"),
            onWebViewReady: { weakWebView = $0 }))
        try await settle { weakWebView != nil }
        XCTAssertNotNil(weakWebView)

        window.contentView = nil
        try await settle()
        XCTAssertNil(weakWebView)
    }
}
