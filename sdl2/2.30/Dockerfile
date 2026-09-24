FROM maheshivara/sf3000-toolchain:latest

ENV SDL2_VERSION=2.30.9
ENV SDL2_PREFIX=/project/sdl2-mips-dist

RUN wget "https://github.com/libsdl-org/SDL/releases/download/release-${SDL2_VERSION}/SDL2-${SDL2_VERSION}.tar.gz" \
    -O /var/cache/SDL2-${SDL2_VERSION}.tar.gz

COPY build-sdl2.sh /usr/local/bin/build-sdl2.sh
RUN chmod +x /usr/local/bin/build-sdl2.sh

ENTRYPOINT ["/usr/local/bin/build-sdl2.sh"]
