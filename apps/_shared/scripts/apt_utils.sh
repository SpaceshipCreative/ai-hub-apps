#!/usr/bin/env bash
# ---------------------------------------------------------------------
# Copyright (c) 2025 Qualcomm Technologies, Inc. and/or its subsidiaries.
# SPDX-License-Identifier: BSD-3-Clause
# ---------------------------------------------------------------------
# Description: Linux system package installation utilities.
#
# Packages are always named as on Ubuntu. On Arch Linux and its derivatives the
# same functions translate the names and use pacman (see arch_utils.sh).
#
# Functions:
#   install_apt_pkg <package> [extra_apt_args...]
#       Install an apt package if it is not already installed.
#   install_apt_pkgs <package> [<package> ...]
#       Install multiple apt packages, each idempotently.
#   add_apt_repo <ppa>
#       Add an apt repository and refresh the package lists. A no-op on Arch.
#   is_arch_linux
#       Succeed on Arch Linux and its derivatives.
#
# Usage: source apt_utils.sh
# ---------------------------------------------------------------------
_APT_UTILS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "$_APT_UTILS_DIR/load_versions.sh"
# shellcheck disable=SC1091
source "$_APT_UTILS_DIR/sudo.sh"
# shellcheck disable=SC1091
source "$_APT_UTILS_DIR/interactive.sh"
# shellcheck disable=SC1091
source "$_APT_UTILS_DIR/retry.sh"

is_arch_linux() {
    grep -qE '^(ID|ID_LIKE)=.*\barch\b' /etc/os-release 2>/dev/null
}

if is_arch_linux; then
    # shellcheck disable=SC1091
    source "$_APT_UTILS_DIR/arch_utils.sh"
fi

add_apt_repo() {
    if is_arch_linux; then
        return 0
    fi
    $SUDO apt-add-repository -y "$1"
    $SUDO apt-get update -q
}

_apt_pkg_installed() {
    dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q 'install ok installed'
}

_install_apt_pkg() {
    local pkg="$1"; shift
    echo "::step::Installing ${pkg}"
    with_retry "apt-get install ${pkg}" -- $SUDO apt-get install -y "$pkg" "$@"
    echo "::done::${pkg}"
}

install_apt_pkg() {
    if is_arch_linux; then
        install_arch_pkgs "$1"
        return
    fi
    if _apt_pkg_installed "$1"; then
        echo "::skip::$1"
        return 0
    fi
    require_consent "Install apt package '$1' (uses sudo)" -- _install_apt_pkg "$@"
}

_install_apt_pkgs() {
    for pkg in "$@"; do
        _install_apt_pkg "$pkg"
    done
}

install_apt_pkgs() {
    if is_arch_linux; then
        install_arch_pkgs "$@"
        return
    fi
    local -a missing=()
    for pkg in "$@"; do
        if _apt_pkg_installed "$pkg"; then
            echo "::skip::${pkg}"
        else
            missing+=("$pkg")
        fi
    done
    [ ${#missing[@]} -gt 0 ] || return 0
    require_consent "Install apt packages: ${missing[*]} (uses sudo)" -- _install_apt_pkgs "${missing[@]}"
}
