#!/bin/bash
# The live boot arguments have to match the medium that is built. With the layered root
# filesystem on, the medium holds core.lm/*.img and live-boot needs live-media-path and
# module to find them. With it off (LINGMO_LAYERED_ROOTFS=no, which build.sh documents as
# supported) the medium holds a single filesystem.squashfs, and boot arguments that still
# point at core.lm send live-boot to a directory that is not there: the image does not boot.
#
#   bash tools/test_boot_append.sh
#
# Runs the real auto/config with a stub dpkg and a stub lb that records the arguments it is
# given, and reads the --bootappend-live value back for both settings.

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/lb/data/debian-cd/trixie" "$WORK/bin"
printf '#!/bin/sh\necho amd64\n' > "$WORK/bin/dpkg"
printf '#!/bin/sh\nprintf "%%s\\n" "$@" > "$CAPTURE"\n' > "$WORK/bin/lb"
chmod +x "$WORK/bin/dpkg" "$WORK/bin/lb"

passed=0
failed=0
check() { if [ "$2" = "$3" ]; then passed=$((passed + 1)); echo "ok   $1"; else failed=$((failed + 1)); echo "FAIL $1: got '$3', wanted '$2'"; fi; }

append_for() { # $1 = LINGMO_LAYERED_ROOTFS
  # live-build sources auto/config from the scripts directory, and auto/config reads its
  # config from ./lingmo-config, so the run has to start there.
  ( cd "$ROOT/utils/builder/scripts" && \
    CAPTURE="$WORK/args-$1" LIVE_BUILD="$WORK/lb" PATH="$WORK/bin:$PATH" \
    LINGMO_LAYERED_ROOTFS="$1" bash auto/config >"$WORK/out-$1" 2>&1 )
  if [ ! -s "$WORK/args-$1" ]; then
    echo "FAIL auto/config never reached lb config with LINGMO_LAYERED_ROOTFS=$1:"
    tail -3 "$WORK/out-$1"
    failed=$((failed + 1))
    echo ""
    return
  fi
  grep -A1 '^--bootappend-live$' "$WORK/args-$1" | tail -1
}

yes_append="$(append_for yes)"
case "$yes_append" in
  *"live-media-path=core.lm module=core"*) check "the layered build boots from core.lm" 0 0 ;;
  *) check "the layered build boots from core.lm" 0 1 ;;
esac

no_append="$(append_for no)"
case "$no_append" in
  *live-media-path*|*module=*) check "a single-squashfs build is not sent to core.lm" 0 1 ;;
  *) check "a single-squashfs build is not sent to core.lm" 0 0 ;;
esac

echo ""
echo "$passed/$((passed + failed)) boot-append checks passed"
[ "$failed" -eq 0 ]
