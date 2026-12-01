# Kafel — product requirements

Kafel (Polish for "tile") splits each screen into 4 equal quarters, or into 2 halves (top and
bottom). Drag a window, see the parts, drop it, and the window fills the part under the pointer. A 4K
screen gives 4 HD quarters.

Rectangle (free, MIT) and Rectangle Pro (paid) do this and much more. Kafel does only this.

## Users

The author, on a laptop with a 4K screen attached. Then anyone who wants a tiny, free window splitter.

## Version 1

### Split

- Each screen has one of 2 layouts. The person picks it per screen in the menu.
  - **4 quarters** (the default): top left, top right, bottom left, bottom right.
  - **2 halves**, one above the other: top and bottom, each the full width of the screen. (The
    author's wish, 2026-12-01.)
- Kafel splits the screen's **usable area**: below the menu bar and beside the Dock. Windows never
  hide under the menu bar or the Dock. (The author's choice, 2026-11-29.)
  - A 4K screen at 1x (3840 × 2160) with a 30 pt menu bar gives quarters of 1920 × 1065 pixels.
  - A 4K screen at "looks like 1920 × 1080" (2x, Retina) gives quarters of 960 × 527 points, which is
    1920 × 1054 pixels.
- When a side has an odd length, the right column and the top row get the extra point. The parts
  always cover the area with no gap and no overlap. The top half is as high as a top quarter.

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
- Next to each switch, a small picker with 2 icons sets that screen's layout: 4 quarters or 2 halves.
  It keeps the menu open too. It is per screen because the switch is per screen, and screens differ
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

### Not in version 1

- No settings window, no keyboard shortcuts, no other layouts (left and right halves, thirds, custom
  grids).
- No launch at login (the person adds Kafel in System Settings > General > Login Items by hand).
- No Dock icon and no app window.

## Known overlap

macOS 15 and newer can tile a window dragged to a screen edge ("Drag windows to screen edges to tile",
System Settings > Desktop & Dock > Windows). Both act on the same drop. Kafel snaps again after macOS,
so Kafel wins, also over the 1 pt gap of a macOS tile; if the two fight, turn the macOS setting off.

## Platform

- macOS 14 or newer, Apple Silicon and Intel: the release is one universal app. Native Swift and
  AppKit.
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
