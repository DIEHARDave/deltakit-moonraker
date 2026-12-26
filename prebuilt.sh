# The prebuilt files on this repo's release, and how to fetch them. Sourced by
# install.sh and keep_packages.sh, which set BUILD_DIR (where downloads go).
#
# Built by tools/build-prebuilt.sh and checked against these hashes before use:
# the first set on a T1 Pro (the T1 family's Debian 10), the second on a V400
# (its Speeder Pad's Ubuntu 20.04: different glibc, other libraries).
PREBUILT_URL="https://github.com/DIEHARDave/deltakit-moonraker/releases/download/prebuilt-1"
PREBUILT_PY="python-3.13.16-armv7l-buster.tar.xz"
PREBUILT_PY_SHA256="90120067c15ecee3929782556b2ec61b33d5b563061dc33e9b8b01f987249b8e"
PREBUILT_WHEELS="moonraker-v0.11.0-wheels-cp313-armv7l.tar"
PREBUILT_WHEELS_SHA256="27bee18a64e8788dec81feee3030fc5717d6be53d5666afecc4d198bcdad4727"
if grep -qs '^ID=ubuntu' /etc/os-release; then
    PREBUILT_PY="python-3.13.16-armv7l-ubuntu2004.tar.xz"
    PREBUILT_PY_SHA256="8da85ce784de23f6fe4518e776442b84e60450cd65bdf013298320f5b9aa91d0"
    PREBUILT_WHEELS="moonraker-v0.11.0-wheels-cp313-armv7l-ubuntu2004.tar"
    PREBUILT_WHEELS_SHA256="e49cd1d66f6c157a7cf27c19a8eaeaa7ef02ebaac31377e70991035c484325bc"
fi
CA_BUNDLE="/etc/ssl/certs/ca-certificates.crt"

# Downloads release asset $1 unless it's already there, and checks it
# against the hash $2.
fetch_prebuilt() {
    [ -z "$FROM_SOURCE" ] || return 1
    mkdir -p "$BUILD_DIR"
    if ! echo "${2}  ${BUILD_DIR}/${1}" | sha256sum -c --status 2> /dev/null; then
        curl -fsSL --cacert "$CA_BUNDLE" -o "${BUILD_DIR}/${1}" "${PREBUILT_URL}/${1}" \
            || { msg "Couldn't download ${1}"; return 1; }
        echo "${2}  ${BUILD_DIR}/${1}" | sha256sum -c --status \
            || { msg "${1} failed its checksum"; return 1; }
    fi
}
