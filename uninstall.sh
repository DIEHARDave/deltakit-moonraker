#!/bin/bash
# Puts FLSun's Moonraker, its venv and its database back from the *.flsun
# copies install.sh kept. Python 3.13 in /usr/local, the reinstalled
# compiler and the archive.debian.org apt list stay; they don't affect
# FLSun's software.
#
# On the V400 (FLSun's older layout) FLSun's database was never moved: the
# new Moonraker's copy is deleted, moonraker.conf.flsun goes back in place of
# moonraker.conf, and ~/printer_data is taken away if nothing else of
# DeltaKit uses it (legacy_layout.sh).

set -e

MR_DIR="${HOME}/moonraker"
MR_ENV="${HOME}/moonraker-env"
DATA_DIR="${HOME}/printer_data"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONF="${DATA_DIR}/config/moonraker.conf"

msg() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

[ "$(id -u)" -ne 0 ] || die "run as the pi user, not root (sudo is used where needed)"
[ -d "${MR_DIR}.flsun" ] && [ -d "${MR_ENV}.flsun" ] \
    || die "${MR_DIR}.flsun or ${MR_ENV}.flsun is missing; nothing to restore"

msg "Stopping Moonraker"
sudo systemctl stop moonraker

msg "Restoring FLSun's Moonraker"
# Plugins linked in after the switch should still load.
for link in "${MR_DIR}/moonraker/components"/*; do
    [ -L "$link" ] || continue
    ln -sfn "$(readlink "$link")" "${MR_DIR}.flsun/moonraker/components/$(basename "$link")"
done
rm -rf "$MR_DIR" "$MR_ENV"
# The packages keep_packages.sh kept for Moonraker updates.
rm -rf "${HOME}/.local/share/deltakit-moonraker"
mv "${MR_DIR}.flsun" "$MR_DIR"
mv "${MR_ENV}.flsun" "$MR_ENV"

if [ -f "${DATA_DIR}/.deltakit_legacy_layout" ]; then
    if [ -f "${CONF}.flsun" ]; then
        msg "Restoring FLSun's moonraker.conf (sections added since the switch are lost)"
        mv "${CONF}.flsun" "$CONF"
    fi
    bkp="${DATA_DIR}/config/.moonraker.conf.bkp"
    if [ -f "${bkp}.flsun" ]; then mv "${bkp}.flsun" "$bkp"; fi
    msg "Removing the new Moonraker's copy of the database (FLSun's own stays)"
    rm -rf "${DATA_DIR}/database"
    # What the new Moonraker made in ~/printer_data, so the layout can go.
    rm -rf "${DATA_DIR}/backup" "${DATA_DIR}/certs" "${DATA_DIR}/misc" \
        "${DATA_DIR}/tools" "${DATA_DIR}/development" "${DATA_DIR}/moonraker.asvc" \
        "${DATA_DIR}/.moonraker.uuid" \
        "${DATA_DIR}/systemd/moonraker.env"
elif [ -d "${DATA_DIR}/database.flsun" ]; then
    msg "Restoring FLSun's database (changes made since the switch are lost)"
    rm -rf "${DATA_DIR}/database"
    mv "${DATA_DIR}/database.flsun" "${DATA_DIR}/database"
fi

msg "Starting Moonraker"
sudo systemctl start moonraker

if [ -f "${DATA_DIR}/.deltakit_legacy_layout" ]; then
    bash "${REPO_DIR}/legacy_layout.sh" remove moonraker
fi

msg "Done. Delete ~/deltakit-moonraker to finish."
