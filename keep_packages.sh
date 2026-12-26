#!/bin/bash
# Keeps Moonraker updates from compiling Python packages on the printer.
#   keep_packages.sh [<Moonraker venv>]      (default ~/moonraker-env)
#
# PyPI has no builds of Pillow, tornado and a few others for these printers,
# so when a Moonraker update asks for new packages, pip compiles them. This
# keeps the compiled packages from this repo's release in ~/.local/share and
# writes a pip.conf into the venv, which Moonraker's updater uses too. With
# prefer-binary, pip takes a package that is already built over a newer one it
# would have to compile, as long as Moonraker accepts its version. pip never
# goes back from a newer version that is installed.
#
# install.sh runs this, and DeltaKit Updater does at every run for printers
# that were set up before it existed. Once in place it does nothing until the
# release has new packages. A pip.conf that isn't from here is left alone, so
# an empty one of your own turns this off. FROM_SOURCE=1 removes ours.
set -e

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MR_ENV="${1:-${HOME}/moonraker-env}"
KEEP="${HOME}/.local/share/deltakit-moonraker"
WHEELS="${KEEP}/wheels"
PIP_CONF="${MR_ENV}/pip.conf"
MARK="# Written by deltakit-moonraker"

msg() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }

[ "$(id -u)" -ne 0 ] || { echo "run as the pi user, not root" >&2; exit 1; }
# The packages are for Python 3.13, so not for FLSun's own Moonraker.
[ -d "${MR_ENV}/lib/python3.13" ] || exit 0
if [ -e "$PIP_CONF" ] && ! grep -qF "$MARK" "$PIP_CONF"; then exit 0; fi
if [ -n "$FROM_SOURCE" ]; then
    rm -rf "$KEEP" "$PIP_CONF"
    exit 0
fi

BUILD_DIR="${KEEP}/download"
# shellcheck source=prebuilt.sh
. "${REPO_DIR}/prebuilt.sh"

# .release holds the hash of the release file the packages came from.
if [ "$(cat "${WHEELS}/.release" 2> /dev/null)" != "$PREBUILT_WHEELS_SHA256" ]; then
    msg "Keeping Moonraker's prebuilt packages for its updates"
    trap 'rm -rf "$BUILD_DIR"' EXIT
    rm -rf "$BUILD_DIR"
    fetch_prebuilt "$PREBUILT_WHEELS" "$PREBUILT_WHEELS_SHA256"
    tar -xf "${BUILD_DIR}/${PREBUILT_WHEELS}" -C "$BUILD_DIR"
    # Only the ones compiled on a printer; PyPI has the rest. The V400 names
    # some linux_armv8l (its kernel is 64-bit).
    mkdir "${BUILD_DIR}/wheels"
    mv "${BUILD_DIR}/wheelhouse/"*-linux_*.whl "${BUILD_DIR}/wheels/"
    echo "$PREBUILT_WHEELS_SHA256" > "${BUILD_DIR}/wheels/.release"
    rm -rf "$WHEELS"
    mv "${BUILD_DIR}/wheels" "$WHEELS"
fi

# Under [install] and not [global], so tools/build-prebuilt.sh's "pip wheel"
# still builds the newest versions.
conf="${MARK} (keep_packages.sh): use its prebuilt packages
# instead of compiling newer ones during Moonraker updates.
[install]
find-links = ${WHEELS}
prefer-binary = true"
if [ "$(cat "$PIP_CONF" 2> /dev/null)" != "$conf" ]; then
    printf '%s\n' "$conf" > "$PIP_CONF"
fi
