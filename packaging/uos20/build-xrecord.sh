#!/usr/bin/env bash
set -euo pipefail

test "$(getconf GNU_LIBC_VERSION)" = 'glibc 2.28'
cd /source
flags=(-std=gnu11 -O2 -fPIC -shared -pthread -Wl,-z,defs -Iinclude -Isrc)
cc "${flags[@]}" -Wl,-soname,libuiohook.so src/linux/loader.c -ldl -o /native/libuiohook.so
read -r -a xrecord_flags <<< "$(pkg-config --cflags --libs x11 xtst xkbcommon-x11 x11-xcb xt xrandr)"
cc "${flags[@]}" -include xkbcommon-compat.h -Isrc/linux/xrecord -Wl,-soname,libuiohook-xrecord.so \
    src/logger.c src/linux/xrecord/*.c "${xrecord_flags[@]}" -o /native/libuiohook-xrecord.so
