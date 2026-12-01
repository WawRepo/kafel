#!/bin/bash
# Packs Kafel for GNOME as an extension zip: only the files GNOME Shell loads, and the compiled
# settings schema. No tests and no self-test.
#
# Usage: gnome/pack.sh <version> <output folder>
#   writes <output folder>/Kafel-gnome-<version>.zip and its .sha256
# Install the zip: gnome-extensions install --force Kafel-gnome-<version>.zip
# Needs: bash, zip, sha256sum, glib-compile-schemas (Ubuntu: zip, libglib2.0-bin).
set -eu
export TZ=UTC
version=${1:?usage: pack.sh <version> <output folder>}
version=${version#v}
out=${2:?usage: pack.sh <version> <output folder>}
src="$(cd "$(dirname "$0")" && pwd)/kafel@wawrepo"
files=(metadata.json extension.js drag.js menu.js overlay.js screens.js tiles.js stylesheet.css
       icons/kafel-symbolic.svg icons/kafel-quarters-symbolic.svg icons/kafel-halves-symbolic.svg
       schemas/org.gnome.shell.extensions.kafel.gschema.xml)

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
for f in "${files[@]}"; do
    mkdir -p "$stage/$(dirname "$f")"
    cp "$src/$f" "$stage/$f"
done
sed -i "s/\"version-name\": \"[^\"]*\"/\"version-name\": \"$version\"/" "$stage/metadata.json"
grep -q "\"version-name\": \"$version\"" "$stage/metadata.json" || { echo "pack.sh: no version-name in metadata.json" >&2; exit 1; }
glib-compile-schemas "$stage/schemas"

# The same files in the same order with the same times give the same zip.
mkdir -p "$out"
zip_path="$(cd "$out" && pwd)/Kafel-gnome-$version.zip"
rm -f "$zip_path"
find "$stage" -exec touch -h -d '2026-01-01 00:00:00 UTC' {} +
(cd "$stage" && find . -type f | LC_ALL=C sort | sed 's|^\./||' | zip -X -D -q "$zip_path" -@)
(cd "$(dirname "$zip_path")" && sha256sum "$(basename "$zip_path")" > "$(basename "$zip_path").sha256")
echo "Packed $zip_path ($(unzip -Z1 "$zip_path" | wc -l) files)"
