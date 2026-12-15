# Building from source

This page is for people who want to build Markraw themselves. You'll need a Mac with Xcode and a few command line tools.

## Prerequisites

- macOS 13.3 (Ventura) or later
- Xcode 15 or later, from the [Mac App Store](https://apps.apple.com/app/xcode/id497799835)
- [Homebrew](https://brew.sh), which `make setup` uses to install two tools: xcodegen, which creates the Xcode project from `project.yml`, and create-dmg, which makes the disk image. If you don't have Homebrew, this installs it:
  ```bash
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  ```

## Clone and build

The project's `Makefile` runs the usual steps for you (`make help` lists them all):

```bash
# Get the code
git clone https://github.com/carlosrberto/markraw.git
cd markraw

# First time only: installs xcodegen and create-dmg, sets up the git hooks and creates the Xcode project
make setup

# Build and open the app, with its log in the terminal
make run

# ...or open the project in Xcode
make open
```

In Xcode, choose the **Markraw** scheme (at the top of the window, next to the Run button) and press `Cmd + R` to build and run.

## Build via command line

To build without opening Xcode:

```bash
make build          # Debug build
make build-release  # Release build for both Apple silicon and Intel Macs
make run            # Build and open the app from the terminal
make test           # Check the docs, then run the unit tests
make generate       # Create the Xcode project again after editing project.yml
```

`make help` lists the other targets: version numbers, packaging, the icon, QuickLook and more.

## Installing the built app

To build a release copy and put it in `/Applications`:

```bash
make install
```

A copy you build this way is signed for your own Mac only, not by a registered developer. If you copy it to another Mac, macOS blocks it the first time; [macOS blocks the app](troubleshooting.md#macos-blocks-the-app) shows how to open it. It also doesn't update itself: it has no **Check for Updates…**, so the official release never replaces your build. To get a newer version, build it again.

`make dist` and `make dmg` build the `.zip` and the disk image that a release ships. They stop unless an Apple Developer ID certificate and notarization (Apple's malware check) are set up on your Mac, as described under [Signing and notarization](https://github.com/carlosrberto/markraw/blob/main/CONTRIBUTING.md#signing-and-notarization).

## Regenerating the screenshots

The pictures in [`docs/screenshots/`](../screenshots/) are taken from the app itself:

```bash
make screenshots
```

This needs Xcode 16 or later (for `xcresulttool export attachments`). It runs the `MarkrawScreenshots` UI tests, one per screenshot, on the documents in [`samples/`](../../samples/), and copies the pictures into `docs/screenshots/`. It takes about three minutes. Don't use the Mac while it runs, because the tests control real windows.

- Your own copy of Markraw isn't affected. The tests run a separate build (bundle id `com.carlosroberto.markraw.screenshots`) with its own temporary settings and no session restore, and nothing stays registered with Finder or QuickLook afterwards. If a run is stopped partway, `make screenshots-clean` unregisters that build.
- UI tests need macOS Automation Mode. If your Mac asks for authentication to turn it on, the first run asks for Touch ID or your password. Approve it while the Mac is unlocked and nothing else is asking for authentication; otherwise the request is cancelled and the run fails with *"Authentication canceled. System authentication is running."* To allow it without being asked, you can run `sudo automationmodetool enable-automationmode-without-authentication`; whether to do so is up to you.
- Screenshots are taken at the display's scale: 2560 × 1600 pixels on a Retina display, 1280 × 800 on a standard one.
- From one run to the next, the screenshots look the same but aren't identical byte for byte: the window's rounded corners, its edge and the translucent title bar show whatever is behind the window, and the smoothing of the editor's text can differ slightly.
- To add a screenshot, add a test to `MarkrawScreenshots/ScreenshotTests.swift` and its name to `SHOTS` in `scripts/screenshots.sh`. The run fails if a listed screenshot is missing.
