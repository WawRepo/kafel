#!/bin/zsh
# Kafel for Ubuntu (the GNOME Shell extension in gnome/): test and pack it in the shared Ubuntu VM,
# over SSH. Nothing runs in the VM's signed-in desktop: the self-test starts its own headless GNOME
# Shell (gnome/selftest/run.sh).
#
#   scripts/gnome.sh test                the unit tests (gjs), on both module styles; also with the gjs
#                                        of GNOME 42 and 46 when their roots are there
#   scripts/gnome.sh selftest [mode]     the drag and menu self-test on GNOME 50 (the VM's own GNOME
#                                        Shell); mode user (plain GNOME), ubuntu (with Ubuntu's own
#                                        extensions) or both (default). Screenshots go to
#                                        ~/Library/Caches/kafel-dev/gnome/selftest-<mode>/
#   scripts/gnome.sh setup42|setup46     makes the Ubuntu 22.04 (GNOME 42) or 24.04 (GNOME 46) root in
#                                        the VM (gnome/selftest/ubuntu-root.sh, uses sudo there; once)
#   scripts/gnome.sh selftest42|selftest46 [mode]
#                                        the same self-test on GNOME 42 (its own zip) or 46 (the GNOME
#                                        50 zip), in the root through bwrap (own processes, no network);
#                                        mode user, ubuntu, ubuntu-x11 or all (default). Results:
#                                        ~/Library/Caches/kafel-dev/gnome/selftest<42|46>-<mode>/
#   scripts/gnome.sh pack [version]      both extension zips (gnome/pack.sh), in ~/Library/Caches/kafel-dev/gnome/;
#                                        version: default the version-name in metadata.json
# The self-tests install the packed zip, so they test what a person downloads.
#
# The VM is shared with other projects: setup42, setup46 and the self-tests take its lock (~/.vm-lock in the VM,
# the same lock the other projects use) and give it back. KAFEL_VM is the ~/.ssh/config name (default
# ubuntu-vm).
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

# Packs both zips in the VM (GNU tools there) into ~/code/kafel/dist; prints the path in the VM of the
# zip for GNOME $2 (50 or 42).
pack_in_vm() {
  local name=Kafel-gnome; [[ "$2" == 42 ]] && name=Kafel-gnome42
  ssh_vm "cd $remote && rm -rf dist && bash gnome/pack.sh $1 \$HOME/$remote/dist 50 >&2 &&
    bash gnome/pack.sh $1 \$HOME/$remote/dist 42 >&2 && echo \$HOME/$remote/dist/$name-$1.zip" < /dev/null
}

# The older Ubuntus in their roots (gnome/selftest/ubuntu-root.sh): GNOME version to Ubuntu name.
typeset -A suites=(42 jammy 46 noble)

# Runs a command in the root of an older Ubuntu ($1: 42 or 46), without sudo: bwrap shows the root
# read-only with Kafel's copy (read-only) and the test folder, a process list of its own, no network
# and an empty /tmp. $2 is one bash command line, run by bash in the root.
in_root() {
  local dir=/srv/kafel-${suites[$1]}-arm64
  ssh_vm "test -f $dir/etc/kafel-test-root || { echo 'gnome.sh: no ${suites[$1]} root; run scripts/gnome.sh setup$1' >&2; exit 3; }
    mkdir -p \$HOME/.cache/kafel-test
    bwrap --ro-bind $dir / --dev /dev --dev-bind-try /dev/dri /dev/dri --proc /proc --ro-bind /sys /sys \
      --tmpfs /tmp --tmpfs /run --bind \$HOME/.cache/kafel-test \$HOME/.cache/kafel-test \
      --ro-bind \$HOME/$remote \$HOME/$remote --unshare-pid --unshare-ipc --unshare-net --unshare-uts \
      --die-with-parent --chdir \$HOME/$remote /bin/bash -c ${(q)2}" < /dev/null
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
    ssh_vm "cd $remote && echo \"== gjs \$(gjs --version)\" && bash gnome/tests/run.sh" < /dev/null
    rc=0
    for v in 42 46; do
      r=0
      in_root $v "echo \"== GNOME $v root, gjs \$(gjs --version)\" && bash gnome/tests/run.sh" || r=$?
      (( r == 3 )) || (( r == 0 )) || rc=$r
    done
    exit $rc
    ;;
  setup42|setup46)
    v=${cmd#setup}
    sync_gnome
    lock_vm
    trap unlock_vm EXIT
    ssh_vm "bash $remote/gnome/selftest/ubuntu-root.sh ${suites[$v]}" < /dev/null
    ;;
  selftest42|selftest46)
    v=${cmd#selftest}
    modes=("${2:-all}")
    [[ "${modes[1]}" == all ]] && modes=(user ubuntu ubuntu-x11)
    # GNOME 42 has its own zip; GNOME 46 takes the GNOME 50 zip (ES modules).
    target=50; [[ $v == 42 ]] && target=42
    sync_gnome
    zip=$(pack_in_vm "$metadata_version" $target)
    lock_vm
    trap unlock_vm EXIT
    rc=0
    for mode in $modes; do
      in_root $v "KAFEL_DEBUG=${KAFEL_DEBUG:-} bash gnome/selftest/run.sh $mode \$HOME/.cache/kafel-test/out$v-$mode $zip" || rc=$?
      rm -rf "$out/selftest$v-$mode"
      mkdir -p "$out/selftest$v-$mode"
      scp -q -o BatchMode=yes "$vm:.cache/kafel-test/out$v-$mode/*" "$out/selftest$v-$mode/" || true
    done
    exit $rc
    ;;
  selftest)
    modes=("${2:-both}")
    [[ "${modes[1]}" == both ]] && modes=(user ubuntu)
    sync_gnome
    zip=$(pack_in_vm "$metadata_version" 50)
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
    zip=$(pack_in_vm "$version" 50)
    zip42=$(pack_in_vm "$version" 42)
    scp -q -o BatchMode=yes "$vm:$zip" "$vm:$zip.sha256" "$vm:$zip42" "$vm:$zip42.sha256" "$out/"
    echo "Packed $out/${zip:t} and $out/${zip42:t}"
    ;;
  *)
    echo "usage: scripts/gnome.sh test | selftest [user|ubuntu|both] | setup42|setup46 | selftest42|selftest46 [user|ubuntu|ubuntu-x11|all] | pack [version]" >&2
    exit 2
    ;;
esac
