#!/bin/sh
# 复制 WSL init 源码到中文构建目录，只做最小改动：
#   1) init 入口判定 basename 同时接受 "init" 与 "初始"
#      （用户发行版里 init 以 /初始 被 exec，原厂逻辑只认 "init"）
#   2) 其余中文路径改动直接维护在 research/repo 源码中：
#      - LaunchInit: 绑定挂载源 /初始、目标 /初始，并 exec /初始；
#        另外为宿主会话补一份 /init 兼容绑定（宿主固定按 /init 调起，
#        已存在 /init -> /初始 符号链接时跳过）。
#      - MountSystemDistro / 宿主：仍用 /init（宿主 wslservice 按 /init 调起）
set -e
SRC=/root/wslbuild-cn
rm -rf "$SRC"
cp -a /mnt/c/src/wsl/research/repo "$SRC"
cd "$SRC"

FILES=$(find src -type f \( -name '*.cpp' -o -name '*.h' -o -name '*.c' \) ! -name 'lxbusapi.h')

for f in $FILES; do
    sed -i \
        -e 's#strcmp(BaseName, "init") == 0#(strcmp(BaseName, "init") == 0 || strcmp(BaseName, "初始") == 0)#g' \
        "$f"
done

echo "== 改动文件数 =="
echo "$FILES" | wc -l
echo "== 入口判定 =="
grep -n 'BaseName, "初始"' src/linux/init/init.cpp || true
echo "== 发行版绑定路径 =="
grep -n '"/初始"' src/linux/init/main.cpp || true
