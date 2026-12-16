#!/usr/bin/env python3
"""Exercise auto/config without network, root, live-build or an ISO build."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
for arch in ("amd64", "i386", "arm64"):
    with tempfile.TemporaryDirectory(prefix="lingmo-kernel-config-") as directory:
        work = Path(directory)
        shutil.copytree(ROOT / "scripts/lingmo-config/common", work / "lingmo-config/common")
        (work / "lingmo-config/variant-minimal").mkdir()
        (work / "bin").mkdir()
        (work / "live-build/data/debian-cd/trixie").mkdir(parents=True)
        mocks = {
            "wget": "#!/bin/sh\nprintf 'Codename: trixie\\n'\n",
            "lb": "#!/usr/bin/python3\nimport json,sys\nfrom pathlib import Path\nPath('lb-args.json').write_text(json.dumps(sys.argv[1:]))\n",
        }
        for name, content in mocks.items():
            path = work / "bin" / name
            path.write_text(content)
            path.chmod(0o755)
        env = dict(os.environ, PATH=str(work / "bin") + ":" + os.environ["PATH"],
                   LIVE_BUILD=str(work / "live-build"))
        subprocess.run(["bash", str(ROOT / "scripts/auto/config"), "--architectures", arch,
                        "--variant", "minimal"], cwd=work, env=env, check=True, stdout=subprocess.DEVNULL)
        args = json.loads((work / "lb-args.json").read_text())
        # amd64 installs Debian's kernel meta package from the package lists, so
        # auto/config does not pin a flavour there; i386 still needs 686-pae.
        if arch == "i386":
            assert args[args.index("--linux-flavours") + 1] == "686-pae"
        else:
            assert "--linux-flavours" not in args
        selected = []
        for path in (work / "config/package-lists").glob("*.list.chroot"):
            enabled = True
            for line in path.read_text().splitlines():
                if line.startswith("#if ARCHITECTURES "):
                    enabled = arch in line.split()[2:]
                elif line == "#endif":
                    enabled = True
                elif enabled and line and not line.startswith("#"):
                    selected.append(line)
        # The lists gate kernel packages on the target architecture, and the
        # live-build #if ARCHITECTURES blocks must keep them out of other images.
        if arch == "amd64":
            for package in ("linux-image-amd64", "linux-headers-amd64", "gcc-14"):
                assert package in selected, package
            assert "linux-headers-686-pae" not in selected
            assert "linux-headers-arm64" not in selected
        elif arch == "i386":
            assert "linux-headers-686-pae" in selected
            assert "linux-image-amd64" not in selected
        else:
            assert "linux-headers-arm64" in selected
            assert "linux-image-amd64" not in selected
        for stage in ("chroot", "binary"):
            source = (work / f"config/archives/lingmo.list.{stage}").read_text()
            assert "deb https://r2packages.lingmo.org unstable main" in source
        print(f"{arch}: kernel config passed")
