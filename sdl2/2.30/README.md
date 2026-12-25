# SDL2

This directory contains the Docker-based setup to cross-compile [SDL2 (Simple DirectMedia Layer)](https://github.com/libsdl-org/SDL) for the Data Frog SF3000 handheld console (MIPS32r2 architecture).

## Source Details

- **Upstream Repository:** [libsdl-org/SDL](https://github.com/libsdl-org/SDL)
- **Target Version:** `2.30.9`

## Build Instructions

1. Ensure you have your top-level `.env` file configured.
2. Build the target libraries and headers using Docker Compose:

```bash
docker compose run --rm sf3000-sdl2-builder
```

### Output

Upon a successful build, the compiled static library, headers, and `pkg-config` files will be located in your root project directory:

```bash
./project/sdl2-mips-dist/
├── include/
├── lib/
│   ├── libSDL2.a
│   └── libSDL2-2.0.so.0
├── bin/
│   └── sdltest
└── share/
```

## Shared library

`sdltest` is linked statically and needs no SDL2 file on the device. For programs
linked to the shared library, copy it under its soname to a directory on
`LD_LIBRARY_PATH`. FAT32 has no symlinks, so dereference them like:

```sh
cp -L project/sdl2-mips-dist/lib/libSDL2-2.0.so.0 /path/to/sdcard/cubegm/lib/
```

## Display

SDL 2.30 has no framebuffer video driver. This build patches the dummy driver to
show the window on a Linux framebuffer when `SDL_FBDEV` is set:

```sh
export SDL_VIDEODRIVER=dummy SDL_FBDEV=/dev/fb0
```

On a turned panel it switches a landscape framebuffer to the portrait size and
restores it at exit. It rotates for portrait panels (`SDL_FBDEV_ROTATE=0|90|270` overrides the device
tree) and scales with nearest sampling. Drawing and rotation run on the CPU.

## Sound and buttons

- **Audio** (`sf3000` driver) plays through the device's `driver.so` at 48 kHz;
  SDL converts other formats. `SDL_SF3000_VOLUME=0..100`, `SDL_SF3000_MONO=0`,
  `SDL_SF3000_DRIVER=/path/driver.so`.
- **Buttons** appear as one joystick and game controller, read from `cubevol`'s
  shared memory. SDL names face buttons by position, so the button printed A is
  `SDL_CONTROLLER_BUTTON_B`.

Programs need `SDL_INIT_AUDIO` / `SDL_INIT_GAMECONTROLLER`. Keyboard events are
not generated.

`SDL_FBDEV_SCALE` sets the picture size:

| Value           | Result                                                                 |
| --------------- | ---------------------------------------------------------------------- |
| `fit` (default) | As large as possible, same shape                                       |
| `integer`       | Largest whole multiple (`fit` if the window is larger than the screen) |
| `stretch`       | Fills the screen, shape may change                                     |
| `none`          | 1:1, centred, cropped if too large                                     |

## FPS test

Copy `bin/sdltest` to the device and run `./sdltest [seconds]` (default 30), or press
SELECT+START. A beeps and each held button lights a square. It. It
prints FPS, drawing time and present time once a second.
