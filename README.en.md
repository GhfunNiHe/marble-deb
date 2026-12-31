# marble-deb

[![Build Debian RootFS](https://github.com/GhfunNiHe/marble-deb/actions/workflows/rootfs-debian.yml/badge.svg?branch=main)](https://github.com/GhfunNiHe/marble-deb/actions/workflows/rootfs-debian.yml)
[![Build Ubuntu RootFS](https://github.com/GhfunNiHe/marble-deb/actions/workflows/rootfs-ubuntu.yml/badge.svg?branch=main)](https://github.com/GhfunNiHe/marble-deb/actions/workflows/rootfs-ubuntu.yml)

> Simplified Chinese version: [README.md](README.md)

> **Project Status**
>
> This project is still under active development. Some features may be incomplete, and build artifacts may contain unknown issues.
>
> If you encounter a problem, please open an [Issue](https://github.com/GhfunNiHe/marble-deb/issues).

---

## Overview

This repository uses **GitHub Actions** to assemble **Debian** or **Ubuntu** arm64 rootfs and ESP images for the **Xiaomi POCO F5 / Redmi Note 12 Turbo (marble, Qualcomm SM7475)**. Both systems share the partition layout and flashing procedure. Device packages match the selected distribution and suite.

This repository only assembles images. By default, the workflows download the kernel, device support packages, and firmware maintained in [GhfunNiHe/marble-deb-packages](https://github.com/GhfunNiHe/marble-deb-packages) directly from the openSUSE Build Service (OBS) (`https://download.opensuse.org/repositories/home:/GhfunNiHe:/marble-deb-packages/`). The build verifies the repository signature with the project’s public key and keeps the signed OBS repository in the image (`/etc/apt/sources.list.d/marble-obs.list` and `/etc/apt/keyrings/marble-obs.asc`) for future updates. Only when `deb_repo` or `deb_release` is set at run time does the build skip OBS and omit the OBS repository from the image.

When published to a GitHub Release, the images are converted to Android sparse images and compressed:

- `rootfs.simg.7z.*`: ext4 rootfs, split into ~2 GiB (2047 MiB) volumes;
- `esp.simg.xz`: FAT ESP containing the kernel, DTB, and U-Boot boot configuration;
- `SHA256SUMS`: SHA-256 checksums for the compressed release images.

The system does not use an initramfs; U-Boot starts the kernel directly.

---

## Quick Start

### 1. Fork and Enable Actions

Click **Fork** in the upper-right corner to copy the repository to your GitHub account.

Open the **Actions** tab in your fork. If GitHub asks you to enable the workflows, click
`I understand my workflows, go ahead and enable them`.

The default OBS repository URL is hardcoded in the CI configuration, so **no OBS variable setup is needed** after forking, and the OBS source is kept in the built image. To use a GitHub release instead, specify `deb_repo` or `deb_release` when starting the workflow (this skips OBS and does not add the OBS source to the image).

### 2. Run the Build

Select **Build Debian RootFS** (Debian) or **Build Ubuntu RootFS** (Ubuntu) in the left sidebar, then click **Run workflow** on the right.

Expand the form to adjust the build parameters. See [Advanced Configuration](#advanced-configuration) for details. With all defaults unchanged:

- **Debian** builds Debian `trixie` with the Phosh desktop, username `Redmi`, and hostname `marble-debian`;
- **Ubuntu** builds Ubuntu `noble` with the GNOME desktop, username `Redmi`, and hostname `marble-ubuntu`.

Click the green **Run workflow** button to start the build.

### 3. Download the Images

There are two ways to get the images after a successful build:

- **Releases** (recommended, requires `publish_release` enabled): a successful build converts the raw images into Android sparse images, compresses them, and publishes a release whose title and tag include the system, suite, desktop, and build time (UTC). A Debian build is titled like `Debian trixie · Phosh (2026-10-27 13:55 UTC)` with tag `debian-trixie-phosh-20261027-1355`; an Ubuntu build is titled like `Ubuntu noble · GNOME (2026-10-27 13:55 UTC)` with tag `ubuntu-noble-gnome-20261027-1355`. The release body also lists System, Desktop, Hostname, and User, and provides `rootfs.simg.7z.*`, `esp.simg.xz`, and `SHA256SUMS` directly.
- **Artifacts**: open the run summary and download `rootfs-<suite>-<desktop>` and `esp-<suite>-<desktop>` from the **Artifacts** section. Artifacts contain the raw (non-sparse) `rootfs.img` and `esp.img` images (without `SHA256SUMS`, retained for 14 days).

---

## Advanced Configuration

The following inputs are available when running either workflow through `workflow_dispatch`. Both workflows share most inputs (`fxxk_snap` is Ubuntu-only); the Default column lists **Debian / Ubuntu** values.

| Parameter | Description | Options | Default (Debian / Ubuntu) |
|---|---|---|---|
| **distro_suite** | Distribution release to install. Debian `trixie` is Debian 13, `forky` is Debian 14, and `sid` is the rolling development release; Ubuntu `noble` is 24.04 LTS, `resolute` is 26.04 and `stonking` is 26.10. | `trixie` / `forky` / `sid`; `noble` / `resolute` / `stonking` | `trixie` / `noble` |
| **desktop** | Desktop environment to preinstall. On Ubuntu, `KDE Plasma` installs the official Plasma meta-package `kde-plasma-desktop`; select `server` to build without a graphical interface. | `Phosh` / `KDE Plasma Mobile` / `KDE Plasma` / `GNOME` / `server` | `Phosh` / `GNOME` |
| **autologin** | Whether the created user should be logged in automatically. GNOME uses GDM; KDE Plasma and Plasma Mobile use SDDM on Debian `trixie` and Ubuntu, and `plasma-login-manager` on Debian `forky` and newer; **not applicable to Phosh**, which has to go through a greeter (Debian `phrog`; Ubuntu `noble` `phog`, `resolute` and newer `phrog`) — greetd's `initial_session` bypasses it and the session then misses `XDG_CURRENT_DESKTOP`, so gnome-control-center refuses to start and the phone has no Settings app. Not applicable to `server` mode. | `true` / `false` | `true` |
| **username** | Name of the non-root user. The user is added to the available `sudo`, `audio`, `video`, `render`, `input`, `netdev`, and `plugdev` groups. | string | `Redmi` |
| **hostname** | System hostname. | string | `marble-debian` / `marble-ubuntu` |
| **language** | System locale. Selecting `None (C.UTF-8)` keeps the default locale; selecting another option generates both `en_US.UTF-8` and the selected locale, and makes the selected locale the default. | `None (C.UTF-8)` / `en_US.UTF-8` / `zh_CN.UTF-8` / `zh_TW.UTF-8` / `ja_JP.UTF-8` / `ko_KR.UTF-8` / `de_DE.UTF-8` / `fr_FR.UTF-8` / `es_ES.UTF-8` / `ru_RU.UTF-8` | `None (C.UTF-8)` |
| **image_size** | Rootfs image size. | e.g. `10G`, `8192M` | `10G` |
| **esp_size** | ESP image size; must not exceed the device's ESP partition size. | a size such as `128M` or `1G` | `128M` |
| **root_partition** | GPT partition label containing the rootfs. The value is written to `fstab`, and the kernel package's `postinst` copies it to `root=` in `extlinux.conf`. It must match the actual partition label. | GPT partition label | `linux` |
| **deb_repo** | GitHub repository for device packages. Leave both this and `deb_release` empty to use and persist the built-in OBS source. Setting either field skips OBS (and omits it from the image) and downloads standalone `.deb` assets only. If only a tag is set, the repository defaults to `GhfunNiHe/marble-deb-packages`. | `owner/repository` | empty |
| **deb_release** | GitHub release tag. Specifying only `deb_repo` or using `latest` downloads the repository’s latest release. The release must include the device packages and supporting dependencies for the selected suite. | release tag | empty |
| **extra_deb_urls** | Additional HTTP or HTTPS `.deb` URLs. Works with either package source without switching between them. Separate URLs with semicolons (`;`) only, without spaces. | `https://example.org/a.deb;https://example.org/b.deb` | empty |
| **publish_release** | Whether to convert the images to sparse format, compress them, and publish a GitHub Release after a successful build. | `true` / `false` | `true` |
| **extra_packages** | Extra packages to install with the base set. Separate names with semicolons (`;`) only, without spaces. | `git;htop;tmux` | empty |
| **enable_adbd** | Whether to preinstall and enable early-boot USB ADB debugging (`adbd` over FunctionFS `0x18d1:0x4ee7`). Binds the UDC only in peripheral mode without overriding the Type-C role switch, preserving automatic USB OTG host/peripheral switching. Packaged natively in Debian `trixie`+ and Ubuntu `resolute`+; Ubuntu `noble` (24.04) does not ship `adbd` in its archive (use a newer suite or supply DEBs via `extra_deb_urls`). | `true` / `false` | `false` |
| **fxxk_snap** | Ubuntu only: whether to block and purge `snapd` and install the deb Firefox from the mozillateam PPA. When disabled, the PPA is not added, Firefox is not installed, and `snapd` is neither blocked nor purged. | `true` / `false` | — / `true` |

### Ubuntu Build Notes

- arm64 packages come from `main`, `restricted`, `universe`, and `multiverse` on `ports.ubuntu.com`. Ubuntu's official Firefox is a snap; with `fxxk_snap` enabled (the default) the build blocks `snapd`, installs the deb from the mozillateam PPA, and purges `snapd` afterwards. If that PPA lacks a build for the current architecture, the Firefox failure is only a warning and does not abort the build. When `fxxk_snap` is disabled, the PPA is not added, Firefox is not installed, and `snapd` is neither blocked nor purged.
- `KDE Plasma` maps to the official Plasma meta-package `kde-plasma-desktop`, not Kubuntu's meta-package; `KDE Plasma Mobile` and `Phosh` are separate options, matching Debian.
- The Phosh greeter depends on the suite: `noble` uses `phog` (the archive has no `phrog`), while `resolute`/`stonking` use `phrog` plus `squeekboard`. Both are started by `greetd` without `initial_session`, so `autologin` has no effect under Phosh.
- Virtual keyboard: `noble` (Plasma 5.27) uses `maliit-keyboard`, and `resolute`/`stonking` (Plasma 6.6+) use `plasma-keyboard`. Plasma and Plasma Mobile use SDDM on all suites.

> **Common Notes**
>
> - The initial passwords for the normal user and root come from the repository secret `ROOTFS_PASSWORD`. Create this secret before running the build.
> - If `ROOTFS_PASSWORD` is not set, the build still runs, but the password falls back to the insecure default value `password`.
> - `esp_size` must not exceed the device's ESP partition size.
> - `root_partition` must match the actual GPT partition label. The ESP partition label must remain `esp`, because U-Boot locates the boot partition by that label.
> - Enable `enable_adbd` only for debugging: Debian/Ubuntu `adbd` runs as `root` without interactive host-key prompts, granting root `adb shell` access over USB.

---

## Artifacts

| Artifact | Source | Description |
|---|---|---|
| `rootfs.simg.7z.*` | Release | Android sparse ext4 image with no partition table. The filesystem LABEL is fixed to `linux`; booting uses the GPT partition label specified by `root_partition`. Split into ~2 GiB (2047 MiB) volumes; keep all volumes to extract. |
| `esp.simg.xz` | Release | Android sparse FAT image with LABEL `ESP` and 4096-byte logical sectors. |
| `SHA256SUMS` | Release | SHA-256 checksums for `rootfs.simg.7z.*` and `esp.simg.xz`. |
| `rootfs.img` / `esp.img` | Artifacts | Raw (non-sparse) ext4 and FAT images uploaded in `rootfs-<suite>-<desktop>` and `esp-<suite>-<desktop>`. |

The ESP contains:

- `/marble/vmlinuz`;
- `/marble/sm8475-xiaomi-marble.dtb`;
- `/extlinux/extlinux.conf`.

`vmlinuz` must be an uncompressed arm64 `Image`, because U-Boot boots the kernel with `booti`.

The ESP must use 4096-byte logical sectors. The marble UFS uses 4096-byte logical sectors; with a 512-byte FAT, Linux may fail to mount the ESP, resulting in emergency mode or a black screen. The build parses the FAT BPB and verifies the sector size.

`esp.simg` is a bare filesystem image rather than a disk image, so its loop mount used during assembly has no `PARTLABEL`. The kernel `postinst` therefore also accepts the image's filesystem `LABEL=ESP`; on the device, the partition should still retain `PARTLABEL=esp`.

The device boot chain is:

```text
ABL
  -> boot_b (U-Boot)
  -> esp:/extlinux/extlinux.conf
  -> esp:/marble/vmlinuz + DTB
  -> root=PARTLABEL=<root_partition>
```

The build also checks that all expected ESP files are present, that the kernel is an uncompressed arm64 Image, and that `root=` in `extlinux.conf` matches `fstab`.

---

## Flashing

### Prerequisites

- Bootloader is unlocked;
- a third-party recovery such as TWRP or OrangeFox is installed;
- `platform-tools` is configured on your computer;
- `esp` and rootfs partitions already exist on the device (the default rootfs label is `linux`).

> **Warning**
>
> The following steps modify device partitions and may cause data loss. Back up important data first, and make sure you understand each command.

### Flash the Images

These instructions assume a dual-boot setup with `esp` and `linux` already partitioned.

Download the current device's [U-Boot image](https://github.com/iLtanaka/u-boot-marble/releases/download/v20261008/boot-uboot.img) and the published Release files.

Download `rootfs.simg.7z.*`, `esp.simg.xz`, and `SHA256SUMS` from Releases, place them all in one directory, and run:

```bash
# 1. Verify and decompress the images
sha256sum -c SHA256SUMS
7z x rootfs.simg.7z.001
xz -d esp.simg.xz

# 2. Flash U-Boot
fastboot flash boot_b path/to/boot-uboot.img

# 3. Flash the ESP
fastboot flash esp esp.simg

# 4. Flash the rootfs
fastboot flash linux rootfs.simg

# 5. Set the active boot slot
fastboot set_active b

# 6. Reboot
fastboot reboot
```

If you downloaded the raw `rootfs.img` and `esp.img` from Artifacts instead, skip the checksum and extraction steps and flash them directly (or convert them with `img2simg` first).

If you used a custom label for `root_partition`, replace `linux` in `fastboot flash linux` with the actual partition label.

The ESP partition label must remain `esp`; do not change only `root_partition` while ignoring the actual partition layout.

---

## Device Components

See [GhfunNiHe/marble-deb-packages](https://github.com/GhfunNiHe/marble-deb-packages) for device package sources and build configuration. Patch, version, and per-suite dependency details are recorded in each package’s `debian/changelog` and `.obs/targets.json`.

Debian provides the `fprintd` service in its official repositories. Install it with `sudo apt install fprintd`. The marble kernel includes drivers for the FPC 1540 and Goodix 3626 side-mounted sensors.

On an FPC 1540 phone with the marble `libfprint` driver and the `marble-fpc-sensor` backend installed, run `fprintd-list "$USER"` in a local desktop terminal to list the reader. During testing, `finger-present` changed to true on contact and false on release while a client held the reader. PolicyKit restricts claims from SSH sessions. Enrollment still needs hardware authorization from the stock Gatekeeper service. Fingerprint matching and desktop unlock are unavailable. The Goodix 3626 variant and the Ubuntu user-space stack still need hardware testing.

| Package | Purpose | Upstream |
|---|---|---|
| `linux-xiaomi-marble` | marble kernel, DTB, kernel modules, and ESP boot payload. | [GhfunNiHe/linux-marble](https://github.com/GhfunNiHe/linux-marble) |
| `marble-device-support` | Device services, including WLAN / Bluetooth MAC restoration, NetworkManager configuration, sensor recovery, display-rotation integration, IMS enablement, and hardware tuning. | [iLtanaka/marble-device-support](https://github.com/iLtanaka/marble-device-support) |
| `modemmanager-marble` | ModemManager with marble patches for GNSS unlocking, NMEA synthesis, and related fixes. | [freedesktop ModemManager](https://gitlab.freedesktop.org/mobile-broadband/ModemManager) |
| `libqmi` | QMI communication library including the QMI_LOC client-identification TLV. | [freedesktop libqmi](https://gitlab.freedesktop.org/mobile-broadband/libqmi) |
| `libssc` | Qualcomm SSC / SLPI sensor communication library. | [DylanVanAssche/libssc](https://codeberg.org/DylanVanAssche/libssc) |
| `iio-sensor-proxy-ssc` | Exposes SSC sensor data over D-Bus for desktop environments. | [hadess/iio-sensor-proxy](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy) |
| `libva-v4l2-iris` | VA-API backend providing hardware H.264 / HEVC / VP9 decoding together with the kernel patch. | [FFT-infra/qualcomm-iris-vaapi](https://github.com/FFT-infra/qualcomm-iris-vaapi) |
| `libcamera` / `gstreamer1.0-libcamera` | marble-adapted libcamera stack with GStreamer and V4L2 compatibility layers. | [libcamera](https://git.libcamera.org/libcamera/libcamera.git) |
| `libfprint-2-2` / `marble-fpc-sensor` | libfprint build and user-space backend for the marble FPC 1540 side fingerprint reader. | [freedesktop libfprint](https://gitlab.freedesktop.org/libfprint/libfprint) |
| `hexagonrpcd` / `callaudiod` / `swclock-offset` | Qualcomm Hexagon DSP RPC daemon, call audio routing, and software clock offset restoration. | respective upstream projects (see `marble-deb-packages`) |
| `firmware-xiaomi-marble-installer` | Downloads and verifies the pinned firmware from GitHub during image creation, installs the firmware and sensor registry, and builds the audio topology. | [GhfunNiHe/firmware-xiaomi-marble](https://github.com/GhfunNiHe/firmware-xiaomi-marble) |

---

## License and Third-Party Components

This repository is released under the **MIT** license; see [LICENSE](LICENSE).

The repository and build process use the following third-party content. All rights remain with the respective owners:

| Content | Source | License |
|---|---|---|
| `.github/workflows/rootfs-debian.yml` | this repository | MIT |
| `.github/workflows/rootfs-ubuntu.yml` | this repository | MIT |
| `.github/scripts/*` | this repository | MIT |
| all device `.deb` packages | [GhfunNiHe/marble-deb-packages](https://github.com/GhfunNiHe/marble-deb-packages) | see each package’s `debian/copyright` |
| `libva-v4l2-iris` | [FFT-infra/qualcomm-iris-vaapi](https://github.com/FFT-infra/qualcomm-iris-vaapi) | MIT and LGPL-2.0 |
| kernel, drivers, and device patches | their respective upstream projects listed above | GPL-2.0-only and others, following upstream |
| firmware blobs | Qualcomm / Xiaomi, distributed only for the device | proprietary, for running Linux on your own device |

---

## Credits

This project benefits from the following projects and community work:

- **iLtanaka**: mainline marble port, including the kernel, U-Boot, device-support layer, pmaports, firmware packages, and ALT Mobile integration;
- **LazyBonesLZY** ported the stock fingerprint drivers to Linux 7.2 and mapped the interrupt, reset, and power supplies on marble. Fingerprint Cards AB’s FPC 1540 driver credits Aleksej Makarov and Henrik Tillman. Goodix supplied the 3626 driver, and Wuzhen wrote the Xiaomi fingerprint platform driver. [Driver port](https://github.com/LazyBonesLZY/linux-marble/commit/07d993a17b11f0da3d8d942f228e6ddc20341867) · [Board wiring](https://github.com/LazyBonesLZY/linux-marble/commit/42169ddd1104bbda638547849b4305bfff0b0601) · [Sensor power supplies](https://github.com/LazyBonesLZY/linux-marble/commit/91af1bd833f6c282a8a97b3bced640b84dc3de6e)
- **ianchb** provided the reference implementation for ath11k MAC configuration. ianchb developed the FPC1553 user-space port for the Xiaomi Pad 6S Pro (sheng). The marble FPC1540 backend uses its QSEECom interface header and Qualcomm’s MINK adaptor. [QSEECom interface](https://github.com/ianchb/xiaomi-sheng-fingerprint/blob/76e7301163b0e708f609c9864b3e5833e9f57402/backend/include/fpc_qtee_compat.h) · [Qualcomm MINK adaptor](https://github.com/qualcomm/minkipc/tree/ce145804d9e994e0a7913f8d224d52e84bce6608/libminkadaptor)
- **Dylan Van Assche**: SSC backends for `libssc` and `iio-sensor-proxy`;
- **DebianOnMobile**: Phosh metapackages and mobile integration.
