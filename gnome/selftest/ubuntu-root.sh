#!/bin/bash
# An older Ubuntu for Kafel's GNOME self-test, in the shared Ubuntu VM: a root made by debootstrap
# (agreed with the other projects that use the VM on 2026-12-01: about 1 GB each).
#
#   jammy: Ubuntu 22.04, GNOME Shell 42, at /srv/kafel-jammy-arm64
#   noble: Ubuntu 24.04, GNOME Shell 46, at /srv/kafel-noble-arm64
#
# Each has GNOME Shell with Ubuntu's session mode, dock, theme and default settings (ubuntu-settings:
# the dock stays on the left), GTK 4 for the test window, and an X server without a screen (Xvfb)
# for the X11 test.
#
# Nothing goes on the VM itself: apt runs only in the root, in a mount namespace of its own (the
# mounts end with the command), and no service starts in the root. The self-test later runs in the
# root without sudo, through bwrap (scripts/gnome.sh selftest42 or selftest46).
#
# Run in the VM (it uses sudo): bash gnome/selftest/ubuntu-root.sh <jammy|noble>
# It skips what is in place, and prints GNOME Shell's version and the root's size at the end.
set -euo pipefail
suite=${1:?usage: ubuntu-root.sh <jammy|noble>}
case "$suite" in
    jammy) extra=() ;;
    # 24.04's Ubuntu mode also turns on Ubuntu's Tiling Assistant.
    noble) extra=(gnome-shell-extension-ubuntu-tiling-assistant) ;;
    *) echo "ubuntu-root: the Ubuntu must be jammy or noble" >&2; exit 2 ;;
esac
root=/srv/kafel-$suite-arm64
# The ARM64 archive (the main archive hosts only x64 and x86).
mirror=http://ports.ubuntu.com/ubuntu-ports/
APT=(gnome-shell gjs ubuntu-session ubuntu-settings yaru-theme-gnome-shell gnome-shell-extension-ubuntu-dock
     gnome-shell-extension-appindicator "${extra[@]}" libgtk-4-1 gir1.2-gtk-4.0 librsvg2-common libgl1-mesa-dri
     libegl-mesa0 dbus xvfb fonts-cantarell fonts-ubuntu fonts-dejavu-core zip unzip libglib2.0-bin)

die() { printf 'ubuntu-root: %s\n' "$*" >&2; exit 1; }
[ "$(uname -m)" = aarch64 ] || die "this script is for the ARM64 VM (uname -m: $(uname -m))"
command -v debootstrap >/dev/null || die "no debootstrap on the VM"
uid=$(id -u)
gid=$(id -g)

in_root() { # command...: run as root in the root, with /proc, /dev and /sys only for this command
    sudo unshare --mount --propagation private -- /bin/bash -c '
        root=$1; shift
        mount -t proc proc "$root/proc"; mount --rbind /dev "$root/dev"; mount --rbind /sys "$root/sys"
        exec chroot "$root" "$@"' in_root "$root" "$@"
}

if [ ! -f "$root/etc/kafel-test-root" ]; then
    # A root left by a failed run goes first, but never with anything mounted in it.
    if findmnt -rn -o TARGET | grep -q "^$root/"; then die "something is mounted in $root"; fi
    sudo rm -rf --one-file-system "$root"
    sudo debootstrap --arch=arm64 --variant=minbase --components=main,universe "$suite" "$root" "$mirror"
    printf 'deb %s %s main universe\ndeb %s %s-updates main universe\ndeb %s %s-security main universe\n' \
        "$mirror" "$suite" "$mirror" "$suite" "$mirror" "$suite" | sudo tee "$root/etc/apt/sources.list" > /dev/null
    echo "nameserver 127.0.0.53" | sudo tee "$root/etc/resolv.conf" > /dev/null
    # No service starts in the root while apt installs (a dbus daemon would stay behind).
    printf '#!/bin/sh\nexit 101\n' | sudo tee "$root/usr/sbin/policy-rc.d" > /dev/null
    sudo chmod 755 "$root/usr/sbin/policy-rc.d"
    in_root groupadd -g "$gid" "$(id -gn)"
    in_root useradd -u "$uid" -g "$gid" -M -d "$HOME" -s /bin/bash "$USER"
    echo "kafel: Ubuntu $suite root for the GNOME self-test, gnome/selftest/ubuntu-root.sh" |
        sudo tee "$root/etc/kafel-test-root" > /dev/null
fi
in_root env DEBIAN_FRONTEND=noninteractive apt-get update -q
in_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends "${APT[@]}"
in_root apt-get clean
in_root dbus-uuidgen --ensure
# The places the self-test binds into the root (bwrap cannot make folders in a read-only root).
sudo mkdir -p "$root$HOME/code/kafel" "$root$HOME/.cache/kafel-test"
sudo chown -R "$uid:$gid" "$root$HOME"
echo "ubuntu-root: $(sudo chroot "$root" gnome-shell --version 2>/dev/null), gjs $(sudo chroot "$root" gjs --version 2>/dev/null)"
echo "ubuntu-root: $(sudo du -sh --one-file-system "$root" | cut -f1) in $root"
