#!/bin/sh
# 打包中文路径 init 与 initrd
set -e
A=/mnt/c/src/wsl/research/artifacts
mkdir -p "$A"
cp /root/wslbuild-cn/out/init "$A/init-cn-2.7.11"
cd /root/wslbuild-cn/out
printf 'init\n' | cpio -o -H newc > "$A/initrd-cn.img"
ls -l "$A/init-cn-2.7.11" "$A/initrd-cn.img"
echo "== 校验 init 内的中文常量 =="
for p in 配置 设备 进程 系统 运行 临时 二进制 系统二进制 库 用户程序 挂载 发行版; do
    n=$(grep -ac "/$p" "$A/init-cn-2.7.11" 2>/dev/null || echo 0)
    echo "  /$p : $n"
done
