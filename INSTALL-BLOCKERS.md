# Install blockers — running list

The work is done in this order. Nothing is "done" until stage 8 passes on a built
image. "Code-verified" means the file was read and, where it is a script, checked
with `bash -n` or `sh -n`; no ISO has been built and nothing has been booted.

| Stage | Area | State |
|---|---|---|
| 1 | Build scripts: file modes, path resolution, variant pointers, debootstrap options | partly fixed; one defect needs a real push |
| 2 | Live image contents: package lists, Xwayland, firmware, locale | Xwayland fixed, firmware/locale not audited |
| 3 | Layer images: hook producing `core.lm/*.img` and the module manifest | default fixed, not run |
| 4 | Boot: GRUB, kernel/initrd, `live-media-path`, `module=core` | not audited |
| 5 | Session: `lingmo-dm` autologin, `lingmo-session`, `lingmo-aurora` on the HD 630 | chain read end to end, no defect proven; the login loop needs the machine's journal |
| 6 | Installer: Calamares modules, unpackfs against the nine layers, cleanup | Xwayland fixed; module set not audited |
| 7 | Installed system: OOBE account creation, autologin switch, reboot into the desktop | not audited |
| 8 | Full run: install onto a disposable disk, then the OptiPlex | needs a build host |

## Open defects

### 1. `build.sh` and the layer hook are committed non-executable

`git ls-files -s` reports mode 100644 for both
`utils/builder/scripts/build.sh` and
`utils/builder/scripts/lingmo-config/common/hooks/live/20-make-layer-images.binary`.

`./build.sh` therefore fails with "Permission denied", and live-build only runs a
binary hook that is executable, so the layered rootfs is never produced. The medium
then holds a single `filesystem.squashfs` while GRUB boots with `module=core
live-media-path=core.lm` and Calamares' `unpackfs.conf` needs nine
`core.lm/*.img` layers. Live boot survives (live-boot falls back to listing
`*.squashfs` when there is no module manifest); the installer does not.

Fix: `chmod +x` both files and commit the mode change. The GitHub web editor cannot
set the executable bit, so this needs a real `git push`.

## Fixed, and how it was verified

- **Script paths and variant pointers** (`scripts/build.sh`, commit "fix(builder):
  resolve script paths and variant pointers from the repo root"): `.getopt.sh` and
  `tools/build_version.sh` are loaded relative to the script instead of the working
  directory, `variant_config_dir()` resolves the `variant-default` pointer file to
  `variant-everything`, an unknown variant now exits non-zero instead of printing a
  line, and non-default image names keep their hyphen. Verified by reading the file
  back at its path (byte-identical to the reviewed copy), `bash -n`, and exercising
  `variant_config_dir()` in a harness against a fake config tree. Not built.
- **Xwayland in the live image** (`package-lists/hardware-support.list.chroot`):
  `xwayland` and `x11-xserver-utils` are now declared explicitly, because
  `--apt-recommends false` was dropping the X11 server that Calamares needs when it
  runs as root. Verified by reading the file back and grepping for the packages.
  Not built, and the package names have not been resolved against the trixie mirror.
- **Layer hook default** (`hooks/live/20-make-layer-images.binary`): the hook now
  defaults to `LINGMO_LAYERED_ROOTFS=yes` like `build.sh` and the README, and an
  explicit `no` prints a warning that the image cannot be installed. Verified by
  reading it back and `sh -n`. Not run.

## Audited, no defect found

- The session chain `lingmo-wayland-session` -> `lingmo-session` -> `lingmo-aurora`
  is coherent: `lingmo-wayland.desktop` installs into `/usr/share/wayland-sessions`,
  the DM resolves the session id as the file name without `.desktop`
  (`lingmo-wayland`), and `/etc/lingmo-dm.conf` uses the keys the DM reads
  (`[Autologin] User` / `Session`). `XwaylandEnvironment` times out and continues
  without X11, so a missing Xwayland delays the desktop but does not kill the
  session. Why `lingmo-aurora` exits on the OptiPlex cannot be settled without that
  machine's journal (`journalctl -b -u lingmo-dm` and the `lingmo-session` journal).

## Process notes

- Issues are disabled on this fork: the API answers `HTTP 410 Issues has been
  disabled in this repository`. Until they are enabled in Settings, this file is the
  issue list.
- The GitHub web upload widget stores an uploaded file under a counter-prefixed name
  instead of replacing the target path, so uploads cannot edit an existing file. Use
  the edit page for existing files and the create-file page for new ones; with a
  token, use a real push.
