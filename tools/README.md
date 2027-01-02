# tools

Scripts that run around a Lingmo live-build: three checks that catch the failures which
would otherwise surface hours in, or on the installed machine, and three helpers the build
scripts call. Each check has a `test_*.sh` next to it; run the test before trusting the
check.

## The checks

| script | what it catches | run it |
| --- | --- | --- |
| `ensure_hook_modes.sh` | live-build skips a hook that is not executable, so the layered rootfs is never written and the medium cannot be installed. Sets the bit before `lb config` copies the hooks. | `bash tools/ensure_hook_modes.sh` |
| `check_layer_names.sh` | the layer list the hook writes and the list Calamares unpacks live in two repositories; this says whether they still agree. | `bash tools/check_layer_names.sh` |
| `check_packages.sh` | a package name in the build's lists that the archive no longer has. apt stops the whole build on the first one. | `bash tools/check_packages.sh /path/to/*.Packages` |
| `test_boot_append.sh` | the live boot arguments no longer matching the medium: with the layered rootfs off the medium has one `filesystem.squashfs`, and arguments that still name `core.lm` send live-boot to a directory that is not there. | `bash tools/test_boot_append.sh` |

`check_packages.sh` needs the Debian `Packages` indexes for every component the build
enables, so it is not run by `build.sh`; fetch them first, then run it:

```bash
for c in main contrib non-free non-free-firmware; do
  curl -sSL -o "/tmp/$c.xz" "https://deb.debian.org/debian/dists/trixie/$c/binary-amd64/Packages.xz" &&
  xz -dc "/tmp/$c.xz" > "/tmp/$c.Packages"
done
bash tools/check_packages.sh /tmp/*.Packages
```

## The build helpers

| script | what it does |
| --- | --- |
| `build_version.sh` | writes and prints the build stamp, tens of minutes included. |
| `update_status.sh` | writes a version into `get_status.build.sa` without `sed` reading `&` or `/` in it as syntax. |
| `config.sh` | copies the tree's source directories into the package the build assembles. |
| `test.sh` | prints the build stamp `build_version.sh` generates. |

## Before a build

Run `ensure_hook_modes.sh` (the build does this itself), then `check_layer_names.sh`, then
`check_packages.sh` with the indexes above, then `test_boot_append.sh`. The four together cover
the failures this repository can see on its own. Boot, the session, the installer module set and the installed
system still need a machine; `INSTALL-REPORT.md` says what is proven and what is not.
