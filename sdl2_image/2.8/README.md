# SDL2_image

This directory contains the Docker-based setup to cross-compile [SDL2_image](https://github.com/libsdl-org/SDL_image) lib for the Data Frog SF3000 handheld console (MIPS32r2 architecture).

## Source Details

- **Upstream Repository:** [libsdl-org/SDL](https://github.com/libsdl-org/SDL_image)
- **Target Version:** `2.8.12`

## Build Instructions

1. Ensure you have your top-level `.env` file configured.
2. Copy the built SDL2 lib to `deps/lib` and the SDL header to `deps/include`
3. Build the target library and header using Docker Compose:

```bash
docker compose run --rm sf3000-sdl2_image-builder
```

### Output

Upon a successful build, the compiled static library, headers, and `pkg-config` files will be located in your root project directory:

```bash
./project/sdl2_image-mips-dist/
├── include/
├── lib/
│   ├── libSDL2_image.a
│   └── libSDL2_image-2.0.so.0
```

## Shared library

For programs linked to the shared library, copy it to a directory on
`LD_LIBRARY_PATH`. FAT32 has no symlinks, so dereference them like:

```sh
cp -L project/sdl2_image-mips-dist/lib/libSDL2_image-2.0.so.0 /path/to/sdcard/cubegm/lib/
```
