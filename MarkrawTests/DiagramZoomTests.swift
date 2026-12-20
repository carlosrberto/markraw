// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
import WebKit
@testable import Markraw

/// The zoom controls on rendered Mermaid diagrams (`markraw-render.js`,
/// `config.diagramZoom`): the toolbar, zooming by button and by ⌘/ctrl-scroll,
/// dragging a zoomed diagram, the zoom kept across a live re-render, the
/// expanded view and Esc, the print rules, and the HTML export. Real
/// WKWebView, page served through `PreviewSchemeHandler` with the production CSP.
private let zoomTestDiagram = "```mermaid\ngraph LR\n  A[Alpha] --> B[Beta] --> C[Gamma]\n```\n"

@MainActor
final class DiagramZoomTests: XCTestCase, WKNavigationDelegate {
    private var loaded: XCTestExpectation?
    private var handler: PreviewSchemeHandler!

    private static var diagram: String { zoomTestDiagram }
    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        MainActor.assumeIsolated { loaded?.fulfill() }
    }

    private func load(_ markdown: String = zoomTestDiagram) async throws -> WKWebView {
        let dir = FileManager.default.temporaryDirectory
        let html = HTMLRenderer.page(markdown: markdown, themeColors: MarkdownTheme.githubLight.colors,
                                     fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100, fileDir: dir.path)
        handler = PreviewSchemeHandler()
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(handler, forURLScheme: PreviewSchemeHandler.scheme)
        let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600), configuration: config)
        webView.navigationDelegate = self
        loaded = expectation(description: "page loaded")
        webView.load(URLRequest(url: handler.serve(html: html, pagePath: dir.appendingPathComponent("doc.md").path,
                                                   readableRoot: dir)))
        await fulfillment(of: [loaded!], timeout: 10)
        try await waitForRender(webView)
        return webView
    }

    private func waitForRender(_ webView: WKWebView) async throws {
        for _ in 0..<200 {
            if try await js(webView, "return document.body.dataset.renderState") as? String == "done" { return }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTFail("render never finished")
    }

    @discardableResult
    private func js(_ webView: WKWebView, _ body: String) async throws -> Any? {
        try await webView.callAsyncJavaScript(body, arguments: [:], contentWorld: .page)
    }

    private func zoom(_ webView: WKWebView, _ scope: String = "#content") async throws -> String? {
        try await js(webView, "return document.querySelector('\(scope) .mermaid-viewport').dataset.zoom") as? String
    }

    private func transform(_ webView: WKWebView) async throws -> String? {
        try await js(webView, "return document.querySelector('#content .mermaid-canvas').style.transform") as? String
    }

    private func click(_ webView: WKWebView, _ selector: String) async throws {
        try await js(webView, "document.querySelector(\"\(selector)\").click()")
    }

    func testDiagramGetsAToolbarAndAZoomableCanvas() async throws {
        let wv = try await load()
        let labels = try await js(wv, """
            return Array.from(document.querySelectorAll('#content .mermaid-toolbar button'))
                .map(b => b.getAttribute('aria-label'))
            """) as? [String]
        XCTAssertEqual(labels, ["Zoom in", "Zoom out", "Reset zoom", "Expand diagram"])
        let nested = try await js(wv, """
            return document.querySelectorAll('#content .mermaid-diagram > .mermaid-viewport > .mermaid-canvas > svg').length
            """) as? Int
        XCTAssertEqual(nested, 1)
        let zoomLevel = try await zoom(wv)
        XCTAssertEqual(zoomLevel, "1")
        let identity = try await transform(wv)
        XCTAssertEqual(identity, "")
    }

    // The wrapper mustn't change the diagram's size: Mermaid's SVG is
    // width="100%" capped at its natural width (style max-width), so it's
    // drawn at that width or the column's, whichever is smaller. (An
    // inline-block canvas once made it 300px.)
    func testTheDiagramKeepsItsSize() async throws {
        let wide = "```mermaid\ngraph LR\n  A[A long first label] --> B[A long second label] --> C[A long third label] --> D[A long fourth label] --> E[A long fifth label]\n```\n"
        let wv = try await load(wide)
        let sizes = try await js(wv, """
            const svg = document.querySelector('#content svg[id^=markraw-mermaid]');
            const vp = document.querySelector('#content .mermaid-viewport');
            return [svg.getBoundingClientRect().width, parseFloat(svg.style.maxWidth), vp.clientWidth];
            """) as? [Double] ?? []
        XCTAssertEqual(sizes.count, 3)
        guard sizes.count == 3 else { return }
        XCTAssertEqual(sizes[0], min(sizes[1], sizes[2]), accuracy: 1, "drawn \(sizes[0]) wide, natural \(sizes[1]), column \(sizes[2])")
        XCTAssertGreaterThan(sizes[0], 400)
    }

    func testButtonsZoomAndResetReturnsToTheLayout() async throws {
        let wv = try await load()
        try await click(wv, "#content .mermaid-zoom-in")
        var level = try await zoom(wv)
        XCTAssertEqual(level, "1.25")
        let zoomed = try await transform(wv)
        XCTAssertTrue(zoomed?.contains("scale(1.25)") == true, zoomed ?? "nil")

        try await click(wv, "#content .mermaid-zoom-out")
        try await click(wv, "#content .mermaid-zoom-out")
        level = try await zoom(wv)
        XCTAssertEqual(level, "0.8")

        try await click(wv, "#content .mermaid-zoom-reset")
        level = try await zoom(wv)
        XCTAssertEqual(level, "1")
        let reset = try await transform(wv)
        XCTAssertEqual(reset, "")
    }

    // ⌘- or ctrl-scroll zooms (a trackpad pinch is ctrl-wheel outside WebKit);
    // a plain scroll is left to the page.
    func testModifiedWheelZoomsAndAPlainWheelScrollsThePage() async throws {
        let wv = try await load()
        let plainNotPrevented = try await js(wv, """
            const vp = document.querySelector('#content .mermaid-viewport');
            return vp.dispatchEvent(new WheelEvent('wheel', { deltaY: -100, bubbles: true, cancelable: true }));
            """) as? Bool
        XCTAssertEqual(plainNotPrevented, true)
        var level = try await zoom(wv)
        XCTAssertEqual(level, "1")

        try await js(wv, """
            const vp = document.querySelector('#content .mermaid-viewport');
            const r = vp.getBoundingClientRect();
            vp.dispatchEvent(new WheelEvent('wheel', { deltaY: -50, metaKey: true, clientX: r.left + 20,
                                                       clientY: r.top + 20, bubbles: true, cancelable: true }));
            """)
        level = try await zoom(wv)
        XCTAssertGreaterThan(Double(level ?? "") ?? 0, 1.5)
    }

    func testDragPansOnlyAZoomedDiagram() async throws {
        let wv = try await load()
        let drag = """
            const vp = document.querySelector('#content .mermaid-viewport');
            const opts = (x, y) => ({ pointerId: 7, button: 0, clientX: x, clientY: y, bubbles: true, cancelable: true });
            vp.dispatchEvent(new PointerEvent('pointerdown', opts(100, 100)));
            vp.dispatchEvent(new PointerEvent('pointermove', opts(130, 120)));
            vp.dispatchEvent(new PointerEvent('pointerup', opts(130, 120)));
            return document.querySelector('#content .mermaid-canvas').style.transform;
            """
        let unzoomed = try await js(wv, drag) as? String
        XCTAssertEqual(unzoomed, "", "a diagram at its normal size moved")

        try await click(wv, "#content .mermaid-zoom-in")
        let before = try await transform(wv) ?? ""
        let after = try await js(wv, drag) as? String ?? ""
        XCTAssertNotEqual(before, after)
        // translate(x, y): the drag moved it 30 right and 20 down.
        func offsets(_ t: String) -> [Double] {
            let inner = t.components(separatedBy: "translate(").last?.components(separatedBy: ")").first ?? ""
            return inner.split(separator: ",").map { Double($0.replacingOccurrences(of: "px", with: "")
                .trimmingCharacters(in: .whitespaces)) ?? .nan }
        }
        let a = offsets(before), b = offsets(after)
        XCTAssertEqual(b[0] - a[0], 30, accuracy: 0.01, "\(before) → \(after)")
        XCTAssertEqual(b[1] - a[1], 20, accuracy: 0.01, "\(before) → \(after)")
    }

    // Split-mode typing re-renders the page; an unchanged diagram keeps its zoom.
    func testZoomSurvivesALiveRerenderOfTheSameDiagram() async throws {
        let wv = try await load()
        try await click(wv, "#content .mermaid-zoom-in")
        let call = HTMLRenderer.renderCall(markdown: Self.diagram + "\nmore text\n", fileDir: "")
        try await js(wv, call)
        try await waitForRender(wv)
        let level = try await zoom(wv)
        XCTAssertEqual(level, "1.25")

        // A changed diagram starts at its normal size.
        let changed = HTMLRenderer.renderCall(markdown: "```mermaid\ngraph LR\n  X --> Y\n```\n", fileDir: "")
        try await js(wv, changed)
        try await waitForRender(wv)
        let fresh = try await zoom(wv)
        XCTAssertEqual(fresh, "1")
    }

    func testExpandShowsTheDiagramOverThePageAndEscapeCloses() async throws {
        let wv = try await load()
        try await click(wv, "#content .mermaid-expand")
        let open = try await js(wv, """
            const o = document.querySelector('.mermaid-overlay');
            if (!o) return null;
            const r = o.getBoundingClientRect();
            return [o.getAttribute('role'), o.querySelectorAll('svg.flowchart, svg[id^=markraw-mermaid]').length,
                    Math.round(r.width), Math.round(r.height), document.documentElement.style.overflow,
                    document.activeElement && document.activeElement.getAttribute('aria-label')]
            """) as? [Any]
        XCTAssertEqual(open?[0] as? String, "dialog")
        XCTAssertEqual(open?[1] as? Int, 1, "the expanded view has no copy of the diagram")
        XCTAssertEqual(open?[2] as? Int, 800, "the expanded view doesn't cover the window")
        XCTAssertEqual(open?[3] as? Int, 600, "the expanded view doesn't cover the window")
        XCTAssertEqual(open?[4] as? String, "hidden", "the page behind still scrolls")
        XCTAssertEqual(open?[5] as? String, "Close")
        // Fitted to the window: this small diagram is scaled up.
        let fitted = try await zoom(wv, ".mermaid-overlay")
        XCTAssertGreaterThan(Double(fitted ?? "") ?? 0, 1)

        let closed = try await js(wv, """
            document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true, cancelable: true }));
            return [document.querySelectorAll('.mermaid-overlay').length, document.documentElement.style.overflow,
                    document.activeElement && document.activeElement.getAttribute('aria-label')]
            """) as? [Any]
        XCTAssertEqual(closed?[0] as? Int, 0)
        XCTAssertEqual(closed?[1] as? String, "")
        XCTAssertEqual(closed?[2] as? String, "Expand diagram", "focus didn't go back to the Expand button")
    }

    func testTheExpandedViewsCloseButtonCloses() async throws {
        let wv = try await load()
        try await click(wv, "#content .mermaid-expand")
        try await click(wv, ".mermaid-overlay .mermaid-close")
        let count = try await js(wv, "return document.querySelectorAll('.mermaid-overlay').length") as? Int
        XCTAssertEqual(count, 0)
    }

    // Printing (PDF export) shows neither the toolbar nor the expanded view,
    // and a zoomed diagram prints at its normal size.
    func testPrintRulesHideTheControlsAndTheZoom() async throws {
        let wv = try await load()
        let printCSS = try await js(wv, """
            const rules = [];
            for (const sheet of document.styleSheets) {
                for (const rule of sheet.cssRules) {
                    if (rule instanceof CSSMediaRule && rule.conditionText === 'print') rules.push(rule.cssText);
                }
            }
            return rules.join('\\n');
            """) as? String ?? ""
        XCTAssertTrue(printCSS.contains(".mermaid-toolbar"), printCSS)
        XCTAssertTrue(printCSS.contains(".mermaid-overlay"), printCSS)
        XCTAssertTrue(printCSS.contains("transform: none"), printCSS)
    }

    func testTheToolbarIsNotSearchable() async throws {
        let wv = try await load(Self.diagram + "\nZoom in on the text.\n")
        let text = try await js(wv, "return MarkrawRender.searchableText(document.getElementById('content'))") as? String
        XCTAssertEqual(text?.components(separatedBy: "Zoom").count, 2, text ?? "nil")
    }

    func testHTMLExportHasZoomControls() async throws {
        let html = HTMLRenderer.page(markdown: Self.diagram, themeColors: MarkdownTheme.githubLight.colors,
                                     fontSize: 16, contentMaxWidth: 980, imageMaxWidth: 100,
                                     fileDir: "", standalone: true)
        let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
        webView.navigationDelegate = self
        loaded = expectation(description: "page loaded")
        webView.loadHTMLString(html, baseURL: nil)
        await fulfillment(of: [loaded!], timeout: 10)
        try await waitForRender(webView)
        let buttons = try await js(webView, "return document.querySelectorAll('.mermaid-toolbar button').length") as? Int
        XCTAssertEqual(buttons, 4)
        try await js(webView, "document.querySelector('.mermaid-zoom-in').click()")
        let level = try await js(webView, "return document.querySelector('.mermaid-viewport').dataset.zoom") as? String
        XCTAssertEqual(level, "1.25")
    }
}
