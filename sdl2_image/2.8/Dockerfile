FROM maheshivara/sf3000-toolchain:latest

ENV SDL2_IMAGE_VERSION=2.8.12
ENV SDL2_IMAGE_PREFIX=/project/sdl2_image-mips-dist

RUN wget "https://github.com/libsdl-org/SDL_image/releases/download/release-${SDL2_IMAGE_VERSION}/SDL2_image-${SDL2_IMAGE_VERSION}.tar.gz" \
  -O /var/cache/SDL2_image-${SDL2_IMAGE_VERSION}.tar.gz \
  && echo "393f5efb50536ec13ca4f4affb69cc9966d3c3f969e6c5e701faddf9f9785381  /var/cache/SDL2_image-${SDL2_IMAGE_VERSION}.tar.gz" | sha256sum -c -

COPY deps /var/cache/libcache

COPY build-sdl2_image.sh /usr/local/bin/build-sdl2_image.sh
RUN chmod +x /usr/local/bin/build-sdl2_image.sh

ENTRYPOINT ["/usr/local/bin/build-sdl2_image.sh"]
