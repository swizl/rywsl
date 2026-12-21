#!/bin/sh
# 重编 musl：把硬编码的系统目录改成中文（只翻译顶层目录名，文件名保持英文）
set -e
T=/mnt/c/src/wsl/research/musl_1.2.6.orig.tar.gz
B=/root/musl-cn
rm -rf "$B"
mkdir -p "$B"
tar xzf "$T" -C "$B" --strip-components=1
cd "$B"

FILES=$(grep -rl '"/\(etc\|dev\|proc\|sys\|tmp\|var\|usr\|bin\|sbin\|lib\)/' src include 2>/dev/null)
for f in $FILES; do
    sed -i \
        -e 's#"/etc/#"/章程/#g' \
        -e 's#"/dev/#"/设备/#g' \
        -e 's#"/proc/#"/进程/#g' \
        -e 's#"/sys/#"/系统/#g' \
        -e 's#"/tmp/#"/暂存/#g' \
        -e 's#"/var/#"/数据/#g' \
        -e 's#"/usr/#"/软件/#g' \
        -e 's#"/bin/#"/命令/#g' \
        -e 's#"/sbin/#"/管理/#g' \
        -e 's#"/lib/#"/库/#g' \
        -e 's#/usr/local/bin:/bin:/usr/bin#/软件/local/bin:/命令:/软件/bin#g' \
        -e 's#/软件/local/bin:/bin:/usr/bin#/软件/local/bin:/命令:/软件/bin#g' \
        "$f"
done

# 动态链接器默认库搜索路径（原厂为 /lib:/usr/local/lib:/usr/lib）
sed -i 's#"/lib:/usr/local/lib:/usr/lib"#"/库:/软件/local/库:/软件/库"#' ldso/dynlink.c

echo "== 改写文件数: $(echo "$FILES" | wc -l) =="
echo "== 残留英文绝对路径 =="
grep -rn '"/\(etc\|dev\|proc\|sys\|tmp\|var\|usr\|bin\|sbin\|lib\)/' src include 2>/dev/null | head -10 || true

./configure --prefix=/用户程序 --libdir=/库 --syslibdir=/库
make -j"$(nproc)" >/root/musl-cn-build.log 2>&1 || { tail -30 /root/musl-cn-build.log; exit 1; }
make DESTDIR="$B/out" install >>/root/musl-cn-build.log 2>&1

mkdir -p /mnt/c/src/wsl/research/artifacts
tar czf /mnt/c/src/wsl/research/artifacts/musl-cn-1.2.6.tar.gz -C "$B/out" .
echo "== 产物 =="
ls -l /mnt/c/src/wsl/research/artifacts/musl-cn-1.2.6.tar.gz
echo "== 关键路径自检（按 UTF-8 字节匹配） =="
for p in 章程 设备 进程 暂存 数据 软件 命令 管理; do
    n=$(grep -ac "/$p/" "$B/out/库/libc.so" 2>/dev/null || echo 0)
    echo "  /$p/ : $n"
done
