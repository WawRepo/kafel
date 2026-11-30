#!/bin/zsh
# Builds Kafel.app into ~/Library/Caches/kafel-dev/dist/ (release; pass --debug for a debug build).
# Start it with: open ~/Library/Caches/kafel-dev/dist/Kafel.app
# KAFEL_VERSION sets the version (default 1.0.0). KAFEL_RELEASE=1 leaves the self-tests out. KAFEL_SIGN_IDENTITY picks the signing certificate;
# "-" signs ad hoc. KAFEL_DIST changes the output folder.
set -eu
root="${0:A:h:h}"
config=release
[[ "${1:-}" == "--debug" ]] && config=debug
scratch="${KAFEL_SCRATCH:-$HOME/Library/Caches/kafel-dev/build/${root:t}}"
dist="${KAFEL_DIST:-$HOME/Library/Caches/kafel-dev/dist}"
app="$dist/Kafel.app"

# Development builds carry the self-tests (KAFEL_SELFTEST=...); release builds (KAFEL_RELEASE=1,
# set by scripts/release.sh) leave them out.
selftests=(-Xswiftc -DKAFEL_SELFTESTS)
[[ "${KAFEL_RELEASE:-}" == 1 ]] && selftests=()
"$root/scripts/build.sh" -c "$config" --product Kafel "${selftests[@]}"

rm -rf "$app"   # only ever our own build output
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$scratch/$config/Kafel" "$app/Contents/MacOS/Kafel"
# The icon comes from scripts/make-icon.swift (run it again after changing the logo).
cp "$root/assets/AppIcon.icns" "$app/Contents/Resources/AppIcon.icns"

version="${KAFEL_VERSION:-1.0.0}"
build_number=$(git -C "$root" rev-list --count HEAD 2>/dev/null || echo 1)
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>io.github.wawrepo.kafel</string>
  <key>CFBundleName</key><string>Kafel</string>
  <key>CFBundleDisplayName</key><string>Kafel</string>
  <key>CFBundleExecutable</key><string>Kafel</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$build_number</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
  <key>LSUIElement</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# By default, sign with the local development certificate if there is one, else ad hoc. The
# Accessibility permission belongs to the signature: with a certificate it stays across rebuilds,
# with an ad hoc signature every rebuild needs a new grant.
identity="${KAFEL_SIGN_IDENTITY:-$(security find-identity -p codesigning -v 2>/dev/null | awk -F'"' '/Apple Development/ {print $2; exit}')}"
identity="${identity:--}"
timestamp=--timestamp=none
[[ "$identity" == "Developer ID Application"* ]] && timestamp=--timestamp
if ! output=$(codesign --force --options runtime --sign "$identity" "$timestamp" "$app" 2>&1); then
  print -r -- "$output" >&2
  exit 1
fi
signed="ad hoc"
[[ "$identity" != "-" ]] && signed="certificate"
echo "Built $app ($config, version $version, build $build_number, signed: $signed)"
