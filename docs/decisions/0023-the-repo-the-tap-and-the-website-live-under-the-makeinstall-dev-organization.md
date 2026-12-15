# 0023. The repo, the tap and the website live under the makeinstall-dev organization

- Status: superseded by [0033](0033-the-repo-the-tap-and-the-website-live-under-the-maintainer-s-account-with-the-organization-kept-for-its-redirects.md)
- Date: 2026-11-25

## Context

[0019](0019-the-website-is-hosted-on-github-pages-and-published-from-release-tags.md)
put the website at `https://markraw.app`, an apex domain, served from the
repo `carlosrberto/markraw`. That domain was never bought and the site
never went live. The Homebrew cask planned in
[going-public.md](../plans/going-public.md) was to go in the
maintainer's personal tap, `carlosrberto/homebrew-tap`.

The maintainer publishes more than one open source app and owns the
GitHub organization `makeinstall-dev` and the domain `makeinstall.dev`
for them. Each app on its own apex domain means a domain to buy and
renew per app, eight A/AAAA records plus a `www` redirect per app, and a
domain verification per app.

## Decision

- **Repository:** `github.com/makeinstall-dev/markraw`, transferred from
  `carlosrberto/markraw`. Every link in the repo (README, guide,
  CONTRIBUTING, issue templates, the About window, the Help menu,
  `website/hugo.toml`) names the organization's repo.
- **Homebrew tap:** `makeinstall-dev/homebrew-tap`, so the tap is
  `makeinstall-dev/tap` and the install command is
  `brew install --cask makeinstall-dev/tap/markraw`.
- **Website:** `https://markraw.makeinstall.dev`, a subdomain of the
  organization's domain. The DNS is one CNAME record, `markraw` →
  `makeinstall-dev.github.io`. `makeinstall.dev` is verified once for
  the organization (organization settings → Pages), which also covers
  its immediate subdomains, so each app's subdomain needs no
  verification of its own. `.dev`, like `.app`, is on the HSTS preload
  list, so browsers only reach the site over HTTPS.
- The rest of 0019 stands: GitHub Pages, deployed by
  `.github/workflows/website.yml` from release tags and never from
  `main`, with pinned tools, minimal permissions and the output check.
  The workflow's `SITE_URL` is `https://markraw.makeinstall.dev/`, and
  the custom domain is set in the repo's Pages settings, not in a
  `CNAME` file.

## Alternatives

- **Keep `markraw.app`.** A name of its own for the app. Rejected: a
  domain to buy and renew per app, an apex setup (A/AAAA records and a
  `www` redirect) per app, and nothing tying the apps together.
- **Keep the repo and tap under the personal account and use only the
  domain.** Fewer moves. Rejected: the organization is where the
  maintainer's open source apps live, and a Pages site under an
  organization is served through `makeinstall-dev.github.io`, which is
  what the subdomain's CNAME names.
- **`makeinstall-dev.github.io/markraw`.** No DNS at all. Rejected, as
  in 0019: the site would need a base path, and its address would change
  if a domain were added later.

## Consequences

- GitHub redirects the old repo URLs after the transfer, so links in
  older releases, commit history and `CHANGELOG.md` keep working. The
  changelog isn't rewritten.
- Installed builds keep their bundle identifier and preferences domain
  (`com.carlosroberto.markraw`, [0009](0009-a-bundle-identifier-and-a-preferences-migration-where-the-legacy-domain-wins.md));
  the move changes addresses only.
- A new app of the maintainer's gets its site with one CNAME record and
  no new verification.
- The Pages setup belongs to the organization: the organization's
  verified domain and its `github.io` name. Moving the repo out of the
  organization means a new domain setup.
