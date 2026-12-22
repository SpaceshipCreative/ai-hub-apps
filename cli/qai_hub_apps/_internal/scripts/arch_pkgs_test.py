# ---------------------------------------------------------------------
# Copyright (c) 2025 Qualcomm Technologies, Inc. and/or its subsidiaries.
# SPDX-License-Identifier: BSD-3-Clause
# ---------------------------------------------------------------------
"""Every system package an Ubuntu app installs must have an Arch Linux answer."""

import re
import subprocess
from pathlib import Path

import pytest

APPS_ROOT = Path(__file__).resolve().parents[4] / "apps"
ARCH_UTILS = APPS_ROOT / "_shared" / "scripts" / "arch_utils.sh"
INSTALL_SCRIPTS = sorted(APPS_ROOT.glob("*_ubuntu_py/install_runtime.sh"))


def _arch_pkgs_for(package: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["bash", "-c", f'. "{ARCH_UTILS}"; arch_pkgs_for "$1"', "_", package],
        capture_output=True,
        text=True,
        check=False,
    )


@pytest.mark.bundler_unit
@pytest.mark.parametrize("script", INSTALL_SCRIPTS, ids=lambda p: p.parent.name)
def test_app_packages_have_an_arch_mapping(script: Path) -> None:
    text = script.read_text().replace("\\\n", " ")
    calls = re.findall(r"^install_apt_pkgs? (.+)$", text, re.MULTILINE)
    packages = " ".join(calls).split()
    assert packages
    unmapped = [p for p in packages if _arch_pkgs_for(p).returncode != 0]
    assert unmapped == []


@pytest.mark.bundler_unit
@pytest.mark.parametrize("script", INSTALL_SCRIPTS, ids=lambda p: p.parent.name)
def test_apps_do_not_call_apt_directly(script: Path) -> None:
    assert "apt-get" not in script.read_text()
    assert "apt-add-repository" not in script.read_text()


@pytest.mark.bundler_unit
def test_unknown_package_is_an_error() -> None:
    result = _arch_pkgs_for("no-such-package")
    assert result.returncode != 0
    assert "no-such-package" in result.stderr
