#!/bin/bash
# The layered rootfs is produced by one hook and unpacked by Calamares, and the two lists
# live in different repositories: the hook's ORDER in lingmo-builder, the unpack list in
# lingmo-installer-config. Adding or renaming a layer means changing both, and nothing
# noticed when they drifted: the installer then looks for a layer that was never written,
# or leaves out one that was, and the install fails on a machine, not in the build.
# This reads both files and says whether they agree.
#
#   bash tools/check_layer_names.sh [hook] [unpackfs.conf]
#
# Exit 0 when the layer list, the layer directory and the module name agree, 1 with one
# line per disagreement otherwise.

set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOOK="${1:-$ROOT/utils/builder/scripts/lingmo-config/common/hooks/live/20-make-layer-images.binary}"
UNPACK="${2:-$ROOT/system/installation-config/calamares/modules/unpackfs.conf}"

for f in "$HOOK" "$UNPACK"; do
  if [ ! -r "$f" ]; then
    echo "ERROR: cannot read $f" >&2
    exit 1
  fi
done

# The hook's layer order, and the directory the layers are written into.
order_line=$(grep -m1 '^ORDER=' "$HOOK" || true)
if [ -z "$order_line" ]; then
  echo "ERROR: no ORDER= line in $HOOK" >&2
  exit 1
fi
ORDER=$(printf '%s\n' "$order_line" | sed 's/^ORDER="//; s/".*$//')
LIVE_DIR=$(sed -n 's/^LIVE_DIR="\${LB_LIVE_DIR:-\([^}]*\)}".*/\1/p' "$HOOK" | head -1)
LIVE_DIR="${LIVE_DIR:-core.lm}"

# What Calamares unpacks: the directory and the .img names.
UNPACK_DIRS=$(grep -o 'source: "[^"]*"' "$UNPACK" | sed 's/source: "//; s/"$//' | sed 's#/[^/]*$##' | sort -u)
UNPACK_NAMES=$(grep -o 'source: "[^"]*"' "$UNPACK" | sed 's/source: "//; s/"$//' | sed 's#^.*/##; s/\.img$//' | tr '\n' ' ' | sed 's/ $//')

problems=0
fail() { echo "$1"; problems=$((problems + 1)); }

for layer in $ORDER; do
  case " $UNPACK_NAMES " in
    *" $layer "*) ;;
    *) fail "the hook writes ${layer}.img but unpackfs.conf never unpacks it" ;;
  esac
done
for name in $UNPACK_NAMES; do
  case " $ORDER " in
    *" $name "*) ;;
    *) fail "unpackfs.conf unpacks ${name}.img but the hook never writes that layer" ;;
  esac
done
for dir in $UNPACK_DIRS; do
  if [ "$(basename "$dir")" != "$LIVE_DIR" ]; then
    fail "unpackfs.conf reads from $(basename "$dir") but the hook writes into $LIVE_DIR"
  fi
done

if [ "$problems" -eq 0 ]; then
  echo "I: $(( $(printf '%s\n' $ORDER | wc -l) )) layers agree: $UNPACK_NAMES (in $LIVE_DIR)"
  exit 0
fi
echo ""
echo "$problems disagreement(s) between the layer hook and unpackfs.conf"
exit 1
