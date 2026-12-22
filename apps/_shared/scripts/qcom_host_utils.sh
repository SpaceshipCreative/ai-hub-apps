#!/usr/bin/env bash
# ---------------------------------------------------------------------
# Copyright (c) 2025 Qualcomm Technologies, Inc. and/or its subsidiaries.
# SPDX-License-Identifier: BSD-3-Clause
# ---------------------------------------------------------------------
# Description: Qualcomm host (driver) package installation for Ubuntu and Arch devices.
#
# These packages live on the host, not in the app container: they provide the
# Adreno/FastRPC user-space drivers that talk to the kernel.
#
# Functions:
#   qcom_host_libcdsprpc
#       Echo the path to libcdsprpc.so, or nothing if it is not installed.
#   install_qcom_host_pkgs
#       Install the host packages after a single user consent prompt. A no-op
#       when libcdsprpc.so is already present. Errors on non-arm64 hosts.
#
# Usage: source qcom_host_utils.sh
# ---------------------------------------------------------------------
_QCOM_HOST_UTILS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$_QCOM_HOST_UTILS_DIR/sudo.sh"
# shellcheck disable=SC1091
source "$_QCOM_HOST_UTILS_DIR/apt_utils.sh"
# shellcheck disable=SC1091
source "$_QCOM_HOST_UTILS_DIR/interactive.sh"
# shellcheck disable=SC1091
source "$_QCOM_HOST_UTILS_DIR/retry.sh"

QCOM_HOST_PPA="ppa:ubuntu-qcom-iot/qcom-ppa"
QCOM_HOST_PKGS=(qcom-adreno1 qcom-fastrpc1 qcom-fastrpc-dev)

qcom_host_libcdsprpc() {
    local candidate
    for candidate in /usr/lib/aarch64-linux-gnu/libcdsprpc.so /usr/lib/libcdsprpc.so; do
        if [ -f "$candidate" ]; then
            echo "$candidate"
            return 0
        fi
    done
    return 1
}

# The DSP cannot start a session without a fastrpc_shell that matches its firmware.
# It comes with the machine's firmware package, not with fastrpc, and QNN's error
# for it missing ("Failed to load skel") does not name it.
_warn_if_no_dsp_shell() {
    local dir
    for dir in /usr/share/qcom /usr/lib/rfsa/adsp /usr/lib/dsp /vendor/dsp; do
        if [ -d "$dir" ] && [ -n "$(find -L "$dir" -name 'fastrpc_shell*_3' -print -quit)" ]; then
            return 0
        fi
    done
    echo "::warning::No fastrpc_shell found for this machine's NPU, so models will not run on it. Install the DSP firmware package for your device (for example asus-zenbook-a16-firmware on Omarchy)." >&2
}

_install_qcom_host_pkgs() {
    if is_arch_linux; then
        install_apt_pkgs "${QCOM_HOST_PKGS[@]}"
        return
    fi
    echo "::step::Adding $QCOM_HOST_PPA"
    with_retry "apt-add-repository $QCOM_HOST_PPA" -- \
        $SUDO apt-add-repository -y "$QCOM_HOST_PPA"
    with_retry "apt-get update" -- $SUDO apt-get update -q
    echo "::done::$QCOM_HOST_PPA"

    install_apt_pkgs "${QCOM_HOST_PKGS[@]}"
}

install_qcom_host_pkgs() {
    if is_arch_linux; then
        _warn_if_no_dsp_shell
    fi
    if qcom_host_libcdsprpc >/dev/null; then
        echo "::skip::Qualcomm host packages (libcdsprpc.so already installed)"
        return 0
    fi

    local arch
    arch="$(uname -m)"
    if [ "$arch" != "aarch64" ]; then
        echo "::error::libcdsprpc.so not found, and this host is '$arch', not aarch64. The Qualcomm host packages are arm64-only." >&2
        return 1
    fi

    local source_desc=" from $QCOM_HOST_PPA"
    is_arch_linux && source_desc=""
    require_consent \
        "Install the Qualcomm host packages (${QCOM_HOST_PKGS[*]} or their Arch equivalents)${source_desc} (uses sudo)" \
        -- _install_qcom_host_pkgs

    if ! qcom_host_libcdsprpc >/dev/null; then
        echo "::error::libcdsprpc.so is still missing after installing ${QCOM_HOST_PKGS[*]}." >&2
        return 1
    fi
}
