#!/bin/bash
# Runs Kafel's GNOME self-test in its own headless GNOME Shell, in the Ubuntu VM. It never touches the
# signed-in desktop: the test shell has its own D-Bus session, its own settings (dconf in a temporary
# folder), its own Wayland socket and 2 virtual screens (1920 x 1080 and 1280 x 800).
#
# GNOME 50 runs in the VM itself. GNOME 42 and 46 run in roots of Ubuntu 22.04 and 24.04
# (gnome/selftest/ubuntu-root.sh), started by scripts/gnome.sh selftest42 or selftest46 through bwrap:
# own process list, no network. This script picks the self-test extension for the GNOME Shell it finds.
#
# Usage: run.sh <mode> <output folder> <extension zip>
#   mode: user (plain GNOME), ubuntu (with Ubuntu's own extensions: the dock, Tiling Assistant, ...) or,
#         GNOME 48 and older, ubuntu-x11 (Ubuntu's session on an X server with 1 screen, Xvfb)
#   the zip from gnome/pack.sh: the test installs it as a person would, with gnome-extensions install
# Exit code: 0 when every check passed, 1 when one failed, 2 when the test did not finish.
set -u
here=$(cd "$(dirname "$0")" && pwd)
mode=${1:-user}
out=${2:-$HOME/.cache/kafel-test/out-$mode}
zip=${3:?usage: run.sh <mode> <output folder> <extension zip>}
shell_major=$(gnome-shell --version | grep -oE '[0-9]+' | head -1)
if [ "$shell_major" -lt 45 ]; then selftest=$here/gnome42/kafel-selftest@wawrepo; else selftest=$here/kafel-selftest@wawrepo; fi
# The session's variables, as GNOME's login sets them for each mode.
session=wayland
case "$mode" in
    user) desktop=GNOME; shell_mode=user; data_dirs=/usr/local/share/:/usr/share/ ;;
    ubuntu) desktop=ubuntu:GNOME; shell_mode=ubuntu; data_dirs=/usr/share/ubuntu:/usr/local/share/:/usr/share/:/var/lib/snapd/desktop ;;
    ubuntu-x11) desktop=ubuntu:GNOME; shell_mode=ubuntu; session=x11
                data_dirs=/usr/share/ubuntu:/usr/local/share/:/usr/share/:/var/lib/snapd/desktop
                [ "$shell_major" -lt 49 ] || { echo "run.sh: GNOME $shell_major has no X11 session" >&2; exit 2; } ;;
    *) echo "run.sh: mode must be user, ubuntu or ubuntu-x11" >&2; exit 2 ;;
esac

run=$HOME/.cache/kafel-test/run-$mode
rm -rf "$run" "$out"
mkdir -p "$run/config" "$run/data" "$run/cache" "$run/runtime" "$out"
chmod 700 "$run/runtime"
extensions=$run/data/gnome-shell/extensions
mkdir -p "$extensions"
# GNOME 42's gnome-extensions unpacks the zip in the cache folder first: the test's own one.
env -i HOME="$HOME" LANG=C.UTF-8 PATH=/usr/bin:/bin XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" \
    gnome-extensions install --force "$zip" || exit 2
cp -r "$selftest" "$extensions/"
cp "$here/testwin.js" "$run/"

# Ubuntu mode: leave out the 2 Ubuntu extensions that reach past this test shell. Desktop Icons
# (ding@...) stops every other copy of its program, also the one of the signed-in desktop; the snap
# prompt client (snapd-prompting@...) would register with snapd for the whole computer. Their ids
# come from the mode file.
# In a root of an older Ubuntu (gnome/selftest/ubuntu-root.sh): the root is read-only, so the test's
# message bus cannot ask the VM's AppArmor for its rules. The bus is the test's own, so it runs
# without them.
bus=()
if [ -f /etc/kafel-test-root ]; then
    cat > "$run/session.conf" <<'CONF'
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <include>/usr/share/dbus-1/session.conf</include>
  <apparmor mode="disabled"/>
