#!/bin/sh
cd /root/wslbuild-cn
find src -type f \( -name '*.cpp' -o -name '*.h' -o -name '*.c' \) > /tmp/filelist.txt
grep -n '"/[A-Za-z]' $(cat /tmp/filelist.txt) 2>/dev/null \
  | grep -v lxbusapi \
  | grep -v '"/init"' \
  | head -40
