#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Fetch a locked distro source package and adapt its build to Noble arm64."""
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import urllib.request

ASSETS = Path(__file__).resolve().parent
REVISION = "+marble2"
PATCH_SOURCE = "https://github.com/dianqk/nixos-android-devices/commit/865fb12ddfb0aaa1496a9c479be7e017df3aac9c"


def download(url, path, digest):
    if not path.exists():
        with urllib.request.urlopen(url, timeout=60) as response:
            path.write_bytes(response.read())
    if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
        raise RuntimeError(f"SHA-256 mismatch: {path}")


def verify_sensor_metadata(source, upstream):
    if upstream == "0.2.0":
        relative = "src/libcamera/camera_sensor_properties.cpp"
    else:
        relative = "src/libcamera/sensor/camera_sensor_properties.cpp"
    properties = (source / relative).read_text()
    expected_modes = {
        "gc02m1": [],
        "ov64b40": [("Off", 0), ("ColorBars", 1), ("ColorBarsFadeToGray", 2)],
        "s5k3p9": [("Off", 0), ("SolidColor", 1), ("ColorBars", 2),
                    ("ColorBarsFadeToGray", 3), ("Pn9", 4)],
    }
    blocks = {}
    for sensor in (*expected_modes, "imx355"):
        marker = f'{{ "{sensor}", {{'
        start = properties.find(marker)
        if start < 0:
            raise RuntimeError(f"Marble sensor properties are missing for {sensor}")
        following = properties.find('\n\t\t{ "', start + len(marker))
        if following < 0:
            following = properties.find("\n\t};", start)
        blocks[sensor] = properties[start:following]

    for sensor, expected in expected_modes.items():
        marker = ".testPatternModes = {"
        mode_start = blocks[sensor].find(marker)
        if mode_start < 0:
            raise RuntimeError(f"Test-pattern metadata is missing for {sensor}")
        mode_body = blocks[sensor][mode_start + len(marker):]
        if mode_body.lstrip().startswith("}"):
            actual = []
        else:
            mode_end = mode_body.find("\n\t\t\t},")
            if mode_end < 0:
                raise RuntimeError(f"Unterminated test-pattern metadata for {sensor}")
            actual = []
            for line in mode_body[:mode_end].splitlines():
                if "TestPatternMode" not in line:
                    continue
                name, index = line.split("TestPatternMode", 1)[1].split(",", 1)
                actual.append((name.strip(), int(index.strip().rstrip(" } ,"))))
        if actual != expected:
            raise RuntimeError(f"Unexpected test-pattern metadata for {sensor}: {actual}")

    if upstream != "0.2.0":
        for sensor, block in blocks.items():
            marker = ".sensorDelays = {"
            delay_start = block.find(marker)
            if delay_start < 0:
                raise RuntimeError(f"Static control delays are missing for {sensor}")
            delay_end = block.find("\n\t\t\t},", delay_start)
            if delay_end < 0:
                raise RuntimeError(f"Unterminated static control delays for {sensor}")
            delay_block = block[delay_start:delay_end]
            for field in ("exposureDelay", "gainDelay", "vblankDelay", "hblankDelay"):
                values = [line.split("=", 1)[1].strip().rstrip(",")
                          for line in delay_block.splitlines() if f".{field} =" in line]
                if values != ["2"]:
                    raise RuntimeError(f"{sensor} {field} must be two frames")


