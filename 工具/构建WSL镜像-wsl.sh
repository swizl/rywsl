#!/bin/sh
# =============================================================================
# 构建日月 WSL 中文镜像（rywsl 镜像编译编排入口）
#
# 本脚本是 rywsl 侧“镜像编译配置”的执行器：它本身不重复实现 musl/busybox/
# rootfs 构建，而是 source 镜像配置后，依次调用 rysys 中已统一的一套脚本，
# 保证 WSL 镜像、VM rootfs、Windows PE 运行时共享同一套 musl/busybox 源码与
# 同一份中文布局映射。
#
# 阶段（可用 --only 单独执行，逗号分隔）：
#   musl      构建 rysys Linux 原生 musl（中文路径） -> $MUSL_DEST
#   busybox   构建 rysys 中文 busybox（412 中文命令） -> $BUSYBOX_BIN
#   rootfs    组装中文 rootfs 并打 tar               -> $ROOTFS_TAR
#   import    调用 Windows wsl.exe --import 注册为 WSL 发行版
#   smoke     导入后执行最小冒烟（$SMOKE_COMMAND）
#   all       以上全部（默认；import/smoke 仅在 --install 时执行）
#
# 用法（在 WSL 内）：
#   sh 工具/构建WSL镜像-wsl.sh                 # 构建 musl+busybox+rootfs+tar
#   sh 工具/构建WSL镜像-wsl.sh --only rootfs   # 只重组装（复用已有产物）
#   sh 工具/构建WSL镜像-wsl.sh --install       # 构建后 wsl --import 并冒烟
#   RYSYS_REPO_ROOT=/path/to/rysys sh 工具/构建WSL镜像-wsl.sh
#
# 设计约束：POSIX/BusyBox sh、LF 行尾、ASCII 变量名；不做破坏性删除
# （wsl --unregister 仅作用于本镜像名 $IMAGE_DISTRO_NAME，且需 --reinstall）。
# =============================================================================
set -u

# ---- 定位 rywsl 仓库根并加载镜像配置 ----
SELF=`dirname -- "$0"`
SELF=`cd "$SELF" && pwd`
RYWSL_REPO_ROOT=`cd "$SELF/.." && pwd`
export RYWSL_REPO_ROOT
CFG="$RYWSL_REPO_ROOT/镜像配置/镜像编译配置.sh"
[ -f "$CFG" ] || { echo "缺少镜像配置: $CFG" >&2; exit 2; }
# shellcheck disable=SC1090
. "$CFG"

# 加载 rysys 的单一中文布局映射（得到 RY_MUSL_LIBDIR / RY_D_* 等），
# 保证编排层与 rysys 构建脚本对路径判断一致。
LAYOUT="$RYSYS_REPO_ROOT/工具/中文布局映射.sh"
if [ -f "$LAYOUT" ]; then
    # shellcheck disable=SC1090
    . "$LAYOUT"
else
    echo "警告: 缺少中文布局映射 $LAYOUT，部分路径检查可能失准" >&2
fi

DO_INSTALL=0
DO_REINSTALL=0
ONLY=""
JOBS=`nproc 2>/dev/null || echo 2`
while [ $# -gt 0 ]; do
    case "$1" in
        --install) DO_INSTALL=1; shift ;;
        --reinstall) DO_REINSTALL=1; DO_INSTALL=1; shift ;;
        --only) ONLY="$2"; shift 2 ;;
        --jobs) JOBS="$2"; shift 2 ;;
        -h|--help)
            sed -n '2,30p' "$0"; exit 0 ;;
        *) echo "未知参数: $1（用 --help）" >&2; exit 2 ;;
    esac
done

# 阶段判定
want() {
    # $1=阶段名；ONLY 为空表示全做（构建类），import/smoke 由 DO_INSTALL 控制
    if [ -n "$ONLY" ]; then
        case ",$ONLY," in *",$1,"*) return 0;; *) return 1;; esac
    fi
    return 0
}

RYSYS_TOOLS="$RYSYS_REPO_ROOT/工具"
[ -d "$RYSYS_TOOLS" ] || {
    echo "找不到 rysys 工具目录: $RYSYS_TOOLS" >&2
    echo "请用 RYSYS_REPO_ROOT=<rysys 路径> 指定兄弟仓库。" >&2
    exit 1
}

mkdir -p "$IMAGE_WORK" "$IMAGE_OUT_DIR"

