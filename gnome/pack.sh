#!/bin/bash
# Packs Kafel for GNOME as an extension zip: only the files GNOME Shell loads, and the compiled
# settings schema. No tests and no self-test.
#
# Usage: gnome/pack.sh <version> <output folder> [50|42]
#   50 (default): GNOME 45 and newer (ES modules), from kafel@wawrepo/ -> Kafel-gnome-<version>.zip
#   42: GNOME 42 (Ubuntu 22.04), from gnome42/ with the shared tiles.js, icons and schema
#       -> Kafel-gnome42-<version>.zip
#   writes the zip and its .sha256 into <output folder>
# Install the zip: gnome-extensions install --force <zip>
# Needs: bash, sed, zip, unzip, sha256sum, glib-compile-schemas (Ubuntu: zip, unzip, libglib2.0-bin).
set -eu
export TZ=UTC
usage='usage: pack.sh <version> <output folder> [50|42]'
version=${1:?$usage}
version=${version#v}
out=${2:?$usage}
target=${3:-50}
gnome="$(cd "$(dirname "$0")" && pwd)"
main="$gnome/kafel@wawrepo"
shared=(icons/kafel-symbolic.svg icons/kafel-quarters-symbolic.svg icons/kafel-halves-symbolic.svg icons/kafel-columns-symbolic.svg
        schemas/org.gnome.shell.extensions.kafel.gschema.xml)
own=(metadata.json extension.js drag.js menu.js overlay.js screens.js stylesheet.css)
case "$target" in
    50) src="$main"; name=Kafel-gnome ;;
    42) src="$gnome/gnome42"; name=Kafel-gnome42 ;;
    *) echo "$usage" >&2; exit 2 ;;
esac

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
copy() { mkdir -p "$stage/$(dirname "$2")"; cp "$1/$2" "$stage/$2"; }
for f in "${own[@]}"; do copy "$src" "$f"; done
for f in "${shared[@]}"; do copy "$main" "$f"; done
if [ "$target" = 42 ]; then
    # GNOME 42 loads the old module style: a module's top-level var, function and class names are what
    # it gives other files. tiles.js has no imports, so its exports are the only thing to change.
    sed -E -e 's/^export (const|let) /var /' -e 's/^export function /function /' \
        -e 's/^export class ([A-Za-z_][A-Za-z0-9_]*)/var \1 = class \1/' "$main/tiles.js" > "$stage/tiles.js"
    if grep -nE '^\s*(export|import) ' "$stage/tiles.js" >&2; then
        echo "pack.sh: tiles.js still has an export or import line (above) for GNOME 42" >&2; exit 1
    fi
else
    copy "$main" tiles.js
fi
sed -i "s/\"version-name\": \"[^\"]*\"/\"version-name\": \"$version\"/" "$stage/metadata.json"
grep -q "\"version-name\": \"$version\"" "$stage/metadata.json" || { echo "pack.sh: no version-name in metadata.json" >&2; exit 1; }
glib-compile-schemas "$stage/schemas"

# The same files in the same order with the same times give the same zip.
mkdir -p "$out"
zip_path="$(cd "$out" && pwd)/$name-$version.zip"
rm -f "$zip_path"
find "$stage" -exec touch -h -d '2026-01-01 00:00:00 UTC' {} +
(cd "$stage" && find . -type f | LC_ALL=C sort | sed 's|^\./||' | zip -X -D -q "$zip_path" -@)
(cd "$(dirname "$zip_path")" && sha256sum "$(basename "$zip_path")" > "$(basename "$zip_path").sha256")
echo "Packed $zip_path ($(unzip -Z1 "$zip_path" | wc -l) files)"
