#!/bin/bash
# keep_packages.sh in a throwaway HOME, with curl stubbed to hand out a small
# made-up release file.
#   bash test/test_keep_packages.sh
set -u
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fails=0
check() {   # check <description> <command...>
    local what="$1"; shift
    if "$@"; then echo "ok   $what"; else echo "FAIL $what"; fails=$((fails + 1)); fi
}
not() { ! "$@"; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home"
ENV="$HOME/moonraker-env"
KEEP="$HOME/.local/share/deltakit-moonraker"
CONF="$ENV/pip.conf"
mkdir -p "$ENV/lib/python3.7" "$TMP/bin" "$TMP/repo" "$TMP/wheelhouse"

touch "$TMP/wheelhouse/pillow-1-cp313-cp313-linux_armv7l.whl" \
    "$TMP/wheelhouse/dbus_fast-1-cp313-cp313-linux_armv8l.whl" \
    "$TMP/wheelhouse/zeroconf-1-cp313-cp313-manylinux2014_armv7l.manylinux_2_31_armv7l.whl" \
    "$TMP/wheelhouse/click-1-py3-none-any.whl"
tar -C "$TMP" -cf "$TMP/release.tar" wheelhouse
cat > "$TMP/bin/curl" <<'STUB'
#!/bin/bash
echo call >> "$STUB_DIR/calls"
[ ! -e "$STUB_DIR/offline" ] || exit 6
while [ $# -gt 0 ]; do [ "$1" = -o ] && cp "$STUB_DIR/release.tar" "$2"; shift; done
STUB
chmod +x "$TMP/bin/curl"
export STUB_DIR="$TMP" PATH="$TMP/bin:$PATH"
cp "$REPO/keep_packages.sh" "$TMP/repo/"
use_hash() {
    sed "s/^\( *PREBUILT_WHEELS_SHA256=\).*/\1$1/" "$REPO/prebuilt.sh" > "$TMP/repo/prebuilt.sh"
}
use_hash "$(sha256sum < "$TMP/release.tar" | cut -d' ' -f1)"
keep() { bash "$TMP/repo/keep_packages.sh" > "$TMP/out" 2>&1; }
calls() { [ "$(cat "$TMP/calls" 2> /dev/null | wc -l)" -eq "$1" ]; }

check "FLSun's Python 3.7 venv: succeeds" keep
check "  and changes nothing" not test -e "$CONF" -o -e "$KEEP"

mkdir -p "$ENV/lib/python3.13"
touch "$TMP/offline"
check "offline: fails" not keep
check "  without a pip.conf" not test -e "$CONF"
rm "$TMP/offline" "$TMP/calls"

check "first run: succeeds" keep
check "  keeps only the compiled packages" \
    test "$(ls "$KEEP/wheels" | tr '\n' ' ')" = "dbus_fast-1-cp313-cp313-linux_armv8l.whl pillow-1-cp313-cp313-linux_armv7l.whl "
check "  pip.conf names them" grep -qx "find-links = $KEEP/wheels" "$CONF"
check "  pip.conf prefers builds" grep -qx "prefer-binary = true" "$CONF"
check "  leaves no download" not test -e "$KEEP/download"
check "second run: succeeds" keep
check "  downloads nothing" calls 1
check "  says nothing" not test -s "$TMP/out"

good="$(cat "$TMP/repo/prebuilt.sh")"
use_hash 0000
check "bad checksum: fails" not keep
check "  the packages from before stay" test -e "$KEEP/wheels/pillow-1-cp313-cp313-linux_armv7l.whl"
echo "$good" > "$TMP/repo/prebuilt.sh"

FROM_SOURCE=1 keep
check "FROM_SOURCE=1 removes both" not test -e "$CONF" -o -e "$KEEP"
: > "$CONF"
check "a pip.conf of the user's own: succeeds" keep
check "  stays as it is" test ! -s "$CONF" -a ! -e "$KEEP"

echo "$fails failed"
[ "$fails" -eq 0 ]
