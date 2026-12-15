# Installation

Markraw runs on macOS 13.3 (Ventura) or later. You can install it with Homebrew or download it yourself.

## Installing with Homebrew

[Homebrew](https://brew.sh) is a free tool that installs apps and keeps track of them from Terminal, the app in **Applications > Utilities** where you type commands. If you already use it, open Terminal and type:

```sh
brew install --cask carlosrberto/tap/markraw
```

Homebrew downloads Markraw and puts it in your **Applications** folder. The first time you open it, macOS asks whether you want to open an app downloaded from the internet: click **Open**. Markraw then updates itself, as described in [Updating Markraw](#updating-markraw), so you don't need to update it through Homebrew.

To remove it later, type `brew uninstall --cask markraw`. Adding `--zap` (`brew uninstall --cask --zap markraw`) also deletes your Markraw settings and favorites. If you installed the `markraw` command (see [Command line](command-line.md)), uninstall it in Markraw's Settings first.

If you don't have Homebrew, the download below needs nothing else.

## Downloading Markraw

1. Download the latest `Markraw-<version>.dmg` from the [GitHub Releases page](https://github.com/carlosrberto/markraw/releases/latest).
2. Double-click the file to open it, then drag **Markraw** onto the **Applications** folder shown next to it.
3. Eject the Markraw disk in Finder's sidebar. If you downloaded `Markraw-<version>.zip` instead, double-click it and drag **Markraw.app** into your **Applications** folder.
4. Open Markraw. The first time, macOS says it's an app downloaded from the internet and asks whether you want to open it: click **Open**.

Markraw is signed by its developer and checked by Apple for malware, so macOS opens it without further steps. Version 1.13.0 and earlier weren't signed: macOS blocks those the first time, and [macOS blocks the app](troubleshooting.md#macos-blocks-the-app) shows how to open them anyway.

Once you've opened Markraw, you can preview Markdown files in Finder with the Space bar ([QuickLook preview](quicklook.md)) and choose Markraw in Finder's **Open With** menu. To open files from Terminal, see [Command line](command-line.md).

If you'd rather build Markraw yourself, see [Building from source](building-from-source.md).

## Updating Markraw

Markraw checks for a new version once a day while it's open. When it finds one, it shows what's new and asks whether to install it: click **Install Update**, and Markraw downloads it, replaces itself and opens again. To check now, choose **Markraw > Check for Updates…**. To stop the daily check, turn off **Automatically check for updates** in [Settings > General](settings.md#general).

If the **Markraw** menu has no **Check for Updates…** item, your version can't update itself: install the new version with the steps above, once. From then on it updates itself.

## Upgrading from an earlier version

To see which version you have, choose **Markraw > About Markraw**.

To upgrade from version 1.13.0 or earlier, quit Markraw, then install the latest version as described above, replacing the copy in your **Applications** folder. These versions can't update themselves: you download the new one by hand this once. From then on, Markraw updates itself ([Updating Markraw](#updating-markraw)).

If you're upgrading from version 1.9.1 or earlier, a few more things change:

- **macOS 13.3 or later is required.** On macOS 13.0, 13.1 or 13.2, update macOS first, in **System Settings > General > Software Update**.
- **The app is about 8 MB larger.** It now includes what it needs to show diagrams and math, both in the app and in its Finder preview.
- **Your settings and favorites carry over** the first time you open the new version. If you chose a language in Settings, it may apply only from the second time you open Markraw.
- **Windows reopen at launch.** Markraw now reopens the windows, folders and tabs you had open when you quit. To turn this off, open **Markraw > Settings…**, then **General** and uncheck **Reopen windows and documents at launch**.
- **Finder may need to be told about Markraw again.** If double-clicking a Markdown file opens it in another app, or pressing Space in Finder shows plain text or an older look, follow the steps in [QuickLook preview doesn't work](troubleshooting.md#quicklook-preview-doesnt-work): choose Markraw with **Always Open With**, then restart QuickLook.
