# Kafel

A very small macOS menu bar app that splits each screen into 4 equal quarters.

Drag any window. Kafel draws the 4 quarters on the screen under the pointer and lights the one the
window will fill. Drop it, and the window fills that quarter. A 4K screen gives 4 HD quarters.

The menu bar icon has one on/off switch per attached screen: Kafel on or off for that screen.

No settings window, no keyboard shortcuts, no other layouts. For more, use
[Rectangle](https://github.com/rxhanson/Rectangle).

## Build

Needs macOS 14 or newer and Swift 6 (Xcode or the command line tools).

```sh
scripts/build-app.sh                       # writes ~/Library/Caches/kafel-dev/dist/Kafel.app
open ~/Library/Caches/kafel-dev/dist/Kafel.app
KAFEL_SWIFT=test scripts/build.sh          # unit tests
```

## Permission

Kafel moves other apps' windows through the macOS Accessibility API. On first launch macOS asks for
the permission. Turn Kafel on in System Settings > Privacy & Security > Accessibility.

Kafel makes no network connections and collects nothing.

## License

MIT. See `LICENSE`.
