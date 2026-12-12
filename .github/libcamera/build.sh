#!/bin/sh
# SPDX-License-Identifier: MIT
set -eu
assets=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=/dev/null
. /etc/os-release
[ "$ID:$VERSION_ID" = ubuntu:24.04 ] || {
    echo 'ERROR: build libcamera on Ubuntu 24.04.' >&2
    exit 1
}
[ "$(dpkg --print-architecture)" = arm64 ] || exit 1
target=${1:?Usage: build.sh DISTRO-SUITE OUTPUT_DIRECTORY WORK_DIRECTORY}
output=${2:?Missing output directory}
work=${3:?Missing work directory}
mkdir -p "$output" "$work"
output=$(CDPATH='' cd -- "$output" && pwd)
work=$(CDPATH='' cd -- "$work" && pwd)
mkdir -p "$work/tmp"
TMPDIR="$work/tmp"
export TMPDIR
cd "$work"
python3 "$assets/prepare.py" "$target" "$work"
cd source
DEB_BUILD_PROFILES='nodoc pkg.libcamera.nopython pkg.libcamera.noqt pkg.libcamera.nosdl pkg.libcamera.notrace' \
    DEB_BUILD_OPTIONS="parallel=${BUILD_JOBS:-4}" dpkg-buildpackage -B -us -uc
for deb in ../*.deb; do
    case "$deb" in *-dbgsym_*|*-dev_*|*-doc_*) continue ;; esac
    cp "$deb" "$output/"
done
