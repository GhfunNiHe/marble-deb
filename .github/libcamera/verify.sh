#!/bin/sh
# SPDX-License-Identifier: MIT
# Run in the target distribution after all desktop packages are installed.
set -eu
expected=${1:?Usage: verify.sh EXPECTED_VERSION WORK_DIRECTORY}
work=${2:?Missing work directory}
mkdir -p "$work"
registry=$(mktemp -d "$work/registry.XXXXXXXX")
trap 'rm -rf "$registry"' EXIT HUP INT TERM
for package in libcamera-ipa libcamera-tools libcamera-v4l2 gstreamer1.0-libcamera; do
    actual=$(dpkg-query -W -f='${Version}' "$package")
    [ "$actual" = "$expected" ] || {
        echo "ERROR: $package was replaced: expected $expected, found $actual" >&2
        exit 1
    }
    [ "$(dpkg-query -W -f='${db:Status-Abbrev}' "$package")" = 'ii ' ]
done
library=$(dpkg-query -W -f='${Package} ${Version}\n' 'libcamera0.*' | awk -v version="$expected" '$2 == version {print $1}')
[ -n "$library" ] || { echo 'ERROR: matching libcamera runtime is missing' >&2; exit 1; }
export GST_REGISTRY_1_0="$registry/registry.bin"
gst-inspect-1.0 libcamerasrc
cam --list
# Verify every installed IPA with the public key from this exact build.
modules=$(dpkg-query -L libcamera-ipa | sed -n '/\/ipa_[^/]*\.so$/p')
[ -n "$modules" ] || { echo 'ERROR: no installed IPA modules found' >&2; exit 1; }
printf '%s\n' "$modules" | while IFS= read -r file; do
    ipa_verify "$file"
done
case "$expected" in
    0.2.*) module=ipa_vimc.so ;;
    0.8.*)
        module=ipa_softisp.so
        test -s /usr/share/libcamera/ipa/softisp/imx355.yaml ;;
    *) module=ipa_soft_simple.so ;;
esac
if ! printf '%s\n' "$modules" | awk -F/ -v module="$module" '$NF == module {found=1} END {exit !found}'; then
    echo "ERROR: required IPA module $module is missing" >&2
    exit 1
fi
apt-get check
audit=$(dpkg --audit)
[ -z "$audit" ] || { printf '%s\n' "$audit" >&2; exit 1; }
# shellcheck source=/dev/null
. /etc/os-release
echo "Verified libcamera $expected on $PRETTY_NAME"