</busconfig>
CONF
    bus=(--config-file="$run/session.conf")
    # GNOME Shell also needs a system bus. The test gets an empty one of its own: no service of the VM
    # (login, power, network) is reachable from the test shell.
    cat > "$run/system.conf" <<CONF
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>system</type>
  <listen>unix:path=$run/runtime/system_bus_socket</listen>
  <auth>EXTERNAL</auth>
  <apparmor mode="disabled"/>
  <policy context="default">
    <allow user="*"/>
    <allow own="*"/>
    <allow send_destination="*"/>
    <allow receive_sender="*"/>
  </policy>
</busconfig>
CONF
    system_bus=$run/system.conf
fi

skip="[$(grep -oE '"(ding|snapd-prompting)@[^"]+"' /usr/share/gnome-shell/modes/ubuntu.json 2>/dev/null | sort -u | paste -sd, -)]"

env -i HOME="$HOME" USER="$USER" LOGNAME="$USER" LANG=C.UTF-8 PATH=/usr/local/bin:/usr/bin:/bin \
    XDG_CURRENT_DESKTOP="$desktop" XDG_SESSION_TYPE="$session" XDG_DATA_DIRS="$data_dirs" \
    XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" XDG_CACHE_HOME="$run/cache" \
    XDG_RUNTIME_DIR="$run/runtime" KAFEL_OUT="$out" KAFEL_MODE="$mode" KAFEL_SHELL_MODE="$shell_mode" \
    KAFEL_SESSION="$session" KAFEL_DEBUG="${KAFEL_DEBUG:-}" KAFEL_SKIP="$skip" KAFEL_SYSTEM_BUS="${system_bus:-}" KAFEL_TESTWIN="$run/testwin.js" \
    timeout 420 dbus-run-session "${bus[@]}" -- bash -c '
        if [ -n "$KAFEL_SYSTEM_BUS" ]; then
            dbus-daemon --config-file="$KAFEL_SYSTEM_BUS" --fork --print-pid > "$XDG_RUNTIME_DIR/system-bus.pid"
            export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/system_bus_socket"
        fi
        gsettings set org.gnome.shell enabled-extensions "[\"kafel@wawrepo\", \"kafel-selftest@wawrepo\"]"
        gsettings set org.gnome.shell disable-user-extensions false
        gsettings set org.gnome.shell welcome-dialog-last-shown-version "999999"
        gsettings set org.gnome.desktop.session idle-delay 0
        gsettings set org.gnome.shell disabled-extensions "$KAFEL_SKIP"
        # The virtual mouse starts at 0,0: with hot corners on, it would open the overview.
        gsettings set org.gnome.desktop.interface enable-hot-corners false
        if [ "$KAFEL_SESSION" = x11 ]; then
            # An X server with one 1920 x 1080 screen, only in this test (bwrap gives it its own /tmp
            # and network). GNOME Shell runs on it as the X11 window manager.
            Xvfb :42 -screen 0 1920x1080x24 -nolisten tcp > "$KAFEL_OUT/xvfb.log" 2>&1 &
            xvfb=$!
            for _ in $(seq 1 50); do [ -e /tmp/.X11-unix/X42 ] && break; sleep 0.1; done
            export DISPLAY=:42
            gnome-shell --x11 --mode="$KAFEL_SHELL_MODE" > "$KAFEL_OUT/shell.log" 2>&1 &
        else
            gnome-shell --headless --wayland --no-x11 --wayland-display kafel-test --mode="$KAFEL_SHELL_MODE" \
                --virtual-monitor 1920x1080 --virtual-monitor 1280x800 > "$KAFEL_OUT/shell.log" 2>&1 &
        fi
        shell=$!
        for _ in $(seq 1 700); do
            [ -e "$KAFEL_OUT/done" ] && break
            kill -0 $shell 2>/dev/null || break
            sleep 0.5
        done
        kill $shell 2>/dev/null
        wait $shell 2>/dev/null
        [ -n "${xvfb:-}" ] && { kill $xvfb 2>/dev/null; wait $xvfb 2>/dev/null; }
        [ -s "$XDG_RUNTIME_DIR/system-bus.pid" ] && kill "$(cat "$XDG_RUNTIME_DIR/system-bus.pid")" 2>/dev/null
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
[ "$fails" -eq 0 ] && [ -z "$errors" ] && { echo "selftest: all passed ($mode, GNOME $shell_major)"; exit 0; }
exit 1
