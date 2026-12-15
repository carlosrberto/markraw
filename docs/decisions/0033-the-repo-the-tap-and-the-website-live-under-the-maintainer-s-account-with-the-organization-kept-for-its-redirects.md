# 0033. The repo, the tap and the website live under the maintainer's account, with the organization kept for its redirects

- Status: accepted, supersedes [0023](0023-the-repo-the-tap-and-the-website-live-under-the-makeinstall-dev-organization.md)
- Date: 2026-12-15

## Context

[0023](0023-the-repo-the-tap-and-the-website-live-under-the-makeinstall-dev-organization.md)
moved the repo and the Homebrew tap from the maintainer's account into
the `makeinstall-dev` organization and put the website at
`https://markraw.makeinstall.dev`. The maintainer decided to publish
Markraw under their own name and domain instead.

Every copy released so far has the organization's addresses compiled in:
the update feed (`SPARKLE_FEED_URL`,
`github.com/makeinstall-dev/markraw/releases/latest/download/appcast.xml`),
and the website, docs, changelog and repo links in the Help menu and the
About window. The tap is installed as `makeinstall-dev/tap` on the Macs
that used it.

## Decision

- **Repository:** `github.com/carlosrberto/markraw`, transferred from
  the organization. Every current link in the repo names it.
- **Homebrew tap:** `carlosrberto/homebrew-tap`, transferred, not
  recreated, so its history and the clones on users' Macs carry on. The
  install command is `brew install --cask carlosrberto/tap/markraw`.
- **Website:** `https://markraw.carlosroberto.dev`, on GitHub Pages as
  before: a CNAME `markraw` → `carlosrberto.github.io` (DNS only, at
  Cloudflare), `carlosroberto.dev` verified on the maintainer's account,
  the custom domain set in the repo's Pages settings. The rest of 0019
  and 0023's hosting stands: deployed by `.github/workflows/website.yml`
  from release tags or by hand, never from a push to `main`.
- **Old addresses keep working:**
  - GitHub redirects `makeinstall-dev/markraw` and
    `makeinstall-dev/homebrew-tap` to the new owner, release downloads
    and git fetches included (checked after the transfer: the old feed
    address ends at the latest `appcast.xml`, and a tap installed as
    `makeinstall-dev/tap` fetches). So released copies keep updating and
    `brew upgrade` keeps working without a release.
  - `markraw.makeinstall.dev` answers with a permanent redirect to the
    same path on the new domain: a proxied Cloudflare record pointed at
    a placeholder address (`192.0.2.1`) with a Redirect Rule.
- **The organization is kept,** and no repository named
  `makeinstall-dev/markraw` or `makeinstall-dev/homebrew-tap` is created
  again: either ends its redirect. `makeinstall.dev` stays registered.
- Umami stays on `stats.makeinstall.dev`; only the site's domain changes
  in its settings.

## Alternatives

- **A new tap with `tap_migrations.json` left in the old one.**
  Homebrew's way to move a cask, with a message to users. Not needed:
  the transfer keeps one repo under both names, and keeping a repo at the
  old name would end the transfer's redirect.
- **Keep the repo and the tap in the organization and move only the
  domain.** No redirect to depend on. Rejected: the maintainer wants
  Markraw under their own account, and a Pages site under the
  organization's verified domain can't be served from another account
  anyway.
- **Leave the old domain unanswered.** Rejected: released copies link to
  it from the Help menu and the About window.

## Consequences

- Released copies depend on GitHub's redirect for updates until they
  update to a build with the new `SPARKLE_FEED_URL`; deleting the
  organization, or recreating a repository at an old name, would leave
  them without updates and no error.
- `makeinstall.dev` has to be renewed for the old website address to keep
  redirecting.
- Links in older releases, commit history, `CHANGELOG.md` and the earlier
  decision records keep the old addresses; the redirects cover them.
- The bundle identifier, the preferences domain, the signing identity and
  the update-signing key don't change.
