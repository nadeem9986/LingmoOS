#!/bin/bash
# Every package name in the build's package lists has to exist in the archive the build
# uses. apt stops the whole build on the first name it cannot find, hours in, and the
# names that go stale are the quiet ones: an architecture that stopped shipping a kernel
# flavour, a firmware package that moved to another component.
#
#   bash tools/check_packages.sh [--arch amd64] [--ignore 'lingmo-*'] [--config DIR] INDEX...
#
# INDEX is a Debian Packages file (uncompressed). Point it at every component the build
# enables, so a name that lives in non-free-firmware is not reported as missing:
#
#   for c in main contrib non-free non-free-firmware; do
#     curl -sSL -o "/tmp/$c" "https://deb.debian.org/debian/dists/trixie/$c/binary-amd64/Packages.xz" &&
#     xz -dc "/tmp/$c" > "/tmp/$c.Packages"
#   done
#   bash tools/check_packages.sh /tmp/*.Packages
#
# Lines under "#if ARCHITECTURES" are read only for the architecture being checked, the
# way live-build reads them. Names matching --ignore (default: lingmo-*, built here and
# not in the archive) are left out. Only files under a package-lists directory are read:
# the archives directory holds apt source lines ("deb http://... trixie main"), where the
# first word is "deb" and not a package.
#
# Exit 0 when every name is in the archive, 1 with one line per name that is not.

set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARCH=amd64
IGNORE='lingmo-*'
CONFIG="$ROOT/utils/builder/scripts/lingmo-config"
INDEXES=()

while [ $# -gt 0 ]; do
  case "$1" in
    --arch) ARCH="${2:-}"; shift 2 ;;
    --ignore) IGNORE="${2:-}"; shift 2 ;;
    --config) CONFIG="${2:-}"; shift 2 ;;
    -*) echo "unknown option: $1" >&2; exit 2 ;;
    *) INDEXES+=("$1"); shift ;;
  esac
done

if [ ${#INDEXES[@]} -eq 0 ]; then
  echo "usage: check_packages.sh [--arch A] [--ignore GLOB] [--config DIR] INDEX..." >&2
  exit 2
fi
if [ ! -d "$CONFIG" ]; then
  echo "no config directory at $CONFIG" >&2
  exit 2
fi

known="$(mktemp)"
trap 'rm -f "$known" "$found"' EXIT
found="$(mktemp)"

for index in "${INDEXES[@]}"; do
  if [ ! -f "$index" ]; then
    echo "no package index at $index" >&2
    exit 2
  fi
  awk '/^Package: /{print $2}' "$index" >> "$known"
done
sort -u -o "$known" "$known"

if [ ! -s "$known" ]; then
  echo "the indexes name no packages: is that really a Packages file?" >&2
  exit 2
fi

while IFS= read -r -d '' list; do
  awk -v arch="$ARCH" -v file="$list" '
    /^[[:space:]]*#if[[:space:]]+ARCHITECTURES/ {
      skip = 1
      n = split($0, parts, /ARCHITECTURES[[:space:]]+/)
      if (n > 1) {
        m = split(parts[2], archs, /[[:space:]]+/)
        for (i = 1; i <= m; i++) if (archs[i] == arch) skip = 0
      }
      next
    }
    /^[[:space:]]*#endif/ { skip = 0; next }
    /^[[:space:]]*#/ { next }
    NF == 0 { next }
    skip { next }
    {
      name = $1
      if (name ~ /^[a-z0-9][a-z0-9+.-]+$/) print file "\t" NR "\t" name
    }
  ' "$list" >> "$found"
done < <(find "$CONFIG" -path '*/package-lists/*' \( -name '*.list.chroot' -o -name '*.list.binary' \) -print0 | sort -z)

if [ ! -s "$found" ]; then
  echo "no package-lists directory under $CONFIG names a package" >&2
  exit 2
fi

missing=0
while IFS=$'\t' read -r file line name; do
  case "$name" in
    $IGNORE) continue ;;
  esac
  if ! grep -qxF -- "$name" "$known"; then
    echo "$file:$line: $name is not in the archive for $ARCH"
    missing=$((missing + 1))
  fi
done < "$found"

if [ "$missing" -gt 0 ]; then
  echo
  echo "$missing package name(s) would stop the build"
  exit 1
fi
echo "every package name is in the archive for $ARCH"
