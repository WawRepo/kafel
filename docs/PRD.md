# Kafel — product requirements

Kafel (Polish for "tile") splits each screen into 4 equal quarters, or into 2 halves (top and
bottom, or left and right). Drag a window, see the parts, drop it, and the window fills the part under the pointer. A 4K
screen gives 4 HD quarters.

Rectangle (free, MIT) and Rectangle Pro (paid) do this and much more. Kafel does only this.

## Users

The author, on a laptop with a 4K screen attached. Then anyone who wants a tiny, free window splitter.

## Version 1

### Split

- Each screen has one of 3 layouts. The person picks it per screen in the menu.
  - **4 quarters** (the default): top left, top right, bottom left, bottom right.
  - **2 halves**, one above the other: top and bottom, each the full width of the screen. (The
    author's wish, 2026-12-01.)
  - **2 halves side by side**: left and right, each the full height of the screen. (The author's
    wish, 2026-12-03: "add also vertical split".)
- Kafel splits the screen's **usable area**: below the menu bar and beside the Dock. Windows never
  hide under the menu bar or the Dock. (The author's choice, 2026-11-29.)
  - A 4K screen at 1x (3840 × 2160) with a 30 pt menu bar gives quarters of 1920 × 1065 pixels.
  - A 4K screen at "looks like 1920 × 1080" (2x, Retina) gives quarters of 960 × 527 points, which is
    1920 × 1054 pixels.
- When a side has an odd length, the right column and the top row get the extra point. The parts
  always cover the area with no gap and no overlap. The top half is as high as a top quarter, and the
left half is as wide as a left quarter.

### Drag and drop

- Kafel watches the mouse. When the person presses on a window and the window moves with the pointer,
  it is a window drag. Selecting text, dragging a file and resizing a window are not.
- While a window drag lasts, Kafel draws the parts of the screen under the pointer (its layout) and
  lights the part the window will fill. The lit part shows its size in pixels. When the pointer goes
  to another screen, the drawing goes with it.
- On drop, Kafel moves and resizes the window to fill the lit part. If the app or macOS moves the
  window away right after, Kafel snaps it back once.
- Kafel works on standard app windows. It leaves full-screen windows, minimized windows, dialogs,
  panels and its own windows alone.
- An app can refuse a size (a minimum size, or a terminal that sizes in whole characters). Then the
  window is as close as the app allows.

### Menu bar

- A menu bar icon (four tiles). Its menu has one Apple-style on/off switch per attached screen, named
  by the screen and its pixels, for example "4K Display  3840 × 2160". On by default.
- A click on a switch (or its row) flips it and the menu stays open, so the person can flip several.
  A click outside the menu closes it. (The author's wish, 2026-11-30.)
- Next to each switch, a small picker with 3 icons sets that screen's layout: 4 quarters, 2 halves
  (top and bottom) or 2 halves side by side (left and right). The 2-halves icon of 2026-12-01 keeps
  its place and meaning. It keeps the menu open too. It is per screen because the switch is per screen, and screens differ
  in size. While a screen is off, its picker is dimmed. (The author's wish, 2026-12-01: "close to
  toggle".)
- When a screen is off, Kafel draws nothing there and snaps nothing there.
- Kafel remembers each screen's switch and layout by the display's UUID, across restarts and when the
  screen is plugged in again.
- The menu also shows whether Kafel has the Accessibility permission, and has Quit.

### Accessibility permission

- Moving other apps' windows needs macOS's Accessibility permission. Only the person can grant it.
- On first launch macOS asks. Until the permission is on, the menu bar icon is a warning sign and the
  menu has "Allow Kafel in Accessibility…", which opens the right page in System Settings.
- The release is signed ad hoc, so macOS ties the permission to that exact copy. After an update the
  person grants it again: the old entry stays in the list, switched on, so they remove it first
  (README, "Install"). Kafel notices the new permission within 2 seconds, without a restart.

### Not in version 1

- No settings window, no keyboard shortcuts, no other layouts (thirds, custom grids).
- No launch at login (the person adds Kafel in System Settings > General > Login Items by hand).
- No Dock icon and no app window.

## Ubuntu (GNOME)

The owner's wish, 2026-12-01: "you make kafet for ubuntu?". The same app for Ubuntu, with the same
rules as above. What differs:

- **A GNOME Shell extension, not an app.** Ubuntu's desktop is GNOME on Wayland. There, an app cannot
  see or move other apps' windows; only GNOME Shell can. So Kafel for Ubuntu is a GNOME Shell
  extension: JavaScript that GNOME Shell runs. No Accessibility permission is needed.
- **The top bar button** (four tiles) takes the place of the menu bar icon. Its menu has the same rows:
  the screen's name and pixels, the layout picker and the on/off switch. There is no Quit: turn Kafel
  off in the Extensions app.
- **Drag:** GNOME Shell reports each window move made with the mouse. A press that does not move the
  window is not a drag. Moves with the keyboard are left alone.
- **Usable area:** below the top bar and beside the dock, as GNOME gives it.
- **Settings:** GNOME's settings store (GSettings, `org.gnome.shell.extensions.kafel`): the screens
  that are off and the screens set to one of the 2-halves layouts. Kafel names a screen by its maker, model and serial
  number, so the settings follow the screen to another port.
- **Platform:** GNOME Shell 50 (Ubuntu 26.04 LTS), GNOME Shell 46 (Ubuntu 24.04 LTS, the same zip; the owner's PC),
  and GNOME Shell 42 (Ubuntu 22.04 LTS; the owner's answer "A" on 2026-12-01). GNOME
  45 changed how extensions load, so
  GNOME 42 gets its own copy of the extension (`gnome/gnome42/`) with the same behaviour; the layout
  math (`tiles.js`) is shared. On 22.04 Kafel works in the Wayland and the X11 session. Other GNOME
  versions get support only after a test on them.
- **Download:** `Kafel-gnome-<version>.zip` (GNOME 46 and 50) and `Kafel-gnome42-<version>.zip` (GNOME 42) on
  the Releases page, installed with `gnome-extensions install`. extensions.gnome.org only on the
  owner's word.

## Known overlap

macOS 15 and newer can tile a window dragged to a screen edge ("Drag windows to screen edges to tile",
System Settings > Desktop & Dock > Windows). Both act on the same drop. Kafel snaps again after macOS,
so Kafel wins, also over the 1 pt gap of a macOS tile; if the two fight, turn the macOS setting off.

GNOME also tiles a window dropped at a screen edge (a half at the left or right edge, the whole screen
at the top edge), and Ubuntu's Tiling Assistant does the same and more. Kafel looks again after the
drop and puts the window back in its part, so Kafel wins. If the two fight, turn Tiling Assistant off
in the Extensions app.

## Platform

- macOS 14 or newer, Apple Silicon and Intel: the release is one universal app. Native Swift and
  AppKit.
- Ubuntu 26.04 LTS (GNOME Shell 50), 24.04 LTS (GNOME Shell 46) and 22.04 LTS (GNOME Shell 42): a
  GNOME Shell extension in JavaScript (see "Ubuntu (GNOME)").
- No network, no telemetry, no account.
- License MIT. Public on GitHub, with a disk image on the Releases page. The release is signed ad hoc
  (not notarized); `scripts/release.sh` can sign and notarize with a Developer ID certificate.

## Milestones

1. **Setup and plan:** this PRD, the rules for working on the repo, the Swift package, build scripts.
2. **Version 1:** quarter math with unit tests, drag detection, the overlay, snap on drop, the menu bar
   switches, the app bundle, self-tests.
3. **Daily use test:** grant Accessibility, test on the 4K screen and the laptop screen. Fix what
   comes up.
4. **Public release:** GitHub repo, MIT license, logo and app icon, a disk image.
5. **Ubuntu:** the GNOME Shell extension, its unit tests and self-test in the Ubuntu test computer,
   the zip on the Releases page.
