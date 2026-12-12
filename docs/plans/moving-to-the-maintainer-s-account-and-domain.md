# Moving the repo, the tap and the website to the maintainer's account

**Status:** proposed

Markraw moves out of the `makeinstall-dev` organization:

| | Now | After |
| --- | --- | --- |
| Repository | `github.com/makeinstall-dev/markraw` | `github.com/carlosrberto/markraw` |
| Homebrew tap | `makeinstall-dev/homebrew-tap` (`makeinstall-dev/tap`) | `carlosrberto/homebrew-tap` (`carlosrberto/tap`) |
| Website | `https://markraw.makeinstall.dev` | `https://markraw.carlosroberto.dev` |
| Update feed | `github.com/makeinstall-dev/markraw/releases/latest/download/appcast.xml` | the same path under `carlosrberto/markraw` |

This reverses [0023](../decisions/0023-the-repo-the-tap-and-the-website-live-under-the-makeinstall-dev-organization.md), which moved the repo and the tap from the personal account into the organization. A new decision record supersedes it.

## What has to keep working

Copies already installed have the organization's addresses compiled in:

- **Update feed** (`SPARKLE_FEED_URL`): after the transfer, GitHub redirects `makeinstall-dev/markraw` release downloads to the new owner, and Sparkle follows redirects. The redirect lasts only while no repository named `makeinstall-dev/markraw` exists again, so **the organization is kept and that name is never reused**. If someone else could register the organization's name, they could serve an update feed to every older copy. Sparkle would still reject an update not signed with the EdDSA key, but those copies would stop getting real updates.
- **About window and Help menu** link to `markraw.makeinstall.dev` (the site, its docs and its changelog): a permanent redirect from the old domain to the new one, path kept. `makeinstall.dev` stays registered.
- **Homebrew:** existing installs keep upgrading, and the old install command points to the new tap (see *Tap*).
- **Links in posts, commit history and `CHANGELOG.md`:** the GitHub and domain redirects cover them. The changelog and the decision records aren't rewritten.

The bundle identifier, the preferences domain, the signing identity and the update-signing key don't change.

## Website and domain

- GitHub doesn't redirect Pages on a transfer, and the organization's verified domain `makeinstall.dev` stops the personal account from serving any of its subdomains. So the domain moves at the same time as the repo.
- **On the personal account:** verify `carlosroberto.dev` (Settings → Pages → Add a domain, TXT record `_github-pages-challenge-carlosrberto`). Keep the record afterwards; removing it un-verifies the domain.
- **DNS for `carlosroberto.dev`:** CNAME `markraw` → `carlosrberto.github.io`. If it's at Cloudflare, set it to *DNS only* (GitHub can't issue the certificate through Cloudflare's proxy).
- **After the transfer, in the repo:** Settings → Pages → custom domain `markraw.carlosroberto.dev`, Enforce HTTPS once the certificate is issued. Check that the `github-pages` environment's deployment rules (release tags, `main` for runs started by hand) came across.
- **Old domain, at Cloudflare:** switch the `markraw` record on `makeinstall.dev` to proxied, pointed at a placeholder address (`192.0.2.1`), and add a Redirect Rule for host `markraw.makeinstall.dev`: 301 to `concat("https://markraw.carlosroberto.dev", http.request.uri.path)`, with the query string kept. Do this only once the new site is live.
- **Umami:** the script stays on `stats.makeinstall.dev`; change the site's domain in the Umami dashboard to the new one. The website id (`statsWebsite`) stays.
- **Search Console and other listings:** add the new domain and use the change-of-address tool from the old one, if the old one was registered.

## Tap

- **New tap:** create `carlosrberto/homebrew-tap` and push the existing tap's full history to it, so the history continues. (`carlosrberto/homebrew-tap` currently redirects to the organization's tap. Creating it ends that redirect; nobody installed from the personal tap, because the cask was first published under the organization.) Update the README's install commands. Point `../homebrew-tap`'s `origin` at it.
- **Old tap** (`makeinstall-dev/homebrew-tap`, kept): one commit that removes `Casks/markraw.rb` and `Formula/woma.rb` and adds `tap_migrations.json` at its root:

  ```json
  { "markraw": "carlosrberto/tap", "woma": "carlosrberto/tap" }
  ```

  Its README says where the tap moved. On the next `brew update`, installs from the old tap are migrated to the new one and Homebrew says so. Before relying on it, check on this Mac what an existing install and a fresh `brew install --cask makeinstall-dev/tap/markraw` print. If the fresh install doesn't point to the new tap clearly, keep the cask in the old tap with `deprecate! date: "<day>", because: "moved to carlosrberto/tap/markraw"` instead of removing it.
