// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

/// `ShrinkingTabsLayout.widths`: tabs keep their natural width while they fit,
/// then the widest narrow first, down to the minimum, after which the row is
/// wider than the bar (and the bar scrolls).
final class TabBarLayoutTests: XCTestCase {
    private func widths(_ natural: [CGFloat], _ available: CGFloat, min: CGFloat = 120) -> [CGFloat] {
        ShrinkingTabsLayout.widths(natural: natural, available: available, minWidth: min)
    }

    func testTabsThatFitKeepTheirNaturalWidth() {
        XCTAssertEqual(widths([150, 200, 180], 1000), [150, 200, 180])
        XCTAssertEqual(widths([150, 200, 180], 530), [150, 200, 180])
    }

    func testNoTabsGiveNoWidths() {
        XCTAssertEqual(widths([], 500), [])
    }

    func testTheWidestTabsNarrowFirstAndTheRowFillsTheBar() {
        // 150 fits its share (500 / 3); the other two split the rest.
        let result = widths([150, 300, 250], 500)
        XCTAssertEqual(result, [150, 175, 175])
        XCTAssertEqual(result.reduce(0, +), 500, accuracy: 0.001)
    }

    func testEqualTabsNarrowEvenly() {
        XCTAssertEqual(widths([200, 200, 200, 200], 600), [150, 150, 150, 150])
    }

    func testTabsStopAtTheMinimumAndTheRowOverflows() {
        let result = widths(Array(repeating: 200, count: 10), 800)
        XCTAssertEqual(result, Array(repeating: 120, count: 10))
        XCTAssertGreaterThan(result.reduce(0, +), 800)
    }

    func testATabNarrowerThanTheMinimumKeepsItsWidth() {
        XCTAssertEqual(widths([90, 300, 300], 400, min: 160), [90, 160, 160])
    }
}
