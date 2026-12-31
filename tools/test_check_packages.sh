#!/bin/bash
# Checks the package-name checker itself: an architecture block is read only for the
# architecture being built, a locally built name is not reported, and a name that is
# genuinely absent is.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail=0
say() { if [ "$1" = 0 ]; then echo "ok   $2"; else echo "FAIL $2"; fail=1; fi; }

mkdir -p "$TMP/config/package-lists"
printf 'Package: alpha\nVersion: 1\n\nPackage: beta\nVersion: 2\n' > "$TMP/index"
cat > "$TMP/config/package-lists/test.list.chroot" <<'LIST'
# a comment, and a header line that is not a package
alpha
#if ARCHITECTURES arm64
gamma
#endif
lingmo-built-here
LIST
bash "$HERE/check_packages.sh" --config "$TMP/config" "$TMP/index" > "$TMP/out1" 2>&1
[ $? -eq 0 ] && say 0 "a list whose names are all present passes" || { say 1 "a list whose names are all present passes"; cat "$TMP/out1"; }

cat >> "$TMP/config/package-lists/test.list.chroot" <<'LIST'
delta
LIST
bash "$HERE/check_packages.sh" --config "$TMP/config" "$TMP/index" > "$TMP/out2" 2>&1
[ $? -eq 1 ] && say 0 "a name that is not in the archive fails" || { say 1 "a name that is not in the archive fails"; cat "$TMP/out2"; }
grep -q 'delta is not in the archive' "$TMP/out2" && say 0 "the missing name is the one reported" || { say 1 "the missing name is the one reported"; cat "$TMP/out2"; }
grep -q 'gamma' "$TMP/out2" && { say 1 "the other architecture's block is left alone"; cat "$TMP/out2"; } || say 0 "the other architecture's block is left alone"

bash "$HERE/check_packages.sh" --arch arm64 --config "$TMP/config" "$TMP/index" > "$TMP/out3" 2>&1
grep -q 'gamma is not in the archive' "$TMP/out3" && say 0 "checking arm64 reads the arm64 block" || { say 1 "checking arm64 reads the arm64 block"; cat "$TMP/out3"; }


mkdir -p "$TMP/config/archives"
printf 'deb http://deb.debian.org/debian trixie main\n' > "$TMP/config/archives/base.list.chroot"
bash "$HERE/check_packages.sh" --config "$TMP/config" "$TMP/index" > "$TMP/out5" 2>&1
grep -q 'deb is not in the archive' "$TMP/out5" && { say 1 "an apt source line is not read as a package"; cat "$TMP/out5"; } || say 0 "an apt source line is not read as a package"

printf 'nothing here\n' > "$TMP/notanindex"
bash "$HERE/check_packages.sh" --config "$TMP/config" "$TMP/notanindex" > "$TMP/out4" 2>&1
[ $? -eq 2 ] && say 0 "a file that is not a package index is refused" || { say 1 "a file that is not a package index is refused"; cat "$TMP/out4"; }

exit "$fail"
