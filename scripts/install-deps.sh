#!/bin/bash
set -euo pipefail

MODE="${1:---wow64}"
echo "[install-deps] Installing Linux dependencies for Warcraft3-Linux (mode=$MODE)..."

if command -v apt-get >/dev/null 2>&1; then
    SUDO=""
    [[ "$(id -u)" -ne 0 ]] && command -v sudo >/dev/null 2>&1 && SUDO="sudo"
    $SUDO apt-get update
    BASE_PKGS=(ca-certificates curl xz-utils zstd unar p7zip-full xvfb xauth x11-apps libgl1 libglx-mesa0 libegl1 libegl-mesa0 libfreetype6 fonts-noto-cjk python3)
    if [[ "$MODE" == "--multiarch" ]]; then
        $SUDO dpkg --add-architecture i386
        $SUDO apt-get update
        BASE_PKGS+=(wine wine32:i386 libgl1:i386 libglx-mesa0:i386 libfreetype6:i386)
    fi
    $SUDO apt-get install -y "${BASE_PKGS[@]}"
elif command -v dnf >/dev/null 2>&1; then
    sudo dnf install -y curl xz zstd unar p7zip xorg-x11-server-Xvfb xorg-x11-apps mesa-libGL mesa-libEGL google-noto-sans-cjk-ttc-fonts python3
elif command -v pacman >/dev/null 2>&1; then
    sudo pacman -Sy --noconfirm curl xz zstd unarchiver p7zip xorg-server-xvfb xorg-xwd mesa noto-fonts-cjk python
else
    echo "[WARN] Unsupported package manager; please install curl, xz, xvfb, xwd, libGL, libEGL, CJK fonts, and python3 manually." >&2
fi

echo "[install-deps] Done!"
