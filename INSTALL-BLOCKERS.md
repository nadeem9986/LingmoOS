# Install blockers — running list

The work is done in this order. Nothing is "done" until stage 8 passes on a built
image. "Code-verified" means the file was read and, where it is a script, checked
with `bash -n` or `sh -n`. "Test-verified" means a checked-in test ran green
against the committed tree. No ISO has been built, nothing has been booted, and no
install has been attempted, so nothing below is a claim about how an image behaves.

| Stage | Area | State |
|---|---|---|
| 1 | Build scripts: file modes, path resolution, variant pointers, debootstrap options | variant pointer, script paths, debootstrap options and hook modes fixed; `build.sh` itself still committed non-executable |
| 2 | Live image contents: package lists, Xwayland, firmware, locale | Xwayland fixed; every package name now resolved against the configured archives; firmware/locale not audited |
| 3 | Layer images: hook producing `core.lm/*.img` and the module manifest | default fixed; hook mode is not the defect it was reported as; not run |
| 4 | Boot: GRUB, kernel/initrd, `live-media-path`, `module=core` | not audited |
| 5 | Session: `lingmo-dm` autologin, `lingmo-session`, `lingmo-aurora` on the HD 630 | chain read end to end, no defect proven; the login loop needs the machine's journal |
| 6 | Installer: Calamares modules, unpackfs against the nine layers, cleanup | Xwayland fixed; module set not audited |
| 7 | Installed system: OOBE account creation, autologin switch, reboot into the desktop | installer source read; its test suite now actually runs (see below); not installed |
| 8 | Full run: install onto a disposable disk, then the OptiPlex | needs a build host |

## Fixed, and how it was verified

- **Installer tests can find the installer in the monorepo** (commit
  `2d878a3d`, 2026-12-16). `system/installation-config/tests/test_installed_system.py`
  looked for the installer repo next to the installer-config repo, which is the flat
  builder workspace layout. In this monorepo that sibling is `system/installation`, so
  the packagechooser catalog check globbed an empty list and passed without checking a
  single catalog, and the displaymanager test died with `FileNotFoundError`. The tests
  now resolve the sibling by workspace name and fall back to the monorepo name, and the
  catalog check asserts it found something. Test-verified on the committed tree: before,
  5 tests passed and 1 errored, with 0 of 81 `calamares_*.ts` catalogs checked; after,
  6 pass with 80 catalogs checked (81 found, `ja-Hira` skipped by the test). Removing
  `name[de]` from `packagechooser.conf` now fails the suite, and a simulated flat
  workspace checkout still passes, so the builder layout is unchanged.
- **The builder's kernel-config test matches the tree it ships with** (commit
  `ba6851ce`, 2026-12-16). `utils/builder/tests/kernel-config-test.py` asserted a
  superseded design: an amd64 `--linux-flavours 6.18.62-lingmo` pin, the exact
  `linux-image-6.18.62-lingmo` / `linux-headers-6.18.62-lingmo` packages, and an archive
  line of `deb [arch=amd64] ... stable main`. `auto/config` now leaves amd64 on Debian's
  kernel meta packages and the archive line is `unstable main`, so the test failed with
  `ValueError` on the tree it shipped with. It now asserts what the tree does and keeps
  the architecture gating covered. Test-verified: amd64, i386 and arm64 all pass, and all
  four builder tests pass from a fresh export of the commit.
- **Both debootstrap options are kept** (commit `1d9a7523`, 2026-12-15). Run with the
  real `auto/config` and the packaged Lingmo live-build
  `1:20250505+deb13u1+lingmo1` on Trixie amd64 "everything", with only the codename
  lookup stubbed: before the fix the generated `config/common` kept only the package
  includes, after it also carries the explicit Debian archive keyring, and that is the
  only difference in the generated config. Not a proved bootstrap or signature failure.
- **The live variant name reaches `auto/config`** (commit `5a644d13`, 2026-12-14). One
  changed line strips the `variant-` prefix; clean exported source, real scripts with
  package probes, mirror and ISO build stubbed: default and everything copied the
  expected package lists byte-for-byte, minimal excluded everything, an unknown variant
  exited 1.
