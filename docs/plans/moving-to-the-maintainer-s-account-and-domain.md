# Moving the repo, the tap and the website to the maintainer's account

**Status:** in progress: the move is done and the site is live at the new address; *Enforce HTTPS*, the Umami domain and the first release from the new owner are left.

The decisions are in [0033](../decisions/0033-the-repo-the-tap-and-the-website-live-under-the-maintainer-s-account-with-the-organization-kept-for-its-redirects.md): the repo at `carlosrberto/markraw`, the tap transferred to `carlosrberto/homebrew-tap` (so `makeinstall-dev/tap` and `carlosrberto/tap` are the same repo and no tap migration is needed), the website at `https://markraw.carlosroberto.dev`, and the organization kept for GitHub's redirects.

## Done

- Repo and tap transferred to `carlosrberto`; local clones' `origin` updated.
- The old feed address redirects to the latest `appcast.xml` under the new owner, and a tap installed as `makeinstall-dev/tap` fetches through the redirect (both checked after the transfer).
- `carlosroberto.dev` verified on the account; CNAME `markraw` → `carlosrberto.github.io` (DNS only); the repo's Pages custom domain set and its certificate issued.
- Every current address in the repo changed, record 0033 written.
- Umami moved to `stats.carlosroberto.dev`, and the site loads its script from there.
- The site deployed from `main` and live at `https://markraw.carlosroberto.dev`.
- `markraw.makeinstall.dev` redirects at Cloudflare: 301 to the same path and query string on the new domain, from `http://` too (checked on `/`, `/docs/installation/`, `/changelog/`, `/gallery/`).
- The repo's website field names the new address; the tap's README names `carlosrberto/tap`.

## Left

1. Turn on *Enforce HTTPS* in the repo's Pages settings.
2. In Umami, change the site's domain to `markraw.carlosroberto.dev`.
3. Next release (`make prepare`, `make release`): the app gets the new feed URL and links, the appcast the new download URL, the cask the new repo and homepage. Then check an update end to end from 1.14.1, as AGENTS.md (*Auto-updates*) describes, and that `brew upgrade --cask --greedy markraw` from `makeinstall-dev/tap` gets it.
4. When convenient, outside this repo: woma's README and release script name `carlosrberto/tap` (the old name keeps working).
5. Delete this plan.
