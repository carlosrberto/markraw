// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest

/// Many open tabs never push the sidebar out of the window: the tabs narrow to
/// share the tab bar (`ShrinkingTabsLayout`), down to `TabBarView.minTabWidth`,
/// and past that the tab bar scrolls, keeping the active tab in view. Not docs
/// screenshots: run it with `make ui-test TESTS=TabBarOverflowUITests`.
///
/// Same isolation as `ScreenshotTests`: Screenshots configuration only,
/// `MARKRAW_UI_TEST=1`. The documents are written to a folder of the test's
/// own in the temporary directory.
final class TabBarOverflowUITests: XCTestCase {

    private var app: XCUIApplication!
    private var folder: URL!
    private static let fileCount = 16

    override func setUpWithError() throws {
        continueAfterFailure = false
        let id = Bundle(for: TabBarOverflowUITests.self).bundleIdentifier
        guard id == ScreenshotTests.expectedBundleIdentifier else {
            throw ScreenshotTests.WrongConfiguration(bundleIdentifier: id)
        }
        folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("markraw-tab-bar-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for number in 1...Self.fileCount {
            let name = Self.fileName(number)
            try "# \(name)\n\nTab \(number).\n".write(
                to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }
    }

    override func tearDown() {
        app?.terminate()
        app = nil
        if let folder { try? FileManager.default.removeItem(at: folder) }
    }

    /// Same length for every name, so the tabs' natural widths are equal: in a
    /// 1100-point window, about four fit at their natural width, six fit
    /// narrowed, and more than that scroll.
    private static func fileName(_ number: Int) -> String {
        String(format: "chapter-%02d-notes.md", number)
    }

    func testTabsNarrowThenScrollAndTheSidebarStays() {
        launch()
        let window = app.windows.firstMatch
        let tabBar = element("tab-bar")
        let sidebar = element("sidebar")
        XCTAssertTrue(tab(1).waitForExistence(timeout: 5), "the first document's tab isn't there")

        // A few tabs: every one at its natural width, all in view.
        for number in 2...4 { open(number) }
        attachScreenshot("1-four-tabs")
        let naturalWidth = tab(1).frame.width
        for number in 1...4 { assertInView(tab(number), tabBar, "with 4 tabs, tab \(number)") }

        // More tabs than fit at their natural width: they narrow, and all
        // are still in view.
        for number in 5...6 { open(number) }
        attachScreenshot("2-six-tabs")
        XCTAssertLessThan(tab(1).frame.width, naturalWidth - 5,
                          "with 6 tabs, the tabs didn't narrow (\(tab(1).frame.width) vs \(naturalWidth))")
        for number in 1...6 { assertInView(tab(number), tabBar, "with 6 tabs, tab \(number)") }

        // Many tabs: they stop at the minimum width and the tab bar scrolls.
        for number in 7...Self.fileCount { open(number) }
        attachScreenshot("3-many-tabs")

        XCTAssertTrue(sidebar.exists, "the sidebar is gone")
        XCTAssertGreaterThanOrEqual(sidebar.frame.minX, window.frame.minX - 1,
                                    "the sidebar was pushed out of the window (\(sidebar.frame) in \(window.frame))")
        XCTAssertGreaterThan(sidebar.frame.width, 150, "the sidebar was squeezed (\(sidebar.frame.width))")
        XCTAssertLessThanOrEqual(tabBar.frame.maxX, window.frame.maxX + 1,
                                 "the tab bar is wider than the window (\(tabBar.frame) in \(window.frame))")

        let last = tab(Self.fileCount)
        assertInView(last, tabBar, "the active (last opened) tab")
        // A tab's width is the step from one tab to the next (its select
        // button doesn't span the whole tab).
        let step = last.frame.minX - tab(Self.fileCount - 1).frame.minX
        XCTAssertEqual(step, 120, accuracy: 1, "the tabs aren't at the minimum width (\(step))")
        XCTAssertLessThanOrEqual(tab(1).frame.maxX, tabBar.frame.minX + 1,
                                 "the first tab should have scrolled out of view (\(tab(1).frame) in \(tabBar.frame))")

        // The next tab after the last is the first: the bar scrolls back to it.
        app.typeKey(.tab, modifierFlags: .control)
        settle()
        attachScreenshot("4-back-to-the-first")
        assertInView(tab(1), tabBar, "after ⌃Tab to the first tab, it")
        XCTAssertGreaterThanOrEqual(sidebar.frame.minX, window.frame.minX - 1, "the sidebar moved")
    }

    // MARK: - Helpers

    private func tab(_ number: Int) -> XCUIElement {
        app.buttons["tab-\(Self.fileName(number))"].firstMatch
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    /// Opens a document in a new tab with Quick Open (the sidebar's rows can't
    /// be matched by label reliably).
    private func open(_ number: Int) {
        app.typeKey("p", modifierFlags: .command)
        settle(seconds: 0.5)
        app.typeText(String(Self.fileName(number).dropLast(3)))
        settle(seconds: 0.5)
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(tab(number).waitForExistence(timeout: 5), "tab \(number) didn't open")
        settle(seconds: 0.7)
    }

    private func assertInView(_ tab: XCUIElement, _ tabBar: XCUIElement, _ what: String,
                              file: StaticString = #filePath, line: UInt = #line) {
        let frame = tab.frame, bar = tabBar.frame
        XCTAssertTrue(frame.minX >= bar.minX - 1 && frame.maxX <= bar.maxX + 1,
                      "\(what) isn't fully in view (\(frame) in the tab bar \(bar))", file: file, line: line)
        XCTAssertTrue(tab.isHittable, "\(what) can't be clicked", file: file, line: line)
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = "tab-bar-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func launch() {
        let app = XCUIApplication()
        app.launchEnvironment["MARKRAW_UI_TEST"] = "1"
        app.launchArguments = [
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-MarkrawSceneWindowSize", "1100x700",
            "-MarkrawSceneAppTheme", "light",
            "-MarkrawSceneMarkdownTheme", "auto",
            "-MarkrawSceneTOC", "NO",
            "-MarkrawSceneSidebarPanel", "explorer",
            "-MarkrawSceneViewMode", "preview",
            "-MarkrawSceneFolder", folder.path,
            "-MarkrawSceneFile", folder.appendingPathComponent(Self.fileName(1)).path,
        ]
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 10), "no window")
        self.app = app
        settle()
    }

    private func settle(seconds: TimeInterval = 1.5) {
        let pause = expectation(description: "settle")
        pause.isInverted = true
        wait(for: [pause], timeout: seconds)
    }
}
