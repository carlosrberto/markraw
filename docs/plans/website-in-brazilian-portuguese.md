# The website in Brazilian Portuguese

**Status:** proposed

The whole website in Brazilian Portuguese (`pt-BR`) besides English, with a language menu in the header. English stays the default and the reference: a Portuguese page is a translation of an English one, and a check keeps the two from drifting apart.

## What the visitor gets

- English at the current addresses (`/`, `/docs/…`); Portuguese under `/pt-br/` (`/pt-br/`, `/pt-br/docs/…`). Hugo lowercases language folders, so the path is `pt-br` (checked with Hugo 0.170: a language keyed `pt-BR` builds to `/pt-br/`); the pages still say `pt-BR` wherever a language code appears (`<html lang>`, `hreflang`, `og:locale`).
- **Language menu** in the header, next to the GitHub mark: an icon button styled like `.header-icon` and `.theme-toggle` (a language/translate glyph, `aria-label` "Language" / "Idioma"), opening a small menu with *English* and *Português (Brasil)*, the current one marked. Each item links to the same page in that language (`.Translations`; the language's home when a page has none). Keyboard: opens with Enter or Space, Escape closes, focus returns to the button; it works as plain links without scripts.
- **Automatic choice**, in a small script in `<head>` (like `head/theme.html`), wrapped in `try` so it never breaks the page:
  - A choice made in the menu is saved in `localStorage` (`lang` = `en` or `pt-BR`) and wins on every later visit: a page in the other language redirects to its translation (`location.replace`, so Back isn't trapped).
  - With no saved choice, an English page redirects to its Portuguese translation when the browser's first language in `navigator.languages` is Portuguese (`pt`, `pt-BR`, `pt-PT`…). A Portuguese page never redirects to English on its own: a link someone shared in Portuguese stays Portuguese.
  - No redirect when the page has no translation.
- The privacy page (both languages) says the language choice is stored in the browser, like the theme.

## What's translated

| Part | Source now | Portuguese |
| --- | --- | --- |
| User guide, 12 pages | `docs/guide/*.md` | `docs/guide/pt-BR/*.md`, same file names, mounted for the pt-BR site only. Links between pages stay repo-relative `.md` links within the folder. |
| Home, features, docs and gallery lists | `website/data/*.toml` | Per-language data, whichever way Hugo 0.170 does it cleanly (data files per language, or a `pt-BR` key per entry); decide while building and record it. |
| Download, privacy, license, 404 | `website/content/`, `website/layouts/404.html` | Per-language content files (`*.pt-BR.md` or a content dir per language). |
| Interface strings in templates (nav, buttons, footer, headings, "Edit this page", alt text…) | hardcoded in `website/layouts/` | `website/i18n/en.toml` + `website/i18n/pt-BR.toml`, through `T` / `i18n`. |
| Gallery intro | `samples/README.md` | Translated; the sample documents stay in English (they reproduce GitHub's examples and match their screenshots). |
| Changelog | `CHANGELOG.md` | Not translated: the pt-BR nav links to the English changelog, labeled as being in English. |
| Screenshots | `docs/screenshots/*.png` | A pt-BR set (the app's own Portuguese interface), see below. |

**App terms.** Every menu, command, setting, button and panel name in the Portuguese pages is written exactly as the app shows it in pt-BR, taken from `Markraw/Localizable.xcstrings` (its `pt-BR` values), keyboard shortcuts included. Where the guide names something the catalog doesn't have, use Apple's pt-BR term for it (Finder, Ajustes do Sistema, Terminal…).

**Wording.** Same rules as the English user docs (AGENTS.md, *Writing*): "você", plain Brazilian Portuguese, no selling words or translated stock phrases, standard terms. After the translation, a pass with the humanizer skill's patterns applied to Portuguese: no em dashes, no inflated or generic phrasing, nothing that reads as translated, while keeping the app's terms exactly as above.

## Keeping the translation current

- A manifest, `docs/guide/pt-BR/TRANSLATED_FROM` (or a better-placed equivalent), lists every translated source with the sha256 of the English version it was translated from: each guide page, `samples/README.md`, the data files, the content pages, `i18n/en.toml`.
- `scripts/check-docs.sh` (so `make check-docs`, `make test` and the pre-push hook) fails when an English source has no Portuguese counterpart, or its hash differs from the manifest's, naming the files to update. Updating the Portuguese page and its manifest line clears it; a script or make target (`make translation-hashes FILE=…`) writes the line so nobody computes hashes by hand.
- `scripts/check-website-output.sh` also checks the pt-BR pages exist and that no page links to `/pt-BR/` (capitalized) by mistake.
- AGENTS.md's *Docs rules* gain: a change to an English user doc updates its pt-BR copy in the same commit; a new guide page gets its pt-BR page and entries in both languages' data.

## Screenshots

`scripts/screenshots.sh` gains a language: `make screenshots LANG=pt-BR` (or a second pass in one run) launches with `-AppleLanguages (pt-BR)` and writes `docs/screenshots/pt-BR/<name>.png`, mounted for the pt-BR site. Same isolation as today (Screenshots configuration, `MARKRAW_UI_TEST=1`, the bundle-id check). UI tests take over the Mac, so they run only when the maintainer says the computer is free.

## Steps

1. Hugo multilingual setup: `[languages]` in `hugo.toml` (`en` weight 1, default, at the root; `pt-BR` with `locale = "pt-BR"`), mounts per language, `i18n/` strings, per-language data and content, `hreflang` alternates and `og:locale` in `head/seo.html`, the sitemap listing both languages, the language menu and the redirect script. The English site's output stays the same apart from the menu and the alternates.
2. Translate everything in *What's translated*, with the app's terms from the catalog.
3. The humanizer pass over the Portuguese text.
4. The manifest and the drift check; AGENTS.md, `website/README.md` and `docs/guide/` contributor notes updated; a decision record (`make decision`) for the languages, the URLs, the automatic choice and the drift rule.
5. Portuguese screenshots (when the Mac is free).
6. Review: `make website-check`, `make test`, both languages browsed locally (menu by mouse and keyboard, the redirect with a Portuguese browser, a saved English choice, no scripts), then the maintainer's read of the Portuguese text. This plan is deleted when it ships.

## Open

- Per-language data: separate files or keys per entry (step 1).
- Whether the gallery's per-sample captions in `data/gallery.toml` are translated (likely yes; the samples' source stays English).
