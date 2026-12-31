#!/usr/bin/env bash
# Variables in single quotes are evaluated by the target shell or dpkg-query.
# shellcheck disable=SC2016
# Install the marble device DEB set with the target distribution's own APT
# resolver and verify the result. This script is shared by the Debian and
# Ubuntu rootfs workflows and by the cross-distribution install test.
#
# Rules it enforces:
#   * every downloaded DEB is a valid arm64/all package with a readable payload;
#   * build/debug/documentation packages are excluded by an explicit rule;
#   * all local packages are resolved *together* by APT, never dpkg -i;
#   * an installed package may only disappear when a selected package
#     declares both Provides and Conflicts/Replaces for that exact name
#     (modemmanager-marble -> modemmanager, iio-sensor-proxy-ssc ->
#     iio-sensor-proxy); every other removal is a build failure;
#   * every expected package is checked for exact version and "ii " state;
#   * dpkg --audit output is inspected (its exit status alone is not enough).
#
# Environment:
#   ROOTFS_MOUNT  target root (chroot mode). Unset = operate on the current
#                 root, used by the container install tests.
#   DEB_DIR       directory holding the downloaded DEBs (default: debs).

set -euo pipefail

ROOTFS_MOUNT="${ROOTFS_MOUNT:-}"
DEB_DIR="${DEB_DIR:-debs}"
STAGE_DIR=/tmp/device-debs

# Runtime floor required by modemmanager-marble (libmbim >= 1.32).
LIBMBIM_MIN_VERSION=1.32.0

# Same-named packages built by the device repository. A missing entry is
# skipped; when present, the device copy wins and a version lower than the
# target archive is refused. Device-only packages are deliberately omitted so
# a custom device package set does not need to edit this script.
REQUIRED_PACKAGES=(
    libmm-glib0
    gir1.2-modemmanager-1.0
    libqmi-glib5
    libqmi-proxy
    libqmi-utils
    gir1.2-qmi-1.0
    hexagonrpcd
    libhexagonrpc0.4
    libfprint-2-2
    gir1.2-fprint-2.0
)

fail() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

info() {
    printf '  %s\n' "$*"
}

if [ "$(id -u)" -eq 0 ]; then
    as_root() { "$@"; }
else
    command -v sudo >/dev/null 2>&1 || fail "sudo is required to write into $ROOTFS_MOUNT"
    as_root() { sudo "$@"; }
fi

if [ -n "$ROOTFS_MOUNT" ]; then
    [ -d "$ROOTFS_MOUNT" ] || fail "ROOTFS_MOUNT is not a directory: $ROOTFS_MOUNT"
    run_target() { as_root chroot "$ROOTFS_MOUNT" "$@"; }
    stage_host="$ROOTFS_MOUNT$STAGE_DIR"
else
    [ "$(id -u)" -eq 0 ] || fail "run as root when ROOTFS_MOUNT is unset"
    run_target() { "$@"; }
    stage_host="$STAGE_DIR"
fi

verify_package() {
    local name=$1 version=$2 actual
    actual=$(run_target dpkg-query -W -f='${db:Status-Abbrev}${Version}' "$name" 2>/dev/null) \
        || fail "$name is not installed"
    [[ $actual == "ii $version" ]] \
        || fail "unexpected state or version for $name: expected 'ii $version', got '$actual'"
    info "$name $actual"
}

if [[ ${1:-} == --verify-obs ]]; then
    [[ -s $DEB_DIR/obs-packages ]] || fail "missing downloaded OBS package versions"
    while read -r name version; do
        verify_package "$name" "$version"
    done < "$DEB_DIR/obs-packages"
    run_target test -s /usr/lib/firmware/updates/qcom/sm8450/SM8475-Xiaomi-Marble-tplg.bin \
        || fail "the firmware installer did not activate the audio topology"
    run_target test -d /usr/share/qcom/hexagonfs \
        || fail "the firmware installer did not activate the sensor registry"
    run_target test -s /etc/apt/keyrings/marble-obs.asc \
        || fail "missing persisted OBS keyring /etc/apt/keyrings/marble-obs.asc"
    run_target test -s /etc/apt/sources.list.d/marble-obs.list \
        || fail "missing persisted OBS source /etc/apt/sources.list.d/marble-obs.list"
    run_target apt-get check
    exit 0
fi

command -v dpkg-deb >/dev/null 2>&1 || fail "dpkg-deb is required on the build host"

