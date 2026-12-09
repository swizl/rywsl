#!/bin/sh
# 复制 WSL init 源码到中文构建目录，并把其中硬编码的顶层系统目录改成中文
set -e
SRC=/root/wslbuild-cn
rm -rf "$SRC"
cp -a /mnt/c/src/wsl/research/repo "$SRC"
cd "$SRC"

FILES=$(find src -type f \( -name '*.cpp' -o -name '*.h' -o -name '*.c' \) ! -name 'lxbusapi.h')

for f in $FILES; do
    sed -i \
        -e 's#"/systemvhd"#"/系统盘镜像"#g' \
        -e 's#"/system"#"/系统盘"#g' \
        -e 's#"/sys/#"/系统/#g' \
        -e 's#"/sys"#"/系统"#g' \
        -e 's#"/sbin/#"/系统二进制/#g' \
        -e 's#"/sbin"#"/系统二进制"#g' \
        -e 's#"/bin/#"/二进制/#g' \
        -e 's#"/bin"#"/二进制"#g' \
        -e 's#"/lib/#"/库/#g' \
        -e 's#"/lib"#"/库"#g' \
        -e 's#"/usr/#"/用户程序/#g' \
        -e 's#"/etc/#"/配置/#g' \
        -e 's#"/etc"#"/配置"#g' \
        -e 's#"/dev/#"/设备/#g' \
        -e 's#"/dev"#"/设备"#g' \
        -e 's#"/proc/#"/进程/#g' \
        -e 's#"/proc"#"/进程"#g' \
        -e 's#"/run/#"/运行/#g' \
        -e 's#"/run"#"/运行"#g' \
        -e 's#"/tmp/#"/临时/#g' \
        -e 's#"/tmp"#"/临时"#g' \
        -e 's#"/var/#"/可变数据/#g' \
        -e 's#"/mnt/wsl"#"/挂载/wsl"#g' \
        -e 's#"/mnt/#"/挂载/#g' \
        -e 's#"/mnt"#"/挂载"#g' \
        -e 's#"/home/#"/家/#g' \
        -e 's#"/root/#"/管理员/#g' \
        -e 's#"/opt/#"/可选/#g' \
        -e 's#"/srv/#"/服务/#g' \
        -e 's#"/media/#"/媒体/#g' \
        -e 's#"/wslg"#"/图形"#g' \
        -e 's#"/wslg/#"/图形/#g' \
        -e 's#"/modules_overlay"#"/模块覆盖"#g' \
        -e 's#"/modules"#"/模块"#g' \
        -e 's#"/distro"#"/发行版"#g' \
        -e 's#"/dhcpcd.conf"#"/配置/dhcpcd.conf"#g' \
        "$f"
done

echo "== 改动文件数 =="
echo "$FILES" | wc -l
echo "== 仍存在的英文顶层路径字面量（应为空或仅 /init） =="
grep -rn '"/\(etc\|dev\|proc\|sys\|run\|tmp\|var\|use\|bin\|sbin\|lib\|mnt\|home\|root\|opt\|srv\|media\)[/"]' src --include='*.cpp' --include='*.h' --include='*.c' | grep -v lxbusapi.h | head -20 || true
