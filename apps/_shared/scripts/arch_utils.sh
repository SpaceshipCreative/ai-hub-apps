#!/usr/bin/env bash
# ---------------------------------------------------------------------
# Copyright (c) 2025 Qualcomm Technologies, Inc. and/or its subsidiaries.
# SPDX-License-Identifier: BSD-3-Clause
# ---------------------------------------------------------------------
# Description: Arch Linux (and Omarchy) backend for apt_utils.sh.
#
# Apps list their system packages by Ubuntu name. On Arch, apt_utils.sh sources
# this file, which translates those names and installs them with pacman, so the
# apps themselves need no Arch-specific package lists.
#
# Functions:
#   arch_pkgs_for <ubuntu_package>
#       Echo the Arch package(s) that replace an Ubuntu package. Echoes nothing
#       when none is needed. Fails for a package that has no entry here.
#   install_arch_pkgs <ubuntu_package> [<ubuntu_package> ...]
#       Translate, then install whatever is missing, after one consent prompt.
#
# Usage: sourced by apt_utils.sh on Arch; expects sudo.sh and interactive.sh.
# ---------------------------------------------------------------------

arch_pkgs_for() {
    case "$1" in
        # Same name on both.
        diffutils | ffmpeg | unzip | uv | v4l-utils | wget) echo "$1" ;;

        # PyGObject has no wheels, so pip compiles it.
        pkg-config) echo "pkgconf gcc" ;;
        libcairo2-dev) echo "cairo" ;;
        libgirepository1.0-dev) echo "libgirepository" ;;

        gir1.2-gstreamer-1.0 | gstreamer1.0-tools) echo "gstreamer" ;;
        gstreamer1.0-plugins-base) echo "gst-plugins-base" ;;
        gstreamer1.0-plugins-good) echo "gst-plugins-good" ;;
        gstreamer1.0-libav) echo "gst-libav" ;;

        libsndfile1) echo "libsndfile" ;;
        libportaudio2) echo "portaudio" ;;

        libegl1 | libgles2) echo "libglvnd" ;;
        libegl-mesa0 | libgl1-mesa-dri) echo "mesa" ;;

        qcom-fastrpc1 | qcom-fastrpc-dev) echo "fastrpc" ;;

        # Not needed: the GPU driver is Mesa, and fastrpc allocates from
        # /dev/dma_heap itself.
        qcom-adreno1 | qcom-libdmabufheap) ;;
        # Not needed: these drive the camera stack of Qualcomm's IoT boards.
        # Laptops capture through V4L2.
        gstreamer1.0-plugins-qcom-qmmfsrc | gstreamer1.0-plugins-qcom-vtransform) ;;
        # Not needed: no app uses it, and installing the DKMS module could clash
        # with one already shipped by the kernel package (as on Omarchy).
        v4l2loopback-dkms | v4l2loopback-utils) ;;

        *)
            echo "::error::No Arch package is known for the Ubuntu package '$1'. Add it to arch_pkgs_for in arch_utils.sh." >&2
            return 1
            ;;
    esac
}

_pacman_install() {
    echo "::step::Installing $*"
    # Deliberately no -y: refreshing the package lists without a full upgrade is
    # an unsupported partial upgrade on Arch.
    if ! $SUDO pacman -S --needed --noconfirm "$@"; then
        echo "::error::pacman could not install: $*. If a download was not found, update the system first (Omarchy: 'omarchy update', Arch: 'pacman -Syu')." >&2
        return 1
    fi
    echo "::done::$*"
}

install_arch_pkgs() {
    local ubuntu_pkg pkg translated
    local -a missing=()
    for ubuntu_pkg in "$@"; do
        translated="$(arch_pkgs_for "$ubuntu_pkg")" || return 1
        for pkg in $translated; do
            # -T is satisfied by a package that provides the name, so a -git
            # build counts.
            if pacman -T "$pkg" >/dev/null 2>&1; then
                echo "::skip::$pkg"
            elif [[ " ${missing[*]} " != *" $pkg "* ]]; then
                missing+=("$pkg")
            fi
        done
    done
    [ ${#missing[@]} -gt 0 ] || return 0

    for pkg in "${missing[@]}"; do
        if [ "$pkg" = fastrpc ] && ! pacman -Si fastrpc >/dev/null 2>&1; then
            echo "::error::'fastrpc' is not in your pacman repositories. Omarchy's repository has it; on other Arch systems build and install https://github.com/qualcomm/fastrpc first." >&2
            return 1
        fi
    done
    require_consent "Install packages with pacman: ${missing[*]} (uses sudo)" \
        -- _pacman_install "${missing[@]}"
}
