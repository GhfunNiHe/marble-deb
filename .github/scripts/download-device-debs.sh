#!/usr/bin/env bash
# Download device packages before adding any extra_deb_urls.
set -euo pipefail
export LC_ALL=C

fail() {
    echo "::error::$*" >&2
    exit 1
}

default_repo=GhfunNiHe/marble-deb-packages
obs_base_url='https://download.opensuse.org/repositories/home:/GhfunNiHe:/marble-deb-packages'
repo=${DEB_REPO:-}
tag=${DEB_RELEASE:-}
mkdir -p debs
rm -f debs/obs-packages debs/obs-repo-url debs/obs-release.asc
if [[ -n $repo || -n $tag ]]; then
    repo=${repo:-$default_repo}
    if [[ -z $tag || $tag == latest ]]; then
        echo "Downloading device packages from $repo @ latest"
        gh release download --repo "$repo" --dir debs --pattern '*.deb'
    else
        echo "Downloading device packages from $repo @ $tag"
        gh release download --repo "$repo" --dir debs --pattern '*.deb' -- "$tag"
    fi
    compgen -G 'debs/*.deb' >/dev/null || fail "No device DEBs in $repo @ ${tag:-latest}"
    exit 0
fi

root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
manifest="https://raw.githubusercontent.com/$default_repo/main/.obs/targets.json"
curl -fsSL --proto '=https' --retry 3 -o "$root/targets.json" "$manifest"
repository=$(jq -er --arg t "$TARGET" '.targets[$t].repository' "$root/targets.json") \
    || fail "No OBS repository for $TARGET in $manifest"
[[ $repository =~ ^[A-Za-z0-9_][A-Za-z0-9_.+-]*$ ]] || fail "Invalid OBS repository: $repository"
jq -er --arg t "$TARGET" '.packages + .targets[$t].packages | .[]' "$root/targets.json" > "$root/packages"
mapfile -t packages < "$root/packages"
for name in "${packages[@]}"; do
    [[ $name =~ ^[a-z0-9][a-z0-9+.-]+$ ]] || fail "Invalid package for $TARGET: $name"
done

url="$obs_base_url/$repository/"
echo "Downloading $TARGET device packages from $url"
# Subprojects can inherit their signing key and have no _pubkey of their own.
curl -fsSL --proto '=https' --retry 3 -o "$root/obs.asc" "${url}Release.key"
# Isolate APT from the runner's sources, hooks, installed versions and caches.
mkdir -p "$root"/{apt.conf.d,sources.list.d,preferences.d,lists/partial,archives/partial}
touch "$root/status"
echo "deb [arch=arm64 signed-by=$root/obs.asc] $url /" > "$root/sources.list"
export APT_CONFIG="$root/apt.conf"
cat > "$APT_CONFIG" <<EOF
Dir::Etc "$root";
Dir::Etc::main "-";
Dir::State "$root";
Dir::State::status "$root/status";
Dir::Cache "$root";
Dir::Log "$root";
APT::Architecture "arm64";
APT::Architectures { "arm64"; };
Acquire::Languages "none";
Acquire::Retries "3";
EOF
apt-get --error-on=any update
# Flat repositories can also index foreign architectures. Allow only arm64/all.
(cd debs && apt-get download "${packages[@]/%/:arm64}")

# Keep the exact versions and OBS repo metadata so install-device-debs.sh can
# persist the signed OBS source into the image and verify it after desktop install.
for file in debs/*.deb; do
    name=$(dpkg-deb -f "$file" Package)
    version=$(dpkg-deb -f "$file" Version)
    echo "$name $version"
done > debs/obs-packages
printf '%s\n' "$url" > debs/obs-repo-url
cp -- "$root/obs.asc" debs/obs-release.asc
sort -o "$root/packages" "$root/packages"
cut -d' ' -f1 debs/obs-packages | sort | diff -u "$root/packages" - \
    || fail "Unexpected or missing OBS packages for $TARGET"