shopt -s nullglob
mapfile -t debs < <(find "$DEB_DIR" -maxdepth 3 -type f -name '*.deb' -print | sort)
((${#debs[@]} > 0)) || fail "no device DEBs found in $DEB_DIR"

declare -A pkg_version=()
declare -A pkg_deb=()

echo "--- reading downloaded DEBs ---"
for deb in "${debs[@]}"; do
    name=$(dpkg-deb -f "$deb" Package) || fail "missing Package in $deb"
    version=$(dpkg-deb -f "$deb" Version) || fail "missing Version in $deb"
    arch=$(dpkg-deb -f "$deb" Architecture) || fail "missing Architecture in $deb"

    case "$arch" in
        arm64|all) ;;
        *) fail "unsupported architecture '$arch' in $deb; expected arm64 or all" ;;
    esac
    dpkg-deb --contents "$deb" >/dev/null || fail "invalid payload in $deb"
    [ -n "$name" ] || fail "empty Package in $deb"
    [ -n "$version" ] || fail "empty Version in $deb"

    [ -z "${pkg_version[$name]+x}" ] || fail "duplicate package: $name"
    pkg_version["$name"]="$version"
    pkg_deb["$name"]="$deb"

    info "$name $version ($arch)"
done

for required in "${REQUIRED_PACKAGES[@]}"; do
    [ -n "${pkg_version[$required]+x}" ] \
        || info "$required is not in the package set; skipping"
done

# Explicit classification: -dev/-doc/-dbgsym packages are build or debug
# artefacts. Everything else in the release is a runtime package and is
# installed; this keeps libqmi-utils, libqmi-proxy, gir data and libssc (which
# combines runtime and headers in one package) in the rootfs.
install_names=()
excluded=()
mapfile -t sorted_names < <(printf '%s\n' "${!pkg_version[@]}" | sort)
for name in "${sorted_names[@]}"; do
    case "$name" in
        *-dbgsym|*-dbg|*-dev|*-doc)
            excluded+=("$name (build/debug/documentation package)")
            ;;
        *)
            install_names+=("$name")
            ;;
    esac
done

echo "--- refreshing target APT metadata ---"
run_target apt-get --error-on=any update

target_name=$(run_target sh -c '. /etc/os-release 2>/dev/null; printf "%s" "${PRETTY_NAME:-unknown}"' 2>/dev/null || true)
[ -n "$target_name" ] || target_name=unknown

# libmbim 1.32 is a compatibility backport for Ubuntu 24.04 (1.31.2). Prefer
# the copy shipped with the package set. Fall back to the archive only when
# the set has none, and require the archive to meet the runtime floor.
if [ -n "${pkg_deb[libmbim-glib4]+x}" ]; then
    for required in libmbim-glib4 libmbim-proxy; do
        [ -n "${pkg_deb[$required]+x}" ] \
            || fail "the package set contains libmbim-glib4 but is missing $required"
    done
else
    libmbim_candidate="(none)"
    if run_target apt-cache show libmbim-glib4 >/dev/null 2>&1; then
        libmbim_candidate=$(run_target apt-cache policy libmbim-glib4 \
            | awk '/Candidate:/ { print $2 }')
    fi
    { [ -n "$libmbim_candidate" ] && [ "$libmbim_candidate" != "(none)" ] \
        && dpkg --compare-versions "$libmbim_candidate" ge "$LIBMBIM_MIN_VERSION"; } \
        || fail "$target_name has libmbim candidate $libmbim_candidate (< $LIBMBIM_MIN_VERSION) and the package set does not contain libmbim-glib4; modemmanager-marble cannot be satisfied"
fi

selected=()
for name in "${install_names[@]}"; do
    case "$name" in
        callaudiod)
            # Every OBS target supplies compatible WirePlumber, so any
            # conflict must fail the install. Only probe custom releases.
            if [[ -s $DEB_DIR/obs-packages ]]; then
                selected+=("$name")
                continue
            fi
            # Desktops install WirePlumber later. Prefer the WirePlumber
            # stack shipped by this release when it is present, so the probe
            # resolves against the versions that will actually be installed.
            probe_sources=("${pkg_deb[$name]}")
            for dep in wireplumber libwireplumber-0.5-0; do
                if [ -n "${pkg_deb[$dep]+x}" ]; then
                    probe_sources+=("${pkg_deb[$dep]}")
                fi
            done
            probe_paths=()
            for src in "${probe_sources[@]}"; do
                dest=$(run_target mktemp --suffix=.deb /tmp/probe.XXXXXXXX)
                as_root install -m 0644 -- "$src" "$ROOTFS_MOUNT$dest"
                probe_paths+=("$dest")
            done
            probe_args=("${probe_paths[@]}")
            if [ -z "${pkg_deb[wireplumber]+x}" ]; then
                probe_args+=(wireplumber)
            fi
            if run_target apt-get -s --no-remove install "${probe_args[@]}" >/dev/null 2>&1; then
                selected+=("$name")
            else
                excluded+=("$name (target APT cannot co-install the release daemon and WirePlumber)")
            fi
            for dest in "${probe_paths[@]}"; do
                run_target rm -f -- "$dest"
            done
            ;;
        *)
            selected+=("$name")
            ;;
    esac
