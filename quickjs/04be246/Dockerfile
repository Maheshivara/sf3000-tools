FROM maheshivara/sf3000-toolchain:latest

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        git \
    && rm -rf /var/lib/apt/lists/*

RUN git init /opt/quickjs && \
    cd /opt/quickjs && \
    git remote add origin https://github.com/bellard/quickjs.git && \
    git fetch --depth 1 origin 04be246001599f5995fa2f2d8c91a0f198d3f34c && \
    git checkout FETCH_HEAD

COPY build-quickjs.sh /usr/local/bin/build-quickjs.sh

RUN chmod +x /usr/local/bin/build-quickjs.sh

WORKDIR /project

ENTRYPOINT ["/usr/local/bin/build-quickjs.sh"]
