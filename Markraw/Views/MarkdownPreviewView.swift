// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

// MARK: - Preview

struct MarkdownPreviewView: View {
    @EnvironmentObject var appState: AppState
    let themeColors: ThemeColors
    let searchQuery: String
    var searchNavigation: SearchNavigation = .idle
    var onMatchUpdate: ((Int, Int) -> Void)? = nil
    @AppStorage("contentMaxWidth") private var contentMaxWidth: Double = 980
    @AppStorage("imageMaxWidth") private var imageMaxWidth: Double = 100
    @AppStorage("previewFontSize") private var previewFontSize: Double = 16
    @AppStorage(SettingsStore.showFrontMatterKey) private var showFrontMatter = true
    /// Only tracked in a UI test (see `renderStateElement`).
    @State private var renderState = "loading"

    var body: some View {
        MarkdownWebView(
            markdown: appState.selectedContent,
            themeColors: themeColors,
            searchQuery: searchQuery,
            searchNavigation: searchNavigation,
            currentFileURL: appState.selectedFileURL,
            readableRoot: appState.selectedFileURL.map { appState.previewReadableRoot(for: $0) },
            contentMaxWidth: contentMaxWidth,
            imageMaxWidth: imageMaxWidth,
            fontSize: previewFontSize,
            showFrontMatter: showFrontMatter,
            scrollToText: appState.pendingScrollText,
            onLocalMdLink: { relativePath in
                appState.navigateToLocalMdFile(relativePath: relativePath)
            },
            onWebViewReady: { webView in
                appState.webView = webView
            },
            onScrollConsumed: {
                appState.pendingScrollText = nil
            },
            onMatchUpdate: onMatchUpdate,
            onRenderState: LaunchMode.isUITest ? { renderState = $0 } : nil,
            host: appState.previewHost
        )
        .overlay(alignment: .topLeading) {
            if LaunchMode.isUITest { renderStateElement }
        }
        .onChange(of: appState.scrollToAnchor) { anchor in
            guard let anchor, !anchor.isEmpty else { return }
            appState.scrollToWebView(anchor: anchor)
            DispatchQueue.main.async { appState.scrollToAnchor = nil }
        }
    }
}

extension MarkdownPreviewView {
    /// A UI test can't read the page's DOM, so in UI-test mode the preview
    /// publishes its render state ("loading", "pending", "done") as the value
    /// of an invisible accessibility element, `preview-render-state`, that the
    /// test waits on before taking a screenshot.
    var renderStateElement: some View {
        RenderStateAccessibilityView(state: renderState)
            .frame(width: 1, height: 1)
            .allowsHitTesting(false)
    }
}

/// An AppKit view so the state is a real `AXValue`: SwiftUI's
/// `.accessibilityValue` on a plain element isn't exposed to XCUITest
/// (the first screenshot run saw the element with no value at all).
struct RenderStateAccessibilityView: NSViewRepresentable {
    let state: String

    final class ElementView: NSView {
        var state = "" {
            didSet {
                guard state != oldValue else { return }
                NSAccessibility.post(element: self, notification: .valueChanged)
            }
        }
        override func isAccessibilityElement() -> Bool { true }
        override func accessibilityRole() -> NSAccessibility.Role? { .staticText }
        override func accessibilityValue() -> Any? { state }
        override func accessibilityIdentifier() -> String { "preview-render-state" }
    }

    func makeNSView(context: Context) -> ElementView {
        let view = ElementView()
        view.state = state
        return view
    }

    func updateNSView(_ view: ElementView, context: Context) {
        view.state = state
    }
}