- **Script paths and variant pointers** (`scripts/build.sh`): `.getopt.sh` and
  `tools/build_version.sh` are loaded relative to the script, `variant_config_dir()`
  resolves the `variant-default` pointer to `variant-everything`, an unknown variant
  exits non-zero, and non-default image names keep their hyphen.
- **The layer list, across the two repositories** (stage 6, partly): the hook's `ORDER`
  and Calamares' `unpackfs.conf` agree on all nine layers (system firmware kernel desktop
  lingmo apps vendor device misc), on the directory `core.lm` and on the module name
  `core`. That agreement is now checked rather than trusted: `tools/check_layer_names.sh`
  reads both files and fails on a layer one side has and the other does not, or on a
  different directory, and `tools/test_layer_names.sh` covers each of those drifts, 10/10.
  What this does not cover is whether Calamares actually installs the unpacked layers
  correctly, which needs the machine.
- **Package names against trixie** (`package-lists/`): every name in
  `hardware-support.list.chroot` (22: firmware, X11, wireless) resolves in trixie, checked
  against `packages.debian.org/trixie/<name>` on 31 Dec 2026. Two names in
  `linux-headers.list.chroot` did not: `linux-headers-686-pae` (i386) and
  `linux-headers-marvell` (armel), and trixie has no `linux-image-686-pae` either, so both
  blocks are removed rather than left to fail an i386 or armel build at apt. The amd64,
  arm64 and armhf names all resolve. Only names are checked, not their dependencies or the
  packages they pull in.
- **Xwayland in the live image** (`package-lists/hardware-support.list.chroot`):
  `xwayland` and `x11-xserver-utils` are declared explicitly, because
  `--apt-recommends false` was dropping the X11 server Calamares needs when it runs as
  root. Both names resolve in the archives (see below). Not built.
- **Layer hook default** (`hooks/live/20-make-layer-images.binary`): the hook defaults to
  `LINGMO_LAYERED_ROOTFS=yes` like `build.sh` and the README, and an explicit `no` prints
  a warning that the image cannot be installed. Not run.
- **The package manifest is kept with the image** (commit `2b46e031`, 2026-12-17). `build.sh`
  moved only the ISO and the build log, so a built image carried no record of its own
  contents. It now also moves `live-image-<arch>.packages` and `.contents` next to the
  image, each only when it exists: live-build skips the manifest when the chroot
  filesystem is `none` (armel and armhf here) and only writes `.contents` when the
  checksums stage runs. Exercised the committed lines under `set -e` with both files,
  one file, and neither. This is what makes a kernel or firmware claim checkable from
  an image rather than from package lists.
- **Package names resolve against the configured archives** (checked 2026-12-16). Every
  entry in `lingmo-config/*/package-lists/*.list.*` was compared with the amd64 package
  indexes of Debian trixie main/contrib/non-free/non-free-firmware and the Lingmo
  `unstable` archive (576 packages). Nothing is missing once three kinds of line are set
  aside: apt source lines in `archives/`, the `! Packages Priority standard` directive in
  `standard.list.chroot`, and entries gated by `#if ARCHITECTURES` (`linux-headers-686-pae`,
  `-arm64`, `-marvell`, `-armmp`, `-armmp-lpae`, `grub-efi-arm64`,
  `shim-helpers-i386-signed`, `shim-helpers-arm64-signed`). live-build expands those
  conditionals itself (`share/live/build/functions/packagelists.sh`, `Expand_packagelist`),
  and `binary_package-lists` uses the same expander, so the arm64 and i386 entries never
  reach an amd64 build. The Lingmo archive serves `Packages`, `.gz` and `.bz2` but no
  `.xz`; apt falls back to `.gz`, so this costs a 404, not a failure.

## Corrected or withdrawn findings

- **Hook file modes are not the reason a hook is skipped.** `build.sh` and
  `20-make-layer-images.binary` are committed `100644`, and an earlier version of this
  file called that the cause of the missing layered rootfs. The packaged live-build
  `chroot_hooks` does `chmod +x chroot/root/<hook>` (line 71) and `binary_hooks` does
  `chmod +x <hook>` (line 46) before running them, so a `100644` hook still runs. What the
  mode does prove is that `./build.sh` fails on a fresh checkout unless something chmods
  it, which the CI recipe does to its staged copy. Whether the layers are produced is
  still unproven either way.
