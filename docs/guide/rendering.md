# Rendering

Markraw formats Markdown the way GitHub does, including diagrams, math, alerts and front matter. The [`samples/`](../../samples/) folder has an example document for each of them.

All of this works in the preview, in split view, in PDF and HTML exports, and in Finder's QuickLook preview. Markraw includes everything it needs, so it works without an internet connection.

## Diagrams and math

Markraw draws [Mermaid](https://mermaid.js.org) diagrams and shows math written in LaTeX, a common notation for formulas, using the same syntax as GitHub.

Write a diagram in a code block marked `mermaid`:

````markdown
```mermaid
graph TD
  A[Start] --> B{Works?}
  B -->|Yes| C[Ship it]
```
````

If a diagram has a mistake in it, Markraw shows a box with Mermaid's error message in its place. Diagrams switch between light and dark colors with the Markdown theme.

### Zooming into a diagram

A large diagram can be shrunk to fit the page until its labels are hard to read. When you point at a diagram, buttons appear in its top-right corner:

| Button | What it does |
|---|---|
| **+** and **−** | zoom in and out, inside the diagram's own space on the page |
| the circular arrow | go back to the normal size |
| the four corners | open the diagram over the whole window, sized to fill it |

Inside the diagram you can also zoom by pinching on the trackpad or by scrolling while you hold Command (⌘), and drag a zoomed diagram to see another part of it. Scrolling without ⌘ still scrolls the document.

In the full-window view, scrolling moves the diagram, the buttons zoom in and out, the circular arrow fits the diagram to the window again, and the × button or the Esc key takes you back to the document.

The buttons also work in an exported HTML file. They don't appear in PDFs or printouts, where a diagram is always printed at its normal size, or in Finder's QuickLook preview.

Math can be written four ways:

| You write | You see |
|---|---|
| `$E = mc^2$` | a formula inside the line of text |
| `` $`a $ b`$ `` | a formula inside the line that itself contains a `$` |
| `$$` on the lines before and after the formula | a formula centered on its own line |
| a code block marked `math` | a formula centered on its own line |

So that prices aren't read as math, a formula inside a line follows GitHub's rules: there can't be a space right after the opening `$`, and there can't be a space right before the closing `$` or a digit right after it. That's why `costs $5 and $10` stays plain text. A dollar sign written as `\$` is always shown as a dollar sign.

When you search a file, a word inside a formula is found once, and text inside a diagram isn't searched.

## Alerts

Alerts are GitHub's colored notes. Each one is a quote (lines starting with `>`) whose first line is a marker such as `[!NOTE]`, and it's shown with an icon and a title:

```markdown
> [!NOTE]
> Useful information that users should know, even when skimming.

> [!TIP]
> Helpful advice for doing things better or more easily.

> [!IMPORTANT]
> Key information users need to know to achieve their goal.

> [!WARNING]
> Urgent info that needs immediate user attention to avoid problems.

> [!CAUTION]
> Advises about risks or negative outcomes of certain actions.
```

The rules are GitHub's:

- The marker must be alone on the first line of the quote.
- Upper or lower case doesn't matter (`[!note]` works).
- The alert needs some text after the marker.
- An unknown type, text after the marker on the same line, or an alert inside another quote or a list is shown as an ordinary quote.

Titles are in English ("Note", "Tip" and so on), as on GitHub, and the colors follow the light or dark Markdown theme.

## Front matter

Front matter is a block of settings at the very top of a file, between two `---` lines. Website builders and note-taking apps use it to store details such as a title, an author or tags. Markraw shows it as a table above the document:

```markdown
---
title: My note
tags: [swift, macos]
---
```

The block is written in YAML, a format for settings. Markraw shows these kinds of YAML as a table:

- `key: value` lines
- lists on one line, such as `[a, b]`
- lists with one `- item` per line
- longer text after `>` or `|`

More complex YAML, such as settings nested inside other settings, is shown as written. The block can also end with a `...` line instead of `---`. Headings inside front matter don't appear in the table of contents.

To hide the table, choose **View > Show Front Matter**, or turn off **Show front matter above the document** in **Settings > Content**. The front matter is then left out of the preview and of PDF and HTML exports. The editor still shows it, since it's part of the file, and so does the QuickLook preview in Finder.

## Images

- For an image on your Mac, the path is read relative to the document's folder, as on GitHub. A document can show any image inside a folder you've opened in the sidebar, even one in a folder above the document's own. A file you opened on its own can show the images in its own folder.
- Images from the web load only from secure (`https://`) addresses. Images from `http://` addresses are blocked and show a placeholder.
- In the [QuickLook preview](quicklook.md), images from the web never load.
