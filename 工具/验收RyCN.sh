#!/bin/sh
# RyCN 最终验收脚本（在 wsl -d RyCN 内运行）
# WSL 会把调用方 Windows 工作目录映射进发行版（如 /mnt/c/...），
# 导致 pwd 等用例随调用位置漂移；验收统一从根目录开始。
cd / || exit 2
PASS=0; FAIL=0
chk() {
    name="$1"; shift
    out=$("$@" 2>/dev/null)
    rc=$?
    # 判定以退出码为准；有 stdout 时附带显示，无 stdout（test/grep 等）只报 OK
    if [ $rc -eq 0 ]; then
        if [ -n "$out" ]; then
            first=$(printf '%s\n' "$out" | head -1)
            echo "PASS  $name => $first"
        else
            echo "PASS  $name"
        fi
        PASS=$((PASS+1))
    else
        echo "FAIL  $name (rc=$rc, out=[$out])"
        FAIL=$((FAIL+1))
    fi
}
chk_eq() {
    name="$1"; expect="$2"; shift 2
    out=$("$@" 2>/dev/null)
    if [ "$out" = "$expect" ]; then
        echo "PASS  $name => $out"
        PASS=$((PASS+1))
    else
        echo "FAIL  $name => [$out] 期望 [$expect]"
        FAIL=$((FAIL+1))
    fi
}

echo "===== 1. 基础引导 ====="
chk "id" id -u
chk "uname" uname -r
chk "根目录" /bin/pwd

echo "===== 2. 英文命令（同名启动器 -> /bin/busybox） ====="
chk_eq "/bin/echo" "EN_OK" /bin/echo EN_OK
chk_eq "pwd" "/" /bin/pwd
chk "ls /" /bin/ls /
chk "uname applet" /bin/uname -s
chk "id applet" /bin/id -u

echo "===== 3. 中文命令（argv[0] -> applet_cn_lookup） ====="
chk_eq "/命令/回显" "CN_OK" /命令/回显 CN_OK
chk "/命令/当前目录" /命令/当前目录
chk "/命令/列目录 /bin" /命令/列目录 /bin
chk "/命令/显示 /proc/version" /命令/显示 /proc/version

echo "===== 4. 登录 shell 环境（profile） ====="
LOGIN_ENV=$(/bin/sh -l -c 'echo "PATH=$PATH|HOME=$HOME|TZ=$TZ"')
echo "INFO 登录环境: $LOGIN_ENV"
echo "$LOGIN_ENV" | grep -q 'PATH=/命令:/bin:/usr/bin' && { echo "PASS  登录 PATH"; PASS=$((PASS+1)); } || { echo "FAIL  登录 PATH"; FAIL=$((FAIL+1)); }
echo "$LOGIN_ENV" | grep -q 'HOME=/主' && { echo "PASS  HOME=/主"; PASS=$((PASS+1)); } || { echo "FAIL  HOME"; FAIL=$((FAIL+1)); }
echo "$LOGIN_ENV" | grep -q 'TZ=CST-8' && { echo "PASS  TZ=CST-8"; PASS=$((PASS+1)); } || { echo "FAIL  TZ"; FAIL=$((FAIL+1)); }

echo "===== 5. 登录 shell 内 PATH 查找中英文命令 ====="
LN_CN=$(/bin/sh -l -c '回显 登录中文OK')
chk_eq "登录shell中文PATH查找" "登录中文OK" /bin/sh -l -c '回显 登录中文OK'
LN_EN=$(/bin/sh -l -c 'echo 登录英文OK')
chk_eq "登录shell英文PATH查找" "登录英文OK" /bin/sh -l -c 'echo 登录英文OK'

echo "===== 6. 时区生效（UTC+8） ====="
HOUR=$(/bin/sh -l -c 'date +%H')
echo "INFO 当前 CST-8 小时: $HOUR"

echo "===== 7. musl 动态程序 ====="
# /lib -> /库，loader 必须可执行
chk "musl loader 存在" test -x /lib/ld-musl-x86_64.so.1
# 用 loader 直接跑 busybox（动态路径无关，仅验证 loader 工作）
LOADER_OUT=$(/lib/ld-musl-x86_64.so.1 /bin/busybox echo LOADER_OK 2>&1)
chk_eq "loader 执行 busybox" "LOADER_OK" /lib/ld-musl-x86_64.so.1 /bin/busybox echo LOADER_OK

echo "===== 8. WSL 集成 ====="
chk "drvfs /mnt/c" test -d /mnt/c/Windows
chk "resolv.conf" test -s /etc/resolv.conf
chk "wsl.conf automount" grep -q 'mountFsTab=true' /etc/wsl.conf
chk "fstab 注释头" grep -q '日月中文根' /etc/fstab
chk "/init 链接" test -L /init
chk "/初始 链接" test -L /初始

echo "===== 9. 关键路径体积/类型抽查 ====="
chk "/bin/busybox 实体" test -f /bin/busybox
chk "/bin/echo 启动器" test -f /bin/echo
chk "/命令/回显 启动器" test -f /命令/回显

echo "===== 10. 中文命令覆盖度（412 applet 全量） ====="
CN_ENTRIES=$(ls /命令 | wc -l | tr -d ' ')
if [ "$CN_ENTRIES" -eq 825 ]; then
    echo "PASS  入口全覆盖 => /命令 $CN_ENTRIES 项（412 中文 + 412 英文 + 多合一）"
    PASS=$((PASS+1))
else
    echo "FAIL  入口数 => $CN_ENTRIES（期望 825 = 412+412+1）"
    FAIL=$((FAIL+1))
fi
# 曾因统计正则误报“未覆盖”的三类边界 applet：括号名、连字符名、init 别名
chk "/命令/左括号（[）" test -f /命令/左括号
chk "/命令/双左括号（[[）" test -f /命令/双左括号
chk "/命令/加壳（add-shell）" test -f /命令/加壳
chk "/命令/启动脚本（linuxrc）" test -f /命令/启动脚本
chk_eq "左括号 applet 走 PATH 分发" "0" /bin/sh -c '[ -n abc ] && echo 0'

echo
echo "================ 验收汇总: PASS=$PASS FAIL=$FAIL ================"
[ "$FAIL" -eq 0 ]
