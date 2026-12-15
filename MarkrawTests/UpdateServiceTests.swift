// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest
@testable import Markraw

@MainActor
final class UpdateServiceTests: XCTestCase {
    private typealias Configuration = UpdateService.Configuration
    private let feed = "https://github.com/carlosrberto/markraw/releases/latest/download/appcast.xml"
    private let key = "pfIShU4dEXqPd5ObYNfDBiQWcXozk7estwzTnF9BamQ="

    // A release build with an https feed and a public key runs the updater.
    func testReleaseBuildWithFeedAndKeyIsEnabled() {
        let config = Configuration(feedURL: feed, publicEDKey: key, isDebugBuild: false, isSignedByTeam: true)
        XCTAssertTrue(config.isEnabled)
        XCTAssertEqual(config.feedURL?.absoluteString, feed)
        XCTAssertEqual(config.publicEDKey, key)
    }

    // No key (or the empty build-setting default) means no updater, so builds
    // without one never show Sparkle's "can't verify updates" error.
    func testMissingOrEmptyKeyIsDisabled() {
        XCTAssertFalse(Configuration(feedURL: feed, publicEDKey: nil, isDebugBuild: false, isSignedByTeam: true).isEnabled)
        XCTAssertFalse(Configuration(feedURL: feed, publicEDKey: "", isDebugBuild: false, isSignedByTeam: true).isEnabled)
        XCTAssertFalse(Configuration(feedURL: feed, publicEDKey: "  \n", isDebugBuild: false, isSignedByTeam: true).isEnabled)
    }

    func testMissingFeedIsDisabled() {
        XCTAssertFalse(Configuration(feedURL: nil, publicEDKey: key, isDebugBuild: false, isSignedByTeam: true).isEnabled)
        XCTAssertFalse(Configuration(feedURL: "", publicEDKey: key, isDebugBuild: false, isSignedByTeam: true).isEnabled)
    }

    func testNonHTTPSFeedsAreRejected() {
        XCTAssertFalse(Configuration(feedURL: "http://example.com/appcast.xml", publicEDKey: key, isDebugBuild: false, isSignedByTeam: true).isEnabled)
        XCTAssertFalse(Configuration(feedURL: "file:///tmp/appcast.xml", publicEDKey: key, isDebugBuild: false, isSignedByTeam: true).isEnabled)
        XCTAssertFalse(Configuration(feedURL: "not a url", publicEDKey: key, isDebugBuild: false, isSignedByTeam: true).isEnabled)
    }

    // Debug builds never update themselves, even with a feed and a key.
    func testDebugBuildIsNeverEnabled() {
        XCTAssertFalse(Configuration(feedURL: feed, publicEDKey: key, isDebugBuild: true, isSignedByTeam: true).isEnabled)
    }

    // A copy signed ad hoc (make install without a Developer ID) never
    // updates itself, even as a release build with a feed and a key: Sparkle
    // would replace someone's own build with the official release.
    func testCopySignedAdHocIsDisabled() {
        XCTAssertFalse(Configuration(feedURL: feed, publicEDKey: key, isDebugBuild: false, isSignedByTeam: false).isEnabled)
    }

    // The test host is signed ad hoc (project.yml: CODE_SIGN_IDENTITY "-"), so
    // its signature names no team.
    func testAdHocSignatureHasNoTeamIdentifier() {
        XCTAssertNil(Configuration.teamIdentifier(of: .main))
    }

    // A path that isn't a signed bundle reads as no team, not a crash.
    func testUnsignedPathHasNoTeamIdentifier() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("markraw-unsigned-\(UUID().uuidString).app")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let bundle = try XCTUnwrap(Bundle(url: dir))
        XCTAssertNil(Configuration.teamIdentifier(of: bundle))
    }

    // The test host is a debug build without a key, so the real bundle and the
    // shared service are off.
    func testTestHostIsDisabled() {
        XCTAssertFalse(Configuration(bundle: .main).isEnabled)
        XCTAssertFalse(UpdateService.shared.isEnabled)
    }

    func testDisabledServiceIsInert() {
        let service = UpdateService(configuration: Configuration(feedURL: nil, publicEDKey: nil, isDebugBuild: false, isSignedByTeam: false))
        XCTAssertFalse(service.isEnabled)
        XCTAssertFalse(service.canCheckForUpdates)
        XCTAssertFalse(service.automaticallyChecksForUpdates)
        service.checkForUpdates() // no controller: must not crash or show UI
    }
}
