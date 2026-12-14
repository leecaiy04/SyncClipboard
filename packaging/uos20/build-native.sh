#!/usr/bin/env bash
set -euo pipefail

test "$(getconf GNU_LIBC_VERSION)" = 'glibc 2.28'
cd /source
flags=(-std=gnu11 -O2 -fPIC -shared -pthread -Wl,-z,defs -Iinclude -Isrc)
cc "${flags[@]}" -Wl,-soname,libuiohook.so src/linux/loader.c -ldl -o /native/libuiohook.so
read -r -a xrecord_flags <<< "$(pkg-config --cflags --libs x11 xtst xkbcommon-x11 x11-xcb xt xrandr)"
cc "${flags[@]}" -include xkbcommon-compat.h -Isrc/linux/xrecord -Wl,-soname,libuiohook-xrecord.so \
    src/logger.c src/linux/xrecord/*.c "${xrecord_flags[@]}" -o /native/libuiohook-xrecord.so

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
unzip -q /native/sqlite.zip -d "$work"
sqlite_flags=(-DSQLITE_THREADSAFE=1 -DSQLITE_ENABLE_COLUMN_METADATA -DSQLITE_ENABLE_FTS3
    -DSQLITE_ENABLE_FTS3_PARENTHESIS -DSQLITE_ENABLE_FTS4 -DSQLITE_ENABLE_FTS5
    -DSQLITE_ENABLE_GEOPOLY -DSQLITE_ENABLE_MATH_FUNCTIONS -DSQLITE_ENABLE_PREUPDATE_HOOK
    -DSQLITE_ENABLE_RTREE -DSQLITE_ENABLE_SESSION -DSQLITE_ENABLE_SNAPSHOT)
cc -O2 -fPIC -shared "${sqlite_flags[@]}" "$work/sqlite-amalgamation-3530300/sqlite3.c" \
    -Wl,-z,defs -Wl,-soname,libe_sqlite3.so -ldl -lm -pthread -o /native/libe_sqlite3.so

cp -a /imagemagick "$work/imagemagick"
cd "$work/imagemagick"
export CFLAGS='-O2 -fPIC'
export CXXFLAGS='-O2 -fPIC'
./configure --prefix="$work/install" --disable-shared --enable-static --disable-openmp \
    --disable-opencl --disable-deprecated --enable-64bit-channel-masks --enable-force-cpp \
    --without-utilities --without-magick-plus-plus --without-x --disable-docs \
    --with-quantum-depth=16 --disable-hdri
make -j"$(nproc)" install
include="$work/install/include/ImageMagick-7"
cp MagickCore/*-private.h "$include/MagickCore/"
mkdir -p "$include/coders"
cp coders/*-private.h "$include/coders/"
export PKG_CONFIG_PATH="$work/install/lib/pkgconfig"
read -r -a magick_flags <<< "$(pkg-config --cflags --libs --static MagickWand-7.Q16)"
cd /magick-native/src/Magick.Native
mapfile -d '' sources < <(find . -name '*.c' -print0)
c++ -std=c++17 -O2 -fPIC -shared -pthread -DMAGICK_NATIVE_LINUX -I. \
    "${sources[@]}" "${magick_flags[@]}" -Wl,-z,defs \
    -o /native/Magick.Native-Q16-x64.dll.so
