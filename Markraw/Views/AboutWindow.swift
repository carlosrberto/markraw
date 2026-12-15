// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import AppKit

// MARK: - About Window

enum AboutWindow {
    static func show() {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 350),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = String(localized: "About Markraw", comment: "Title of the About window")
        window.center()
        window.isReleasedWhenClosed = false

        // Hosted outside the scenes' `.defaultAppStorage`: a view in here that
        // uses @AppStorage needs `.defaultAppStorage(LaunchMode.defaults)`.
        // `.themedWindowContent()` follows theme changes while it's open.
        let view = NSHostingView(rootView: AboutView(version: version, build: build)
            .themedWindowContent()
            .defaultAppStorage(LaunchMode.defaults))
        window.contentView = view
        window.makeKeyAndOrderFront(nil)
    }
}

struct AboutView: View {
    let version: String
    let build: String

    var body: some View {
        VStack(spacing: 16) {
            // App icon
            if let icon = NSApp.applicationIconImage {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 80, height: 80)
            }

            // App name
            Text("Markraw")
                .font(.title2)
                .fontWeight(.semibold)

            // Version
            Text("Version \(version) (\(build))")
                .font(.caption)
                .foregroundStyle(.secondary)

            // Author
            HStack(spacing: 4) {
                Text("by")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Link("carlosrberto", destination: URL(string: "https://github.com/carlosrberto")!)
                    .font(.caption)
            }

            // Website, then GitHub. The address is passed as a String so
            // SwiftUI shows it as is instead of looking it up for translation.
            Link(Self.websiteName, destination: URL(string: "https://markraw.carlosroberto.dev")!)
                .font(.caption)

            Link("View on GitHub", destination: URL(string: "https://github.com/carlosrberto/markraw")!)
                .font(.caption)
                .foregroundStyle(.secondary)

            // Copyright + license
            VStack(spacing: 2) {
                Text(copyright)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                Link("View License", destination: URL(string: "https://github.com/carlosrberto/markraw/blob/main/LICENSE")!)
                    .font(.caption2)
            }
        }
        .padding(24)
        .frame(width: 300, height: 350)
    }

    private static let websiteName = "markraw.carlosroberto.dev"

    /// Copyright shown in the About window — sourced from the bundle's
    /// NSHumanReadableCopyright (Info.plist) so there's a single source of truth.
    private var copyright: String {
        Bundle.main.infoDictionary?["NSHumanReadableCopyright"] as? String
            ?? "© 2026 Carlos Roberto Gomes Junior. Licensed under the GNU GPL v3."
    }
}
