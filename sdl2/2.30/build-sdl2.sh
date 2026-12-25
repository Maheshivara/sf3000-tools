#!/bin/sh
set -eu

SDL2_VERSION="${SDL2_VERSION:-2.30.9}"
SDL2_SHA256="${SDL2_SHA256:-24b574f71c87a763f50704bbb630cbe38298d544a1f890f099a4696b1d6beba4}"
PREFIX="${SDL2_PREFIX:-/project/sdl2-mips-dist}"
TARBALL="${TARBALL:-/var/cache/SDL2-${SDL2_VERSION}.tar.gz}"
SRC_DIR="${SRC_DIR:-/usr/local/share/sf3000-sdl2}"
BUILD_DIR="${BUILD_DIR:-/tmp/sdl2-build}"

SDK="${SDK:-/opt/mipsel-buildroot-linux-gnu_sdk-buildroot}"
CROSS_COMPILE="${CROSS_COMPILE:-$SDK/bin/mips-mti-linux-gnu-}"
CC="${CC:-${CROSS_COMPILE}gcc}"
CXX="${CXX:-${CROSS_COMPILE}g++}"
AR="${AR:-${CROSS_COMPILE}ar}"
RANLIB="${RANLIB:-${CROSS_COMPILE}ranlib}"
SYSROOT="${SYSROOT-$SDK/mipsel-buildroot-linux-gnu/sysroot}"

ARCH="-EL -march=mips32r2 -mtune=24kc -mfp32 -mhard-float"
CFLAGS="${CFLAGS:-$ARCH -O3}"
CXXFLAGS="${CXXFLAGS:-$ARCH -O3}"
LDFLAGS="${LDFLAGS:-$ARCH}"

case "$($CC -dumpmachine)" in
    mips*) ;;
    *) echo "CC=$CC does not build for MIPS" >&2; exit 1 ;;
esac

if [ -n "$SYSROOT" ]; then
    export PKG_CONFIG_SYSROOT_DIR="$SYSROOT"
    export PKG_CONFIG_LIBDIR="$SYSROOT/usr/lib/pkgconfig:$SYSROOT/usr/share/pkgconfig"
fi
export CC CXX AR RANLIB CFLAGS CXXFLAGS LDFLAGS

echo "$SDL2_SHA256  $TARBALL" | sha256sum -c -
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"
tar -xf "$TARBALL" -C "$BUILD_DIR"
cd "$BUILD_DIR/SDL2-${SDL2_VERSION}"

# SDL 2.30 has no framebuffer driver: make the dummy driver present to fbdev.
cp "$SRC_DIR/SDL_fbdev_present.c" src/video/dummy/
f=src/video/dummy/SDL_nullframebuffer.c
sed -i 's|^int SDL_DUMMY_UpdateWindowFramebuffer|void FBDEV_Present(SDL_Surface *src);\n\n&|' "$f"
sed -i 's|/\* Send the data to the display \*/|&\n    if (SDL_getenv("SDL_FBDEV")) FBDEV_Present(surface);|' "$f"
test "$(grep -c FBDEV_Present "$f")" = 2
# Sound and buttons take the places of SDL's dummy audio and joystick drivers.
cp "$SRC_DIR/SDL_sf3000_audio.c" src/audio/dummy/SDL_dummyaudio.c
cp "$SRC_DIR/SDL_sf3000_joystick.c" src/joystick/dummy/SDL_sysjoystick.c
# With a framebuffer, draw in its usual format: half the bytes, no conversion.
sed -i 's|const Uint32 surface_format = SDL_PIXELFORMAT_RGB888;|const Uint32 surface_format = SDL_getenv("SDL_FBDEV") ? SDL_PIXELFORMAT_RGB565 : SDL_PIXELFORMAT_RGB888;|' "$f"
grep -q SDL_PIXELFORMAT_RGB565 "$f"

# No Linux input devices: buttons come from shared memory. configure has no
# option for this, so switch its detection result off.
sed -i 's/^  use_input_events=yes$/  use_input_events=no/' configure
test "$(grep -c '^  use_input_events=yes$' configure)" = 0

./configure \
    --enable-option-checking=fatal \
    --host=mipsel-linux-gnu \
    --build="$(gcc -dumpmachine)" \
    --prefix="$PREFIX" \
    ${SYSROOT:+--with-sysroot="$SYSROOT"} \
    --enable-static --enable-shared \
    --enable-video-dummy \
    --disable-video-offscreen --disable-video-x11 --disable-video-wayland \
    --disable-video-kmsdrm --disable-video-opengl --disable-video-opengles \
    --disable-video-vulkan \
    --enable-joystick --disable-haptic --disable-sensor --disable-hidapi \
    --disable-pulseaudio --disable-pipewire --disable-alsa --disable-jack \
    --disable-oss --disable-sndio --disable-diskaudio --disable-libsamplerate \
    --disable-dbus --disable-ibus --disable-fcitx --disable-libudev \
    ac_cv_header_linux_input_h=no
grep -q "define SDL_JOYSTICK_DUMMY 1" include/SDL_config.h

make -j"$(nproc)"
make install

config="sh $PREFIX/bin/sdl2-config --prefix=$PREFIX"
mkdir -p "$PREFIX/bin"
# shellcheck disable=SC2046,SC2086
$CC $CFLAGS -Wall $($config --cflags) "$SRC_DIR/sdltest.c" -o "$PREFIX/bin/sdltest" \
    $LDFLAGS $($config --static-libs)
echo "Built $PREFIX/lib (libSDL2.a, libSDL2-2.0.so.0) and $PREFIX/bin/sdltest"
