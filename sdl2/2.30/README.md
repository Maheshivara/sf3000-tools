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
│   └── libSDL2.a
└── share/
```

## Compilation Features & Configuration

The library is adjusted specifically for the SF3000 embedded environment:

- **Enabled Options:** Static library build (`--enable-static`) with framebuffer console support (`--enable-video-fbcon`).
- **Disabled Options:** Desktop/heavy display protocols (OpenGL, OpenGLES, Vulkan, X11, Wayland, KMSDRM), default desktop audio backends (ALSA, PulseAudio, JACK, OSS, SoundIO), shared library output, joystick/haptic subsytems, and desktop IME input.
