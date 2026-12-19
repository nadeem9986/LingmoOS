# SPDX-License-Identifier: GPL-3.0-or-later
"""The installer only runs if every module in the sequence resolves.

Calamares stops the whole install when a step cannot be loaded, and this
distribution has already been bitten by that: the changelog for 5.0.13 records
the dpkg-unsafe-io step failing because the helper scripts had no executable bit
and the command exited 126. These checks are static; nothing is installed.
"""
import re
from pathlib import Path
import unittest
import yaml

SOURCE = Path(__file__).resolve().parents[1]
MONOREPO = {"lingmo-installer": "installation"}


def sibling(name):
    """The installer repo, in a flat builder workspace or in the monorepo."""
    for directory in (SOURCE.parent / name, SOURCE.parent / MONOREPO.get(name, name)):
        if directory.is_dir():
            return directory
    raise FileNotFoundError(f"no sibling repo {name} next to {SOURCE}")


def sequence():
    settings = yaml.safe_load((SOURCE / "calamares/settings.conf").read_text())
    shown, executed = [], []
    for phase in settings["sequence"]:
        for key, target in (("show", shown), ("exec", executed)):
            for name in phase.get(key) or []:
                target.append(name)
    return shown, executed


def custom_modules():
    root = SOURCE / "calamares-modules"
    return {d.name: d for d in root.iterdir() if d.is_dir()}


class ModuleWiring(unittest.TestCase):
    def test_every_step_resolves(self):
        builtin = {d.name for d in (sibling("lingmo-installer") / "src/modules").iterdir() if d.is_dir()}
        custom = custom_modules()
        shown, executed = sequence()
        self.assertTrue(shown and executed, "the sequence must have both phases")
        for name in shown + executed:
            self.assertTrue(name in custom or name in builtin, f"{name} is neither a custom module nor a Calamares module")

    def test_custom_modules_describe_themselves(self):
        for name, directory in custom_modules().items():
            desc = directory / "module.desc"
            self.assertTrue(desc.exists(), f"{name} has no module.desc")
            text = desc.read_text()
            parsed = yaml.safe_load(text)
            self.assertEqual(parsed.get("name"), name, f"{name} must name itself in module.desc")
            interface = str(parsed.get("interface", ""))
            if interface == "python":
                self.assertTrue((directory / "main.py").exists(), f"{name} is a python module with no main.py")
            elif interface == "process":
                command = re.search(r'command:\s*"([^"]+)"', text).group(1)
                helper = SOURCE / "helpers" / Path(command.split()[0]).name
                self.assertTrue(helper.exists(), f"{name} runs {command}, which is not in helpers/")
                self.assertTrue(helper.stat().st_mode & 0o111, f"{helper.name} must be executable or Calamares exits 126")
            else:
                self.fail(f"{name} has an interface this test does not know: {interface}")

    def test_helpers_are_executable_and_installed(self):
        install = (SOURCE / "debian/install").read_text()
        self.assertIn("helpers/* usr/share/calamares/helpers", install)
        helpers = sorted(p for p in (SOURCE / "helpers").iterdir() if p.is_file())
        self.assertTrue(helpers, "the helpers directory must not be empty")
        for helper in helpers:
            self.assertTrue(helper.stat().st_mode & 0o111, f"{helper.name} must keep its executable bit in git")

    def test_every_custom_module_is_used_or_documented(self):
        # A module that exists but is not in the sequence is dead weight; say so rather
        # than let it drift.
        _, executed = sequence()
        for name in custom_modules():
            self.assertIn(name, executed, f"{name} is not in the install sequence")


if __name__ == "__main__":
    unittest.main()
