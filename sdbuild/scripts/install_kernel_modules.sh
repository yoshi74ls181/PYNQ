#!/bin/bash
# Unpack the kernel-devsrc RPM into the target rootfs and run depmod.
#
# This needs /dev bind-mounted into the chroot. Previously the Makefile did the
# mount, the chroot work, and the umount as three separate recipe lines, so any
# failure in between (e.g. depmod against a wrong kernel version) aborted make
# with /dev still mounted inside the staging tree -- and the next build's
# `rm -rf <staging>` then deleted the host's device nodes. Doing it here means
# the trap always unmounts, whatever fails.
set -uo pipefail

staging="${1:?usage: $0 <staging-dir> <kernel-rpm> [linux-version]}"
kernel_rpm="${2:?usage: $0 <staging-dir> <kernel-rpm> [linux-version]}"
want_version="${3:-}"

cleanup() {
  local rc=$?
  if mountpoint -q "$staging/dev"; then
    sudo umount -l "$staging/dev" || sudo umount -lf "$staging/dev" || true
  fi
  return $rc
}
trap cleanup EXIT

sudo mount -o bind /dev "$staging/dev"

rpm2cpio "$kernel_rpm" | sudo chroot "$staging" cpio -id

# Resolve the kernel version from what is actually installed. depmod fails hard
# on a name that does not exist under /lib/modules, and the configured version
# can drift from the kernel PetaLinux really built.
mapfile -t installed < <(cd "$staging/lib/modules" 2>/dev/null && ls -1 2>/dev/null || true)
version="$want_version"
if [ -n "$version" ] && [ ! -d "$staging/lib/modules/$version" ]; then
  echo "WARNING: /lib/modules/$version not present in the target rootfs." >&2
  echo "         Installed: ${installed[*]:-<none>}" >&2
  version=""
fi
if [ -z "$version" ]; then
  if [ "${#installed[@]}" -eq 1 ]; then
    version="${installed[0]}"
    echo "Using detected kernel version: $version"
  else
    echo "ERROR: cannot determine kernel version; found: ${installed[*]:-<none>}" >&2
    exit 1
  fi
fi

sudo chroot "$staging" depmod -a "$version"
