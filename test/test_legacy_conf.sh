#!/bin/bash
# The V400 path of install.sh and uninstall.sh, in a throwaway HOME laid out
# like FLSun's Speeder Pad image V1.4 (test/v400/moonraker.conf is FLSun's):
#   - legacy_layout.sh makes ~/printer_data from links,
#   - legacy_conf (install.sh) keeps moonraker.conf.flsun and drops the
#     deprecated options, once however often it runs,
#   - optionally, Moonraker itself runs on that config with a copy of FLSun's
#     database: it must convert the copy in ~/printer_data/database, leave
#     FLSun's database alone and skip install validation,
#   - uninstall.sh (with sudo and systemctl stubbed) puts back every file of
#     FLSun's and takes ~/printer_data away.
#
#   bash test/test_legacy_conf.sh [<moonraker checkout> <python with its packages> <FLSun LMDB folder>]
#
# Without the arguments the Moonraker run is skipped. FLSun's database is on
# the V400 image as /home/pi/.moonraker_database_1.
set -u
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MR_SRC="${1:-}"; MR_PY="${2:-}"; FLSUN_DB="${3:-}"
fails=0
check() {   # check <description> <command...>
    local what="$1"; shift
    if "$@"; then echo "ok   $what"; else echo "FAIL $what"; fails=$((fails + 1)); fi
}
snapshot() {   # FLSun's files, with contents (logs left out: Moonraker writes there)
    (cd "$HOME" && find klipper_config gcode_files .moonraker_database_1 moonraker moonraker-env \
        -type f -print0 2> /dev/null | sort -z | xargs -0 sha256sum)
}

export HOME; HOME="$(mktemp -d)"
P1="$HOME/klipper_config/printer_1"
mkdir -p "$P1" "$HOME/klipper_logs" "$HOME/gcode_files" "$HOME/.moonraker_database_1" \
    "$HOME/moonraker/moonraker/components" "$HOME/moonraker-env/bin"
# What legacy_layout.sh knows a V400 by
printf '[tmc2209 stepper_a]\n[printer]\nprint_radius: 152\n' > "$P1/printer.cfg"
sed "s|/home/pi|$HOME|g; s|^port: 7125|port: 17125|" "$REPO/test/v400/moonraker.conf" > "$P1/moonraker.conf"
echo "FLSun's last good config" > "$P1/.moonraker.conf.bkp"
if [ -n "$FLSUN_DB" ]; then cp -a "$FLSUN_DB"/. "$HOME/.moonraker_database_1/"; else echo db > "$HOME/.moonraker_database_1/data.mdb"; fi
echo "FLSun moonraker" > "$HOME/moonraker/moonraker/moonraker.py"
echo "FLSun env" > "$HOME/moonraker-env/bin/python"
before="$(snapshot)"
orig_conf="$(cat "$P1/moonraker.conf")"

# --- install.sh's V400 steps -----------------------------------------------------------
bash "$REPO/legacy_layout.sh" setup moonraker > /dev/null
DATA_DIR="$HOME/printer_data"; CONF="$DATA_DIR/config/moonraker.conf"
eval "$(sed -n '/^legacy_conf() {/,/^}/p' "$REPO/install.sh")"
legacy_conf; legacy_conf
check "LEGACY_DB is FLSun's database_path" [ "$LEGACY_DB" = "$HOME/.moonraker_database_1" ]
check "moonraker.conf.flsun is FLSun's file" [ "$(cat "$P1/moonraker.conf.flsun")" = "$orig_conf" ]
check ".moonraker.conf.bkp kept as .flsun" [ -f "$P1/.moonraker.conf.bkp.flsun" ]
check "deprecated options gone" bash -c "! grep -qE '^(database_path|config_path|log_path|enable_debug_logging)' '$P1/moonraker.conf'"
check "[machine] added once" [ "$(grep -c '^\[machine\]' "$P1/moonraker.conf")" = 1 ]
check "klippy_uds_address kept" grep -q '^klippy_uds_address: /tmp/klippy_uds-1' "$P1/moonraker.conf"
check "[update_manager KlipperScreen] kept" grep -q '^\[update_manager KlipperScreen\]' "$P1/moonraker.conf"
cp -a "$LEGACY_DB" "$DATA_DIR/database"     # what the switch step does

# --- Moonraker on it -------------------------------------------------------------------
if [ -n "$MR_SRC" ]; then
    # FLSun's service: -c and -l, no -d (so ~/printer_data is the data path).
    timeout 25 "$MR_PY" "$MR_SRC/moonraker/moonraker.py" -c "$P1/moonraker.conf" \
        -l "$HOME/klipper_logs/moonraker-1.log" > "$HOME/mr.out" 2>&1
    log="$HOME/klipper_logs/moonraker-1.log"
    check "Moonraker made its SQLite database in printer_data" [ -f "$DATA_DIR/database/moonraker-sql.db" ]
    if grep -q "MDB_INVALID" "$log"; then
        # LMDB files hold the machine's pointer size: FLSun's (32-bit ARM)
        # can't be opened on a 64-bit PC, only on the pad itself.
        echo "skip Moonraker converted the LMDB copy (32-bit ARM database on a 64-bit machine)"
    else
        check "Moonraker converted the LMDB copy" grep -q "Converting LMDB namespace" "$log"
    fi
    check "no fallback to FLSun's database folder" bash -c "! grep -q 'Reverting to legacy database' '$log'"
    check "no install validation" bash -c "! grep -q 'Performing Service Validation' '$log'"
    check "no deprecated-option warnings" bash -c "! grep -qiE 'deprecated' '$log'"
    check "FLSun's database untouched by Moonraker" [ ! -e "$HOME/.moonraker_database_1/moonraker-sql.db" ]
    grep -E "Unparsed|warning|Failed|Error" "$log" | grep -v "klippy" | head -5 | sed 's/^/     log: /'
fi

# --- uninstall.sh ----------------------------------------------------------------------
# Moonraker (or this test) left its own files; the upstream copy replaces FLSun's.
mkdir -p "$DATA_DIR/backup" "$DATA_DIR/misc" && touch "$DATA_DIR/moonraker.asvc"
mv "$HOME/moonraker" "$HOME/moonraker.flsun"; mv "$HOME/moonraker-env" "$HOME/moonraker-env.flsun"
mkdir -p "$HOME/moonraker/moonraker/components" "$HOME/moonraker-env/bin"
echo upstream > "$HOME/moonraker/moonraker/moonraker.py"
mkdir -p "$HOME/stub"; printf '#!/bin/sh\n[ "$1" = systemctl ] && exit 0\nexec "$@"\n' > "$HOME/stub/sudo"; chmod +x "$HOME/stub/sudo"
PATH="$HOME/stub:$PATH" bash "$REPO/uninstall.sh" > "$HOME/uninstall.out" 2>&1
check "uninstall.sh ran" [ $? = 0 ]
check "~/printer_data gone" [ ! -e "$DATA_DIR" ]
check "moonraker.conf is FLSun's again" [ "$(cat "$P1/moonraker.conf")" = "$orig_conf" ]
check "no .flsun copies left" [ -z "$(find "$HOME" -name '*.flsun' -print -quit)" ]
check "every file of FLSun's as before" [ "$(snapshot)" = "$before" ]
[ $fails = 0 ] || cat "$HOME/uninstall.out"
rm -rf "$HOME"

[ $fails = 0 ] && echo "All passed" || { echo "$fails failed"; exit 1; }
