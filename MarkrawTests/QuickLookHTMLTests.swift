// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
import WebKit
@testable import Markraw

/// Renders the QuickLook page against the embedded extension's own resources
/// (as `PreviewViewController` does). The test host is unsandboxed, unlike the
/// real extension, so this checks the page + bundle layout, not the sandbox.
@MainActor
final class QuickLookHTMLTests: XCTestCase, WKNavigationDelegate {
    private var loaded: XCTestExpectation?

    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        MainActor.assumeIsolated { loaded?.fulfill() }
    }

    private var extensionResources: URL? {
        Bundle.main.builtInPlugInsURL?
            .appendingPathComponent("QuickLookExtension.appex/Contents/Resources")
    }

    private func render(_ markdown: String) async throws -> WKWebView {
        let base = try XCTUnwrap(extensionResources)
        XCTAssertTrue(FileManager.default.fileExists(atPath: base.appendingPathComponent("markraw-render.js").path))
        let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
        webView.navigationDelegate = self
        // The QuickLook host gives the extension's web view read access to its
        // bundle; an app-hosted web view needs a file load to get it first.
        loaded = expectation(description: "read access granted")
        webView.loadFileURL(base.appendingPathComponent("markraw-render.js"), allowingReadAccessTo: base)
        await fulfillment(of: [loaded!], timeout: 10)
        loaded = expectation(description: "page loaded")
        webView.loadHTMLString(QuickLookHTML.page(markdown: markdown), baseURL: base)
        await fulfillment(of: [loaded!], timeout: 10)
        for _ in 0..<200 {
            if try await webView.evaluateJavaScript("document.body.dataset.renderState") as? String == "done" { break }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        return webView
    }

    func testRendersMathAndDiagramsFromExtensionBundle() async throws {
        let wv = try await render("# T\n\nInline $x^2$.\n\n```mermaid\ngraph TD\n  A[Alpha] --> B\n```\n")
        let result = try await wv.evaluateJavaScript("""
            [document.body.dataset.renderState,
             document.querySelectorAll('.katex').length,
             document.querySelectorAll('.mermaid-diagram svg').length,
             document.fonts.check('16px KaTeX_Main')]
            """) as? [Any]
        XCTAssertEqual(result?[0] as? String, "done")
        XCTAssertEqual(result?[1] as? Int, 1)
        XCTAssertEqual(result?[2] as? Int, 1)
        XCTAssertEqual(result?[3] as? Bool, true)
    }

    // The zoom controls are the app's: QuickLook shows diagrams as they lay out.
    func testDiagramsHaveNoZoomControls() async throws {
        let wv = try await render("```mermaid\ngraph TD\n  A --> B\n```\n")
        let result = try await wv.evaluateJavaScript("""
            [document.querySelectorAll('.mermaid-diagram svg').length,
             document.querySelectorAll('.mermaid-toolbar, .mermaid-viewport').length]
            """) as? [Int]
        XCTAssertEqual(result, [1, 0])
    }

    func testPlainFileLoadsNoLibraries() async throws {
        let wv = try await render("# Plain\n\nIt costs $5 and $10.\n")
        let result = try await wv.evaluateJavaScript(
            "[typeof katex, typeof mermaid, document.querySelectorAll('.math').length]") as? [Any]
        XCTAssertEqual(result?[0] as? String, "undefined")
        XCTAssertEqual(result?[1] as? String, "undefined")
        XCTAssertEqual(result?[2] as? Int, 0)
    }

    func testRendersGitHubAlerts() async throws {
        let wv = try await render("> [!WARNING]\n> Careful.\n\n> [!FOO]\n> plain\n")
        let result = try await wv.evaluateJavaScript("""
            [document.querySelectorAll('.markdown-alert').length,
             document.querySelector('.markdown-alert-warning .markdown-alert-title').textContent,
             document.querySelectorAll('.markdown-alert-warning svg.octicon-alert').length,
             document.querySelectorAll('blockquote').length,
             document.getElementById('content').textContent.includes('[!WARNING]')]
            """) as? [Any]
        XCTAssertEqual(result?[0] as? Int, 1)
        XCTAssertEqual(result?[1] as? String, "Warning")
        XCTAssertEqual(result?[2] as? Int, 1)
        XCTAssertEqual(result?[3] as? Int, 1, "the unknown type stays a blockquote")
        XCTAssertEqual(result?[4] as? Bool, false)
    }

    func testStaysOffline() {
        let html = QuickLookHTML.page(markdown: "x")
        XCTAssertTrue(html.contains("img-src file: data:;"))
        XCTAssertTrue(html.contains("connect-src 'none'"))
        XCTAssertFalse(html.contains("https:"))
    }
}
