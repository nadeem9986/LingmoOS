#!/bin/bash
# The build status file is written with sed, and sed treats & as "the whole match" and /
# as the delimiter. A version carrying either one used to corrupt the line, or make sed
# fail while the script still printed that it had updated the value. These checks run the
# real script in a scratch directory and read the file back.
#
#   bash tools/test_update_status.sh

set -u

SRC="$(cd "$(dirname "$0")" && pwd)/update_status.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cp "$SRC" "$WORK/update_status.sh"
cd "$WORK" || exit 1

passed=0
failed=0
check() {
    if [ "$2" = "$3" ]; then
        passed=$((passed + 1)); echo "ok   $1"
    else
        failed=$((failed + 1)); echo "FAIL $1: got '$3', wanted '$2'"
    fi
}
value_of() { grep -m1 "^$1=" get_status.build.sa | cut -d= -f2-; }

bash update_status.sh -v 3.0.5 >/dev/null
check "a plain version lands in the file" "3.0.5" "$(value_of BUILD_VERSION)"

bash update_status.sh -v '3.0.6&beta' >/dev/null
check "an ampersand is written as itself" "3.0.6&beta" "$(value_of BUILD_VERSION)"

bash update_status.sh -v '3.0.7/rc1' >/dev/null
check "a slash is written as itself" "3.0.7/rc1" "$(value_of BUILD_VERSION)"

bash update_status.sh -a arm64 >/dev/null
check "a second key is added, not replacing the first" "3.0.7/rc1" "$(value_of BUILD_VERSION)"
check "and the new key is there" "arm64" "$(value_of BUILD_ARCH)"

bash update_status.sh -p software_status 1 >/dev/null
check "a status code is written" "1" "$(value_of AUTO_BUILD_STATUS_LINGMO_PKG)"

bash update_status.sh -p software_status 9 >/dev/null 2>&1
check "a status code outside 0-4 is refused" "1" "$(value_of AUTO_BUILD_STATUS_LINGMO_PKG)"

# getopts stops at the first argument that is not an option, and the -p status code is
# written as a bare argument after the type. Everything after it was dropped without a
# word, so a build that set its status and its version in one call kept the old version.
bash update_status.sh -p software_status 2 -v 4.0.0 >/dev/null
check "an option after the status code is still read" "4.0.0" "$(value_of BUILD_VERSION)"
check "and the status code from the same call is written" "2" "$(value_of AUTO_BUILD_STATUS_LINGMO_PKG)"

bash update_status.sh -v '1.0' >/dev/null
check "one key updated twice keeps one line" "1" "$(grep -c '^BUILD_VERSION=' get_status.build.sa)"

echo ""
echo "$passed/$((passed + failed)) update-status checks passed"
[ "$failed" -eq 0 ]
