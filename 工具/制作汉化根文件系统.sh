#!/bin/sh
# 构建中文目录布局的 Alpine rootfs（英文名保留为兼容符号链接）
set -e

TARBALL=/mnt/c/src/wsl/alpine-3.25.0-wsl-minimal.tar.gz
STAGE=/root/cn-stage
OUT=/mnt/c/src/wsl/alpine-cn-rootfs.tar.gz

if [ "$1" = "inspect" ]; then
    tar tzf "$TARBALL" | sed 's#^\./##' | cut -d/ -f1 | sort -u | tr '\n' ' '
    echo
    echo "--- symlinks at top level ---"
    tar tvzf "$TARBALL" | awk '$1 ~ /^l/ && $NF !~ /\//'
    exit 0
fi

rm -rf "$STAGE"
mkdir -p "$STAGE"
tar xzf "$TARBALL" -C "$STAGE"

cd "$STAGE"
for pair in bin:二进制 sbin:系统二进制 lib:库 etc:配置 usr:用户程序 var:可变数据 \
            tmp:临时 home:家 root:管理员 opt:可选 srv:服务 mnt:挂载 media:媒体 \
            boot:启动 dev:设备 proc:进程 sys:系统 run:运行; do
    en=${pair%%:*}
    zh=${pair#*:}
    if [ -e "$en" ] || [ -L "$en" ]; then
        mv "$en" "$zh"
        ln -s "/$zh" "$en"
    fi
done

# wsl.conf：把自动挂载根目录改成中文真实路径
cat > "$STAGE/配置/wsl.conf" <<'EOF'
[automount]
enabled = true
root = /挂载
options = "metadata,umask=022,fmask=011"

[interop]
enabled = true
appendWindowsPath = true

[network]
generateResolvConf = true
EOF

# root 家目录使用中文真实路径
sed -i 's#^root:x:0:0:root:/root:#root:x:0:0:root:/管理员:#' "$STAGE/配置/passwd"

echo "=== 顶层结果 ==="
ls -la "$STAGE"

echo "=== 打包 ==="
tar czf "$OUT" -C "$STAGE" .
ls -l "$OUT"