done

((${#selected[@]} > 0)) || fail "no runtime packages left to install"

# Only a name the target archive also ships can be replaced by it. Prefer the
# package-set copy and refuse a downgrade instead of producing a mixed set.
echo "--- checking target archive versions ---"
for name in "${selected[@]}"; do
    if run_target apt-cache show "$name" >/dev/null 2>&1; then
        candidate=$(run_target apt-cache policy "$name" \
            | awk '/Candidate:/ { print $2 }')
        if [ -n "$candidate" ] && [ "$candidate" != "(none)" ] \
            && dpkg --compare-versions "$candidate" gt "${pkg_version[$name]}"; then
            fail "target archive has $name $candidate, newer than release ${pkg_version[$name]}; refusing a downgrade"
        fi
    fi
done

echo "--- install set ---"
for name in "${selected[@]}"; do
    info "$name ${pkg_version[$name]}"
done
if ((${#excluded[@]} > 0)); then
    echo "--- excluded by classification/compatibility rule ---"
    for reason in "${excluded[@]}"; do
        info "$reason"
    done
fi

# Only allow removal of an installed archive package when a selected local
# package declares both Provides and Conflicts/Replaces for that exact name.
# Different package names are never compared by version; this is a name-based
# replacement, not a downgrade.
field_names() {
    local field="$1"
    [ -n "$field" ] || return 0
    printf '%s\n' "$field" \
        | tr ',' '\n' \
        | sed -E 's/\([^)]*\)//g; s/[[:space:]]+//g' \
        | tr '|' '\n' \
        | sed -E 's/:any$//' \
        | awk 'NF'
}

declare -A allowed_removal=()
for name in "${selected[@]}"; do
    deb="${pkg_deb[$name]}"
    provides=$(field_names "$(dpkg-deb -f "$deb" Provides || true)")
    conflicts=$(field_names "$(dpkg-deb -f "$deb" Conflicts || true)")
    replaces=$(field_names "$(dpkg-deb -f "$deb" Replaces || true)")
    replacement_names=$(printf '%s\n%s\n' "$conflicts" "$replaces" | awk 'NF' | sort -u)
    for provided in $provides; do
        if printf '%s\n' "$replacement_names" | grep -qxF "$provided"; then
            allowed_removal["$provided"]="$name"
        fi
    done
done

if ((${#allowed_removal[@]} > 0)); then
    echo "--- declared package replacements ---"
    mapfile -t replaced_names < <(printf '%s\n' "${!allowed_removal[@]}" | sort)
    for replaced in "${replaced_names[@]}"; do
        info "$replaced -> ${allowed_removal[$replaced]}"
    done
fi

before_file=$(mktemp)
after_file=$(mktemp)
cleanup() {
    rm -f "$before_file" "$after_file"
}
trap cleanup EXIT

run_target dpkg-query -W -f='${Package} ${db:Status-Abbrev}\n' \
    | awk '$2 == "ii" { print $1 }' | sort > "$before_file"

echo "--- staging DEBs inside the target root ---"
as_root rm -rf "$stage_host"
as_root install -d "$stage_host"
install_args=()
if [[ -s $DEB_DIR/obs-packages && -z ${pkg_deb[wireplumber]+x} ]]; then
    install_args+=(wireplumber)
fi
if [ -z "${pkg_deb[network-manager]+x}" ]; then
    info "This release has no network-manager DEB. Installing NetworkManager from $target_name."
    install_args+=(network-manager)
fi
for name in "${selected[@]}"; do
    deb=${pkg_deb[$name]}
    as_root cp -- "$deb" "$stage_host/"
    install_args+=("$STAGE_DIR/${deb##*/}")
done

echo "--- installing with the target distribution's APT resolver ---"
run_target env DEBIAN_FRONTEND=noninteractive apt-get install -y "${install_args[@]}"

echo "--- verifying installed packages ---"
for name in "${selected[@]}"; do
    verify_package "$name" "${pkg_version[$name]}"
done

for required in "${REQUIRED_PACKAGES[@]}"; do
    status=$(run_target dpkg-query -W -f='${db:Status-Abbrev}' "$required" 2>/dev/null) \
        || { info "$required is not installed; skipping"; continue; }
    [ "$status" = "ii " ] \
        || fail "required package $required is not fully installed (state: '$status')"
done

libmbim_version=$(run_target dpkg-query -W -f='${Version}' libmbim-glib4) \
    || fail "libmbim-glib4 is not installed"
dpkg --compare-versions "$libmbim_version" ge "$LIBMBIM_MIN_VERSION" \
    || fail "libmbim-glib4 $libmbim_version is older than $LIBMBIM_MIN_VERSION"

libmbim_proxy_version=$(run_target dpkg-query -W -f='${Version}' libmbim-proxy) \
    || fail "libmbim-proxy is not installed"
dpkg --compare-versions "$libmbim_proxy_version" ge "$LIBMBIM_MIN_VERSION" \
    || fail "libmbim-proxy $libmbim_proxy_version is older than $LIBMBIM_MIN_VERSION"

krel=$(run_target cat /usr/share/linux-xiaomi-marble/kernel.release) \
    || fail "kernel release marker is missing"
[ -n "$krel" ] || fail "kernel release marker is empty"
run_target test -d "/usr/lib/modules/$krel" \
    || fail "kernel modules for $krel are missing"
run_target test -s "/boot/vmlinuz-$krel" \
    || fail "/boot/vmlinuz-$krel is missing"
run_target test -s "/boot/sm8475-xiaomi-marble-$krel.dtb" \
    || fail "/boot/sm8475-xiaomi-marble-$krel.dtb is missing"

run_target test -s /boot/efi/marble/vmlinuz \
    || fail "kernel postinst did not write /boot/efi/marble/vmlinuz"
run_target test -s /boot/efi/marble/sm8475-xiaomi-marble.dtb \
    || fail "kernel postinst did not write the DTB to the ESP"
run_target test -s /boot/efi/extlinux/extlinux.conf \
    || fail "kernel postinst did not write /boot/efi/extlinux/extlinux.conf"

run_target dpkg-query -W -f='${Package} ${db:Status-Abbrev}\n' \
    | awk '$2 == "ii" { print $1 }' | sort > "$after_file"
removed=$(comm -23 "$before_file" "$after_file")
if [ -n "$removed" ]; then
    while IFS= read -r removed_pkg; do
        [ -n "$removed_pkg" ] || continue
        replacement="${allowed_removal[$removed_pkg]:-}"
        [ -n "$replacement" ] \
            || fail "APT removed unexpected package: $removed_pkg"
        status=$(run_target dpkg-query -W -f='${db:Status-Abbrev}' "$replacement" 2>/dev/null) \
            || fail "APT removed $removed_pkg but replacement $replacement is not installed"
        [ "$status" = "ii " ] \
            || fail "replacement $replacement is not fully installed (state: '$status')"
        info "replaced $removed_pkg with $replacement"
    done <<< "$removed"
fi

audit_output=$(run_target dpkg --audit 2>&1) || fail "dpkg --audit failed: $audit_output"
if [ -n "$audit_output" ]; then
    echo "ERROR: dpkg --audit reported unfinished packages:" >&2
    printf '%s\n' "$audit_output" >&2
    exit 1
fi

if [[ -s $DEB_DIR/obs-repo-url && -s $DEB_DIR/obs-release.asc ]]; then
    echo "--- persisting OBS APT repository in target root ---"
    obs_url=$(head -n 1 "$DEB_DIR/obs-repo-url")
    [[ -n $obs_url ]] || fail "empty $DEB_DIR/obs-repo-url"
    as_root install -d -m 0755 "${ROOTFS_MOUNT}/etc/apt/keyrings" "${ROOTFS_MOUNT}/etc/apt/sources.list.d"
    as_root install -m 0644 -- "$DEB_DIR/obs-release.asc" "${ROOTFS_MOUNT}/etc/apt/keyrings/marble-obs.asc"
    printf 'deb [arch=arm64 signed-by=/etc/apt/keyrings/marble-obs.asc] %s /\n' "$obs_url" \
        | as_root tee "${ROOTFS_MOUNT}/etc/apt/sources.list.d/marble-obs.list" >/dev/null
    as_root chmod 0644 "${ROOTFS_MOUNT}/etc/apt/sources.list.d/marble-obs.list"
    run_target apt-get --error-on=any update
    info "persisted OBS source: $obs_url"
fi

run_target apt-get check

as_root rm -rf "$stage_host"
echo "All device packages installed and verified ($krel)"
