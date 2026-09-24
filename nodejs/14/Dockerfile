FROM maheshivara/sf3000-toolchain:latest

ARG NODE_VERSION=14.21.3
ARG PYTHON_VERSION=3.10.16

ENV DEBIAN_FRONTEND=noninteractive

# Build dependencies
RUN dpkg --add-architecture i386 && \
  apt-get update && \
  apt-get install -y --no-install-recommends \
  gcc \
  g++ \
  gcc-multilib \
  g++-multilib \
  libc6-dev:i386 \
  libgcc-12-dev:i386 \
  libstdc++-12-dev:i386 \
  git \
  wget \
  xz-utils \
  zlib1g-dev \
  libffi-dev \
  libbz2-dev \
  liblzma-dev \
  libncurses5-dev \
  libreadline-dev \
  libsqlite3-dev \
  libssl-dev \
  libgdbm-dev \
  libgdbm-compat-dev \
  uuid-dev \
  tk-dev \
  pkg-config \
  && rm -rf /var/lib/apt/lists/*

# Build native Python 3.10 as Node.js 14 requires Python <= 3.10.
RUN set -eux; \
  cd /tmp; \
  wget -q \
  "https://www.python.org/ftp/python/${PYTHON_VERSION}/Python-${PYTHON_VERSION}.tar.xz"; \
  tar -xf "Python-${PYTHON_VERSION}.tar.xz"; \
  cd "Python-${PYTHON_VERSION}"; \
  \
  env -i \
  HOME=/root \
  PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  CC=gcc \
  CXX=g++ \
  AR=ar \
  RANLIB=ranlib \
  LD=ld \
  CFLAGS="-O2" \
  CXXFLAGS="-O2" \
  CPPFLAGS="" \
  LDFLAGS="" \
  ./configure \
  --prefix="/opt/python-${PYTHON_VERSION}" \
  --with-ensurepip=install \
  --disable-test-modules; \
  \
  env -i \
  HOME=/root \
  PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  CC=gcc \
  CXX=g++ \
  AR=ar \
  RANLIB=ranlib \
  LD=ld \
  CFLAGS="-O2" \
  CXXFLAGS="-O2" \
  CPPFLAGS="" \
  LDFLAGS="" \
  make -j"$(nproc)"; \
  \
  env -i \
  HOME=/root \
  PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  make install; \
  \
  /opt/python-${PYTHON_VERSION}/bin/python3.10 --version; \
  \
  cd /; \
  rm -rf \
  "/tmp/Python-${PYTHON_VERSION}" \
  "/tmp/Python-${PYTHON_VERSION}.tar.xz"

ENV PATH="/opt/python-${PYTHON_VERSION}/bin:${PATH}"
ENV PYTHON="/opt/python-${PYTHON_VERSION}/bin/python3.10"

RUN ln -sf \
  "/opt/python-${PYTHON_VERSION}/bin/python3.10" \
  /usr/local/bin/python3 && \
  ln -sf \
  "/opt/python-${PYTHON_VERSION}/bin/python3.10" \
  /usr/local/bin/python


RUN git init /opt/node && \
  cd /opt/node && \
  git remote add origin https://github.com/nodejs/node.git && \
  git fetch --depth 1 origin "v${NODE_VERSION}" && \
  git checkout FETCH_HEAD


COPY build-node.sh /usr/local/bin/build-node.sh

RUN chmod +x /usr/local/bin/build-node.sh


WORKDIR /project

ENTRYPOINT ["/usr/local/bin/build-node.sh"]
