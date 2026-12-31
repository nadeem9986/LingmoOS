# Install report — LingmoOS on the OptiPlex 3050 Micro

Written 2026-12-28. This is the short version for whoever picks up the machine.
The stage-by-stage tracker with every fix and its evidence is in
[INSTALL-BLOCKERS.md](INSTALL-BLOCKERS.md).

## What was tried

On 2026-12-11 the unstable 5.0 image (`lingmo-builder`, build of 14 November) was
written to a USB stick and booted on the OptiPlex 3050 Micro. It did not reach a
usable desktop, and the machine has not been reinstalled since.

## What changed in this tree since 28 December

None of this is a claim about the boot failure; it is what a build host would now get
that the tree did not give it before.

- `tools/config.sh` no longer drops `shell/bc`, `shell/cc`, `windows` and `lib` from the
  package. Its destination for that second group was assigned to itself, so it was empty,
  and the globs were quoted, so `cp` looked for a file literally named `shell/bc/*`. Every
  copy failed without a word. A package built from this tree before that fix is missing
  those four.
- `tools/config.sh` now names a source directory that is not in the tree (`daemon`,
  `libcoreui`, `posic`, `server/*` live in the assembled tree, not here) instead of
  skipping it silently.
- `tools/update_status.sh` writes a version containing `&` or `/` as itself. Before, the
  `&` was substituted with the matched line and the file came out as
  `BUILD_VERSION=3.0.6BUILD_VERSION=3.0.5beta`, and a `/` made `sed` fail while the script
  still printed that it had updated the value.
- `tools/build_version.sh` puts the tens of minutes in the build stamp. It was computed as
  `minute / 100`, always 0, so every build in an hour carried the same stamp.

- `tools/check_packages.sh` checks every package name in the build's lists against the
  Debian indexes the build uses, so a name that has left the archive is found before a
  build rather than hours into one. Two such names (`linux-headers-686-pae`,
  `linux-headers-marvell`) were found by hand on 31 December and are gone from the lists;
  run against trixie (main, contrib, non-free, non-free-firmware, amd64) the check reports
  every name in this tree as present. `tools/test_check_packages.sh` checks the checker.

Each has a check under `tools/test_config_copy.sh`, `tools/test_update_status.sh` and
`tools/test_build_version.sh`; all three pass on a clean checkout of `main`.

## What is known about the failure

- The live session comes up, and the login/desktop chain (`lingmo-dm` autologin ->
  `lingmo-session` -> `lingmo-aurora` on the HD 630) has been read end to end in this
  tree with no defect proven.
- The missing-executable-bit theory does **not** explain it: the build runner makes
  both hooks executable before running them.
- A Calamares handler for `lingmo-dm` is present in the fork, so a missing installer
  handler is not the explanation either.

Everything past that is inference until the machine itself says what it did. No ISO
has been built from this tree, nothing has been booted from one, and no install has
been attempted, so nothing here is a claim about how a built image behaves.

## What cannot be done from where this was written

- **Build the image.** The Debian live-build tree needs a Debian trixie host with the
  Lingmo live-build package. There is no such host reachable here.
- **Read the machine.** The failing boot is on the OptiPlex; its journal is not
  available from here.
- **File an issue.** The fork's Issues tab answers "Issue creation is restricted in
  this repository", so this file is the report instead.

## What would move it, in order

1. **The journal from a failing boot.** On the machine, after it fails to reach the
   desktop:

   ```
   journalctl -b -u lingmo-dm --no-pager | tail -100
   journalctl -b -p err --no-pager | tail -100
   ```

   Paste both here or in a file in this repo. The login loop is the one symptom that
   cannot be reasoned about from the source alone.
2. **A build host.** A Debian trixie machine (or VM) with the tree checked out is
   enough to produce a clean ISO; the build scripts and variant pointers are fixed and
   test-verified as recorded in INSTALL-BLOCKERS.md. Until an ISO is built from this
   tree, stages 4-8 of the tracker stay unproven.
3. **A place to record failures.** If Issues stay restricted, keep using this file:
   one section per attempt, with the date, the image, and the journal excerpt.

## State of the tree, in one line

Stages 1-3 have named fixes with evidence in the tracker; stage 4 (boot), stage 5
(session on the machine), stage 6 (installer module set) and stage 7 (installed
system) are read but unproven; stage 8 (install onto a disposable disk, then the
OptiPlex) needs the build host and the machine.
