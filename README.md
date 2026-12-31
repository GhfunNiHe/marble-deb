# marble-deb

[![Build Debian RootFS](https://github.com/GhfunNiHe/marble-deb/actions/workflows/rootfs-debian.yml/badge.svg?branch=main)](https://github.com/GhfunNiHe/marble-deb/actions/workflows/rootfs-debian.yml)
[![Build Ubuntu RootFS](https://github.com/GhfunNiHe/marble-deb/actions/workflows/rootfs-ubuntu.yml/badge.svg?branch=main)](https://github.com/GhfunNiHe/marble-deb/actions/workflows/rootfs-ubuntu.yml)

> English version: [README.en.md](README.en.md)

> **项目状态**
>
> 本项目仍在持续开发中，部分功能可能尚未完善，构建产物可能存在未知问题。
>
> 如果遇到问题，欢迎提交 [Issue](https://github.com/GhfunNiHe/marble-deb/issues)。

---

## 项目简介

本项目使用 **GitHub Actions**，为 **小米 POCO F5 / Redmi Note 12 Turbo（marble，高通 SM7475）** 组装 **Debian** 或 **Ubuntu** arm64 的 rootfs 与 ESP 镜像。两套系统共用分区布局和刷机流程，设备包按发行版版本选择。

本仓库只组装镜像。内核、设备支持层和固件等软件包由 [GhfunNiHe/marble-deb-packages](https://github.com/GhfunNiHe/marble-deb-packages) 维护，工作流默认直接从 openSUSE Build Service（OBS）下载（`https://download.opensuse.org/repositories/home:/GhfunNiHe:/marble-deb-packages/`）。构建时使用该项目公钥校验仓库签名，并在镜像中保留该 OBS 软件源（`/etc/apt/sources.list.d/marble-obs.list` 与 `/etc/apt/keyrings/marble-obs.asc`）以便后续更新；仅在运行时指定 `deb_repo` 或 `deb_release` 时跳过 OBS 且不在镜像中保留 OBS 软件源。

发布到 GitHub Release 时，构建产物会转换为 Android sparse 镜像并压缩：

- `rootfs.simg.7z.*`：ext4 rootfs，按约 2 GiB（2047 MiB）分卷；
- `esp.simg.xz`：FAT ESP，包含内核、DTB 与 U-Boot 启动配置；
- `SHA256SUMS`：上述镜像压缩包的 SHA-256 校验值。

系统不使用 initramfs，由 U-Boot 直接启动内核。

---

## 快速开始

### 1. Fork 并启用 Actions

点击仓库右上角的 **Fork**，将项目复制到自己的 GitHub 账号。

进入 Fork 后仓库的 **Actions** 页面。如果 GitHub 提示需要启用工作流，点击
`I understand my workflows, go ahead and enable them`。

默认 OBS 软件源已直接硬编码在 CI 配置中，Fork 后**无需配置任何 OBS 变量**即可直接运行构建，且会在镜像中保留该 OBS 软件源。若需改用 GitHub Release，在运行时填写 `deb_repo` 或 `deb_release` 即可（此时不使用 OBS，也不会在镜像中保留 OBS 软件源）。

### 2. 运行构建

在左侧选择 **Build Debian RootFS**（Debian）或 **Build Ubuntu RootFS**（Ubuntu），点击右侧的 **Run workflow**。

展开后可以调整构建参数，具体说明见[高级配置](#高级配置)。如果全部保持默认：

- **Debian** 将构建 Debian `trixie`、Phosh 桌面、用户名 `Redmi`、主机名 `marble-debian`；
- **Ubuntu** 将构建 Ubuntu `noble`、GNOME 桌面、用户名 `Redmi`、主机名 `marble-ubuntu`。

确认参数后，点击绿色的 **Run workflow** 开始构建。

### 3. 下载产物

构建完成后，可以通过两种方式获取产物：

- **Releases**（推荐，需开启 `publish_release`）：构建成功会自动将原始镜像转换为 Android sparse 镜像、压缩并发布 Release，标题与 tag 均包含系统、版本、桌面环境与构建时间（UTC）。Debian 构建标题形如 `Debian trixie · Phosh (2026-10-27 13:55 UTC)`，tag 为 `debian-trixie-phosh-20261027-1355`；Ubuntu 构建标题形如 `Ubuntu noble · GNOME (2026-10-27 13:55 UTC)`，tag 为 `ubuntu-noble-gnome-20261027-1355`。Release 正文还会列出 System、Desktop、Hostname、User 等参数，直接提供 `rootfs.simg.7z.*`、`esp.simg.xz` 与 `SHA256SUMS`。
- **Artifacts**：打开本次运行的摘要页面，在 **Artifacts** 区域下载 `rootfs-<suite>-<desktop>` 与 `esp-<suite>-<desktop>`。Artifact 中为未转换 sparse 的原始镜像 `rootfs.img` 与 `esp.img`（不包含 `SHA256SUMS`，保留 14 天）。

---

## 高级配置

通过 `workflow_dispatch` 运行任一工作流时使用以下参数。两个工作流共享大部分参数（`fxxk_snap` 仅适用于 Ubuntu），下表的「默认值」按 **Debian / Ubuntu** 顺序列出。

| 参数 | 说明 | 可选值 | 默认值（Debian / Ubuntu） |
|---|---|---|---|
| **distro_suite** | 要安装的发行版版本。Debian `trixie` 为 Debian 13，`forky` 为 Debian 14，`sid` 为滚动开发版；Ubuntu `noble` 为 24.04 LTS，`resolute` 为 26.04，`stonking` 为 26.10。 | `trixie` / `forky` / `sid`；`noble` / `resolute` / `stonking` | `trixie` / `noble` |
| **desktop** | 预装的桌面环境。Ubuntu 的 `KDE Plasma` 安装官方 Plasma 元包 `kde-plasma-desktop`；选择 `server` 时不安装图形界面。 | `Phosh` / `KDE Plasma Mobile` / `KDE Plasma` / `GNOME` / `server` | `Phosh` / `GNOME` |
| **autologin** | 是否自动登录创建的用户。GNOME 使用 GDM；KDE Plasma 与 Plasma Mobile 在 Debian `trixie` 和 Ubuntu 上使用 SDDM，在 Debian `forky` 及更新版本使用 `plasma-login-manager`；**Phosh 不适用**——它必须经过 greeter（Debian 为 `phrog`，Ubuntu `noble` 为 `phog`，`resolute` 及更新为 `phrog`），greetd 的 `initial_session` 会绕过 greeter 导致会话缺少 `XDG_CURRENT_DESKTOP`，GNOME 控制中心拒绝启动、系统没有「设置」应用。`server` 模式不适用。 | `true` / `false` | `true` |
| **username** | 非 root 用户名。用户会加入系统中可用的 `sudo`、`audio`、`video`、`render`、`input`、`netdev`、`plugdev` 等用户组。 | 字符串 | `Redmi` |
| **hostname** | 系统主机名。 | 字符串 | `marble-debian` / `marble-ubuntu` |
| **language** | 系统语言。选择 `None (C.UTF-8)` 时保留默认 locale；选择其他项时会同时生成 `en_US.UTF-8` 和所选 locale，并将所选 locale 设为默认。 | `None (C.UTF-8)` / `en_US.UTF-8` / `zh_CN.UTF-8` / `zh_TW.UTF-8` / `ja_JP.UTF-8` / `ko_KR.UTF-8` / `de_DE.UTF-8` / `fr_FR.UTF-8` / `es_ES.UTF-8` / `ru_RU.UTF-8` | `None (C.UTF-8)` |
| **image_size** | rootfs 镜像大小。 | 形如 `10G`、`8192M` | `10G` |
| **esp_size** | ESP 镜像大小，不应超过设备的 ESP 分区大小。 | 形如 `128M`、`1G` 的大小 | `128M` |
| **root_partition** | rootfs 所在 GPT 分区的标签。该值会写入 `fstab`，并由内核包的 `postinst` 同步到 `extlinux.conf` 的 `root=`。必须与实际分区标签一致。 | GPT 分区标签 | `linux` |
| **deb_repo** | 设备包的 GitHub 仓库。与 `deb_release` 都留空时使用内置 OBS 源并写入镜像；填写任一项即跳过 OBS（不写入 OBS 源），只下载 Release 中单独发布的 `.deb`。只填标签时使用 `GhfunNiHe/marble-deb-packages`。 | `owner/repository` | 空 |
| **deb_release** | GitHub Release 标签。只填 `deb_repo` 或标签为 `latest` 时下载该仓库的最新 Release。请确保该 Release 包含目标系统所需的全部设备包及配套依赖。 | Release 标签 | 空 |
| **extra_deb_urls** | 额外的 HTTP 或 HTTPS `.deb` 链接，适用于两种下载方式，不切换设备包来源。多个链接仅用英文分号 `;` 分隔，不加空格。 | `https://example.org/a.deb;https://example.org/b.deb` | 空 |
| **publish_release** | 构建成功后是否将镜像转换为 sparse、压缩并发布 GitHub Release。 | `true` / `false` | `true` |
| **extra_packages** | 随基础软件包一起安装的额外软件包。多个包名仅用英文分号 `;` 分隔，不加空格。 | `git;htop;tmux` | 空 |
| **enable_adbd** | 是否安装并启用早期启动的 USB ADB 调试服务（`adbd`，FunctionFS `0x18d1:0x4ee7`）。仅在 USB 外设模式下绑定 UDC，不写入 Type-C 角色开关，完整保留 USB OTG 主机模式自动切换。Debian `trixie` 及更新版本、Ubuntu `resolute` 及更新版本官方源原生提供 `adbd`；Ubuntu `noble`（24.04）官方源不含该包（需使用更新版本或通过 `extra_deb_urls` 提供）。 | `true` / `false` | `false` |
| **fxxk_snap** | 仅 Ubuntu：是否阻止并清除 `snapd`，并从 mozillateam PPA 安装 deb 版 Firefox。关闭时不添加该 PPA、不安装 Firefox，也不阻止或清除 `snapd`。 | `true` / `false` | — / `true` |

### Ubuntu 构建说明

- arm64 软件包来自 `ports.ubuntu.com` 的 `main`、`restricted`、`universe`、`multiverse`。Ubuntu 官方 Firefox 是 snap 封装，`fxxk_snap`（默认开启）会阻止 `snapd`、从 mozillateam PPA 安装 deb 版 Firefox，并在最后清除 `snapd`；若该 PPA 缺少当前架构的构建，Firefox 安装失败只告警，不会中断构建。关闭 `fxxk_snap` 时不添加该 PPA、不安装 Firefox，也不阻止或清除 `snapd`。
- `KDE Plasma` 对应官方 Plasma 的 `kde-plasma-desktop`，不使用 Kubuntu 元包；`KDE Plasma Mobile` 与 `Phosh` 和 Debian 一样是独立选项。
- Phosh 的登录器按套件分流：`noble` 使用 `phog`（archive 中没有 `phrog`），`resolute`/`stonking` 使用 `phrog` 与 `squeekboard`。两者都由 `greetd` 启动，且不写 `initial_session`，因此 Phosh 下 `autologin` 不生效。
- 虚拟键盘：`noble`（Plasma 5.27）使用 `maliit-keyboard`，`resolute`/`stonking`（Plasma 6.6+）使用 `plasma-keyboard`。Plasma 与 Plasma Mobile 在各套件中都使用 SDDM。

> **通用注意事项**
>
> - 镜像中普通用户和 root 的初始密码来自仓库 Secret `ROOTFS_PASSWORD`，建议在运行构建前创建该 Secret。
> - 如果未设置 `ROOTFS_PASSWORD`，构建仍会继续，但密码会回退为不安全的默认值 `password`。
> - `esp_size` 不应超过设备的 ESP 分区大小。
> - `root_partition` 必须与实际 GPT 分区标签一致；ESP 分区标签固定为 `esp`，因为 U-Boot 会按该标签查找启动分区。
> - `enable_adbd` 仅建议在本地调试时开启：Debian/Ubuntu 的 `adbd` 以 `root` 身份运行且不含公钥授权弹窗，开启后接入电脑即可通过 `adb shell` 获得 root 会话。

---

## 产物说明

| 产物 | 来源 | 说明 |
|---|---|---|
| `rootfs.simg.7z.*` | Release | Android sparse ext4 镜像，没有分区表；文件系统 LABEL 固定为 `linux`，启动时使用 `root_partition` 指定的 GPT 分区标签。按约 2 GiB（2047 MiB）分卷，解压需同时保留全部分卷。 |
| `esp.simg.xz` | Release | Android sparse FAT 镜像，LABEL 为 `ESP`，使用 4096 字节逻辑扇区。 |
| `SHA256SUMS` | Release | `rootfs.simg.7z.*` 与 `esp.simg.xz` 的 SHA-256 校验值。 |
| `rootfs.img` / `esp.img` | Artifacts | 未转换 sparse 的原始 ext4 / FAT 镜像（位于 `rootfs-<suite>-<desktop>` 与 `esp-<suite>-<desktop>` Artifact 中）。 |

ESP 中包含：

- `/marble/vmlinuz`；
- `/marble/sm8475-xiaomi-marble.dtb`；
- `/extlinux/extlinux.conf`。

`vmlinuz` 必须是未压缩的 arm64 `Image`，因为 U-Boot 使用 `booti` 启动内核。

ESP 必须使用 4096 字节逻辑扇区。marble 的 UFS 逻辑扇区大小为 4096 字节；使用 512 字节 FAT 时，Linux 可能无法挂载 ESP，表现为紧急模式或黑屏。构建过程会解析 FAT BPB 并检查扇区大小。

`esp.simg` 是裸文件系统镜像而不是磁盘镜像，因此构建阶段挂载它时没有 `PARTLABEL`。内核包的 `postinst` 因此也接受镜像的文件系统 `LABEL=ESP`；设备上的 ESP 分区仍应保留 `PARTLABEL=esp`。

设备启动链如下：

```text
ABL
  -> boot_b（U-Boot）
  -> esp:/extlinux/extlinux.conf
  -> esp:/marble/vmlinuz + DTB
  -> root=PARTLABEL=<root_partition>
```

构建过程中还会检查 ESP 文件是否齐全、内核是否为未压缩 arm64 Image，以及 `extlinux.conf` 的 `root=` 是否与 `fstab` 一致。

---

## 刷机

### 前置条件

- 已解锁 Bootloader；
- 已安装 TWRP / OrangeFox 等第三方 Recovery；
- 电脑已配置 `platform-tools`；
- 设备上已经创建 `esp` 与 rootfs 分区（默认标签为 `linux`）。

> **警告**
>
> 以下操作会修改设备分区并可能造成数据丢失。请先备份重要数据，并确认自己理解每条命令的作用。

### 刷入镜像

假设你使用双系统启动方式，并且已经分区好 `esp` 和 `linux`。

下载当前设备的 [U-Boot 镜像](https://github.com/iLtanaka/u-boot-marble/releases/download/v20261008/boot-uboot.img) 以及构建好的 Release 产物。

从 Releases 下载 `rootfs.simg.7z.*`、`esp.simg.xz` 与 `SHA256SUMS`，全部放在同一目录，然后执行：

```bash
# 1. 校验并解压镜像
sha256sum -c SHA256SUMS
7z x rootfs.simg.7z.001
xz -d esp.simg.xz

# 2. 刷入 U-Boot
fastboot flash boot_b path/to/boot-uboot.img

# 3. 刷入 ESP
fastboot flash esp esp.simg

# 4. 刷入 rootfs
fastboot flash linux rootfs.simg

# 5. 设置启动槽位
fastboot set_active b

# 6. 重启
fastboot reboot
```

如果只从 Artifacts 下载了原始 `rootfs.img` 与 `esp.img`，可跳过校验与解压步骤，直接刷入（或先用 `img2simg` 转为 sparse 镜像后再刷入）。

如果 `root_partition` 使用了自定义标签，请将 `fastboot flash linux` 中的 `linux` 替换为实际分区标签。

ESP 分区标签必须保持为 `esp`，不要只修改 `root_partition` 而忽略实际分区布局。

---

## 设备组件

设备包源码和构建配置见 [GhfunNiHe/marble-deb-packages](https://github.com/GhfunNiHe/marble-deb-packages)。具体补丁、版本及各发行版套件的依赖组合记录在各包的 `debian/changelog` 与 `.obs/targets.json` 中。

Debian 官方软件源提供通用指纹服务 `fprintd`，可用 `sudo apt install fprintd` 安装。项目内核包含 FPC 1540 和 Goodix 3626 的侧键指纹驱动。

在装有 marble 版 `libfprint` 和 `marble-fpc-sensor` 后端的 FPC 1540 手机上，运行 `fprintd-list "$USER"` 可在桌面终端查看读头。实测中，客户端占用读头时，轻触和松开侧键会让 `finger-present` 分别变为真和假。通过 SSH 占用读头受 PolicyKit 权限限制。指纹录入仍缺少原厂 Gatekeeper 的硬件授权，匹配和桌面解锁尚不可用。Goodix 3626 机型和 Ubuntu 用户态仍待实测。

| 软件包 | 作用 | 上游 |
|---|---|---|
| `linux-xiaomi-marble` | marble 内核、DTB、内核模块与 ESP 启动载荷。 | [GhfunNiHe/linux-marble](https://github.com/GhfunNiHe/linux-marble) |
| `marble-device-support` | 设备支持服务，包括 WLAN / Bluetooth MAC 恢复、NetworkManager 配置、传感器恢复、屏幕旋转联动、IMS 使能和硬件调优。 | [iLtanaka/marble-device-support](https://github.com/iLtanaka/marble-device-support) |
| `modemmanager-marble` | 带 marble 补丁的 ModemManager，用于 GNSS 解锁、NMEA 合成和相关修复。 | [freedesktop ModemManager](https://gitlab.freedesktop.org/mobile-broadband/ModemManager) |
| `libqmi` | QMI 通信库，包含 QMI_LOC 客户端标识 TLV。 | [freedesktop libqmi](https://gitlab.freedesktop.org/mobile-broadband/libqmi) |
| `libssc` | Qualcomm SSC / SLPI 传感器通信库。 | [DylanVanAssche/libssc](https://codeberg.org/DylanVanAssche/libssc) |
| `iio-sensor-proxy-ssc` | 将 SSC 传感器数据提供给 D-Bus，供桌面读取。 | [hadess/iio-sensor-proxy](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy) |
| `libva-v4l2-iris` | VA-API 后端，配合内核补丁提供 H.264 / HEVC / VP9 硬件解码。 | [FFT-infra/qualcomm-iris-vaapi](https://github.com/FFT-infra/qualcomm-iris-vaapi) |
| `libcamera` / `gstreamer1.0-libcamera` | 适配 marble 摄像头的 libcamera 及 GStreamer / V4L2 兼容层。 | [libcamera](https://git.libcamera.org/libcamera/libcamera.git) |
| `libfprint-2-2` / `marble-fpc-sensor` | 面向 marble FPC 1540 侧键指纹读头的 libfprint 与用户态后端。 | [freedesktop libfprint](https://gitlab.freedesktop.org/libfprint/libfprint) |
| `hexagonrpcd` / `callaudiod` / `swclock-offset` | 高通 Hexagon DSP 远程调用守护进程、通话音频路由与 RTC 时间偏移恢复。 | 各自上游项目（见 `marble-deb-packages`） |
| `firmware-xiaomi-marble-installer` | 生成镜像时从 GitHub 下载并校验指定版本的设备固件，安装固件和传感器注册表，生成音频拓扑。 | [GhfunNiHe/firmware-xiaomi-marble](https://github.com/GhfunNiHe/firmware-xiaomi-marble) |

---

## 许可与第三方组件

本仓库以 **MIT** 许可证发布，详见 [LICENSE](LICENSE)。

仓库内以及构建期引入的第三方内容如下，版权归各自权利人所有：

| 内容 | 来源 | 许可 |
|---|---|---|
| `.github/workflows/rootfs-debian.yml` | 本仓库 | MIT |
| `.github/workflows/rootfs-ubuntu.yml` | 本仓库 | MIT |
| `.github/scripts/*` | 本仓库 | MIT |
| 全部设备 `.deb` | [GhfunNiHe/marble-deb-packages](https://github.com/GhfunNiHe/marble-deb-packages) | 见各包 `debian/copyright` |
| `libva-v4l2-iris` | [FFT-infra/qualcomm-iris-vaapi](https://github.com/FFT-infra/qualcomm-iris-vaapi) | MIT and LGPL-2.0 |
| 内核、驱动与设备补丁 | 见上表各上游项目 | GPL-2.0-only 等，随各自上游 |
| 固件 blob | 高通 / 小米，仅随设备分发 | 专有，仅用于在自有设备上运行 Linux |

---

## 致谢

本项目受益于以下项目和社区工作：

- **iLtanaka**：marble 主线移植，包括内核、U-Boot、设备支持层、pmaports、固件包与 ALT Mobile 集成；
- **LazyBonesLZY** 将原厂指纹驱动移植到 Linux 7.2，适配了 marble 的中断、复位和供电。Fingerprint Cards AB 的 FPC 1540 驱动署名 Aleksej Makarov 和 Henrik Tillman。Goodix 提供了 3626 驱动，Wuzhen 编写了小米指纹平台驱动。[驱动移植](https://github.com/LazyBonesLZY/linux-marble/commit/07d993a17b11f0da3d8d942f228e6ddc20341867) · [设备树接线](https://github.com/LazyBonesLZY/linux-marble/commit/42169ddd1104bbda638547849b4305bfff0b0601) · [传感器供电](https://github.com/LazyBonesLZY/linux-marble/commit/91af1bd833f6c282a8a97b3bced640b84dc3de6e)
- **ianchb** 提供了 ath11k MAC 方案的参考实现。ianchb 在小米平板 6S Pro（sheng，FPC1553）上实现了用户态指纹适配。marble 的 FPC1540 后端复用了其中的 QSEECom 接口头文件和高通的 MINK 适配库。[QSEECom 接口](https://github.com/ianchb/xiaomi-sheng-fingerprint/blob/76e7301163b0e708f609c9864b3e5833e9f57402/backend/include/fpc_qtee_compat.h) · [高通 MINK 适配库](https://github.com/qualcomm/minkipc/tree/ce145804d9e994e0a7913f8d224d52e84bce6608/libminkadaptor)
- **Dylan Van Assche**：`libssc` 与 `iio-sensor-proxy` 的 SSC 后端；
- **DebianOnMobile**：Phosh 元包与移动端集成。