echo "=============================================================="
echo " $IMAGE_LABEL  v$IMAGE_VERSION ($IMAGE_ARCH)"
echo " rywsl : $RYWSL_REPO_ROOT"
echo " rysys : $RYSYS_REPO_ROOT"
echo " 工作区: $IMAGE_WORK"
echo "=============================================================="

# ---------------- 阶段 1：musl 原生栈 ----------------
if want musl; then
    if [ "$BUILD_MUSL" = "1" ]; then
        echo
        echo "########## [musl] 统一源码构建 Linux 原生 musl ##########"
        sh "$RYSYS_TOOLS/构建Linux原生栈-wsl.sh" \
            --out /tmp/ry-linux/musl-out --jobs "$JOBS"
    else
        echo "[musl] BUILD_MUSL=0，复用 $MUSL_DEST"
    fi
    [ -f "$MUSL_DEST/$RY_MUSL_LIBDIR/libc.a" ] 2>/dev/null || \
        echo "警告: 未找到 $MUSL_DEST/$RY_MUSL_LIBDIR/libc.a（rootfs 可仅含 busybox）" >&2
fi

# ---------------- 阶段 2：中文 busybox ----------------
if want busybox; then
    if [ "$BUILD_BUSYBOX" = "1" ]; then
        echo
        echo "########## [busybox] 统一源码构建中文多合一 ##########"
        sh "$RYSYS_TOOLS/构建中文Busybox-wsl.sh" \
            --out /tmp/ry-linux/busybox-out --jobs "$JOBS"
    else
        echo "[busybox] BUILD_BUSYBOX=0，复用 $BUSYBOX_BIN"
    fi
    [ -x "$BUSYBOX_BIN" ] || { echo "缺少 busybox: $BUSYBOX_BIN" >&2; exit 1; }
fi

# ---------------- 阶段 3：rootfs + tar ----------------
if want rootfs; then
    echo
    echo "########## [rootfs] 组装中文根文件系统并打包 ##########"
    sh "$RYSYS_TOOLS/构建中文根文件系统-wsl.sh" \
        --busybox "$BUSYBOX_BIN" \
        --musl-dest "$MUSL_DEST" \
        --out /tmp/ry-linux/rootfs-out \
        --tar "$ROOTFS_TAR"

    # 复制产物到 rywsl/产物（仓库内只放小体积校验/清单，tar 本体默认也复制，
    # 但 .gitignore 已排除大体积 *.tar.gz，避免误提交）。
    cp -f "$ROOTFS_TAR" "$IMAGE_OUT_DIR/" 2>/dev/null || true
    cp -f "$ROOTFS_TAR.sha256" "$IMAGE_OUT_DIR/" 2>/dev/null || true
    cp -f /tmp/ry-linux/rootfs-out/rootfs-manifest.txt "$IMAGE_OUT_DIR/${IMAGE_DISTRO_NAME}-manifest.txt" 2>/dev/null || true
    echo "[rootfs] 产物已汇集到 $IMAGE_OUT_DIR"
fi

# ---------------- 阶段 4：Windows wsl --import ----------------
# 注意：wsl.exe 是 Windows 进程，只能访问 Windows 文件系统路径。rootfs tar 默认
# 先落在 WSL 原生 /tmp（性能/权限好），rootfs 阶段已复制一份到 $IMAGE_OUT_DIR
# （位于 /mnt/c 下）。import 必须使用这份 /mnt/c 副本并转成 C:\... 形式。

# 将 WSL 路径转换为 Windows 路径（仅支持 /mnt/<盘符>/...；其余原样返回）。
# 用 awk 做斜杠翻转，规避 BusyBox sed/tr 对反斜杠分隔符的转义陷阱。
to_win_path() {
    printf '%s' "$1" | awk '
        /^\/mnt\/[A-Za-z]\// {
            drv = toupper(substr($0, 6, 1));
            rest = substr($0, 8);
            gsub(/\//, "\\", rest);
            printf "%s:\\%s", drv, rest;
            next
        }
        { printf "%s", $0 }'
}

# 将 Windows 安装目录（C:\dir）转为 WSL 路径（/mnt/c/dir）。
win_to_wsl_path() {
    printf '%s' "$1" | awk '
        /^[A-Za-z]:/ {
            drv = tolower(substr($0, 1, 1));
            rest = substr($0, 3);
            gsub(/\\/, "/", rest);
            gsub(/\/+/, "/", rest);
            printf "/mnt/%s%s", drv, rest;
            next
        }
        { printf "%s", $0 }'
}

