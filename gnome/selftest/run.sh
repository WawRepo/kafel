#!/bin/bash
# Runs Kafel's GNOME self-test in its own headless GNOME Shell, in the Ubuntu VM. It never touches the
# signed-in desktop: the test shell has its own D-Bus session, its own settings (dconf in a temporary
# folder), its own Wayland socket and 2 virtual screens (1920 x 1080 and 1280 x 800).
#
# Usage: run.sh <mode> <output folder> <extension zip>
#   mode: user (plain GNOME) or ubuntu (with Ubuntu's own extensions: the dock, Tiling Assistant, ...)
#   the zip from gnome/pack.sh: the test installs it as a person would, with gnome-extensions install
# Exit code: 0 when every check passed, 1 when one failed, 2 when the test did not finish.
set -u
here=$(cd "$(dirname "$0")" && pwd)
gnome=$(dirname "$here")
mode=${1:-user}
out=${2:-$HOME/.cache/kafel-test/out-$mode}
zip=${3:?usage: run.sh <mode> <output folder> <extension zip>}
# The session's variables, as GNOME's login sets them for each mode.
case "$mode" in
    user) desktop=GNOME; data_dirs=/usr/local/share/:/usr/share/ ;;
    ubuntu) desktop=ubuntu:GNOME; data_dirs=/usr/share/ubuntu:/usr/local/share/:/usr/share/:/var/lib/snapd/desktop ;;
    *) echo "run.sh: mode must be user or ubuntu" >&2; exit 2 ;;
esac

run=$HOME/.cache/kafel-test/run-$mode
rm -rf "$run" "$out"
mkdir -p "$run/config" "$run/data" "$run/cache" "$run/runtime" "$out"
chmod 700 "$run/runtime"
extensions=$run/data/gnome-shell/extensions
mkdir -p "$extensions"
env -i HOME="$HOME" PATH=/usr/bin:/bin XDG_DATA_HOME="$run/data" gnome-extensions install --force "$zip" || exit 2
cp -r "$here/kafel-selftest@wawrepo" "$extensions/"
cp "$here/testwin.js" "$run/"

# Ubuntu mode: leave out the 2 Ubuntu extensions that reach past this test shell. Desktop Icons
# (ding@...) stops every other copy of its program, also the one of the signed-in desktop; the snap
# prompt client (snapd-prompting@...) would register with snapd for the whole computer. Their ids
# come from the mode file.
skip=$(python3 -c 'import json, sys
mode = json.load(open(sys.argv[1]))
print(json.dumps([u for u in mode.get("enabledExtensions", []) if u.split("@")[0] in ("ding", "snapd-prompting")]))
' /usr/share/gnome-shell/modes/ubuntu.json 2>/dev/null || echo '[]')

env -i HOME="$HOME" USER="$USER" LOGNAME="$USER" LANG=C.UTF-8 PATH=/usr/local/bin:/usr/bin:/bin \
    XDG_CURRENT_DESKTOP="$desktop" XDG_SESSION_TYPE=wayland XDG_DATA_DIRS="$data_dirs" \
    XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" \
    XDG_RUNTIME_DIR="$run/runtime" KAFEL_OUT="$out" KAFEL_MODE="$mode" KAFEL_DEBUG="${KAFEL_DEBUG:-}" KAFEL_SKIP="$skip" KAFEL_TESTWIN="$run/testwin.js" \
    timeout 420 dbus-run-session -- bash -c '
        gsettings set org.gnome.shell enabled-extensions "[\"kafel@wawrepo\", \"kafel-selftest@wawrepo\"]"
        gsettings set org.gnome.shell disable-user-extensions false
        gsettings set org.gnome.shell welcome-dialog-last-shown-version "999999"
        gsettings set org.gnome.desktop.session idle-delay 0
        gsettings set org.gnome.shell disabled-extensions "$KAFEL_SKIP"
        # The virtual mouse starts at 0,0: with hot corners on, it would open the overview.
        gsettings set org.gnome.desktop.interface enable-hot-corners false
        gnome-shell --headless --wayland --no-x11 --wayland-display kafel-test --mode="$KAFEL_MODE" \
            --virtual-monitor 1920x1080 --virtual-monitor 1280x800 > "$KAFEL_OUT/shell.log" 2>&1 &
        shell=$!
        for _ in $(seq 1 700); do
            [ -e "$KAFEL_OUT/done" ] && break
            kill -0 $shell 2>/dev/null || break
            sleep 0.5
        done
        kill $shell 2>/dev/null
        wait $shell 2>/dev/null
        true' > "$out/session.log" 2>&1

cat "$out/selftest.txt" 2>/dev/null
# Errors from Kafel count as failures: a load error, or a stack line in one of Kafel's files.
errors=$(grep -E "kafel@wawrepo/|Extension kafel@" "$out/shell.log" | grep -v "selftest: " || true)
if [ -n "$errors" ]; then
    echo "selftest: FAIL GNOME Shell logged errors:"
    echo "$errors" | head -40
fi
if [ ! -e "$out/done" ]; then
    echo "selftest: FAIL the self-test did not finish (see $out/shell.log)"
    tail -30 "$out/shell.log"
    exit 2
fi
fails=$(grep -c "^selftest: FAIL" "$out/selftest.txt")
[ "$fails" -eq 0 ] && [ -z "$errors" ] && { echo "selftest: all passed ($mode)"; exit 0; }
exit 1
