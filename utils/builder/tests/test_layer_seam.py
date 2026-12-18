# SPDX-License-Identifier: GPL-3.0-or-later
"""The seam between the layer hook, the kernel command line and Calamares.

Three files have to agree or the installer silently looks in the wrong place:
the hook writes the layers into binary/<dir>/, auto/config puts that same <dir>
on the kernel command line as live-media-path, and unpackfs.conf reads the
layers back from /run/live/medium/<dir>/. This checks the names, the layer set
and the directory, without building anything.
"""
import re
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
HOOK = ROOT / 'scripts/lingmo-config/common/hooks/live/20-make-layer-images.binary'
CONFIG = ROOT / 'scripts/auto/config'
BUILD = ROOT / 'scripts/build.sh'
UNPACK = ROOT.parents[1] / 'system/installation-config/calamares/modules/unpackfs.conf'


def default_dir(text, pattern):
    """The fallback directory in an ${LB_LIVE_DIR:-...} style expansion."""
    found = re.search(pattern, text)
    assert found, f'no default directory found for {pattern!r}'
    return found.group(1)


class LayerSeam(unittest.TestCase):
    def test_build_script_sets_the_directory_and_module(self):
        build = BUILD.read_text()
        self.assertIn('export LB_LIVE_DIR="${LB_LIVE_DIR:-core.lm}"', build)
        self.assertIn('export LINGMO_LAYER_MODULE="${LINGMO_LAYER_MODULE:-core}"', build)

    def test_hook_and_kernel_command_line_use_the_same_directory(self):
        hook_dir = default_dir(HOOK.read_text(), r'LIVE_DIR="\$\{LB_LIVE_DIR:-([^}]+)\}"')
        config_dir = default_dir(CONFIG.read_text(), r'live-media-path=\$\{LB_LIVE_DIR:-([^}]+)\}')
        self.assertEqual(hook_dir, 'core.lm', 'the hook must write where unpackfs reads')
        self.assertEqual(config_dir, hook_dir, 'live-media-path must name the hook directory')

    def test_module_name_is_core(self):
        hook = HOOK.read_text()
        self.assertIn('MODULE="${LINGMO_LAYER_MODULE:-core}"', hook)
        self.assertIn('module=${LINGMO_LAYER_MODULE:-core}', CONFIG.read_text())

    def test_unpackfs_reads_every_layer_the_hook_writes(self):
        order = re.search(r'^ORDER="([^"]+)"', HOOK.read_text(), re.M)
        self.assertIsNotNone(order, 'the hook must declare its layer order')
        layers = order.group(1).split()
        self.assertEqual(layers, ['system', 'firmware', 'kernel', 'desktop', 'lingmo', 'apps', 'vendor', 'device', 'misc'])
        sources = re.findall(r'source:\s*"([^"]+)"', UNPACK.read_text())
        self.assertTrue(sources, 'unpackfs must list its sources')
        listed = [Path(s).stem for s in sources]
        self.assertEqual(sorted(listed), sorted(layers), 'unpackfs and the hook must name the same layers')
        for source in sources:
            self.assertEqual(Path(source).parent.name, 'core.lm', f'{source} must sit in the hook directory')
            self.assertEqual(Path(source).parent.parent.as_posix(), '/run/live/medium')

    def test_base_layers_are_not_optional(self):
        # A missing base layer must fail loudly; only the add-on layers may be skipped.
        text = UNPACK.read_text()
        blocks = re.findall(r'source:\s*"([^"]+)"(.*?)(?=source:|$)', text, re.S)
        optional = {Path(src).stem for src, rest in blocks if 'optional: true' in rest}
        self.assertEqual(optional, {'firmware', 'apps', 'vendor', 'device'})


if __name__ == '__main__':
    unittest.main()