def prepare(target, work):
    entry = json.loads((ASSETS / "sources.json").read_text())[target]
    dsc = work / entry["url"].rsplit("/", 1)[1]
    download(entry["url"], dsc, entry["sha256"])
    checksums = re.search(r"^Checksums-Sha256:\n((?: .+\n)+)", dsc.read_text(), re.M)
    if not checksums:
        raise RuntimeError("Source descriptor has no SHA-256 checksums")
    for line in checksums[1].splitlines():
        digest, _, name = line.split()
        if Path(name).name != name:
            raise RuntimeError(f"Invalid source filename: {name}")
        download(entry["url"].rsplit("/", 1)[0] + "/" + name, work / name, digest)
    source = work / "source"
    subprocess.run(["dpkg-source", "--no-check", "-x", str(dsc), str(source)], check=True)
    upstream = entry["version"].split("-")[0]
    series = ASSETS / "patches" / (upstream + ".series")
    for name in ["preserve-distro-controls.patch", *series.read_text().splitlines()]:
        if not name or name.startswith("#"):
            continue
        with (ASSETS / "patches" / name).open() as patch:
            subprocess.run(["patch", "--batch", "--forward", "--fuzz=0", "-p1"],
                           cwd=source, stdin=patch, check=True)
    verify_sensor_metadata(source, upstream)

    # The host Python ABI differs from the target. Build C/C++ packages only.
    control = source / "debian/control"
    paragraphs = control.read_text().split("\n\n")
    paragraphs = [p for p in paragraphs if not re.search(
        r"^Package: (python3-libcamera|libcamera-qcam)$", p, re.M)]
    control.write_text("\n\n".join(paragraphs))
    for name in ("libpisp-dev", "libtensorflow-lite-dev", "liblttng-ust-dev"):
        text = control.read_text()
        text = re.sub(r"^\s+" + re.escape(name) + r"[^\n]*\n", "", text, flags=re.M)
        control.write_text(text)

    options = (source / "meson_options.txt").read_text()
    flags = ["--libexecdir=libexec/aarch64-linux-gnu", "-Dpipelines=simple,uvcvideo,vimc",
             "-Dgstreamer=enabled", "-Dcam=enabled", "-Dpycamera=disabled",
             "-Dqcam=disabled", "-Ddocumentation=disabled", "-Dtest=true",
             "-Dv4l2=true", "-Dtracing=disabled"]
    for feature in ("libunwind", "libdw", "cam-output-kms", "cam-output-sdl2", "cam-jpeg", "apps-output-dng"):
        if "option('" + feature + "'" in options:
            flags.append("-D" + feature + "=disabled")
    if upstream == "0.2.0":
        flags.append("-Dipas=vimc")
    elif upstream == "0.8.0":
        flags += ["-Dipas=softisp,vimc", "-Dsoftisp-gpu=enabled"]
    else:
        flags.append("-Dipas=simple,vimc")

    rules = source / "debian/rules"
    text = rules.read_text()
    start = text.index("override_dh_auto_configure:")
    end = text.index("# Only make the tests fail", start)
    configure = "override_dh_auto_configure:\n\tdh_auto_configure -- " + " ".join(flags) + "\n\n"
    text = text[:start] + configure + text[end:]
    rules.write_text(text)
    for name in ("libcamera-ipa.install", "libcamera-v4l2.install"):
        install = source / "debian" / name
        install.write_text(install.read_text().replace("usr/lib/*/libcamera/*_ipa_proxy",
                                                    "usr/libexec/*/libcamera/*_ipa_proxy")
                           .replace("usr/lib/*/libcamera/v4l2-compat.so",
                                    "usr/libexec/*/libcamera/v4l2-compat.so"))
    not_installed = source / "debian/not-installed"
    with not_installed.open("a") as stream:
        stream.write("\nusr/share/doc/libcamera-*\nusr/share/man/man1/qcam.1\n")
    version = entry["version"] + REVISION
    changelog = source / "debian/changelog"
    patch_names = ["preserve-distro-controls.patch", *series.read_text().splitlines()]
    patch_names = [name for name in patch_names if name and not name.startswith("#")]
    changelog.write_text(
        f"libcamera ({version}) {target.split('-', 1)[1]}; urgency=medium\n\n"
        "  * Update Marble sensor metadata and backport CAMSS link fixes.\n"
        "  * Build the selected distribution source on Ubuntu 24.04 arm64.\n\n"
        " -- Marble Linux contributors <noreply@marble.local>  Sun, 13 Dec 2026 00:00:00 +0800\n\n"
        + changelog.read_text())
    provenance = source / "debian/marble-source.json"
    provenance.write_text(json.dumps({
        "target": target,
        **entry,
        "revision": REVISION,
        "patch_source": PATCH_SOURCE,
        "patches": patch_names,
    }, indent=2) + "\n")
    with (source / "debian/libcamera-ipa.docs").open("a") as stream:
        stream.write("\ndebian/marble-source.json\n")
    print(f"Prepared {target}: {version} (upstream {upstream})")


if __name__ == "__main__":
    prepare(sys.argv[1], Path(sys.argv[2]).resolve())
