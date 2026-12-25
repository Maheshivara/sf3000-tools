#!/bin/sh
set -eu

SDL2_IMAGE_VERSION="${SDL2_IMAGE_VERSION:-2.8.12}"
SDL2_IMAGE_SHA256="${SDL2_IMAGE_SHA256:-393f5efb50536ec13ca4f4affb69cc9966d3c3f969e6c5e701faddf9f9785381}"

PREFIX="/project/sd2_image-mips-dist"
EXTRA_LIB_DIR="/var/cache/libcache"
TARBALL="${TARBALL:-/var/cache/SDL2_image-${SDL2_IMAGE_VERSION}.tar.gz}"
BUILD_DIR="${BUILD_DIR:-/tmp/sdl2_image-build}"

SDK="${SDK:-/opt/mipsel-buildroot-linux-gnu_sdk-buildroot}"
CROSS_COMPILE="${CROSS_COMPILE:-$SDK/bin/mips-mti-linux-gnu-}"

CC="${CC:-${CROSS_COMPILE}gcc}"
CXX="${CXX:-${CROSS_COMPILE}g++}"
AR="${AR:-${CROSS_COMPILE}ar}"
RANLIB="${RANLIB:-${CROSS_COMPILE}ranlib}"

SYSROOT="${SYSROOT-$SDK/mipsel-buildroot-linux-gnu/sysroot}"

ARCH="-EL -march=mips32r2 -mtune=24kc -mfp32 -mhard-float"

CFLAGS="${CFLAGS:-$ARCH -O3 -fPIC}"
CXXFLAGS="${CXXFLAGS:-$ARCH -O3 -fPIC}"
LDFLAGS="${LDFLAGS:-$ARCH}"

case "$("$CC" -dumpmachine)" in
    mips*) ;;
    *) echo "CC=$CC does not build for MIPS" >&2; exit 1 ;;
esac

if [ -n "$SYSROOT" ]; then
    CFLAGS="$CFLAGS --sysroot=$SYSROOT"
    CXXFLAGS="$CXXFLAGS --sysroot=$SYSROOT"
    LDFLAGS="$LDFLAGS --sysroot=$SYSROOT"
fi

test -f "$EXTRA_LIB_DIR/include/SDL2/SDL.h"
test -f "$EXTRA_LIB_DIR/lib/libSDL2.so"

echo "$SDL2_IMAGE_SHA256  $TARBALL" | sha256sum -c -

export CC CXX AR RANLIB CFLAGS CXXFLAGS LDFLAGS

export PATH="$SDK/bin:$PATH"

# Use the copied target SDL2 headers and libraries.
export CPPFLAGS="${CPPFLAGS:-} -I$EXTRA_LIB_DIR/include -I$EXTRA_LIB_DIR/include/SDL2"
export LDFLAGS="$LDFLAGS -L$EXTRA_LIB_DIR/lib"

# Avoid host pkg-config metadata.
unset PKG_CONFIG_SYSROOT_DIR
unset PKG_CONFIG_PATH

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

tar -xf "$TARBALL" -C "$BUILD_DIR"

cd "$BUILD_DIR/SDL2_image-${SDL2_IMAGE_VERSION}"

# Generate relocatable metadata for the copied SDL2 installation.
mkdir -p "$BUILD_DIR/pkgconfig"

cat > "$BUILD_DIR/pkgconfig/sdl2.pc" <<EOF
prefix=$EXTRA_LIB_DIR
exec_prefix=\${prefix}
libdir=\${prefix}/lib
includedir=\${prefix}/include

Name: sdl2
Description: Custom MIPS SDL2
Version: 2.30.9
Libs: -L\${libdir} -lSDL2
Cflags: -I\${includedir}/SDL2 -D_REENTRANT
EOF

export PKG_CONFIG_LIBDIR="$BUILD_DIR/pkgconfig"

# Confirm that pkg-config resolves to the target SDL2.
pkg-config --modversion sdl2
pkg-config --cflags --libs sdl2

./configure \
    --enable-option-checking=fatal \
    --host=mipsel-linux-gnu \
    --build="$(gcc -dumpmachine)" \
    --prefix="$PREFIX" \
    --enable-static \
    --enable-shared

make -j"$(nproc)"
make install

echo "Built SDL2_image for MIPS:"
echo "  $PREFIX/lib/libSDL2_image.a"
echo "  $PREFIX/lib/libSDL2_image.so"
echo "  $PREFIX/include/SDL2/SDL_image.h"
