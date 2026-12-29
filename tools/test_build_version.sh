#!/bin/bash
# The build stamp is what tells two builds apart. A minute is 00-59, so the field that
# used to be computed as minute/100 was always 0: every build in an hour carried the same
# stamp and only the revision counter said anything. These checks run the real script
# with the clock stubbed, so the minute is known.
#
#   bash tools/test_build_version.sh

set -u

SRC="$(cd "$(dirname "$0")" && pwd)/build_version.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cp "$SRC" "$WORK/build_version.sh"

passed=0
failed=0
check() {
    if [ "$2" = "$3" ]; then
        passed=$((passed + 1)); echo "ok   $1"
    else
        failed=$((failed + 1)); echo "FAIL $1: got '$3', wanted '$2'"
    fi
}

# Prints the stamp for a given hour:minute on 29 Dec 2026, with the clock stubbed.
stamp_at() {
    local hour="$1" minute="$2"
    ( cd "$WORK" && bash -c '
        source ./build_version.sh
        date() {
            case "$1" in
                +%y) echo 26 ;; +%m) echo 12 ;; +%d) echo 29 ;;
                +%H) echo "'"$hour"'" ;; +%M) echo "'"$minute"'" ;; *) command date "$@" ;;
            esac
        }
        generate_build_ver
    ' )
}

a=$(stamp_at 09 47); a=${a%%.*}
b=$(stamp_at 09 05); b=${b%%.*}
c=$(stamp_at 09 15); c=${c%%.*}

check "09:47 carries 4 in its minute field" "26122994" "$a"
check "09:05 carries 0 in its minute field" "26122990" "$b"
check "09:15 carries 1 in its minute field" "26122991" "$c"
check "two minutes in the same hour give two different stamps" "different" "$([ "$a" = "$b" ] && echo same || echo different)"

echo ""
echo "$passed/$((passed + failed)) build-version checks passed"
[ "$failed" -eq 0 ]
