# Website

Static site built with [Hugo](https://gohugo.io) and the
[Tailwind CSS](https://tailwindcss.com) standalone CLI. Content is not
duplicated under `website/`: Hugo mounts the repo's files (user guide,
samples, changelog, screenshots, app icon, vendored KaTeX and Mermaid) and
renders them at build time. Design record:
[0014](../docs/decisions/0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md).

It's published at <https://markraw.carlosroberto.dev> on GitHub Pages, from each release
tag (see [Deployment](#deployment)). `make test` doesn't build it. The pre-push hook runs `make website-check` when the
pushed commits touch the guide, samples, changelog, screenshots,
`website/` or another mounted file.

## Requirements

| Tool | Version used | Install |
| --- | --- | --- |
| `hugo` (extended) | 0.170.0 | `brew install hugo` |
| `tailwindcss` | 4.3.3 | Standalone binary from [the releases page](https://github.com/tailwindlabs/tailwindcss/releases), on `PATH`. The npm package isn't used. |

`make website` and `make website-serve` exit with an error if either is
missing; `make website-check` prints a message and exits 0.

The deploy workflow installs these same versions (`HUGO_VERSION` and
`TAILWIND_VERSION` in `.github/workflows/website.yml`). After upgrading
either tool locally, update the table, the workflow's version and its
sha256 (see [Upgrading the tools](#upgrading-the-tools)).

## Commands

```sh
make website-serve   # tailwindcss --watch + hugo server on :1414 (SITE_PORT=…)
make website         # minified build into website/public (SITE_URL=https://… for the base URL)
make website-check   # build into a temp dir with --panicOnWarning; website/public is untouched
```

`make website` and `make website-check` run `scripts/website.sh build` and
`scripts/website.sh check`. The script prints Hugo's `ERROR` and `WARN`
lines (deduplicated, repo-relative paths, without the Go stack trace that
`--panicOnWarning` adds), the result with its time and the page, static
file and processed image counts from Hugo's summary. On a Tailwind failure
it prints Tailwind's output. The full output of both tools goes to
`build/website-build.log` or `build/website-check.log`; `VERBOSE=1` prints
it instead. `make website-serve` runs the tools directly.

Build steps (`scripts/website.sh`):

1. `tailwindcss -i assets/css/main.css -o assets/css/tailwind.css` (`--minify` for builds).
2. `hugo --gc --minify --baseURL $(SITE_URL)`. `head/css.html` loads `tailwind.css` fingerprinted with SRI and fails the build if it's missing.

Gitignored output: `website/public/`, `website/resources/`,
`website/.hugo_build.lock`, `website/assets/css/tailwind.css`.

## Deployment

Decision records:
[0019](../docs/decisions/0019-the-website-is-hosted-on-github-pages-and-published-from-release-tags.md)
(hosting and the deploy rule) and
[0033](../docs/decisions/0033-the-repo-the-tap-and-the-website-live-under-the-maintainer-s-account-with-the-organization-kept-for-its-redirects.md)
(the address). `.github/workflows/website.yml` builds the site and
publishes it on GitHub Pages at `https://markraw.carlosroberto.dev`.
Nothing built is committed, and
there's no `gh-pages` branch.

It runs:

- **When a `v*` tag is pushed**, which `make release` does. It builds
  that tag, so the site matches the release.
- **By hand:** on GitHub, **Actions** → **Website** → **Run workflow**,
  then pick a tag or `main` under *Use workflow from*. From the repo:
  `make website-deploy` (on `main`) or `make website-deploy REF=v1.14.0`,
  which runs `gh workflow run website.yml` with the `GH` account of
  `Makefile.local` and shows the run it started; with `WATCH=1` it
  follows the run until it ends, and fails if the run does. Use it for a fix to the
  site between releases, on `main`, only when `main` has no docs for
  unreleased features; otherwise the fix waits for the next release. It
  also puts a release's site back after `make undo-release`, which
  doesn't touch the deployed site. A tag older than the workflow file
  (up to `v1.13.0`) can't be picked.

It never runs on a push to `main`.

| Job | Step | What it does |
| --- | --- | --- |
| `build` | Check out | The tag or branch the run is for |
| | `scripts/install-website-tools.sh` | Downloads Hugo and Tailwind's CLI for Linux x86-64 from their GitHub releases, at the workflow's versions, and stops if a sha256 differs |
| | `scripts/website.sh build` | The same build as `make website SITE_URL=https://markraw.carlosroberto.dev/`, with the tools' full output |
| | `scripts/check-website-output.sh` | Fails if a page is missing (home, docs, download, changelog, gallery, `404.html`, `sitemap.xml`, `robots.txt`), if a canonical link, `og:url`, `og:image` or sitemap entry doesn't start with the base URL, or if a `localhost` address is left |
| | `actions/upload-pages-artifact` | Uploads `website/public` |
| `deploy` | `actions/deploy-pages` | Publishes the artifact to the `github-pages` environment |

The workflow has no permissions by default; `build` gets `contents: read`
and `deploy` gets `pages: write` and `id-token: write`. Actions are pinned
to commit SHAs, with the version in a comment. Runs share the `pages`
concurrency group, so one deploys at a time.

A failed run leaves the previous site online. A deploy replaces the whole
site; Pages has no redirects, so a page that moves keeps its old address
with `aliases` in `data/docs.toml`.

To try the deploy build locally:

```sh
make website SITE_URL=https://markraw.carlosroberto.dev/
scripts/check-website-output.sh website/public https://markraw.carlosroberto.dev/
```

The settings on GitHub and the DNS records aren't in the repo:

- **Repo → Settings → Pages:** source *GitHub Actions*, custom domain
  `markraw.carlosroberto.dev`, *Enforce HTTPS* on. GitHub issues the
  certificate. No `CNAME` file: a workflow deploy ignores it.
- **Repo → Settings → Environments → `github-pages`:** deployments
  allowed from `main` and from tags matching `v*`. Without the tag rule,
  a release tag's deploy is refused.
- **DNS** (`carlosroberto.dev`, at Cloudflare): a CNAME `markraw` →
  `carlosrberto.github.io`, set to *DNS only*. Proxied through
  Cloudflare, GitHub can't issue the certificate.
- **Account → Settings → Pages:** `carlosroberto.dev` is a verified
  domain, so no other account can serve a Pages site at it or its
  subdomains. Its `_github-pages-challenge-carlosrberto` TXT record has
  to stay; removing it un-verifies the domain.
- **The old address** (`makeinstall.dev`, at Cloudflare): an A record
  `markraw` → `192.0.2.1` (a placeholder nothing answers at), proxied,
  with a Redirect Rule for `markraw.makeinstall.dev` that answers 301 to
  `concat("https://markraw.carlosroberto.dev", http.request.uri.path)`,
  query string kept. Released copies link to the old address from the
  Help menu and the About window, so it stays, and `makeinstall.dev`
  stays registered
  ([0033](../docs/decisions/0033-the-repo-the-tap-and-the-website-live-under-the-maintainer-s-account-with-the-organization-kept-for-its-redirects.md)).

A Pages site can be up to 1 GB, with a soft limit of about 100 GB of
traffic a month; this one is about 15 MB.

### Page views

The published site counts page views with Umami on the maintainer's
server, `stats.carlosroberto.dev`
([0031](../docs/decisions/0031-the-website-counts-page-views-with-self-hosted-umami-without-cookies-or-stored-ip-addresses.md)).
`layouts/_partials/head/stats.html` adds the script tag, with
`data-do-not-track="true"`, only when the build's base URL equals
`params.statsSite` in `hugo.toml`, so `make website`, `make
website-serve` and `make website-check` count nothing. The script, the
website id and the site address are in `hugo.toml`. The privacy page,
`content/privacy.md`, says what the server stores; change it when the
server's settings change. Page views show up in the Umami dashboard at
`https://stats.carlosroberto.dev` within a minute of a visit.

### Upgrading the tools

1. Install the new version locally and run `make website-check`.
2. In `.github/workflows/website.yml`, set `HUGO_VERSION` or
   `TAILWIND_VERSION` and its sha256: for Hugo, the
   `hugo_extended_<version>_linux-amd64.tar.gz` line of
   `hugo_<version>_checksums.txt` on the release page; for Tailwind, the
   `tailwindcss-linux-x64` line of the release's `sha256sums.txt`.
3. Update the table in [Requirements](#requirements).

To move an action to a new version, replace its SHA with the commit of
the new release tag and update the comment.

## Mounts

Defined in `hugo.toml` under `[module]`. Paths are relative to `website/`.

| Source | Target | Used for |
| --- | --- | --- |
| `../docs/guide/*.md` | `assets/repo/docs/guide` | Docs pages |
| `../CHANGELOG.md` | `assets/repo/CHANGELOG.md` | `/changelog/`, current version |
| `../samples/*.md` | `assets/repo/samples` | `/gallery/` |
| `../docs/screenshots/*.png` | `assets/screenshots`, `static/screenshots` | Processed images (Open Graph) and direct links |
| `../Markraw/Resources/vendor/katex` (`katex.min.css`, `fonts/*.woff2`) | `static/vendor/katex` | Math styles |
| `../Markraw/Resources/vendor/mermaid.min.js` | `static/vendor/mermaid.min.js` | Diagrams |
| `../Markraw/Assets.xcassets/AppIcon.appiconset/icon_512.png` | `assets/icon` | Favicon, header logo |

Contributor docs (`AGENTS.md`, `CONTRIBUTING.md`, `docs/decisions/`,
`docs/plans/`) are not mounted.

## Layout

| Path | Contents |
| --- | --- |
| `hugo.toml` | `baseURL` (the local server's; a build takes it from `SITE_URL`), site params (`description`, `repo`, `branch`, `minMacOS`), Goldmark settings, mounts |
| `data/docs.toml` | Docs pages: guide file, URL path, nav group, order, optional `description` and `aliases` |
| `data/gallery.toml` | Gallery entries: sample name, screenshot name |
| `data/features.toml` | Home page sections (title, Markdown body, screenshot, link) |
| `content/docs/_content.gotmpl` | Content adapter: one page per `data/docs.toml` entry |
| `content/_content.gotmpl` | Content adapter: `/changelog/` and `/gallery/` |
| `content/download.md`, `layouts/download.html` | `/download/` |
| `layouts/home.html` | Home page |
| `layouts/404.html` | The page GitHub Pages serves for an unknown address |
| `layouts/sitemap.xml`, `layouts/robots.txt` | The sitemap (one `<loc>` per page) and `robots.txt`, which names it |
| `layouts/{docs,gallery,changelog}/` | Section templates |
| `layouts/_markup/` | Render hooks: `render-link`, `render-heading`, `render-image`, `render-blockquote` (alerts), `render-codeblock-mermaid`, `render-passthrough` (math) |
| `layouts/_partials/func/` | `doc.html` (repo file → title, description, HTML), `resolve.html` + `url.html` (repo path → site URL), `version.html`, `og-image.html`, `toc-items.html` |
| `layouts/_partials/head/` | `css.html`, `icons.html`, `seo.html`, `theme.html`, `mermaid.html` |
| `layouts/_partials/layout/` | Header, footer, docs nav and shell, TOC, theme toggle, screenshot switches (`shot-theme.html`), code copy button, lightbox |
| `layouts/_partials/components/shot.html` | Screenshot frame: `<picture>` with a dark `<source>` when the dark file exists, and its Light/Dark switch |
| `assets/css/main.css` | Tailwind input: theme variables, Markdown styles, alerts, components |
| `assets/css/chroma.css` | Generated syntax highlighting (see [Code colors](#code-colors)) |

## Pages from repo files

`func/doc.html` turns a mounted Markdown file into a page:

- **Title:** the file's first `# heading`. A file without one fails the build.
- **Description:** the first paragraph, unless `data/docs.toml` sets `description` (needed when the file starts with a list or a table).
- Guide files have no front matter and must still render correctly on GitHub.

To add a guide page, add an entry to `data/docs.toml`. To add a sample,
add an entry to `data/gallery.toml` and its screenshots to
`docs/screenshots/`.

The current version shown on the site is the first `## [x.y.z]` heading
in `CHANGELOG.md` (`func/version.html`).

## Link resolution

Guide links stay repo-relative so they work on GitHub. `render-link.html`
rewrites them through `func/resolve.html` and `func/url.html`:

| Link in the repo file | URL on the site |
| --- | --- |
| `docs/guide/x.md#a` | `/docs/<path>/#a` (path from `data/docs.toml`) |
| `samples/x.md` | `/gallery/#x` |
| `samples/README.md` | `/gallery/` |
| `CHANGELOG.md` | `/changelog/` |
| `docs/screenshots/x.png` | `/screenshots/x.png` |
| Any other repo file or folder | `<repo>/blob/<branch>/<path>` (`tree` for a folder) on GitHub |

Heading IDs use Goldmark's `github` style, so `#anchors` match GitHub's.

## Build failures

The templates call `errorf` on these, so `make website` and the pre-push
hook stop:

| Condition | Where |
| --- | --- |
| A `.md` link with no page on the site | `func/url.html` |
| A relative link that leaves the repo | `func/resolve.html` |
| A `javascript:`, `vbscript:` or `data:` link | `_markup/render-link.html` |
| An image outside `docs/screenshots/` that isn't a remote URL | `_markup/render-image.html` |
| A `$` outside code in a rendered file | `func/doc.html` |
| Math KaTeX can't parse | `_markup/render-passthrough.html` |
| A missing mount, `# heading`, screenshot or `tailwind.css` | `func/doc.html`, `head/icons.html`, `components/shot.html`, `head/css.html`, `gallery/list.html` |

`make website-check` also fails on Hugo warnings (`--panicOnWarning`).

### Dollar signs

The Goldmark passthrough extension treats `$…$` as inline math and `$$…$$`
as display math anywhere outside code. It does not apply GitHub's dollar
rules ([0007](../docs/decisions/0007-inline-math-follows-github-s-dollar-rules.md)),
so a price like `$5` would be parsed as math. In prose, write `\$`; GitHub
and Markraw render it as `$`.

The check covers the guide, `samples/README.md` and `CHANGELOG.md`. The
changelog is generated from commit subjects, so a commit subject with a
bare `$` breaks the site build until it's escaped there. Other samples are
shown as source and aren't checked. To allow real math in a guide page,
change the check in `func/doc.html` first.

### Raw HTML

`markup.goldmark.renderer.unsafe = true`, for the `<kbd>` elements in
`samples/README.md`. Hugo outputs raw HTML unchanged, so HTML in the guide,
`samples/README.md` or `CHANGELOG.md` is shipped as is. Review it like
code; a `<script>` or an `on*` attribute there runs on the site
([0014](../docs/decisions/0014-the-website-is-built-from-the-repo-s-docs-with-hugo.md)).
Only Markdown links are checked for script URLs.

## Alerts

`render-blockquote.html` follows the same rules as GitHub and the app:
a top-level blockquote whose first line is only `[!NOTE]`, `[!TIP]`,
`[!IMPORTANT]`, `[!WARNING]` or `[!CAUTION]` (case-insensitive), followed
by a body. A custom title, an unknown type or a nested blockquote renders
as a plain blockquote with the marker kept.

## Light and dark themes

Decision record:
[0016](../docs/decisions/0016-the-website-has-a-theme-switch-over-the-system-appearance.md).

- `<html data-theme="light|dark">` overrides `prefers-color-scheme`. The value is stored in `localStorage` under `theme`; no value means follow the system.
- `head/theme.html` (inline, before the stylesheet) applies the stored value and sets the `media` of screenshot `<source>` elements while the parser adds them.
- `layout/theme.html` runs the header toggle, syncs other tabs through the `storage` event and dispatches `themechange` on `document`.
- Each screenshot sits in a frame with its own **Light** / **Dark** switch (`components/shot.html`, run by `layout/shot-theme.html`), so a visitor can see either file without changing the site's theme. A frame starts on the site's theme and goes back to it on every `themechange` and on a system appearance change while no theme is fixed; the choice isn't saved. The frame's `data-shown` (`light`/`dark`) sets its backdrop, the switch's colors and the window's shadow in `main.css`, independent of the site's theme. A screenshot with no `-dark.png` shows the light file and no switch.
- `main.css` defines `@custom-variant dark` and `light`, matching either `data-theme` or the media query. Put theme-specific CSS inside `@variant dark { … }` or `@variant light { … }`. A bare `@media (prefers-color-scheme: …)` ignores the toggle.
- A dark screenshot `<source>` needs the `data-dark-shot` attribute so the scripts can rewrite its `media` (`all` shows the dark file, `not all` the light one). `components/shot.html` adds it.
- Without JavaScript the toggle and the screenshot switches stay hidden and the system setting applies.

Check layout changes in both themes and at phone width.

## Code colors

`markup.highlight.noClasses = false`, so Chroma emits classes and
`assets/css/chroma.css` provides the colors: Chroma's `github` style inside
`@variant light` and `github-dark` inside `@variant dark`. Regenerate it
from `website/`:

```sh
{ echo '/* Code highlighting: Chroma'"'"'s classes (markup.highlight.noClasses = false),'
  echo '   GitHub'"'"'s light and dark styles, each scoped to its theme (main.css'"'"'s light'
  echo '   and dark variants) so no light color leaks into dark. Generated: see'
  echo '   website/README.md ("Code colors"). */'
  echo '.chroma {'
  for m in light:github dark:github-dark; do
    echo "  @variant ${m%%:*} {"
    hugo gen chromastyles --style=${m#*:} --omitClassComments | rg -v '^/\* Generated|^\s*$|\.bg \{|^\.chroma \{' | sed -e 's/^\.chroma /\& /' -e 's/^/    /'
    echo '  }'
  done
  echo '}'; } > assets/css/chroma.css
```

## Math and Mermaid

- **Math:** rendered to HTML at build time by `transform.ToMath` (Hugo's built-in KaTeX) in `render-passthrough.html`. No math JavaScript runs in the browser. Pages with math link the vendored `katex.min.css` and fonts (KaTeX 0.16, `make vendor`). The CSS was checked against Hugo's output in a browser; if a Hugo or KaTeX upgrade causes a visible mismatch, use the CSS version that matches Hugo's KaTeX.
- **Mermaid:** rendered in the browser by the vendored `mermaid.min.js` (Mermaid 11, version pinned in `Markraw/Resources/vendor/VERSIONS`), loaded only on pages with a diagram. `head/mermaid.html` initializes it with `securityLevel: "strict"` and `suppressErrorRendering: true`, keeps each diagram's source, and redraws on `themechange` or a system theme change. Renders run one at a time; each SVG replaces the old one when it's ready.
- No guide page currently contains math or a diagram (the rendering page shows the syntax as code), and the gallery shows samples as source. The hooks exist for future pages.

## Images

- Favicon (32 and 192 px), Apple touch icon (180 px) and header logo (64 px): resized at build time from `icon_512.png` (`head/icons.html`, `layout/header.html`).
- Open Graph image: 1200×630, cropped from the top of `docs/screenshots/preview-basics-light.png` and flattened onto `#fbfbfa` (`func/og-image.html`).
- Screenshots are 2× (2560×1600 px for a 1280×800 pt window), from `make screenshots`. `components/shot.html` sets `width="1280" height="800"` on the `<img>`, so a different capture scale needs no template change.
