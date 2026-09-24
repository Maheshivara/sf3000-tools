FROM maheshivara/sf3000-toolchain:latest

ENV HOST_PYTHON_VER=3.11
ENV PYTHON_VERSION=3.11.16
ENV DIST_PREFIX=/project/python-mips-dist

# Install host Python (must match target version)
RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    wget \
    python${HOST_PYTHON_VER} \
    python${HOST_PYTHON_VER}-dev \
    pkg-config \
    libssl-dev \
    && rm -rf /var/lib/apt/lists/*

RUN wget "https://www.python.org/ftp/python/${PYTHON_VERSION}/Python-${PYTHON_VERSION}.tgz" \
    -O /var/cache/Python-${PYTHON_VERSION}.tgz

COPY build-deps.sh /usr/local/bin/build-deps.sh
RUN chmod +x /usr/local/bin/build-deps.sh && /usr/local/bin/build-deps.sh

# Copy startup script
COPY build-python.sh /usr/local/bin/build-python.sh
RUN chmod +x /usr/local/bin/build-python.sh

ENTRYPOINT ["/usr/local/bin/build-python.sh"]
