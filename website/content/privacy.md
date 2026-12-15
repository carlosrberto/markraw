---
title: Privacy
description: Markraw collects nothing about you or your files. What the app and this website connect to, and why.
layout: legal
---

The Markraw app doesn't collect anything about you or the files you open: there's no account, no analytics and no tracking in it. This website counts page views without cookies and without storing your IP address, as described [below](#this-website).

## What the app connects to

- **Update checks.** Once a day, Markraw downloads a small file from GitHub that names the latest version. If you install an update, it downloads it from GitHub too. GitHub sees these requests as it sees any visit, including your IP address. Markraw sends nothing about you or your files with them. To turn the daily check off, open **Settings > General** and turn off **Automatically check for updates**.
- **Images in your documents.** If a document shows an image from a web address that starts with `https://`, Markraw loads it from that site, as a browser would. Images from `http://` addresses aren't loaded. Finder's spacebar preview (QuickLook) never loads images from the internet.
- **Links you click.** Web links open in your browser, and email links in your mail app.

Nothing else leaves your Mac. Markraw doesn't upload your files, and exports are saved where you choose.

## This website

This website is hosted on GitHub Pages, with no cookies, ads or forms. GitHub keeps logs of visits, including IP addresses, as described in [GitHub's privacy statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement). It uses your computer's own fonts, and loads nothing from other sites except the page counter below.

Page views are counted by [Umami](https://umami.is), running on the developer's own server at `stats.carlosroberto.dev`; no analytics company receives them. For each visit it stores the page, the referring site, the browser, the operating system, the type of device, and the country, region and city worked out from your IP address. The IP address itself isn't stored. There are no cookies: Umami tells visits apart by a salted hash, and the salt changes every month, so the same visitor gets a new identity each month. The counts are kept with no time limit. A browser that sends Do Not Track isn't counted, and blocking `stats.carlosroberto.dev` doesn't change anything else on the site.

If you pick light or dark with the switch in the header, your browser remembers that choice on your own computer.

## Homebrew

If you install Markraw with Homebrew, Homebrew's own [analytics](https://docs.brew.sh/Analytics) apply to the `brew` command, as for anything you install with it.

## Questions

Open an issue on [GitHub](https://github.com/carlosrberto/markraw/issues), or see [about.carlosroberto.dev](https://about.carlosroberto.dev) for other ways to reach the developer.
