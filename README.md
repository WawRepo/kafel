<p align="center"><img src="assets/logo.png" width="128" height="128" alt="Kafel logo: four tiles, one lit"></p>

# Kafel

A very small window splitter for macOS (a menu bar app) and Ubuntu (a GNOME Shell extension). It
splits each screen into 4 equal quarters, or into 2 halves: top and bottom, or left and right.

Drag any window. Kafel draws the parts of the screen under the pointer and lights the one the window
will fill. Drop it, and the window fills that part. A 4K screen gives 4 Full HD quarters.

The menu bar icon has one row per attached screen: a layout picker (4 quarters, 2 halves top and
bottom, or 2 halves left and right) and an on/off switch for Kafel on that screen. The menu stays open while you pick and flip.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/readme-menu-dark.png">
    <img src="docs/images/readme-menu-light.png" width="440" alt="Kafel's menu: a layout picker and an on/off switch for each screen, the Accessibility state, and Quit">
  </picture>
</p>

No settings window, no keyboard shortcuts, no other layouts. For more, use
[Rectangle](https://github.com/rxhanson/Rectangle).

*Kafel* is Polish for "tile".

## Install

1. Download `Kafel-<version>.dmg` from the [Releases](../../releases) page, open it, and drag Kafel
   to Applications.
2. Open Kafel. The release is not notarized by Apple, so macOS stops it the first time. Go to
   System Settings > Privacy & Security, find "Kafel was blocked", and click **Open Anyway**.
3. macOS asks for the Accessibility permission. Turn Kafel on in System Settings > Privacy &
   Security > Accessibility. Until then the menu bar icon is a warning sign.

**After an update** the release is a new copy that macOS does not know yet. The Accessibility list may
still show Kafel switched on, but that switch is for the old copy, and Kafel's menu shows "Allow Kafel
in Accessibility…". Select Kafel in the list, click **−** to remove it, quit and open Kafel again, and
turn it on when macOS asks.

To start Kafel at login, add it in System Settings > General > Login Items.

## Install on Ubuntu

Kafel for Ubuntu is a GNOME Shell extension. It does the same: drag a window, see the parts, drop it.
The top bar button (four tiles) has the same menu: a layout picker and an on/off switch per screen. It
needs no permission. Take the zip for your Ubuntu (`gnome-shell --version` shows your GNOME):

| Ubuntu    | GNOME | Zip                            |
| --------- | ----- | ------------------------------ |
| 26.04 LTS | 50    | `Kafel-gnome-<version>.zip`    |
| 24.04 LTS | 46    | `Kafel-gnome-<version>.zip`    |
| 22.04 LTS | 42    | `Kafel-gnome42-<version>.zip`  |

1. Download the zip from the [Releases](../../releases) page.
2. Install it: `gnome-extensions install --force Kafel-gnome-<version>.zip` (on Ubuntu 22.04:
   `Kafel-gnome42-<version>.zip`). With the wrong zip, the Extensions app says Kafel is incompatible
   with your GNOME.
3. Log out and log in again (GNOME loads a new extension only at login).
4. Turn it on: `gnome-extensions enable kafel@wawrepo`, or in the Extensions app.

GNOME and Ubuntu's Tiling Assistant also tile a window dropped at a screen edge. Kafel puts the window
back in its part right after them. If the two get in each other's way, turn Ubuntu Tiling Assistant
off in the Extensions app.

## Build from source

Needs macOS 14 or newer and Swift 6 (Xcode or the command line tools).

```sh
scripts/build-app.sh                       # writes ~/Library/Caches/kafel-dev/dist/Kafel.app
open ~/Library/Caches/kafel-dev/dist/Kafel.app
KAFEL_SWIFT=test scripts/build.sh          # unit tests
scripts/release.sh v1.0.0                  # the disk image, in ~/Library/Caches/kafel-dev/release/
```

Every push runs the tests and builds the app on GitHub (`.github/workflows/ci.yml`). A version tag
(`git tag v1.0.1 && git push origin v1.0.1`) builds the disk image and publishes it on the Releases
page (`.github/workflows/release.yml`).

The Ubuntu extension is in `gnome/`: plain JavaScript, nothing to build. `gnome/kafel@wawrepo/` is
for GNOME 46 and 50; `gnome/gnome42/` is the same extension in GNOME 42's older module style, and
shares the layout math (`tiles.js`) with it.

```sh
gnome/tests/run.sh                         # unit tests, both module styles (on Ubuntu)
gnome/pack.sh 1.4.0 dist 50                # the zip for GNOME 50
gnome/pack.sh 1.4.0 dist 42                # the zip for GNOME 42
gnome/selftest/run.sh user out dist/Kafel-gnome-1.4.0.zip   # self-test in a hidden GNOME Shell
```

The self-test starts its own headless GNOME Shell with 2 virtual screens, so it never touches your
desktop. It drags a test window to every part of all 3 layouts on both screens and clicks the menu.

`build-app.sh` builds for your Mac's CPU. The release is one universal app (Apple Silicon and
Intel); `KAFEL_ARCHS="arm64 x86_64"` does the same for any build. `build-app.sh` signs with your
first "Apple Development" certificate, so the Accessibility permission stays across rebuilds.
Without one it signs ad hoc, and each rebuild needs the permission again.

## How it works

- A global mouse monitor sees the button go down, the drag and the release in any app. It needs no
  permission and sees only the mouse, never the keyboard.
- The window server's window list tells Kafel when the window under the pointer moves with it.
- On release, the macOS Accessibility API moves and resizes that window to the lit part. Kafel
  leaves full-screen windows, dialogs and panels alone.
- Kafel splits each screen's usable area: below the menu bar and beside the Dock.

macOS 15 and newer can also tile a window dragged to a screen edge. If the two get in each other's
way, turn off "Drag windows to screen edges to tile" in System Settings > Desktop & Dock.

## Privacy

Kafel makes no network connections and collects nothing. It saves 2 settings: the screens you
switched off, and the screens you set to 2 halves (on Ubuntu, in GSettings under
`org.gnome.shell.extensions.kafel`). It never reads window titles or what is inside a window.

For troubleshooting, Kafel writes one debug line per window drag to the macOS log. macOS keeps these
lines only while someone watches the log live:

```sh
/usr/bin/log stream --level debug --predicate 'subsystem == "io.github.wawrepo.kafel"'
```

## License

MIT. See `LICENSE`.
