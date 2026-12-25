#!/bin/sh
# =============================================================================
# 日月 WSL 中文镜像 —— 编译配置（rywsl 侧唯一声明式配置）
#
# 本文件只描述“镜像要编成什么样”，不含构建逻辑。真正的 musl/busybox/rootfs
# 统一源码与构建脚本在兄弟仓库 rysys：
#   ../rysys/src/musl-linux                 Linux 原生 musl 1.2.6（中文路径注入）
#   ../rysys/src/busybox                    中文 busybox 1.38 + 412 中文命令
#   ../rysys/工具/中文布局映射.sh            唯一中文目录/路径映射
#   ../rysys/工具/构建Linux原生栈-wsl.sh
#   ../rysys/工具/构建中文Busybox-wsl.sh
#   ../rysys/工具/构建中文根文件系统-wsl.sh
#
# 编排入口：rywsl/工具/构建WSL镜像-wsl.sh
# 所有变量名一律 ASCII（BusyBox ash 在 C locale 不识别中文变量名）；
# 中文只出现在值里。可被 sh 以 `.` source。
# =============================================================================

# ---- 仓库位置 ----
# 由编排脚本 构建WSL镜像-wsl.sh 先计算并 export RYWSL_REPO_ROOT；
# 若被单独 source（如测试），此处用 BASH_SOURCE 不可移植，故仅在变量为空时
# 按“本文件位于 <rywsl>/镜像配置/”回退一层定位。
if [ -z "${RYWSL_REPO_ROOT:-}" ]; then
    _cfg_dir=`dirname -- "$0"`
    RYWSL_REPO_ROOT=`cd "$_cfg_dir/.." 2>/dev/null && pwd`
fi
export RYWSL_REPO_ROOT
if [ -z "${RYSYS_REPO_ROOT:-}" ]; then
    RYSYS_REPO_ROOT=`cd "$RYWSL_REPO_ROOT/../rysys" 2>/dev/null && pwd`
fi
export RYSYS_REPO_ROOT

# ---- 发行版 / 镜像标识 ----
IMAGE_DISTRO_NAME="${IMAGE_DISTRO_NAME:-RyCN}"
IMAGE_LABEL="${IMAGE_LABEL:-日月 AlpineCN WSL 中文镜像}"
IMAGE_VERSION="${IMAGE_VERSION:-0}"
IMAGE_ARCH="${IMAGE_ARCH:-x86_64}"

# ---- 组件开关：默认全部从 rysys 统一源码现编（同一套 musl+busybox 代码）----
BUILD_MUSL="${BUILD_MUSL:-1}"        # 1=构建 rysys musl-linux；0=复用 MUSL_DEST
BUILD_BUSYBOX="${BUILD_BUSYBOX:-1}"  # 1=构建 rysys 中文 busybox；0=复用 BUSYBOX_BIN
BUILD_ROOTFS="${BUILD_ROOTFS:-1}"    # 1=用 rysys 脚本组装中文 rootfs

# ---- 工作/产物目录（WSL 原生 Linux 文件系统，避免 /mnt/c 的 IO/权限问题）----
IMAGE_WORK="${IMAGE_WORK:-/tmp/ry-image}"
MUSL_DEST="${MUSL_DEST:-/tmp/ry-linux/musl-out/dest}"
BUSYBOX_BIN="${BUSYBOX_BIN:-/tmp/ry-linux/busybox-out/busybox}"
ROOTFS_DIR="${ROOTFS_DIR:-/tmp/ry-linux/rootfs-out/root}"
ROOTFS_TAR="${ROOTFS_TAR:-$IMAGE_WORK/${IMAGE_DISTRO_NAME}-rootfs.tar.gz}"
IMAGE_OUT_DIR="${IMAGE_OUT_DIR:-$RYWSL_REPO_ROOT/产物}"

# ---- WSL 引导/内核（rywsl 负责的部分）----
# 自定义内核与 initrd 为可选项；留空则使用 WSL2 自带内核。
# 现有定制内核（P0-2 恢复）位于 Windows 侧 research/bzImage-cn。
WSL_CUSTOM_KERNEL="${WSL_CUSTOM_KERNEL:-}"
WSL_INITRD="${WSL_INITRD:-}"
# 是否在镜像内写入 /etc/wsl.conf（实际指向 /章程/wsl.conf）
WSL_WRITE_CONF="${WSL_WRITE_CONF:-1}"
WSL_SYSTEMD="${WSL_SYSTEMD:-0}"            # busybox init，不使用 systemd
WSL_APPEND_WINDOWS_PATH="${WSL_APPEND_WINDOWS_PATH:-0}"
WSL_AUTOMOUNT_ROOT="${WSL_AUTOMOUNT_ROOT:-/挂载}"

# ---- 导入/验收（Windows 侧 wsl.exe）----
# wsl --import 的目标 vhdx 目录（Windows 路径），仅在执行“导入”步骤时使用。
WSL_INSTALL_DIR_WIN="${WSL_INSTALL_DIR_WIN:-C:\\wsl-instances\\${IMAGE_DISTRO_NAME}}"
# 验收用的最小命令（在导入后的发行版内执行，必须是 ASCII 路径以规避 relay 编码）。
SMOKE_COMMAND="${SMOKE_COMMAND:-/bin/busybox uname -a}"

# ---- 工具链（AlpineCN 实机把 gcc 私有库放在中文 VM 根时的自动探测根，留空自动）----
RY_TOOLROOT="${RY_TOOLROOT:-}"
export RY_TOOLROOT

# ---- 派生：rywsl 自有引导脚本目录（供内核/initrd 集成）----
RYWSL_BOOT_DIR="$RYWSL_REPO_ROOT/工具"