- **Unknown display manager / double account.** Rejected. The installer source has the
  `DMlingmodm` display-manager module and its Calamares sequence deliberately omits the
  `users` module; the installed-system test above covers both.
- **Broadcom firmware conflict.** Still a hypothesis, not a defect. `firmware-brcm80211`
  and `broadcom-sta-dkms` are both listed and nothing ships a `modprobe.d` file, but two
  package names do not establish which module claimed the card, which was loaded when it
  failed, or that they caused it. No blacklist goes in on this evidence.
- **Greeter/login loop.** Not diagnosed. It needs the OptiPlex's own journal
  (`journalctl -b -u lingmo-dm`, plus the `lingmo-session` journal).

## Open defects

### 1. `build.sh` is committed non-executable

`git ls-files -s` reports mode 100644 for `utils/builder/scripts/build.sh`, so
`./build.sh` fails with "Permission denied" on a fresh checkout. This is a real
usability defect for anyone building by hand; it is not a build defect once anything
chmods the file, and it says nothing about the image. The GitHub web editor cannot set
the executable bit, so this needs a real `git push` with a mode change. Until then run it
as `bash build.sh`.

The hooks under `lingmo-config/common/hooks/live/` had the same missing bit, and there
the effect is worse: `git ls-files -s` reports 100644 for `20-make-layer-images.binary`
and `lingmo-hacks.chroot`, and live-build runs a hook only when it is executable. A
skipped layer hook leaves the medium with a single `filesystem.squashfs` while GRUB boots
with `module=core live-media-path=core.lm` and Calamares' `unpackfs.conf` needs the
`core.lm/*.img` layers: live boot survives, the install does not. That half is fixed in
the tree without needing a push - `tools/ensure_hook_modes.sh` sets the bit on every file
under `*/hooks/*` that lost it, and `build.sh` runs it before `lb config`. Verified
against this tree: both hooks were 644, running the script made both executable, and
`tools/test_hook_modes.sh` covers the fix, the file it must leave alone, the second run
that finds nothing and the wrong-path error, 9/9. Not exercised by a real build.

## Not audited, and what would settle each

- Stage 4 (GRUB, kernel/initrd, `live-media-path`, `module=core`): read the generated
  `config/bootloaders` and the built ISO's `boot/grub/grub.cfg`.
- Stage 6 (Calamares module set and unpackfs against the nine layers): read
  `calamares/settings.conf` against `unpackfs.conf` and the layer names the hook writes.
- Stage 7 (OOBE): the installer source is read and its tests run; what the first boot
  does after `sources-final` needs an installed system.
- A duplicated `source` line in the GRUB configuration is noted but not demonstrated to
  break anything.

## Test limits

- No ISO has been built from this tree, so every claim above is about source and tests.
- A native clean build was attempted in this sandbox and blocked by the environment, not
  by these files: Debian Trixie debootstrap downloaded packages but failed extraction with
  `tar: ./usr/sbin/unix_chkpwd: Cannot change ownership to uid 0, gid 42: Invalid
  argument`, and attaching a disposable loop image failed with `Permission denied`, with
  device-node creation `Operation not permitted`.
- Software QEMU with OVMF did reach a UEFI shell with a blank sparse qcow2 target and
  accepted a virtual reset, so a virtual install target is reachable in principle. No
  Lingmo ISO and no Lingmo guest has been booted, there is no KVM in this environment,
  and a build inside a software-emulated guest was not attempted.

## Process notes

- Issues are disabled on this fork: the API answers `HTTP 410 Issues has been disabled in
  this repository`. Until they are enabled in Settings, this file is the issue list.
- The GitHub web upload widget stores an uploaded file under a counter-prefixed name
  instead of replacing the target path, so uploads cannot edit an existing file. Use the
  edit page for existing files and the create-file page for new ones; with a token, use a
  real push.
