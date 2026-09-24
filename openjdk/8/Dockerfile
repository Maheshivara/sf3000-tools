FROM maheshivara/sf3000-toolchain:latest

RUN apt-get update && \
  apt-get install -y --no-install-recommends \
  autoconf \
  automake \
  bzip2 \
  curl \
  gawk \
  git \
  pkg-config \
  python3 \
  unzip \
  zip \
  libz-dev \
  && rm -rf /var/lib/apt/lists/*

ENV DEBIAN_FRONTEND=noninteractive

ENV OPENJDK_VERSION=8u504-b01
ENV OPENJDK_TAG=jdk8u504-b01

ENV DIST_PREFIX=/project/openjdk-mips-dist
ENV BUILD_DIR=/tmp/openjdk-build

ENV BOOT_JDK=/opt/boot-jdk

ENV TOOLCHAIN=/opt/mipsel-buildroot-linux-gnu_sdk-buildroot/bin
ENV SYSROOT=/opt/mipsel-buildroot-linux-gnu_sdk-buildroot/mipsel-buildroot-linux-gnu/sysroot

ENV CROSS_COMPILE=/opt/mipsel-buildroot-linux-gnu_sdk-buildroot/bin/mips-mti-linux-gnu-

ENV TARGET_CC=${CROSS_COMPILE}gcc
ENV TARGET_CXX=${CROSS_COMPILE}g++
ENV TARGET_LD=${CROSS_COMPILE}ld
ENV TARGET_AR=${CROSS_COMPILE}ar
ENV TARGET_AS=${CROSS_COMPILE}as
ENV TARGET_NM=${CROSS_COMPILE}nm
ENV TARGET_OBJCOPY=${CROSS_COMPILE}objcopy
ENV TARGET_OBJDUMP=${CROSS_COMPILE}objdump
ENV TARGET_STRIP=${CROSS_COMPILE}strip
ENV TARGET_RANLIB=${CROSS_COMPILE}ranlib

ENV TARGET_TRIPLE=mipsel-linux-gnu

# Bootstrap JDK
RUN mkdir -p /opt && \
  wget -q --show-progress \
  -O /tmp/boot-jdk.tar.gz \
  "https://github.com/adoptium/temurin8-binaries/releases/download/jdk8u472-b08/OpenJDK8U-jdk_x64_linux_hotspot_8u472b08.tar.gz" && \
  mkdir -p "${BOOT_JDK}" && \
  tar -xzf /tmp/boot-jdk.tar.gz \
  --strip-components=1 \
  -C "${BOOT_JDK}" && \
  rm -f /tmp/boot-jdk.tar.gz

ENV JAVA_HOME=${BOOT_JDK}
ENV PATH=${BOOT_JDK}/bin:${PATH}

# Build libffi to MIPS
ENV LIBFFI_VERSION=3.4.4
ENV LIBFFI_PREFIX=/opt/mipsel-deps

RUN mkdir -p /tmp/libffi-build && \
  wget -q --show-progress \
  -O /tmp/libffi-build/libffi-${LIBFFI_VERSION}.tar.gz \
  "https://github.com/libffi/libffi/releases/download/v${LIBFFI_VERSION}/libffi-${LIBFFI_VERSION}.tar.gz" && \
  cd /tmp/libffi-build && \
  tar -xzf libffi-${LIBFFI_VERSION}.tar.gz && \
  cd libffi-${LIBFFI_VERSION} && \
  CC="${TARGET_CC}" \
  CXX="${TARGET_CXX}" \
  AR="${TARGET_AR}" \
  AS="${TARGET_AS}" \
  LD="${TARGET_LD}" \
  NM="${TARGET_NM}" \
  RANLIB="${TARGET_RANLIB}" \
  STRIP="${TARGET_STRIP}" \
  ./configure \
  --host="${TARGET_TRIPLE}" \
  --build=x86_64-pc-linux-gnu \
  --prefix="${LIBFFI_PREFIX}" \
  --disable-docs \
  --disable-multi-os-directory \
  CFLAGS="-mips32r2 -mabi=32 -march=mips32r2 -mtune=mips32r2 -EL" \
  LDFLAGS="-mips32r2 -mabi=32 -EL" && \
  make -j"$(nproc)" && \
  make install && \
  mkdir -p "${LIBFFI_PREFIX}/include" && \
  cp -a \
  "${LIBFFI_PREFIX}"/lib/libffi-*/include/* \
  "${LIBFFI_PREFIX}/include/" \
  2>/dev/null || true && \
  rm -rf /tmp/libffi-build

# Download OpenJDK source
RUN mkdir -p /var/cache && \
  wget -q --show-progress \
  -O "/var/cache/openjdk-${OPENJDK_VERSION}.tar.gz" \
  "https://github.com/openjdk/jdk8u/archive/refs/tags/${OPENJDK_TAG}.tar.gz"

COPY build-openjdk-zero.sh \
  /usr/local/bin/build-openjdk-zero.sh

RUN chmod +x /usr/local/bin/build-openjdk-zero.sh

RUN mkdir -p /project

WORKDIR /project

ENTRYPOINT ["/usr/local/bin/build-openjdk-zero.sh"]
