#!/bin/bash
# Runs before Velxio's own /app/entrypoint.sh. When a persistent disk is mounted (RENDER_DISK_PATH, default /data) the
# folders Velxio keeps state in are replaced by symlinks into it, so the Arduino tools and the compile caches survive
# restarts and deploys. Without a disk everything still works; it just starts from scratch each time (about 6 minutes
# for the tool download, and the first ESP32 compile builds the whole core).
#
# A folder that is already a mount point (Docker turns the image's VOLUME folders into anonymous volumes when you run it
# yourself) can't be replaced by a link; it is left alone and keeps working as a Docker volume.
set -e
DISK="${RENDER_DISK_PATH:-/data}"

is_mount() { grep -q " $1 " /proc/mounts 2>/dev/null; }

link_into_disk() { # <folder in the image> <name on the disk>
  local target="$1" name="$2"
  if [ -L "$target" ]; then return 0; fi
  if is_mount "$target"; then
    echo "  $target is a mount point: leaving it as it is"
    return 0
  fi
  # Never remove the image's folder unless the disk copy can really be used.
  if ! mkdir -p "$DISK/$name" 2>/dev/null || [ ! -w "$DISK/$name" ]; then
    echo "  cannot write to $DISK/$name: leaving $target as it is"
    return 0
  fi
  # First run: keep what the image put there (e.g. the seeded board indexes) when the disk copy is still empty.
  if [ -d "$target" ] && [ -z "$(ls -A "$DISK/$name" 2>/dev/null)" ]; then
    cp -a "$target/." "$DISK/$name/" || { echo "  could not copy $target to the disk: leaving it as it is"; return 0; }
  fi
  rm -rf "$target"
  mkdir -p "$(dirname "$target")"
  ln -s "$DISK/$name" "$target"
  echo "  $target -> $DISK/$name"
}

link_all() {
  link_into_disk /app/data data
  link_into_disk /root/.arduino15 arduino15
  link_into_disk /root/Arduino arduino-user-libs
  link_into_disk /var/cache/ccache ccache
  link_into_disk /var/lib/velxio-build build
}

# `source` this file to test the functions; run it to start Velxio.
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  if is_mount "$DISK"; then
    echo "Persistent disk found at $DISK: keeping Velxio's tools and caches on it"
    link_all
  else
    echo "No persistent disk at $DISK: tools and caches will not survive a restart"
  fi
  exec /app/entrypoint.sh
fi
