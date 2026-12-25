FROM maheshivara/sf3000-toolchain:latest

ENV SDL2_VERSION=2.30.9
ENV SDL2_PREFIX=/project/sdl2-mips-dist

RUN wget "https://github.com/libsdl-org/SDL/releases/download/release-${SDL2_VERSION}/SDL2-${SDL2_VERSION}.tar.gz" \
  -O /var/cache/SDL2-${SDL2_VERSION}.tar.gz \
  && echo "24b574f71c87a763f50704bbb630cbe38298d544a1f890f099a4696b1d6beba4  /var/cache/SDL2-${SDL2_VERSION}.tar.gz" | sha256sum -c -

COPY SDL_fbdev_present.c SDL_sf3000_audio.c SDL_sf3000_joystick.c sdltest.c /usr/local/share/sf3000-sdl2/
COPY build-sdl2.sh /usr/local/bin/build-sdl2.sh
RUN chmod +x /usr/local/bin/build-sdl2.sh

ENTRYPOINT ["/usr/local/bin/build-sdl2.sh"]
