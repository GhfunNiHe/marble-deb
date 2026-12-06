#!/bin/sh
# SPDX-License-Identifier: MIT
#
# Install and enable early-boot USB FunctionFS ADB debugging (adbd) inside a
# marble Debian/Ubuntu target rootfs while preserving Type-C USB OTG switching.
#
# Environment:
#   ROOTFS_MOUNT  target root directory (chroot mode); unset = operate on /
set -eu

ROOTFS_MOUNT="${ROOTFS_MOUNT:-}"
SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
GADGET_HELPER_SRC="${SCRIPT_DIR}/marble-adbd-usb-gadget"

fail() {
	printf 'ERROR: %s\n' "$*" >&2
	exit 1
}

if [ "$(id -u)" -eq 0 ]; then
	as_root() { "$@"; }
else
	command -v sudo >/dev/null 2>&1 || fail "sudo is required to write into ${ROOTFS_MOUNT:-/}"
	as_root() { sudo "$@"; }
fi

if [ -n "${ROOTFS_MOUNT}" ]; then
	[ -d "${ROOTFS_MOUNT}" ] || fail "ROOTFS_MOUNT is not a directory: ${ROOTFS_MOUNT}"
	run_target() { as_root chroot "${ROOTFS_MOUNT}" "$@"; }
	target_root="${ROOTFS_MOUNT}"
else
	[ "$(id -u)" -eq 0 ] || fail "run as root when ROOTFS_MOUNT is unset"
	run_target() { "$@"; }
	target_root=""
fi

[ -f "${GADGET_HELPER_SRC}" ] || fail "missing helper script: ${GADGET_HELPER_SRC}"

status="$(run_target dpkg-query -W -f='${db:Status-Abbrev}' adbd 2>/dev/null || true)"
if [ "${status}" != "ii " ]; then
	run_target apt-get update
	candidate="$(run_target apt-cache policy adbd 2>/dev/null | awk '/Candidate:/ { print $2; exit }')"
	if [ -z "${candidate}" ] || [ "${candidate}" = "(none)" ]; then
		fail "package 'adbd' is not available in the target APT archive (requires Debian trixie+ / Ubuntu resolute+ or custom DEBs via extra_deb_urls)"
	fi
	run_target env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends adbd
fi

run_target test -x /usr/lib/android-sdk/platform-tools/adbd \
	|| fail "/usr/lib/android-sdk/platform-tools/adbd is missing after installing adbd"

as_root install -d -m 0755 "${target_root}/usr/local/sbin"
as_root install -m 0755 "${GADGET_HELPER_SRC}" "${target_root}/usr/local/sbin/marble-adbd-usb-gadget"

as_root install -d -m 0755 "${target_root}/etc/systemd/system"
as_root tee "${target_root}/etc/systemd/system/adbd.service" >/dev/null <<'EOF'
[Unit]
Description=Android Debug Bridge (ADB) daemon (early USB debug)
Documentation=file:/usr/share/doc/adbd/README.adbd
DefaultDependencies=no
Wants=sys-kernel-config.mount
After=local-fs.target sys-kernel-config.mount systemd-udevd.service
Before=marble-panel-on.service display-manager.service multi-user.target shutdown.target
Conflicts=shutdown.target

[Service]
Type=notify
EnvironmentFile=-/etc/default/adbd
ExecStartPre=/usr/local/sbin/marble-adbd-usb-gadget setup
ExecStart=/usr/lib/android-sdk/platform-tools/adbd
ExecStartPost=/usr/local/sbin/marble-adbd-usb-gadget activate
ExecStopPost=/usr/local/sbin/marble-adbd-usb-gadget reset
Restart=always
RestartSec=1

[Install]
WantedBy=sysinit.target multi-user.target
EOF
as_root chmod 0644 "${target_root}/etc/systemd/system/adbd.service"

as_root install -d -m 0755 "${target_root}/etc/udev/rules.d"
as_root tee "${target_root}/etc/udev/rules.d/90-marble-adbd-udc.rules" >/dev/null <<'EOF'
# Bind FunctionFS ADB gadget when DWC3 transitions from OTG host to peripheral mode
ACTION=="add", SUBSYSTEM=="udc", TEST=="/sys/kernel/config/usb_gadget/g1/UDC", RUN+="/usr/local/sbin/marble-adbd-usb-gadget activate"
EOF
as_root chmod 0644 "${target_root}/etc/udev/rules.d/90-marble-adbd-udc.rules"

run_target systemctl enable --force adbd.service
for target_wants in sysinit.target.wants multi-user.target.wants; do
	run_target test -L "/etc/systemd/system/${target_wants}/adbd.service" \
		|| fail "adbd.service was not enabled in ${target_wants}"
done

echo "✓ Early-boot USB ADB debugging (adbd) installed and enabled (OTG preserved)"
