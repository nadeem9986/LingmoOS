#!/bin/bash
# live-build runs a hook only when the file is executable. A binary hook that is not is
# skipped with a warning, the layered rootfs is never produced, and the medium that comes
# out cannot be installed: GRUB boots with module=core live-media-path=core.lm and
# Calamares' unpackfs needs the core.lm/*.img layers. A checkout unpacked from an archive,
# or a hook re-added through a web editor, loses that bit without touching the content.
# The build sets it here, before lb config copies the hooks, rather than failing three
# stages later on an image nobody can install.
#
#   bash tools/ensure_hook_modes.sh [config-dir]
#
# Prints one line per file it made executable. Exits 1 when the config directory is not
# there, so a mistyped path is not mistaken for "nothing to do".

set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG_DIR="${1:-$ROOT/utils/builder/scripts/lingmo-config}"

if [ ! -d "$CONFIG_DIR" ]; then
  echo "ERROR: no config directory at $CONFIG_DIR" >&2
  exit 1
fi

fixed=0
while IFS= read -r hook; do
  [ -n "$hook" ] || continue
  chmod +x "$hook" || {
    echo "ERROR: cannot make $hook executable" >&2
    exit 1
  }
  echo "I: made executable: ${hook#"$ROOT"/}"
  fixed=$((fixed + 1))
done <<HOOKS
$(find "$CONFIG_DIR" -path '*/hooks/*' -type f ! -perm -u+x 2>/dev/null)
HOOKS

echo "I: hook modes: $fixed file(s) needed the executable bit"
