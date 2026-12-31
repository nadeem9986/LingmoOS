#!/bin/bash
# A hook that is not executable is skipped by live-build, and the image that comes out has
# no layer images to install from. tools/ensure_hook_modes.sh is what the build runs before
# lb config, so these checks are about the three things it has to get right: it fixes a
# hook that lost the bit, it leaves an executable one alone, and it says so when the config
# directory it was pointed at is not there.
#
#   bash tools/test_hook_modes.sh

set -u

SCRIPT="$(cd "$(dirname "$0")" && pwd)/ensure_hook_modes.sh"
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

CONFIG="$WORK/config"
mkdir -p "$CONFIG/hooks/live" "$CONFIG/hooks/binary" "$CONFIG/other"
printf '#!/bin/sh\nexit 0\n' > "$CONFIG/hooks/live/20-make-layer-images.binary"
printf '#!/bin/sh\nexit 0\n' > "$CONFIG/hooks/live/lingmo-hacks.chroot"
printf '#!/bin/sh\nexit 0\n' > "$CONFIG/hooks/binary/ok.binary"
printf 'not a hook\n' > "$CONFIG/other/notes.txt"
chmod 644 "$CONFIG/hooks/live/20-make-layer-images.binary" "$CONFIG/hooks/live/lingmo-hacks.chroot" "$CONFIG/other/notes.txt"
chmod 755 "$CONFIG/hooks/binary/ok.binary"

out=$(bash "$SCRIPT" "$CONFIG" 2>&1)
check "a binary hook that lost the bit is made executable" "yes" "$([ -x "$CONFIG/hooks/live/20-make-layer-images.binary" ] && echo yes || echo no)"
check "a chroot hook that lost it too" "yes" "$([ -x "$CONFIG/hooks/live/lingmo-hacks.chroot" ] && echo yes || echo no)"
check "a file that is not a hook is left alone" "no" "$([ -x "$CONFIG/other/notes.txt" ] && echo yes || echo no)"
check "it says which files it fixed" "2" "$(printf '%s\n' "$out" | grep -c 'made executable')"
check "and counts them" "yes" "$(printf '%s\n' "$out" | grep -q 'hook modes: 2 file' && echo yes || echo no)"

out2=$(bash "$SCRIPT" "$CONFIG" 2>&1)
check "a second run has nothing to fix" "yes" "$(printf '%s\n' "$out2" | grep -q 'hook modes: 0 file' && echo yes || echo no)"
check "and leaves the hook that was already executable alone" "yes" "$([ -x "$CONFIG/hooks/binary/ok.binary" ] && echo yes || echo no)"

bash "$SCRIPT" "$WORK/not-here" > "$WORK/err.txt" 2>&1
check "a config directory that is not there is an error" "1" "$?"
check "and it says so" "yes" "$(grep -q 'no config directory at' "$WORK/err.txt" && echo yes || echo no)"

echo ""
echo "$passed/$((passed + failed)) hook-mode checks passed"
[ "$failed" -eq 0 ]
