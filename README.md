# marble-deb

[![Build Debian RootFS](https://github.com/GhfunNiHe/marble-deb-build/actions/workflows/rootfs-debian.yml/badge.svg?branch=main)](https://github.com/GhfunNiHe/marble-deb-build/actions/workflows/rootfs-debian.yml)
[![Build Ubuntu RootFS](https://github.com/GhfunNiHe/marble-deb-build/actions/workflows/rootfs-ubuntu.yml/badge.svg?branch=main)](https://github.com/GhfunNiHe/marble-deb-build/actions/workflows/rootfs-ubuntu.yml)

> English version: [README.en.md](README.en.md)

> **项目状态**
>
> 本项目仍在持续开发中，部分功能可能尚未完善，构建产物可能存在未知问题。
>
> 如果遇到问题，欢迎提交 [Issue](https://github.com/GhfunNiHe/marble-deb-build/issues)。

---

## 项目简介

本项目使用 **GitHub Actions**，为 **小米 POCO F5 / Redmi Note 12 Turbo（marble，高通 SM7475）** 组装 **Debian** 或 **Ubuntu** arm64 的 rootfs 与 ESP 镜像。两套系统使用相同的设备 `.deb`、分区布局与刷机流程，仅发行版与桌面环境不同。

仓库负责组装系统镜像，并在 Ubuntu 24.04 arm64 环境中为所选发行版回移植 libcamera 补丁。内核、设备支持层、网络与传感器组件、固件等全部以 `.deb` 形式从 [GhfunNiHe/marble-deb-packages](https://github.com/GhfunNiHe/marble-deb-packages) 的 Release 获取。

构建完成后会生成 Android sparse 镜像：

- `rootfs.simg.7z.001`：ext4 rootfs，约 2 GiB 分卷；
- `esp.simg.xz`：FAT ESP，包含内核、DTB 与 U-Boot 启动配置。

系统不使用 initramfs，由 U-Boot 直接启动内核。

---

## 快速开始

### 1. Fork 并启用 Actions

点击仓库右上角的 **Fork**，将项目复制到自己的 GitHub 账号。

进入 Fork 后仓库的 **Actions** 页面。如果 GitHub 提示需要启用工作流，点击
`I understand my workflows, go ahead and enable them`。

### 2. 运行构建

在左侧选择 **Build Debian RootFS**（Debian）或 **Build Ubuntu RootFS**（Ubuntu），点击右侧的 **Run workflow**。

展开后可以调整构建参数，具体说明见[高级配置](#高级配置)。如果全部保持默认：

- **Debian** 将构建 Debian `trixie`、Phosh 桌面、用户名 `Redmi`、主机名 `marble-debian`；
- **Ubuntu** 将构建 Ubuntu `noble`、KDE Plasma（Kubuntu）桌面、用户名 `Redmi`、主机名 `marble-ubuntu`；
- 两者均使用 10 GiB rootfs 与 128 MiB ESP。

确认参数后，点击绿色的 **Run workflow** 开始构建。

### 3. 下载产物

构建完成后，可以通过两种方式获取产物：

- **Releases**（推荐）：构建成功会自动发布 Release，标题与 tag 均包含系统、版本、桌面环境与构建时间（UTC）。Debian 构建标题形如 `Debian trixie · Phosh (2026-10-27 13:55 UTC)`，tag 为 `debian-trixie-phosh-20261027-1355`；Ubuntu 构建标题形如 `Ubuntu noble · KDE Plasma (2026-10-27 13:55 UTC)`，tag 为 `ubuntu-noble-kde-plasma-20261027-1355`。Release 正文还会列出 System、Desktop、Hostname、User 等参数。Release 中直接提供 `rootfs.simg.7z.*`、`esp.simg.xz` 与 `SHA256SUMS`，无需再解压 Artifact ZIP。
- **Artifacts**：打开本次运行的摘要页面，在 **Artifacts** 区域下载 `rootfs-<suite>-<desktop>` 与 `esp-<suite>-<desktop>`。

rootfs 产物中还包含 `SHA256SUMS`，可以在刷机前校验镜像完整性。

---

## 高级配置

通过 `workflow_dispatch` 运行任一工作流时使用以下参数。两个工作流共享大部分参数（`fxxk_snap` 仅适用于 Ubuntu），下表的「默认值」按 **Debian / Ubuntu** 顺序列出。

| 参数 | 说明 | 可选值 | 默认值（Debian / Ubuntu） |
|---|---|---|---|
| **distro_suite** | 要安装的发行版版本。Debian `trixie` 为 Debian 13，`forky` 为 Debian 14，`sid` 为滚动开发版；Ubuntu `noble` 为 24.04 LTS，`resolute` 为 26.04，`stonking` 为 26.10。 | `trixie` / `forky` / `sid`；`noble` / `resolute` / `stonking` | `trixie` / `noble` |
| **desktop** | 预装的桌面环境。Ubuntu 的 `KDE Plasma` 安装官方 Plasma 元包 `kde-plasma-desktop`；选择 `server` 时不安装图形界面。 | `Phosh` / `KDE Plasma Mobile` / `KDE Plasma` / `GNOME` / `server` | `Phosh` / `KDE Plasma` |
| **autologin** | 是否自动登录创建的用户。GNOME 使用 GDM；KDE Plasma 与 Plasma Mobile 在 Debian `trixie` 和 Ubuntu 上使用 SDDM，在 Debian `forky` 及更新版本使用 plasma-login-manager；**Phosh 不适用**——它必须经过 greeter（Debian 为 `phrog`，Ubuntu `noble` 为 `phog`，`resolute` 及更新为 `phrog`），greetd 的 `initial_session` 会绕过 greeter 导致会话缺少 `XDG_CURRENT_DESKTOP`，GNOME 控制中心拒绝启动、系统没有「设置」应用。`server` 模式不适用。 | `true` / `false` | `true` |
| **username** | 非 root 用户名。用户会加入系统中可用的 `sudo`、`audio`、`video`、`render`、`input`、`netdev`、`plugdev` 等用户组。 | 字符串 | `Redmi` |
| **hostname** | 系统主机名。 | 字符串 | `marble-debian` / `marble-ubuntu` |
| **language** | 系统语言。选择 `None (C.UTF-8)` 时保留默认 locale；选择其他项时会同时生成 `en_US.UTF-8` 和所选 locale，并将所选 locale 设为默认。 | `None (C.UTF-8)` / `en_US.UTF-8` / `zh_CN.UTF-8` / `zh_TW.UTF-8` / `ja_JP.UTF-8` / `ko_KR.UTF-8` / `de_DE.UTF-8` / `fr_FR.UTF-8` / `es_ES.UTF-8` / `ru_RU.UTF-8` | `None (C.UTF-8)` |
| **image_size** | rootfs 镜像的初始大小。`fstab` 配置了 `x-systemd.growfs`，首次启动时会自动扩展到实际分区大小。 | 形如 `10G`、`8192M` 的大小 | `10G` |
| **esp_size** | ESP 镜像大小，不应超过设备的 ESP 分区大小。 | 形如 `128M`、`1G` 的大小 | `128M` |
| **root_partition** | rootfs 所在 GPT 分区的标签。该值会写入 `fstab`，并由内核包的 `postinst` 同步到 `extlinux.conf` 的 `root=`。必须与实际分区标签一致。 | GPT 分区标签 | `linux` |
| **deb_repo** | 发布设备 `.deb` 的 GitHub 仓库。 | `owner/repository` | `GhfunNiHe/marble-deb-packages` |
| **deb_release** | 拉取设备 `.deb` 的 Release 标签。`latest` 表示最新 Release。 | Release 标签 | `latest` |
| **extra_deb_urls** | 额外 `.deb` 的下载地址，一行一个。 | 有效的 `.deb` URL | 空 |
| **publish_release** | 构建成功后是否发布 GitHub Release。 | `true` / `false` | `true` |
| **extra_packages** | 追加安装到基础软件包集合中的软件包，以空格分隔。 | 软件包名称 | 空 |
| **enable_adbd** | 是否安装并启用早期启动的 USB ADB 调试服务（`adbd`，FunctionFS `0x18d1:0x4ee7`）。仅在 USB 外设模式下绑定 UDC，不写入 Type-C 角色开关，完整保留 USB OTG 主机模式自动切换。Debian `trixie` 及更新版本、Ubuntu `resolute` 及更新版本官方源原生提供 `adbd`；Ubuntu `noble`（24.04）官方源不含该包（需使用更新版本或通过 `extra_deb_urls` 提供）。 | `true` / `false` | `false` |
| **fxxk_snap** | 仅 Ubuntu：是否阻止并清除 `snapd`，并从 mozillateam PPA 安装 deb 版 Firefox。关闭时不添加该 PPA、不安装 Firefox，也不阻止或清除 `snapd`。 | `true` / `false` | — / `true` |

### libcamera 回移植

两套镜像 CI 共用 libcamera 构建步骤，始终在 Ubuntu 24.04 arm64 上编译。源码来自所选发行版的原生源码包，保留该版本的 SONAME 和标准包名；运行库、IPA、GStreamer 插件及工具作为同一套包安装。[源码清单](.github/libcamera/sources.json) 固定源码描述文件及其 SHA-256，描述文件中的校验值继续约束源码归档和发行版补丁。

| 发行版 | 源码包版本 |
| --- | --- |
| Debian Trixie | 0.4.0-7 |
| Debian Forky | 0.7.2-1 |
| Debian Sid | 0.8.0-4 |
| Ubuntu Noble | 0.2.0-3fakesync1build6 |
| Ubuntu Resolute / Stonking | 0.7.0-1ubuntu2 |

四摄的增益及静态属性适配参考 [dianqk/nixos-android-devices](https://github.com/dianqk/nixos-android-devices)，并按 marble 内核修正 GC02M1 增益档位和测试图案编号。各源码版本使用适用的补丁序列，已有上游支持不重复添加。产物版本追加 +marble1，缓存按发行版、源码清单、补丁及脚本区分；目标软件源版本更高时，安装检查会拒绝降级。

Noble 0.2.0 的这批回移只补传感器和链路处理，仍没有 simple 软件 ISP，不能据此视为已经支持四摄彩色预览。其他版本的实际取景、自动曝光和画质仍需真机验证。统一构建不生成绑定 Ubuntu 24.04 Python ABI 的 Python 包，也不构建 Qt 取景工具；镜像保留命令行 cam 和标准运行时。

[Check libcamera backports](.github/workflows/libcamera.yml) 在 Ubuntu 24.04 构建六套包，再在对应发行版容器中检查依赖安装、GStreamer 加载、IPA 签名和包状态。镜像工作流在桌面安装后再次检查，防止依赖解析把回移包换回原版。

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

| 产物 | 说明 |
|---|---|
| `rootfs.simg.7z.001` | Android sparse ext4 镜像，没有分区表；文件系统 LABEL 固定为 `linux`。启动时使用 `root_partition` 指定的 GPT 分区标签。按约 2 GiB（2047 MiB）分卷，解压需同时保留全部分卷。 |
| `esp.simg.xz` | Android sparse FAT 镜像，LABEL 为 `ESP`，使用 4096 字节逻辑扇区。 |
| `SHA256SUMS` | rootfs 与 ESP 镜像的 SHA-256 校验值，位于 rootfs 产物中。 |

ESP 中包含：

- `/marble/vmlinuz`；
- `/marble/sm8475-xiaomi-marble.dtb`；
- `/extlinux/extlinux.conf`。

`vmlinuz` 必须是未压缩的 arm64 `Image`，因为 U-Boot 使用 `booti` 启动内核。

ESP 必须使用 4096 字节逻辑扇区。marble 的 UFS 逻辑扇区大小为 4096 字节；使用 512 字节 FAT 时，Linux 可能无法挂载 ESP，表现为紧急模式或黑屏。构建过程会解析 FAT BPB 并检查扇区大小。

`esp.simg` 是裸文件系统镜像而不是磁盘镜像，因此构建阶段挂载它时没有 `PARTLABEL`。内核包的 postinst 因此也接受镜像的文件系统 `LABEL=ESP`；设备上的 ESP 分区仍应保留 `PARTLABEL=esp`。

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
- 已安装 TWRP/OrangeFox 等第三方Recovery；
- 电脑已配置 `platform-tools`；
- 设备上已经创建 `esp` 与 rootfs 分区（默认标签为 `linux`）；

> **警告**
>
> 以下操作会修改设备分区并可能造成数据丢失。请先备份重要数据，并确认自己理解每条命令的作用。

### 刷入镜像

假设你使用双系统启动方式，并且已经分区好 `esp` 和 `linux`。

下载当前设备的 [U-Boot 镜像](https://github.com/iLtanaka/u-boot-marble/releases/download/v20261008/boot-uboot.img) 以及构建好的镜像。

从 Releases 下载 `rootfs.simg.7z.*`、`esp.simg.xz` 与 `SHA256SUMS`（或解压 Artifact ZIP），全部放在同一目录，然后执行：

```bash
# 1. 校验并解压镜像
sha256sum -c SHA256SUMS
7z x rootfs.simg.7z.001
xz -d esp.simg.xz

# 2. 刷入 U-Boot
fastboot flash boot_b path/to/u-boot.img

# 3. 刷入 ESP
fastboot flash esp esp.simg

# 4. 刷入 rootfs
fastboot flash linux rootfs.simg

# 5. 设置启动槽位
fastboot set_active b

# 6. 重启
fastboot reboot
```

如果 `root_partition` 使用了自定义标签，请将 `fastboot flash linux` 中的 `linux` 替换为实际分区标签。

ESP 分区标签必须保持为 `esp`，不要只修改 `root_partition` 而忽略实际分区布局。

---

## 设备组件

所有设备专用软件包均由 [GhfunNiHe/marble-deb-packages](https://github.com/GhfunNiHe/marble-deb-packages) 构建并发布。具体补丁和版本信息记录在各包的 `debian/changelog` 中。

Debian 官方软件源提供通用指纹服务 `fprintd`，可用 `sudo apt install fprintd` 安装。项目内核包含 FPC 1540 和 Goodix 3626 的侧键指纹驱动。

在装有 marble 版 `libfprint` 和 `marble-fpc-sensor` 后端的 FPC 1540 手机上，运行 `fprintd-list "$USER"` 可在桌面终端查看读头。实测中，客户端占用读头时，轻触和松开侧键会让 `finger-present` 分别变为真和假。通过 SSH 占用读头受 PolicyKit 权限限制。指纹录入仍缺少原厂 Gatekeeper 的硬件授权，匹配和桌面解锁尚不可用。Goodix 3626 机型和 Ubuntu 用户态仍待实测。

| 软件包 | 作用 | 上游 |
|---|---|---|
| `linux-xiaomi-marble` | marble 内核、DTB、内核模块与 ESP 启动载荷。 | [GhfunNiHe/linux-marble](https://github.com/GhfunNiHe/linux-marble/tree/marble-7.2) |
| `marble-device-support` | 设备支持服务，包括 WLAN / Bluetooth MAC 恢复、NetworkManager 配置、传感器恢复、IMS 使能和硬件调优。 | [iLtanaka/marble-device-support](https://github.com/iLtanaka/marble-device-support) |
| `modemmanager` | 带 marble 补丁的 ModemManager，用于 GNSS 解锁、NMEA 合成和相关修复。 | [freedesktop ModemManager](https://gitlab.freedesktop.org/mobile-broadband/ModemManager) |
| `libqmi` | QMI 通信库，包含 QMI_LOC 客户端标识 TLV。 | [freedesktop libqmi](https://gitlab.freedesktop.org/mobile-broadband/libqmi) |
| `libssc` | Qualcomm SSC / SLPI 传感器通信库。 | [DylanVanAssche/libssc](https://codeberg.org/DylanVanAssche/libssc) |
| `iio-sensor-proxy-ssc` | 将 SSC 传感器数据提供给 D-Bus，供桌面读取。 | [hadess/iio-sensor-proxy](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy) |
| `libva-v4l2` | VA-API 后端，配合内核补丁提供 H.264 / HEVC / VP9 硬件解码。 | [FFT-infra/qualcomm-iris-vaapi](https://github.com/FFT-infra/qualcomm-iris-vaapi) |
| `firmware-redmi-marble` | ADSP、SLPI、modem、Adreno、IPA、WCN6855 Wi-Fi / Bluetooth 与传感器注册表等固件。 | [iLtanaka/firmware-xiaomi-marble](https://github.com/iLtanaka/firmware-xiaomi-marble) |

---

## 许可与第三方组件

本仓库以 **MIT** 许可证发布，详见 [LICENSE](LICENSE)。

仓库内以及构建期引入的第三方内容如下，版权归各自权利人所有：

| 内容 | 来源 | 许可 |
|---|---|---|
| `.github/workflows/rootfs-debian.yml` | 本仓库 | MIT |
| `.github/workflows/rootfs-ubuntu.yml` | 本仓库 | MIT |
| 全部设备 `.deb` | [GhfunNiHe/marble-deb-packages](https://github.com/GhfunNiHe/marble-deb-packages) 的 Release | 见各包 `debian/copyright` |
| `libva-v4l2` | [FFT-infra/qualcomm-iris-vaapi](https://github.com/FFT-infra/qualcomm-iris-vaapi) | MIT and LGPL-2.0 |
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
