# Decisions

Decision records: why Markraw is built the way it is, and what was turned
down. [`AGENTS.md`](../../AGENTS.md) says how the code works now and links
here for the reasons; [plans](../plans/README.md) hold work that isn't
done yet.

A record is never edited once accepted (a typo or a broken link aside). A
later decision that changes one is a new record: its status says
`accepted, supersedes [NNNN](…)`, and the old one's becomes
`superseded by [NNNN](…)`, the only edit an accepted record gets.

Records 0001–0011 were written after the fact (on 2026-11-11, dated by
the commits that made each decision), from the code, the commits and the
earlier `AGENTS.md`. Their alternatives are the ones that stand out now,
not always all that were weighed at the time.

## Writing one

Write a record when a change sets something a later contributor could
reasonably undo without knowing why: a security boundary, a platform
requirement, a dependency, a persistence format, a cross-cutting pattern.

`make decision TITLE="Mermaid runs in strict mode"` creates the next
number from the template below and adds it to the index. Commit it with
the change it records. `scripts/check-docs.sh` (run by `make test`)
checks the numbering, headings, status and date lines, and this index.

```markdown
# NNNN. Title

- Status: accepted
- Date: YYYY-MM-DD

## Context

What made a decision necessary: the problem, the forces, the constraints.

## Decision

What Markraw does, in the present tense.

## Alternatives

- **Another way**: why not.

## Consequences

What follows, good and bad.
```

Status is `accepted`, `superseded by [NNNN](NNNN-….md)` or, on the newer
record, `accepted, supersedes [NNNN](NNNN-….md)`.

## Index

| | Decision |
|---|---|
| [0001](0001-one-appstate-per-window-only-favorites-shared.md) | One AppState per window; only favorites are shared |
| [0002](0002-the-app-is-unsandboxed-quicklook-is-sandboxed-and-offline.md) | The app is unsandboxed; QuickLook is sandboxed and offline |
| [0003](0003-previews-are-served-from-memory-never-written-to-disk.md) | Previews are served from memory, never written to disk |
| [0004](0004-the-readable-root-is-limited-to-the-folders-the-user-opened.md) | The readable root is limited to the folders the user opened |
| [0005](0005-mermaid-and-katex-are-vendored-and-lazy-loaded.md) | Mermaid and KaTeX are vendored and lazy-loaded |
| [0006](0006-csp-inline-scripts-and-the-assets-host-never-unsafe-eval.md) | CSP: inline scripts and the assets host, never unsafe-eval |
| [0007](0007-inline-math-follows-github-s-dollar-rules.md) | Inline math follows GitHub's dollar rules |
| [0008](0008-macos-13-3-is-the-minimum.md) | macOS 13.3 is the minimum |
| [0009](0009-a-bundle-identifier-and-a-preferences-migration-where-the-legacy-domain-wins.md) | A bundle identifier, and a preferences migration where the legacy domain wins |
| [0010](0010-session-restore-on-by-default-in-a-separate-restore-window-group.md) | Session restore: on by default, in a separate restore window group |
| [0011](0011-plural-strings-with-extra-arguments-use-positional-specifiers.md) | Plural strings with extra arguments use positional specifiers |
| [0012](0012-agents-md-for-the-current-state-records-for-the-reasons.md) | AGENTS.md for the current state, records for the reasons |
| [0013](0013-ui-tests-run-markraw-isolated-under-its-own-bundle-id.md) | UI tests run Markraw isolated, under its own bundle id |
| [0014](0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md) | The website is built from the repo's docs with Hugo |
| [0015](0015-a-forwarding-window-delegate-asks-before-a-window-with-unsaved-tabs-closes.md) | A forwarding window delegate asks before a window with unsaved tabs closes |
| [0016](0016-the-website-has-a-theme-switch-over-the-system-appearance.md) | The website has a theme switch over the system appearance |
| [0017](0017-every-window-applies-the-app-theme-through-its-nswindow-appearance-and-a-rebuild.md) | Every window applies the app theme through its NSWindow appearance and a rebuild |
| [0018](0018-pdf-export-uses-webkit-s-print-operation-in-light-themes-only.md) | PDF export uses WebKit's print operation, in light themes only |
| [0019](0019-the-website-is-hosted-on-github-pages-and-published-from-release-tags.md) | The website is hosted on GitHub Pages and published from release tags |
| [0020](0020-the-main-window-draws-its-own-title-bar-background.md) | The main window draws its own title bar background |
| [0021](0021-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md) | Releases are signed with a Developer ID that stays out of the repository |
| [0022](0022-releases-are-notarized-and-checked-with-gatekeeper-before-they-ship.md) | Releases are notarized and checked with Gatekeeper before they ship |
| [0023](0023-the-repo-the-tap-and-the-website-live-under-the-makeinstall-dev-organization.md) | The repo, the tap and the website live under the makeinstall-dev organization |
| [0024](0024-sparkle-updates-the-app-only-in-release-builds-with-a-key-and-an-https-feed.md) | Sparkle updates the app, only in release builds with a key and an https feed |
| [0025](0025-the-update-feed-is-an-asset-of-the-latest-github-release.md) | The update feed is an asset of the latest GitHub release |
| [0026](0026-a-build-with-the-updater-on-ships-only-signed-with-a-developer-id-and-notarized.md) | A build with the updater on ships only signed with a Developer ID and notarized |
| [0027](0027-the-update-signing-key-is-eddsa-kept-in-the-keychain-and-backed-up-outside-the-repository.md) | The update-signing key is EdDSA, kept in the keychain and backed up outside the repository |
| [0028](0028-sparkle-s-helpers-are-re-signed-inside-out-with-the-developer-id-before-notarization.md) | Sparkle's helpers are re-signed inside out with the Developer ID before notarization |
| [0029](0029-the-homebrew-cask-lives-in-the-maintainer-s-tap-and-make-release-updates-it.md) | The Homebrew cask lives in the maintainer's tap and make release updates it |
| [0030](0030-sparkle-updates-the-app-only-in-release-builds-signed-by-a-team-with-a-key-and-an-https-feed.md) | Sparkle updates the app only in release builds signed by a team, with a key and an https feed |
| [0031](0031-the-website-counts-page-views-with-self-hosted-umami-without-cookies-or-stored-ip-addresses.md) | The website counts page views with self-hosted Umami, without cookies or stored IP addresses |
| [0032](0032-each-window-owns-one-preview-web-view-which-swiftui-s-views-only-contain.md) | Each window owns one preview web view, which SwiftUI's views only contain |
| [0033](0033-the-repo-the-tap-and-the-website-live-under-the-maintainer-s-account-with-the-organization-kept-for-its-redirects.md) | The repo, the tap and the website live under the maintainer's account, with the organization kept for its redirects |
