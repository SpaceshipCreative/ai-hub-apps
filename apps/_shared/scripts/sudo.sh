#!/usr/bin/env bash
# ---------------------------------------------------------------------
# Copyright (c) 2025 Qualcomm Technologies, Inc. and/or its subsidiaries.
# SPDX-License-Identifier: BSD-3-Clause
# ---------------------------------------------------------------------
# Description: Sets $SUDO for privileged commands on a host or in a container.
#
# SUDO="sudo" when running as a non-root user with sudo available,
# otherwise SUDO="". Docker containers typically run as root without sudo
# installed, so this lets the same scripts run in containers and on a host.
# Source this before any privileged commands.
#
# A SUDO already set in the environment is kept, so a desktop without sudo rights
# in the terminal can use a graphical prompt instead: SUDO=pkexec ./launch.sh
#
# Usage: source sudo.sh
# ---------------------------------------------------------------------
export SUDO="${SUDO:-}"
if [ -z "$SUDO" ] && [ "$(id -u)" -ne 0 ] && command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
fi
