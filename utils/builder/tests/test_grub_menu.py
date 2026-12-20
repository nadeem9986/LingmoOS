# SPDX-License-Identifier: GPL-3.0-or-later
"""The GRUB menu the image ships.

auto/config copies lingmo-config/common over config/, so the file checked here
is the one binary_grub_cfg finds as config/bootloaders/grub-pc/grub.cfg and
copies over the stock template. This runs the same substitutions the build
script runs and then reads the result the way GRUB will: one theme, one entry
per label, a test that GRUB's `[` can actually evaluate, and no placeholder
left behind. It does not build or boot anything.
"""
import re
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
GRUB_DIR = ROOT / 'scripts/lingmo-config/common/bootloaders/grub-pc'
MENU = GRUB_DIR / 'grub.cfg'
MEMTEST = GRUB_DIR / 'memtest.cfg'

# What binary_grub_cfg substitutes into ${_TARGET}/*.cfg, with the values a
# lingmo-rolling amd64 build produces.
VALUES = {
    'KERNEL_LIVE': '/core.lm/vmlinuz-6.1.0-lingmo-amd64',
    'INITRD_LIVE': '/core.lm/initrd.img-6.1.0-lingmo-amd64',
    'APPEND_LIVE': 'boot=live components findiso=${iso_path} quiet splash',
    'APPEND_VERIFY_CHECKSUMS': 'boot=live components findiso=${iso_path} verify-checksums',
    'LB_BOOTAPPEND_LIVE': 'boot=live components quiet splash',
    'LB_BOOTAPPEND_LIVE_FAILSAFE': 'boot=live components noapic noapm nodma nomce',
    'KERNEL_GI': '/install/gtk/vmlinuz',
    'INITRD_GI': '/install/gtk/initrd.gz',
    'APPEND_GI': 'vga=788 --- quiet',
    'KERNEL_DI': '/install/vmlinuz',
    'INITRD_DI': '/install/initrd.gz',
    'APPEND_DI': 'vga=normal --- quiet',
    'MEMTEST_DIR': '/core.lm',
    'MEMTEST_BIN': '/core.lm/memtest.bin',
    'MEMTEST_VERSION': '6.10',
    'FLAVOUR_LIVE': 'amd64',
    'ENABLE_INSTALL_MENU': 'false',
    'ENABLE_MEMTEST': 'true',
    'ENABLE_VERIFY_CHECKSUMS': 'true',
}


def rendered(text=None, path=None):
    """A menu file after the build script's substitutions."""
    text = (path or MENU).read_text() if text is None else text
    for key, value in VALUES.items():
        text = text.replace('@%s@' % key, value)
    text = text.replace('//', '/')
    text = re.sub(r'\\ ', ' ', text)
    return text


class GrubMenu(unittest.TestCase):
    def test_no_placeholder_survives(self):
        left = sorted(set(re.findall(r'@[A-Z_]+@', rendered())))
        self.assertEqual(left, [], f'unsubstituted placeholders reach the image: {left}')

    def test_theme_is_sourced_once(self):
        # config.cfg runs theme.cfg, terminal_output and the boot chime, so a
        # second source of it plays the chime twice and re-runs the terminal
        # setup in the middle of the menu.
        body = [line.strip() for line in rendered().splitlines()]
        count = body.count('source /boot/grub/config.cfg')
        self.assertEqual(count, 1, f'config.cfg is sourced {count} times')

    def test_conditions_use_one_operator(self):
        # GRUB's `[` evaluates a single unary or binary operator; `-a` and `-o`
        # are not part of it, so the branch under them never runs.
        for number, line in enumerate(rendered().splitlines(), 1):
            stripped = line.strip()
            if not stripped.startswith('if '):
                continue
            condition = stripped.split('; then')[0]
            words = re.split(r'\s+', condition)
            for operator in ('-a', '-o'):
                self.assertNotIn(operator, words,
                                 f'line {number}: GRUB if/[ takes one operator, not {operator}: {stripped}')

    def test_entry_labels_are_unique(self):
        labels = re.findall(r'^\s*(?:submenu|menuentry)\s+[\'"](.+?)[\'"]', rendered(), re.M)
        seen = {}
        for label in labels:
            seen[label] = seen.get(label, 0) + 1
        duplicates = {k: v for k, v in seen.items() if v > 1}
        self.assertEqual(duplicates, {}, f'the same label appears twice in the menu: {duplicates}')

    def test_braces_balance(self):
        depth = 0
        for number, line in enumerate(rendered().splitlines(), 1):
            stripped = line.strip()
            if stripped.startswith('#'):
                continue
            depth += stripped.count('{') - stripped.count('}')
            self.assertGreaterEqual(depth, 0, f'line {number}: closing brace with nothing open')
        self.assertEqual(depth, 0, 'unbalanced braces in the menu')

    def test_memtest_entry_is_guarded_by_the_build_flag(self):
        # ENABLE_MEMTEST is true only when binary/<live dir>/memtest* exists, so
        # an unguarded entry would point at a file the image does not have.
        text = rendered()
        found = re.search(r'if (true|false); then\s*\nmenuentry \'Memory test\'', text)
        self.assertIsNotNone(found, 'the Memory test entry should sit under if @ENABLE_MEMTEST@')

    def test_memtest_file_also_uses_one_operator_and_computed_paths(self):
        # grub.cfg sources this file on PC, so its own condition has to be one
        # GRUB can evaluate and its paths have to be the ones the build fills in.
        text = rendered(path=MEMTEST)
        for number, line in enumerate(text.splitlines(), 1):
            stripped = line.strip()
            if stripped.startswith('if ') or stripped.startswith('elif '):
                words = re.split(r'\s+', stripped.split('; then')[0])
                for operator in ('-a', '-o'):
                    self.assertNotIn(operator, words,
                                     f'memtest.cfg line {number}: GRUB if/[ takes one operator, not {operator}')
        raw = MEMTEST.read_text()
        self.assertIn('@MEMTEST_BIN@', raw, 'memtest.cfg should use the path the build computes')
        for hardcoded in ('/boot/memtest', '/boot/memtest.bin', '/boot/memtest.efi'):
            self.assertNotIn(hardcoded, text,
                             f'memtest.cfg hardcodes {hardcoded}, but the live directory is configurable')
        # The branches are exclusive at runtime: one of them is taken, the
        # others are skipped, so the menu still shows a single memory entry.
        self.assertEqual(text.count('elif '), 1,
                         'the two PC memory branches should be exclusive with elif')

    def test_memtest_uses_the_computed_path(self):
        raw = MENU.read_text()
        self.assertIn('@MEMTEST_BIN@', raw, 'the memtest entry should use the path the build computes')
        self.assertNotIn('/core.lm/memtest.bin', raw,
                         'a hardcoded live directory breaks when LB_LIVE_DIR changes')


if __name__ == '__main__':
    unittest.main()
