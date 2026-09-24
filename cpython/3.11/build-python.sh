#!/bin/bash
set -e

HOST_PYTHON_VER="${HOST_PYTHON_VER:-3.11}"
PYTHON_VERSION="${PYTHON_VERSION:-3.11.16}"
DIST_PREFIX="${DIST_PREFIX:-/project/python-mips-dist}"

# Log file
mkdir -p "${DIST_PREFIX}"
LOG_FILE="${DIST_PREFIX}/build.log"
exec > >(tee -a "${LOG_FILE}") 2>&1

echo "Starting CPython ${PYTHON_VERSION} build for MIPS..."

BUILD_DIR="/tmp/cpython-build"
mkdir -p "${BUILD_DIR}" && cd "${BUILD_DIR}"

# Use pre-downloaded source archive from Docker image cache if available
if [ -f "/var/cache/Python-${PYTHON_VERSION}.tgz" ]; then
  echo "Using pre-cached Python tarball from Docker image..."
  cp "/var/cache/Python-${PYTHON_VERSION}.tgz" "Python-${PYTHON_VERSION}.tgz"
elif [ ! -f "Python-${PYTHON_VERSION}.tgz" ]; then
  echo "Downloading Python source archive..."
  wget "https://www.python.org/ftp/python/${PYTHON_VERSION}/Python-${PYTHON_VERSION}.tgz"
fi

tar -xzf "Python-${PYTHON_VERSION}.tgz"
mkdir -p build && cd build

TARGET_TRIPLE=$(basename "${CROSS_COMPILE%-}")

export PYTHON_MODULES_INCLUDE_FLAGS="-I${SYSROOT}/usr/include -I${SYSROOT}/usr/include/ncursesw"
export PYTHON_MODULES_LIB_FLAGS="-L${SYSROOT}/usr/lib -L${SYSROOT}/usr/lib/mipsel-r2-hard"

CPPFLAGS="-isystem ${SYSROOT}/usr/include -I${SYSROOT}/usr/include/ncursesw -D_XOPEN_SOURCE_EXTENDED=1" \
CFLAGS="-O2 -march=mips32r2 -fPIC -EL --sysroot=${SYSROOT}" \
CXXFLAGS="-O2 -march=mips32r2 -fPIC -EL --sysroot=${SYSROOT}" \
LDFLAGS="--sysroot=${SYSROOT} -L${SYSROOT}/usr/lib -L${SYSROOT}/usr/lib/mipsel-r2-hard -EL" \
READELF="${CROSS_COMPILE}readelf" \
AR="${CROSS_COMPILE}ar" \
RANLIB="${CROSS_COMPILE}ranlib" \
STRIP="${CROSS_COMPILE}strip" \
../Python-${PYTHON_VERSION}/configure \
  --build=x86_64-pc-linux-gnu \
  --host="${TARGET_TRIPLE}" \
  --with-build-python="python${HOST_PYTHON_VER}" \
  --prefix="${DIST_PREFIX}" \
  --without-ensurepip \
  --disable-ipv6 \
  ac_cv_file__dev_ptmx=no \
  ac_cv_file__dev_ptc=no

make -j$(nproc) \
  EXTRA_CFLAGS="-I${SYSROOT}/usr/include -I${SYSROOT}/usr/include/ncursesw" \
  EXTRA_LDFLAGS="-L${SYSROOT}/usr/lib -L${SYSROOT}/usr/lib/mipsel-r2-hard"

make install WITHOUT_PIP=1 -j$(nproc)

# Strip and clean up unnecessary files
${CROSS_COMPILE}strip "${DIST_PREFIX}/bin/python3.11" 2>/dev/null || true
${CROSS_COMPILE}strip "${DIST_PREFIX}/lib/python3.11/lib-dynload/*.so" 2>/dev/null || true

rm -rf "${DIST_PREFIX}/lib/python3.11/test"
rm -rf "${DIST_PREFIX}/lib/python3.11/config-3.11-mips-linux-gnu"
rm -f "${DIST_PREFIX}/lib/libpython3.11.a"
rm -rf "${DIST_PREFIX}/include"
rm -rf "${BUILD_DIR}"

mkdir -p "${DIST_PREFIX}/lib"

# Search and copy libs
for lib in libffi libreadline libncursesw liblzma libz libbz2 libsqlite3; do
  find "${SYSROOT}" -name "${lib}.so*" -exec cp -Lf {} "${DIST_PREFIX}/lib/" \; 2>/dev/null || true
done

cd "${DIST_PREFIX}/lib" && \
  ln -sf libncursesw.so* libncursesw.so.6 2>/dev/null || true && \
  ln -sf libncursesw.so.6 libncurses.so.6 2>/dev/null || true && \
  ln -sf libreadline.so* libreadline.so.8 2>/dev/null || true && \
  ln -sf libffi.so* libffi.so.8 2>/dev/null || true && \
  ln -sf liblzma.so* liblzma.so.5 2>/dev/null || true

# Strip libraries
for file in "${DIST_PREFIX}"/lib/*.so*; do
  if [ -f "$file" ] && [ ! -h "$file" ]; then
    ${CROSS_COMPILE}strip "$file" 2>/dev/null || true
  fi
done


echo "Build complete! Output saved to ${DIST_PREFIX}"
