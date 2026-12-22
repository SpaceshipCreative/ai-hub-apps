# ---------------------------------------------------------------------
# Copyright (c) 2025 Qualcomm Technologies, Inc. and/or its subsidiaries.
# SPDX-License-Identifier: BSD-3-Clause
# ---------------------------------------------------------------------
"""Access the device this run targets."""

from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path

_ENV_NAME = "QAI_HUB_APPS_DEVICE_NAME"
_ENV_HTP_VERSION = "QAI_HUB_APPS_HEXAGON_VERSION"
_ENV_OS = "QAI_HUB_APPS_DEVICE_OS"
_ENV_CHIPSET = "QAI_HUB_APPS_CHIPSET"
_ENV_SOC_MODEL = "QAI_HUB_APPS_SOC_MODEL"

_DEVICE_TREE = Path("/proc/device-tree")


@dataclass(frozen=True)
class Device:
    name: str
    htp_version: str
    os: str
    chipset: str
    soc_model: int


# Laptops running Linux, by the SoC their device tree names:
# (Hexagon version, AI Hub chipset, QNN SoC model).
_LINUX_LAPTOP_SOCS = {
    "qcom,glymur": ("v81", "qualcomm-snapdragon-x2-elite", 88),
    "qcom,x1e80100": ("v73", "qualcomm-snapdragon-x-elite", 60),
    "qcom,x1p42100": ("v73", "qualcomm-snapdragon-x-plus-8-core", 60),
}


def _detect_host_device() -> Device | None:
    """Return the Snapdragon laptop this is running on, or None if not recognized."""
    try:
        compatible = (_DEVICE_TREE / "compatible").read_bytes()
        model = (_DEVICE_TREE / "model").read_bytes()
    except OSError:
        return None
    for soc in compatible.decode(errors="replace").split("\0"):
        if soc in _LINUX_LAPTOP_SOCS:
            htp_version, chipset, soc_model = _LINUX_LAPTOP_SOCS[soc]
            return Device(
                name=model.decode(errors="replace").rstrip("\0"),
                htp_version=htp_version,
                os="Linux",
                chipset=chipset,
                soc_model=soc_model,
            )
    return None


def get_current_device() -> Device | None:
    """Return the device this run targets, or None if it is not known.

    The values come from the ``QAI_HUB_APPS_*`` environment variables that
    ``qai-hub-apps run`` injects. When the app was not launched through it, a
    Snapdragon laptop running Linux is recognized from its device tree.
    """
    name = os.environ.get(_ENV_NAME)
    if name is None:
        return _detect_host_device()
    soc_model = os.environ.get(_ENV_SOC_MODEL)
    return Device(
        name=name,
        htp_version=os.environ.get(_ENV_HTP_VERSION, ""),
        os=os.environ.get(_ENV_OS, ""),
        chipset=os.environ.get(_ENV_CHIPSET, ""),
        soc_model=int(soc_model) if soc_model else 0,
    )
