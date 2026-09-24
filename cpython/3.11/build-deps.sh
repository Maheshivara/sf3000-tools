#!/bin/bash
set -e

WORK_DIR="/tmp/deps-build"
mkdir -p "${WORK_DIR}" && cd "${WORK_DIR}"

PREFIX="${SYSROOT}/usr"

TARGET_TRIPLE=$(basename "${CROSS_COMPILE%-}")

# Target toolchain environment
export CC="${CROSS_COMPILE}gcc --sysroot=${SYSROOT} -EL"
export CXX="${CROSS_COMPILE}g++ --sysroot=${SYSROOT} -EL"
export AR="${CROSS_COMPILE}ar"
export RANLIB="${CROSS_COMPILE}ranlib"
export STRIP="${CROSS_COMPILE}strip"
export CFLAGS="-O2 -march=mips32r2 -fPIC"
export CXXFLAGS="-O2 -march=mips32r2 -fPIC"
export LDFLAGS="--sysroot=${SYSROOT} -L${SYSROOT}/usr/lib -EL"

echo "=================================================="
echo "1/6: Building libffi 3.4.4 for MIPS..."
echo "=================================================="
cd "${WORK_DIR}"
wget -q https://github.com/libffi/libffi/releases/download/v3.4.4/libffi-3.4.4.tar.gz
tar -xzf libffi-3.4.4.tar.gz && cd libffi-3.4.4
./configure --host="${TARGET_TRIPLE}" --build=x86_64-pc-linux-gnu --prefix="${PREFIX}"
make -j$(nproc) && make install
# Copy headers out of multiarch subfolder into standard include path
cp -a ${PREFIX}/lib/libffi-*/include/* "${PREFIX}/include/" 2>/dev/null || true

echo "=================================================="
echo "2/6: Building zlib 1.3.1 for MIPS..."
echo "=================================================="
cd "${WORK_DIR}"
wget -q https://github.com/madler/zlib/releases/download/v1.3.1/zlib-1.3.1.tar.gz
tar -xzf zlib-1.3.1.tar.gz && cd zlib-1.3.1
CC="${CC}" AR="${AR}" RANLIB="${RANLIB}" ./configure --prefix="${PREFIX}"
make -j$(nproc) && make install

echo "=================================================="
echo "3/6: Building bzip2 1.0.8 for MIPS..."
echo "=================================================="
cd "${WORK_DIR}"
wget -q https://sourceware.org/pub/bzip2/bzip2-1.0.8.tar.gz
tar -xzf bzip2-1.0.8.tar.gz && cd bzip2-1.0.8
make PREFIX="${PREFIX}" CC="${CC}" AR="${AR}" RANLIB="${RANLIB}" CFLAGS="${CFLAGS}" libbz2.a
install -m 644 bzlib.h "${PREFIX}/include/"
install -m 644 libbz2.a "${PREFIX}/lib/"

echo "=================================================="
echo "4/6: Building xz/lzma 5.4.6 for MIPS..."
echo "=================================================="
cd "${WORK_DIR}"
wget -q https://github.com/tukaani-project/xz/releases/download/v5.4.6/xz-5.4.6.tar.gz
tar -xzf xz-5.4.6.tar.gz && cd xz-5.4.6
./configure --host="${TARGET_TRIPLE}" --build=x86_64-pc-linux-gnu --prefix="${PREFIX}" --disable-scripts --disable-doc
make -j$(nproc) && make install

echo "=================================================="
echo "5/6: Building ncurses for MIPS..."
echo "=================================================="
cd "${WORK_DIR}"
wget -q https://ftp.gnu.org/gnu/ncurses/ncurses-6.4.tar.gz
tar -xzf ncurses-6.4.tar.gz && cd ncurses-6.4

./configure \
  --host="${TARGET_TRIPLE}" \
  --build=x86_64-pc-linux-gnu \
  --prefix="${PREFIX}" \
  --with-build-cc=gcc \
  --with-shared \
  --without-debug \
  --without-ada \
  --without-manpages \
  --without-progs \
  --enable-widec \
  --disable-stripping \
  --with-strip-program="${STRIP}"

make -j$(nproc)
make install

# Symlink wide-character ncurses to non-w names for readline compatibility
ln -sf libncursesw.so "${PREFIX}/lib/libncurses.so" 2>/dev/null || true
ln -sf libncursesw.a "${PREFIX}/lib/libncurses.a" 2>/dev/null || true
ln -sf ${PREFIX}/include/ncursesw/* "${PREFIX}/include/" 2>/dev/null || true

echo "=================================================="
echo "6/6: Building readline for MIPS..."
echo "=================================================="

cd "${WORK_DIR}"
wget -q https://ftp.gnu.org/gnu/readline/readline-8.2.tar.gz
tar -xzf readline-8.2.tar.gz && cd readline-8.2
./configure \
  --host="${TARGET_TRIPLE}" \
  --build=x86_64-pc-linux-gnu \
  --prefix="${PREFIX}" \
  --with-curses \
  --disable-install-examples \
  CPPFLAGS="-I${PREFIX}/include -I${PREFIX}/include/ncursesw" \
  LDFLAGS="-L${PREFIX}/lib -L${PREFIX}/lib/mipsel-r2-hard" \
  bash_cv_termcap_lib=ncursesw \
  ac_cv_rl_prefix="${PREFIX}"

make -j$(nproc) && make install
