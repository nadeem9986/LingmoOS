# IMPROVEMENTS

Mistakes made while working on this fork, and the check that catches each one
next time. Read this before pushing anything here.

## 1. A fix was pushed without being built

- **Mistake:** the file-manager D-Bus service fix and the installer password
  minimum went to `main` and the report did not say plainly that neither had
  been compiled. No Qt6 was installed on the machine that wrote them.
- **Cause:** "the change is small" was treated as "the change is safe".
- **Check:** before pushing, state for every change whether it was verified by
  running something or only by reading it. If nothing could be run, that line
  goes first in the report.

## 2. Two scripts in the builder shipped without the executable bit

- **Mistake:** `scripts/build.sh` and
  `scripts/lingmo-config/common/hooks/live/20-make-layer-images.binary` are
  committed as mode 644. `./build.sh` fails with "Permission denied", and
  live-build skips a binary hook that is not executable, so no
  `core.lm/*.img` layers are produced even though GRUB boots with
  `module=core` and Calamares' `unpackfs.conf` expects nine layers.
- **Cause:** the files were added through a path that does not carry the mode
  bit, and nothing looked at the mode afterwards.
- **Check:** `git ls-files -s utils/builder/scripts` must show `100755` for
  every `.sh` and for the hooks under `hooks/live/*.binary`. The GitHub web
  editor cannot set the bit, so this one needs a local `chmod +x` and a real
  push.

## 3. The live image shipped without Xwayland

- **Mistake:** the 5.0 unstable image had no `xwayland`. `auto/config` passes
  `--apt-recommends false`, so the X11 server only arrived as a Recommends of
  another package and never got installed. Calamares runs as root, cannot use
  the user's Wayland socket, falls back to xcb, and finds no X server:
  "could not load the Qt platform plugin xcb".
- **Cause:** the session's X11 compatibility server was left to a transitive
  Recommends dependency.
- **Check:** `grep -r xwayland utils/builder/scripts/lingmo-config/common/package-lists/`
  must match, and a booted live system must have `/usr/bin/Xwayland`.

## 4. A variant pointer file was treated as a variant directory

- **Mistake:** `lingmo-config/variant-default` is a one-line pointer file, but
  `build.sh` tested it with `[ -d ]` and only printed an error, then carried on.
  The variant check failed, the package list for the variant was never
  applied, and the build still reported success.
- **Cause:** the pointer file and the directory it names are two different
  spellings of the same variant, and only one of them was handled.
- **Check:** `scripts/build.sh` now resolves the variant through
  `variant_config_dir()` and exits non-zero when it cannot, so run
  `build.sh --variant default --get-image-path` after touching variant
  handling.

## 5. The layer hook disagreed with its own documentation

- **Mistake:** the hook defaulted to `LINGMO_LAYERED_ROOTFS=no` while
  `build.sh` and the README both default it to `yes`. A build started without
  `build.sh` produced a single `filesystem.squashfs` while the boot parameters
  and the installer still expected `core.lm/*.img`.
- **Cause:** the default lived in two places.
- **Check:** `grep -rn 'LINGMO_LAYERED_ROOTFS' utils/builder` must show the same
  default in `build.sh`, the hook and the README.
