# Markraw

A Markdown reader and editor for your Mac. Open several folders in one window, find any file or any line, and read, edit or split with a preview that renders like GitHub.

Markraw is free and open source. To download it or read the guide, go to [markraw.carlosroberto.dev](https://markraw.carlosroberto.dev).

![Markraw showing a document with its table of contents](docs/readme-screenshot.png)

_More [screenshots](docs/screenshots.md): edit and split views, dark mode, settings._

## Features

- **GitHub-style Markdown:** tables, task lists, strikethrough, links and code with syntax colors for the common programming languages.
- **Diagrams and math:** Mermaid diagrams and LaTeX math show as they do on GitHub, in the preview, in exports and in Finder previews. Nothing is downloaded: they work offline.
- **GitHub alerts:** `> [!NOTE]`, `[!TIP]`, `[!IMPORTANT]`, `[!WARNING]` and `[!CAUTION]` blocks show as GitHub's colored boxes.
- **More than 20 themes** for documents, among them GitHub Light, Dark and Dimmed, Solarized, Dracula, Nord, Catppuccin, Tokyo Night and Gruvbox. The app's own light or dark look is set separately.
- **Tabs and windows:** open many files in tabs and several windows, each with its own folders. Markraw reopens them, with their tabs, the next time you open it.
- **Preview, edit or split:** read the rendered document, edit the Markdown text, or do both side by side with the preview following your typing (⌘E switches between them).
- **Folders in a sidebar:** open one or more folders and browse their Markdown files as a tree, with sorting, rename and delete.
- **Search:** go to a file by typing part of its name (⌘P), find text in every file of your open folders, or in the open document.
- **Favorites:** star the files you come back to (⌘D) and find them in their own panel.
- **Changes on disk:** the sidebar and open files update when another app changes them. If you have unsaved edits to the same file, Markraw asks which version to keep.
- **Export:** save a document as a PDF, on A4 or US Letter pages with optional page numbers, or as a single web page with its images inside.
- **Finder previews:** select a `.md` file in Finder and press Space to see it rendered.
- **Command line:** install the `markraw` command to open files and folders from Terminal (`markraw README.md`, `markraw docs/`).
- **Updates:** Markraw checks for a new version once a day and installs it when you agree, or when you choose **Check for Updates…**.
- **15 languages:** Markraw follows your Mac's language, or the one you choose in Settings.

## Requirements

- macOS 13.3 (Ventura) or later
- A Mac with Apple silicon or an Intel processor

## Download

**[Download the latest release](https://github.com/carlosrberto/markraw/releases/latest)**, or see [all releases](https://github.com/carlosrberto/markraw/releases).

With [Homebrew](https://brew.sh), type `brew install --cask carlosrberto/tap/markraw` in Terminal ([Installing with Homebrew](docs/guide/installation.md#installing-with-homebrew)).

Markraw is signed and checked by Apple, so it opens like any app you download: macOS asks once whether you want to open it. From then on, Markraw keeps itself up to date ([Updating Markraw](docs/guide/installation.md#updating-markraw)).

Version 1.13.0 and earlier weren't signed, and macOS blocks them the first time; [Troubleshooting](docs/guide/troubleshooting.md#macos-blocks-the-app) has the steps for those. If you're upgrading from an earlier version, read [Upgrading from an earlier version](docs/guide/installation.md#upgrading-from-an-earlier-version).

## Documentation

- **[User guide](docs/USER_GUIDE.md):** installing, opening files and folders, editing, search, export, settings, every shortcut, and fixes for common problems. The same guide is on the [website](https://markraw.carlosroberto.dev).
- **[Sample documents](samples/README.md):** one file for each kind of content Markraw shows (text, images, tables, code, diagrams, math, alerts, front matter). Open the `samples` folder in Markraw to try them.
- **[Changelog](CHANGELOG.md):** what changed in each version.
- **[Contributing](CONTRIBUTING.md):** building Markraw, how it's organized, and how to send changes.
- **[Security](SECURITY.md):** how to report a security problem privately.

## License

Markraw is free software licensed under the [GNU General Public License v3.0](LICENSE).

Copyright (C) 2026 Carlos Roberto Gomes Junior

You may use, study, share, and modify it under the terms of the GPLv3. If you share Markraw or a modified version, the GPLv3's conditions apply: the same license, and the corresponding source code. Markraw comes with no warranty, to the extent permitted by law. See [LICENSE](LICENSE) for the full text.

Bundled third-party components ([marked](https://github.com/markedjs/marked), [highlight.js](https://github.com/highlightjs/highlight.js), [Mermaid](https://github.com/mermaid-js/mermaid), [KaTeX](https://github.com/KaTeX/KaTeX), [Sparkle](https://github.com/sparkle-project/Sparkle), and the alert icons from [Octicons](https://github.com/primer/octicons)) remain under their own licenses: BSD 3-Clause for highlight.js, MIT for the others.