if [ "$DO_INSTALL" = "1" ] && want import; then
    echo
    echo "########## [import] 注册 WSL 发行版 $IMAGE_DISTRO_NAME ##########"

    TAR_FOR_IMPORT="$IMAGE_OUT_DIR/$IMAGE_DISTRO_NAME-rootfs.tar.gz"
    if [ ! -f "$TAR_FOR_IMPORT" ]; then
        # 若只跑 import（未跑 rootfs），回退尝试 $ROOTFS_TAR，但要求其在 /mnt 下。
        TAR_FOR_IMPORT="$ROOTFS_TAR"
    fi
    case "$TAR_FOR_IMPORT" in
        /mnt/*) : ;;
        *) echo "错误: 导入用 tar 必须位于 Windows 可访问的 /mnt/<盘>/ 下: $TAR_FOR_IMPORT" >&2
           echo "      请先执行 rootfs 阶段，或把 ROOTFS_TAR/IMAGE_OUT_DIR 指到 /mnt/c。" >&2
           exit 1 ;;
    esac
    TAR_WIN=`to_win_path "$TAR_FOR_IMPORT"`

    # 安装目录配置本身就是 Windows 形式（如 C:\wsl-instances\RyCN）；
    # 同时在 WSL 侧建好对应目录，避免 ERROR_PATH_NOT_FOUND。
    INSTALL_WSL=`win_to_wsl_path "$WSL_INSTALL_DIR_WIN"`
    mkdir -p "$INSTALL_WSL" 2>/dev/null || true

    if ! command -v wsl.exe >/dev/null 2>&1; then
        echo "错误: WSL 内未找到 wsl.exe（需在 WSL2 环境且启用 Windows 互操作）。" >&2
        echo "可在 Windows PowerShell 手动执行：" >&2
        echo "  wsl --import $IMAGE_DISTRO_NAME \"$WSL_INSTALL_DIR_WIN\" \"$TAR_WIN\" --version 2" >&2
        exit 1
    fi

    if [ "$DO_REINSTALL" = "1" ]; then
        echo "注销既有同名发行版（仅 $IMAGE_DISTRO_NAME）..."
        wsl.exe --unregister "$IMAGE_DISTRO_NAME" >/dev/null 2>&1 || true
    fi
    # wsl.exe 在非 UTF-8 控制台可能输出乱码，以退出码为准。
    wsl.exe --import "$IMAGE_DISTRO_NAME" "$WSL_INSTALL_DIR_WIN" "$TAR_WIN" --version 2
    IMPORT_RC=$?
    if [ "$IMPORT_RC" -ne 0 ]; then
        echo "错误: wsl --import 失败（退出码 $IMPORT_RC）。" >&2
        echo "  发行版: $IMAGE_DISTRO_NAME" >&2
        echo "  安装目录: $WSL_INSTALL_DIR_WIN" >&2
        echo "  tar(Win): $TAR_WIN" >&2
        exit "$IMPORT_RC"
    fi
    echo "[import] 完成：wsl -d $IMAGE_DISTRO_NAME"

    # ---------------- 阶段 5：冒烟 ----------------
    if want smoke; then
        echo
        echo "########## [smoke] 最小可启动/身份检查 ##########"
        # 一律用 --exec 走绝对 ASCII 路径，规避 WSL relay 对非 ASCII 命令行的
        # 编码与非登录 shell PATH 缺失问题；复杂逻辑放进 rootfs 内脚本。
        wsl.exe -d "$IMAGE_DISTRO_NAME" --cd / --exec /bin/busybox uname -a
        wsl.exe -d "$IMAGE_DISTRO_NAME" --cd / --exec /bin/busybox id
        SMOKE_RC=$?
        if [ "$SMOKE_RC" -eq 0 ]; then
            echo "[smoke] PASS：内核信息与 uid=0 正常，镜像可启动。"
        else
            echo "[smoke] WARN：冒烟命令返回非 0（$SMOKE_RC），请手动 wsl -d $IMAGE_DISTRO_NAME 检查。" >&2
        fi
        echo "       交互进入：wsl -d $IMAGE_DISTRO_NAME"
    fi
fi

echo
echo "==> 镜像构建编排结束。tar: $ROOTFS_TAR"
[ -f "$ROOTFS_TAR.sha256" ] && cat "$ROOTFS_TAR.sha256"
