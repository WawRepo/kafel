#!/bin/zsh
# Kafel for Ubuntu (the GNOME Shell extension in gnome/): test and pack it in the shared Ubuntu VM,
# over SSH. Nothing runs in the VM's signed-in desktop: the self-test starts its own headless GNOME
# Shell (gnome/selftest/run.sh).
#
#   scripts/gnome.sh test              the unit tests (gjs)
#   scripts/gnome.sh selftest [mode]   the drag and menu self-test; mode user (plain GNOME), ubuntu
#                                      (with Ubuntu's own extensions) or both (default). Screenshots go
#                                      to ~/Library/Caches/kafel-dev/gnome/selftest-<mode>/
#   scripts/gnome.sh pack [version]    the extension zip (gnome/pack.sh), in ~/Library/Caches/kafel-dev/gnome/;
#                                      version: default the version-name in metadata.json
# The self-test installs the packed zip, so it tests what a person downloads.
#
# The VM is shared with other projects: the self-test takes its lock (~/.vm-lock in the VM, the same
# lock the other projects use) and gives it back. KAFEL_VM is the ~/.ssh/config name (default ubuntu-vm).
set -eu
root="${0:A:h:h}"
# One heavy job at a time on this Mac: the VM's work runs on the Mac's processor too.
if [[ "${KAFEL_HEAVY_HELD:-}" != 1 ]]; then exec "$root/scripts/heavy.sh" "$0" "$@"; fi

vm="${KAFEL_VM:-ubuntu-vm}"
remote=code/kafel
out="$HOME/Library/Caches/kafel-dev/gnome"
mkdir -p "$out"
ssh_vm() { ssh -o BatchMode=yes -o ConnectTimeout=10 "$vm" "$@"; }
metadata_version=$(sed -n 's/.*"version-name": "\([^"]*\)".*/\1/p' "$root/gnome/kafel@wawrepo/metadata.json")

# Packs the zip in the VM (GNU tools there) into ~/code/kafel/dist; prints the zip's path in the VM.
pack_in_vm() {
  ssh_vm "cd $remote && rm -rf dist && bash gnome/pack.sh $1 \$HOME/$remote/dist >&2 && echo \$HOME/$remote/dist/Kafel-gnome-$1.zip" < /dev/null
}

# Copies gnome/ to the VM (a fresh copy each time).
sync_gnome() {
  ssh_vm "rm -rf $remote/gnome && mkdir -p $remote" < /dev/null
  COPYFILE_DISABLE=1 tar --no-xattrs --no-mac-metadata -C "$root" -cf - gnome |
    ssh_vm "cd $remote && tar -xmf - --warning=no-unknown-keyword"
}

lock_vm() {
  ssh_vm 'lock=~/.vm-lock
if [ -d "$lock" ] && [ -n "$(find "$lock" -maxdepth 0 -mmin +120)" ]; then rm -rf "$lock"; fi
if mkdir "$lock" 2>/dev/null; then printf "kafel since %s\n" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$lock/owner"
else echo "gnome.sh: the VM is taken: $(cat "$lock/owner" 2>/dev/null)" >&2; exit 75; fi' < /dev/null
}

unlock_vm() {
  ssh_vm 'lock=~/.vm-lock; case "$(cat "$lock/owner" 2>/dev/null)" in "kafel since "*) rm -rf "$lock" ;; esac' < /dev/null || true
}

cmd="${1:-}"
case "$cmd" in
  test)
    sync_gnome
    ssh_vm "cd $remote && gjs -m gnome/tests/tiles-test.js" < /dev/null
    ;;
  selftest)
    modes=("${2:-both}")
    [[ "${modes[1]}" == both ]] && modes=(user ubuntu)
    sync_gnome
    zip=$(pack_in_vm "$metadata_version")
    lock_vm
    trap unlock_vm EXIT
    rc=0
    for mode in $modes; do
      ssh_vm "KAFEL_DEBUG=${KAFEL_DEBUG:-} bash $remote/gnome/selftest/run.sh $mode \$HOME/.cache/kafel-test/out-$mode $zip" < /dev/null || rc=$?
      rm -rf "$out/selftest-$mode"
      mkdir -p "$out/selftest-$mode"
      scp -q -o BatchMode=yes "$vm:.cache/kafel-test/out-$mode/*" "$out/selftest-$mode/" || true
    done
    exit $rc
    ;;
  pack)
    version="${2:-$metadata_version}"
    version="${version#v}"
    sync_gnome
    zip=$(pack_in_vm "$version")
    scp -q -o BatchMode=yes "$vm:$zip" "$vm:$zip.sha256" "$out/"
    echo "Packed $out/${zip:t}"
    ;;
  *)
    echo "usage: scripts/gnome.sh test | selftest [user|ubuntu|both] | pack [version]" >&2
    exit 2
    ;;
esac
