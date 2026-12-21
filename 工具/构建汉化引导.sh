#!/bin/sh
set -e
SRC=/root/wslbuild-cn
OUT=$SRC/out
MUSL=${MUSL-/root/musl-cn/out}
mkdir -p "$OUT"

# 工具链目录不存在时（如 AlpineCN）回退到系统自带工具链（/usr -> /用户程序）
if [ ! -d "$MUSL" ]; then
    MUSL=
fi

# MUSL 为空时使用系统自带工具链（AlpineCN 的 /usr -> /用户程序）
if [ -n "$MUSL" ]; then
    MUSL_FLAGS="-isystem $MUSL/软件/include"
    MUSL_LIB="-L$MUSL/库"
else
    MUSL_FLAGS=""
    MUSL_LIB=""
fi

INC="-I$SRC/src/linux/inc -I$SRC/src/linux/init -I$SRC/src/linux/netlinkutil -I$SRC/src/linux/plan9 -I$SRC/src/linux/mountutil -I$SRC/src/shared/inc -I$SRC/src/shared/configfile -I$SRC/src/gsl/include $MUSL_FLAGS"
DEFS="-DWSL_PACKAGE_VERSION=\"2.7.11.0\" -DWSL_PACKAGE_VERSION_MAJOR=2 -DWSL_PACKAGE_VERSION_MINOR=7 -DWSL_PACKAGE_VERSION_REVISION=11 -D_AMD64_=1 -D__forceinline=inline -D__declspec(x)= -Ddirent64=dirent -Dreaddir64=readdir -Dlseek64=lseek -include filesystem -include functional -include format -include atomic -include condition_variable -include mutex -include cstring -include cstdio -Wno-changes-meaning -Wno-narrowing"
CDEFS="-D_GNU_SOURCE -DWSL_PACKAGE_VERSION=\"2.7.11.0\" -D_AMD64_=1 -Ddirent64=dirent -Dreaddir64=readdir -Dlseek64=lseek -D__forceinline=inline -D__declspec(x)="

INIT_SRC="main binfmt config DnsServer DnsTunnelingChannel DnsTunnelingManager drvfs escape GnsEngine GnsPortTracker init localhost Localization NetworkManager plan9 telemetry timezone SecCompDispatcher util WslDistributionConfig wslinfo wslpath"
NETLINK_SRC="Address Interface IpNeighborManager IpRuleManager Neighbor NetlinkError NetlinkParseException NetlinkResponse NetlinkTransaction NetlinkTransactionError Route RoutingTable Rule RuntimeErrorWithSourceLocation SyscallError Utils"
PLAN9_SRC="p9fid p9file p9fs p9handler p9io p9lx p9readdir p9scheduler p9tracelogging p9util p9xattr"

OBJS=""

for s in $INIT_SRC; do
    o="$OUT/init_$s.o"
    g++ -std=c++20 -O2 -fPIC -pthread $DEFS $INC -c "$SRC/src/linux/init/$s.cpp" -o "$o"
    OBJS="$OBJS $o"
done

for s in $NETLINK_SRC; do
    o="$OUT/netlink_$s.o"
    g++ -std=c++20 -O2 -fPIC -pthread $DEFS $INC -c "$SRC/src/linux/netlinkutil/$s.cpp" -o "$o"
    OBJS="$OBJS $o"
done

for s in $PLAN9_SRC; do
    o="$OUT/plan9_$s.o"
    g++ -std=c++20 -O2 -fPIC -pthread $DEFS $INC -c "$SRC/src/linux/plan9/$s.cpp" -o "$o"
    OBJS="$OBJS $o"
done

g++ -std=c++20 -O2 -fPIC -pthread $DEFS $INC -c "$SRC/src/linux/mountutil/mountflags.cpp" -o "$OUT/mountutil_mountflags.o"
OBJS="$OBJS $OUT/mountutil_mountflags.o"

gcc -std=c99 -O2 -fPIC $CDEFS $INC -c "$SRC/src/linux/mountutil/mountutil.c" -o "$OUT/mountutil_mountutil.o"
OBJS="$OBJS $OUT/mountutil_mountutil.o"

g++ -std=c++20 -O2 -fPIC -pthread $DEFS $INC -c "$SRC/src/shared/configfile/configfile.cpp" -o "$OUT/configfile.o"
OBJS="$OBJS $OUT/configfile.o"

g++ -static -no-pie -pthread -o "$OUT/init" $OBJS $MUSL_LIB -lstdc++ -lm -ldl -lrt
ls -l "$OUT/init"