- **woma** shares the tap. Its own repo's release script and README name `makeinstall-dev/tap` and change separately, before its next release.

## Repo changes (one branch)

Every current address of the organization's repo, tap or domain, except in the decision records and `CHANGELOG.md`:

- **App:** `Markraw/Views/AboutWindow.swift` (website link and `websiteName`, GitHub and license links), `Markraw/MarkrawApp.swift` (Help menu: User Guide, Changelog, Report an Issue, GitHub Repository).
- **Updates:** `project.yml` `SPARKLE_FEED_URL` (then `make generate`), `MarkrawTests/UpdateServiceTests.swift`, `scripts/appcast.sh` (`repo`).
- **Release and tap:** `scripts/cask.sh` (`repo`, `homepage`), `Makefile` (the tap's comment and the install command it prints).
- **Website:** `.github/workflows/website.yml` (`SITE_URL`, comment), `website/hugo.toml` (`repo`, `cask`, `statsSite`), `website/README.md` (address, Pages and DNS settings, verified domain, the paragraph on how another app gets its site), `website/content/privacy.md`, `website/content/license.md`, `website/data/features.toml`, `website/layouts/_partials/layout/footer.html`, `website/layouts/_partials/head/stats.html` (comment), `scripts/check-website-output.sh` (example).
- **Docs:** `README.md`, `AGENTS.md`, `CONTRIBUTING.md`, `docs/guide/installation.md`, `docs/guide/building-from-source.md`, `.github/ISSUE_TEMPLATE/bug_report.yml`, `.github/ISSUE_TEMPLATE/config.yml`.
- **Decision record** (`make decision`) superseding 0023: the owner, the tap, the domain, the redirects that have to stay (the organization and the `makeinstall-dev/markraw` name kept, the old domain's Cloudflare rule), the tap migration.

`rg makeinstall` afterwards should match only the decision records, `CHANGELOG.md`, the Umami host and the old tap's migration notes in the new record.

## Steps

1. **Prepare** (nothing visible changes): the repo-changes branch, unmerged; verify `carlosroberto.dev` on the personal account and add the `markraw` CNAME.
2. **New tap:** create `carlosrberto/homebrew-tap` with the old tap's history; repoint `../homebrew-tap`.
3. **Transfer the repo** (Settings → Transfer ownership, to `carlosrberto`). Then `git remote set-url origin git@github-personal:carlosrberto/markraw.git`; check the repo's website field, the Pages custom domain and the `github-pages` environment; check that the `gh` account `GH` names in `Makefile.local` can create releases there.
4. **Check the feed redirect:** `curl -sIL https://github.com/makeinstall-dev/markraw/releases/latest/download/appcast.xml` ends in a 200 under `carlosrberto/markraw`.
5. **Merge the branch and release** (`make prepare`, `make release`): the cask goes to the new tap, the appcast carries the new download URL, and the tag deploys the site to the new domain. Until then the site is down at the old domain, so keep steps 3 to 6 on one day, or run the Website workflow on the last tag right after the transfer.
6. **Redirect the old domain** at Cloudflare; check a few old addresses (`/`, `/docs/installation/`, `/changelog/`) land on the same pages.
7. **Migrate the old tap** (`tap_migrations.json`, README) and check both `brew` cases.
8. **Check an update end to end** from the previous release, as AGENTS.md (*Auto-updates*) describes: an installed copy finds the new release through the old feed address.
9. Delete this plan; the record holds the decisions.

## Open

- Where `carlosroberto.dev`'s DNS is hosted (the steps assume Cloudflare for both domains).
- Whether to do it before the Show HN and Product Hunt launches (recommended, so shared links use the final addresses).
