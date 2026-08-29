#!/bin/bash
# Remove a staging chroot without ever following a stray bind mount out of it.
#
# sdbuild bind-mounts the host's /dev into the staging chroot. If a build step
# fails, make aborts before the matching `umount`, leaving /dev mounted there.
# A later `rm -rf <staging>` then descends through that bind mount and deletes
# the HOST's device nodes -- /dev/null included, which breaks the machine.
#
# This script unmounts everything under the target first, refuses to continue
# if anything is still mounted, and uses rm --one-file-system as a backstop so
# that even a missed mount cannot be crossed.
set -uo pipefail

target="${1:-}"
[ -n "$target" ] || { echo "usage: $0 <chroot-dir>" >&2; exit 1; }
[ -e "$target" ] || exit 0

abs=$(readlink -f "$target")
case "$abs" in
  /|/dev|/proc|/sys|/run|/etc|/usr|/var|/home|/boot|/tools)
    echo "ERROR: refusing to operate on $abs" >&2; exit 1 ;;
esac

# Mount points at or below $abs, deepest first. Field 5 of mountinfo is the
# mount point; using mountinfo avoids parsing `mount` output.
mounts_under() {
  local mp
  while read -r _ _ _ _ mp _; do
    case "$mp" in "$abs"|"$abs"/*) printf '%s\n' "$mp" ;; esac
  done < /proc/self/mountinfo | sort -r -u
}

while IFS= read -r mp; do
  [ -n "$mp" ] || continue
  echo "  unmounting $mp"
  sudo umount -l "$mp" || sudo umount -lf "$mp" || true
done < <(mounts_under)

remaining=$(mounts_under | wc -l)
if [ "$remaining" -ne 0 ]; then
  echo "ERROR: $remaining mount(s) still under $abs; refusing to delete:" >&2
  mounts_under >&2
  exit 1
fi

sudo rm -rf --one-file-system "$abs"
