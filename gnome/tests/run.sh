#!/bin/bash
# Runs the unit tests of the layout math twice: on the ES module (GNOME 45+) and on the tiles.js that
# gnome/pack.sh writes into the GNOME 42 zip (the old module style). Needs gjs, zip, unzip and
# glib-compile-schemas. Exit code 1 when a test fails.
set -eu
gnome="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
gjs -m "$gnome/tests/tiles-test.js"
bash "$gnome/pack.sh" 0.0.0 "$tmp/zip" 42 > /dev/null
mkdir "$tmp/gnome42"
unzip -q -d "$tmp/gnome42" "$tmp/zip/Kafel-gnome42-0.0.0.zip" tiles.js
gjs -m "$gnome/tests/tiles-test.js" "$tmp/gnome42/tiles.js"
