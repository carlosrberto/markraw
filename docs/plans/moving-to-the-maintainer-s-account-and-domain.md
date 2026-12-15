# Moving the repo, the tap and the website to the maintainer's account

**Status:** in progress: the repo and the tap are transferred, the new domain's DNS and Pages settings are done and the repo's addresses are changed; the deploy, the old domain's redirect and the first release from the new owner are left.

The decisions are in [0033](../decisions/0033-the-repo-the-tap-and-the-website-live-under-the-maintainer-s-account-with-the-organization-kept-for-its-redirects.md): the repo at `carlosrberto/markraw`, the tap transferred to `carlosrberto/homebrew-tap` (so `makeinstall-dev/tap` and `carlosrberto/tap` are the same repo and no tap migration is needed), the website at `https://markraw.carlosroberto.dev`, and the organization kept for GitHub's redirects.

## Done

- Repo and tap transferred to `carlosrberto`; local clones' `origin` updated.
- The old feed address redirects to the latest `appcast.xml` under the new owner, and a tap installed as `makeinstall-dev/tap` fetches through the redirect (both checked after the transfer).
- `carlosroberto.dev` verified on the account; CNAME `markraw` → `carlosrberto.github.io` (DNS only); the repo's Pages custom domain set and its certificate issued.
- Every current address in the repo changed, record 0033 written.
- Umami moved to `stats.carlosroberto.dev`, and the site loads its script from there.

## Left

1. Turn on *Enforce HTTPS* in the repo's Pages settings.
2. Merge the address change and deploy the site: `make website-deploy REF=main` (`main` documents nothing unreleased since v1.14.1), or wait for the next release tag. Check `https://markraw.carlosroberto.dev/`, `/docs/installation/`, `/changelog/`.
3. At Cloudflare, `makeinstall.dev`: replace the CNAME `markraw` with an A record → `192.0.2.1`, proxied, and add the Redirect Rule (301 to `concat("https://markraw.carlosroberto.dev", http.request.uri.path)`, query string kept). Check that the same three paths on the old domain land on the new pages.
4. In Umami, change the site's domain to `markraw.carlosroberto.dev`.
5. On the repo's GitHub page, set the website field to the new address.
6. Next release (`make prepare`, `make release`): the app gets the new feed URL and links, the appcast the new download URL, the cask the new repo and homepage. Then check an update end to end from 1.14.1, as AGENTS.md (*Auto-updates*) describes, and that `brew upgrade --cask --greedy markraw` from `makeinstall-dev/tap` gets it.
7. When convenient, outside this repo: the tap's README and woma's release script name `carlosrberto/tap` (the old name keeps working).
8. Delete this plan.
