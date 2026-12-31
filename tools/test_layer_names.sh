#!/bin/bash
# tools/check_layer_names.sh compares the hook that writes the layers with the Calamares
# list that unpacks them. Those two lists live in different repositories, so the checks here
# are the four ways they can drift apart: a layer the installer never unpacks, a layer the
# installer wants but nothing writes, and a different layer directory.
#
#   bash tools/test_layer_names.sh

set -u

SCRIPT="$(cd "$(dirname "$0")" && pwd)/check_layer_names.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

passed=0
failed=0
check() { # <what> <expected> <actual>
  if [ "$2" = "$3" ]; then
    echo "ok   $1"
    passed=$((passed + 1))
  else
    echo "FAIL $1: expected [$2], got [$3]"
    failed=$((failed + 1))
  fi
}

hook() { # <order> <live-dir>
  mkdir -p "$WORK/hooks"
  {
    echo '#!/bin/sh'
    echo "LIVE_DIR=\"\${LB_LIVE_DIR:-$2}\""
    echo "MODULE=\"\${LINGMO_LAYER_MODULE:-core}\""
    echo "ORDER=\"$1\""
  } > "$WORK/hooks/hook.binary"
  echo "$WORK/hooks/hook.binary"
}

unpack() { # <dir> <layer...>
  mkdir -p "$WORK/calamares"
  {
    echo 'unpack:'
    local dir="$1"; shift
    for l in "$@"; do
      echo '    -   source: "/run/live/medium/'"$dir"'/'"$l"'.img"'
      echo '        sourcefs: "squashfs"'
    done
  } > "$WORK/calamares/unpackfs.conf"
  echo "$WORK/calamares/unpackfs.conf"
}

h=$(hook "system kernel misc" "core.lm"); u=$(unpack "core.lm" system kernel misc)
out=$(bash "$SCRIPT" "$h" "$u" 2>&1); rc=$?
check "a matching pair passes" "0" "$rc"
check "and says how many layers" "yes" "$(printf '%s' "$out" | grep -q '3 layers agree' && echo yes || echo no)"

h=$(hook "system kernel misc" "core.lm"); u=$(unpack "core.lm" system kernel)
rc=$(bash "$SCRIPT" "$h" "$u" >/dev/null 2>&1; echo $?)
check "a layer the installer never unpacks is caught" "1" "$rc"
out=$(bash "$SCRIPT" "$h" "$u" 2>&1)
check "and named" "yes" "$(printf '%s' "$out" | grep -q 'misc.img but unpackfs.conf never unpacks it' && echo yes || echo no)"

h=$(hook "system kernel" "core.lm"); u=$(unpack "core.lm" system kernel misc)
rc=$(bash "$SCRIPT" "$h" "$u" >/dev/null 2>&1; echo $?)
check "a layer the installer wants but nothing writes is caught" "1" "$rc"
out=$(bash "$SCRIPT" "$h" "$u" 2>&1)
check "and named" "yes" "$(printf '%s' "$out" | grep -q 'misc.img but the hook never writes' && echo yes || echo no)"

h=$(hook "system kernel misc" "core.lm"); u=$(unpack "live" system kernel misc)
rc=$(bash "$SCRIPT" "$h" "$u" >/dev/null 2>&1; echo $?)
check "a different layer directory is caught" "1" "$rc"
out=$(bash "$SCRIPT" "$h" "$u" 2>&1)
check "and both directories are named" "yes" "$(printf '%s' "$out" | grep -q 'reads from live but the hook writes into core.lm' && echo yes || echo no)"

bash "$SCRIPT" "$WORK/nope" "$u" > "$WORK/err.txt" 2>&1
check "a missing file is an error, not a pass" "1" "$?"
check "and it says which file" "yes" "$(grep -q 'cannot read' "$WORK/err.txt" && echo yes || echo no)"

echo ""
echo "$passed/$((passed + failed)) layer-name checks passed"
[ "$failed" -eq 0 ]
