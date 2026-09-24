#!/usr/bin/env bash
set -e

NODE_VERSION="${NODE_VERSION:-14.21.3}"
PYTHON_VERSION="${PYTHON_VERSION:-3.10.16}"

DOWNLOAD_SRC="/opt/node"
NODE_SRC="/tmp/node"

PYTHON_BIN="/opt/python-${PYTHON_VERSION}/bin/python3.10"

SDK_ROOT="/opt/mipsel-buildroot-linux-gnu_sdk-buildroot"

CROSS_COMPILE="${SDK_ROOT}/bin/mips-mti-linux-gnu-"

TARGET_CC="${CROSS_COMPILE}gcc"
TARGET_CXX="${CROSS_COMPILE}g++"
TARGET_AR="${CROSS_COMPILE}ar"
TARGET_RANLIB="${CROSS_COMPILE}ranlib"
TARGET_STRIP="${CROSS_COMPILE}strip"

SYSROOT="${SDK_ROOT}/mipsel-buildroot-linux-gnu/sysroot"

JOBS="${JOBS:-$(nproc)}"

# Prepare source
rm -rf "${NODE_SRC}"
mkdir -p "${NODE_SRC}"

cp -a "${DOWNLOAD_SRC}/." "${NODE_SRC}/"

cd "${NODE_SRC}"

# Global flags
export CFLAGS=""
export CXXFLAGS=""
export CPPFLAGS=""
export LDFLAGS=""

# Host compiler
export CC="gcc"
export CXX="g++"
export AR="ar"
export RANLIB="ranlib"

export CC_host="gcc"
export CXX_host="g++"
export AR_host="ar"
export RANLIB_host="ranlib"

# IA32 flags
export CFLAGS_host="-m32"
export CXXFLAGS_host="-m32"
export CPPFLAGS_host="-m32"
export LDFLAGS_host="-m32"

# Host linker
export LINK_host="g++ -m32"
export LD_host="g++ -m32"

# Target compiler
export CC_target="${TARGET_CC}"
export CXX_target="${TARGET_CXX}"
export AR_target="${TARGET_AR}"
export RANLIB_target="${TARGET_RANLIB}"

export LINK_target="${TARGET_CXX}"
export LD_target="${TARGET_CXX}"

export CFLAGS_target="--sysroot=${SYSROOT} -march=mips32r2"
export CXXFLAGS_target="--sysroot=${SYSROOT} -march=mips32r2"
export CPPFLAGS_target="--sysroot=${SYSROOT}"
export LDFLAGS_target="--sysroot=${SYSROOT}"

# GYP
export GYP_CROSSCOMPILE=1

export GYP_DEFINES="host_arch=x64 target_arch=mipsel v8_target_arch=mipsel"

# IA32 library paths
IA32_GCC_LIB="/usr/lib/gcc/x86_64-linux-gnu/12/32"
IA32_LIB="/usr/lib/i386-linux-gnu"

if [ -d "${IA32_GCC_LIB}" ]; then
    export LIBRARY_PATH="${IA32_GCC_LIB}:${IA32_LIB}${LIBRARY_PATH:+:${LIBRARY_PATH}}"
fi

# OpenSSL
for f in \
    deps/openssl/openssl_no_asm.gypi \
    deps/openssl/openssl-cl_no_asm.gypi
do
    sed -i \
        's#config/archs/linux-x86_64/no-asm/#config/archs/linux-elf/no-asm/#g' \
        "${f}"
done

# Clean and generate Node configuration
rm -rf out
rm -f config.gypi
rm -f config.mk

"${PYTHON_BIN}" ./configure \
    --dest-os=linux \
    --dest-cpu=mipsel \
    --cross-compiling \
    --with-mips-arch-variant=r2 \
    --with-mips-fpu-mode=fp32 \
    --with-mips-float-abi=hard \
    --openssl-no-asm \
    --with-intl=small-icu \
    --without-dtrace \
    --without-etw \
    --prefix=/usr


# Build
make -j"${JOBS}"

NODE_BIN="out/Release/node"

"${TARGET_STRIP}" "${NODE_BIN}"

DIST_DIR="/project/node-mips-dist"

rm -rf "${DIST_DIR}"
mkdir -p "${DIST_DIR}"

cp \
    "${NODE_BIN}" \
    "${DIST_DIR}/node"

echo
echo "============================================================"
echo "BUILD SUCCESSFUL"
echo "============================================================"
echo
echo "Output:"
echo "  ${DIST_DIR}/node"
echo
