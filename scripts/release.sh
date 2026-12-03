#!/bin/zsh
# Builds the installable disk image: Kafel-<version>.dmg (the app and a link to Applications) and
# Kafel-<version>.dmg.sha256, in ~/Library/Caches/kafel-dev/release/.
# Usage: scripts/release.sh [version]    e.g. scripts/release.sh v1.0.0
# Without a version it uses the newest v* git tag, else 1.4.0. The app has no self-tests and is
# signed ad hoc unless KAFEL_SIGN_IDENTITY names a certificate.
# For a release with no macOS warning, set KAFEL_SIGN_IDENTITY to a "Developer ID Application"
# certificate and KAFEL_NOTARY_PROFILE to a profile made with `xcrun notarytool store-credentials`.
# The script then sends the disk image to Apple's notary service and attaches Apple's answer to it.
set -eu
root="${0:A:h:h}"
tag="${1:-$(git -C "$root" describe --tags --match 'v[0-9]*' --abbrev=0 2>/dev/null || echo 1.4.0)}"
version="${tag#v}"
if [[ ! "$version" =~ '^[0-9]+\.[0-9]+\.[0-9]+([.-][0-9A-Za-z.-]+)?$' ]]; then
  echo "release.sh: \"$tag\" is not a version like v1.0.0" >&2
  exit 1
fi
dist="$HOME/Library/Caches/kafel-dev/release"   # apart from the everyday build in dist/
dmg="$dist/Kafel-$version.dmg"
stage="$dist/dmg-stage"
identity="${KAFEL_SIGN_IDENTITY:--}"
notary="${KAFEL_NOTARY_PROFILE:-}"
if [[ -n "$notary" && "$identity" != "Developer ID Application"* ]]; then
  echo 'release.sh: KAFEL_NOTARY_PROFILE needs KAFEL_SIGN_IDENTITY="Developer ID Application: ..."' >&2
  exit 1
fi

KAFEL_RELEASE=1 KAFEL_DIST="$dist" KAFEL_VERSION="$version" KAFEL_SIGN_IDENTITY="$identity" "$root/scripts/build-app.sh"
codesign --verify --strict "$dist/Kafel.app"

rm -rf "$stage" "$dmg" "$dmg.sha256"   # only ever our own build output
mkdir -p "$stage"
ditto "$dist/Kafel.app" "$stage/Kafel.app"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -volname "Kafel $version" -srcfolder "$stage" -format UDZO "$dmg"
rm -rf "$stage"
if [[ -n "$notary" ]]; then
  codesign --force --sign "$identity" --timestamp "$dmg"
  # Apple gives a refused image no ticket, so stapling fails and the script stops with no checksum.
  xcrun notarytool submit "$dmg" --keychain-profile "$notary" --wait
  xcrun stapler staple "$dmg"
  spctl --assess --type open --context context:primary-signature --verbose "$dmg"
  spctl --assess --type execute --verbose "$dist/Kafel.app"
fi
(cd "$dist" && shasum -a 256 "${dmg:t}" > "${dmg:t}.sha256")
echo "Built $dmg"
cat "$dmg.sha256"
