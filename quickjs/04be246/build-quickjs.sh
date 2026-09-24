#!/bin/sh
set -eu

QUICKJS_SOURCE=/opt/quickjs
QUICKJS_BUILD=/tmp/quickjs
DIST_DIR=/project/quickjs-mips-dist

rm -rf "${QUICKJS_BUILD}"
cp -a "${QUICKJS_SOURCE}" "${QUICKJS_BUILD}"
chmod -R u+rwX "${QUICKJS_BUILD}"

mkdir -p "${DIST_DIR}"

cd "${QUICKJS_BUILD}"

VERSION="$(cat VERSION)"

make clean || true

BUILD_CFLAGS="-D_GNU_SOURCE -DCONFIG_VERSION=\\\"${VERSION}\\\""

make \
    CROSS_PREFIX="${CROSS_COMPILE}" \
    HOST_CC=gcc \
    CFLAGS="${BUILD_CFLAGS}" \
    LIBS="-lm -lpthread -ldl -latomic"

rm -f "${DIST_DIR}/qjs"
cp qjs "${DIST_DIR}/qjs"

"${CROSS_COMPILE}strip" "${DIST_DIR}/qjs"

file "${DIST_DIR}/qjs"
echo "Output: ${DIST_DIR}/qjs"
