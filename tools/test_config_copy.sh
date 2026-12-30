#!/bin/bash
# tools/config.sh collects the tree the package is built from. Two of its copy steps were
# broken and said nothing: the second group's destination was assigned to itself, so it was
# empty, and the globs were quoted, so cp looked for a file literally named "shell/bc/*".
# shell/bc, shell/cc, windows and lib never reached buildpkg. This runs the real script over
# a stand-in tree, with apt and dpkg-buildpackage stubbed out, and checks what lands.
#
#   bash tools/test_config_copy.sh

set -u

SRC="$(cd "$(dirname "$0")" && pwd)/config.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cd "$WORK" || exit 1

mkdir -p boot/splash/BootScreen core daemon fm libcoreui posic \
         server/asyncjobprog server/itframework core32 shell/bc shell/cc windows lib bin
for f in boot/splash/BootScreen/boot.txt core/core.txt shell/bc/bc.txt shell/cc/cc.txt \
         windows/win.txt lib/lib.txt core32/c32.txt; do echo x > "$f"; done
printf '#!/bin/sh\nexit 0\n' > bin/apt
printf '#!/bin/sh\nexit 0\n' > bin/dpkg-buildpackage
chmod +x bin/*
cp "$SRC" config.sh

# The script goes on to build a package; only the copies are under test here.
PATH="$WORK/bin:$PATH" bash config.sh > out.txt 2>&1

passed=0
failed=0
check() {
    if [ "$2" = "$3" ]; then
        passed=$((passed + 1)); echo "ok   $1"
    else
        failed=$((failed + 1)); echo "FAIL $1: got '$3', wanted '$2'"
    fi
}
has() { [ -e "buildpkg/$1" ] && echo yes || echo no; }

check "the first group is copied" "yes" "$(has boot.txt)"
check "shell/bc reaches the package" "yes" "$(has bc.txt)"
check "shell/cc reaches the package" "yes" "$(has cc.txt)"
check "windows reaches the package" "yes" "$(has win.txt)"
check "lib reaches the package" "yes" "$(has lib.txt)"
check "core32 goes to the spcase tree" "yes" "$([ -d buildpkg_spcase/lingmo-workspace ] && echo yes || echo no)"
# The build steps at the end fail here (no .deb was built), so only the source copies are
# checked: none of them may report a failure.
check "no source copy failed" "0" "$(grep -Ec "cannot stat '(shell|windows|lib)/" out.txt)"

# A source directory that is not in this tree has to be named: cp used to fail without a
# word, so the package was quietly missing whatever was not there.
MISSING="$(mktemp -d)"
mkdir -p "$MISSING/core" "$MISSING/shell/bc" "$MISSING/windows" "$MISSING/lib" "$MISSING/core32" "$MISSING/bin"
echo x > "$MISSING/core/core.txt"; echo x > "$MISSING/shell/bc/bc.txt"
printf '#!/bin/sh\nexit 0\n' > "$MISSING/bin/apt"
printf '#!/bin/sh\nexit 0\n' > "$MISSING/bin/dpkg-buildpackage"
chmod +x "$MISSING/bin/"*
cp "$SRC" "$MISSING/config.sh"
( cd "$MISSING" && PATH="$MISSING/bin:$PATH" bash config.sh > out.txt 2>&1 )
check "a missing source directory is named" "yes" "$(grep -q '缺少目录 daemon' "$MISSING/out.txt" && echo yes || echo no)"
check "and the ones that are there still copy" "yes" "$([ -e "$MISSING/buildpkg/core.txt" ] && [ -e "$MISSING/buildpkg/bc.txt" ] && echo yes || echo no)"
rm -rf "$MISSING"

echo ""
echo "$passed/$((passed + failed)) config-copy checks passed"
[ "$failed" -eq 0 ]
