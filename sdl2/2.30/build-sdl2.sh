#!/bin/sh
set -eux

SDL2_VERSION="${SDL2_VERSION:-2.30.9}"
PREFIX="${SDL2_PREFIX:-/project/sdl2-mips-dist}"

CROSS_COMPILE="${CROSS_COMPILE:-/opt/mipsel-buildroot-linux-gnu_sdk-buildroot/bin/mips-mti-linux-gnu-}"
CC="${CC:-${CROSS_COMPILE}gcc}"
CXX="${CXX:-${CROSS_COMPILE}g++}"

SYSROOT="${SYSROOT:-/opt/mipsel-buildroot-linux-gnu_sdk-buildroot/mipsel-buildroot-linux-gnu/sysroot}"

CFLAGS="${CFLAGS:--O2 -march=mips32r2}"
CXXFLAGS="${CXXFLAGS:--O2 -march=mips32r2}"
LDFLAGS="${LDFLAGS:--march=mips32r2}"

PKG_CONFIG_SYSROOT_DIR="$SYSROOT"
PKG_CONFIG_PATH="$SYSROOT/usr/lib/pkgconfig:$SYSROOT/usr/share/pkgconfig"
PKG_CONFIG_LIBDIR="$SYSROOT/usr/lib/pkgconfig:$SYSROOT/usr/share/pkgconfig"

BUILD_DIR="/tmp/sdl2-build"
TARBALL="/var/cache/SDL2-${SDL2_VERSION}.tar.gz"

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

tar -xf "$TARBALL" -C "$BUILD_DIR"

cd "$BUILD_DIR/SDL2-${SDL2_VERSION}"

./configure \
    --host=mipsel-linux-gnu \
    --build="$(gcc -dumpmachine)" \
    --prefix="$PREFIX" \
    --with-sysroot="$SYSROOT" \
    --enable-static \
    --disable-shared \
    --disable-video-opengl \
    --disable-video-opengles \
    --disable-video-vulkan \
    --enable-video-fbcon \
    --disable-video-x11 \
    --disable-video-wayland \
    --disable-video-kmsdrm \
    --disable-render-opengl \
    --disable-render-opengles \
    --disable-joystick \
    --disable-haptic \
    --disable-sensor \
    --disable-pulseaudio \
    --disable-alsa \
    --disable-jack \
    --disable-oss \
    --disable-sndio \
    --disable-dbus \
    --disable-ibus \
    --disable-fcitx

make -j"$(nproc)"
make install -j"$(nproc)"

echo "SDL2 configuration:"
grep -iE "fbcon|opengl|opengles|x11|wayland|alsa|pulseaudio" config.status 2>/dev/null || true
