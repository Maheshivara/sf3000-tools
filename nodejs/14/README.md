# Node.js

This directory contains the Docker-based setup to cross-compile [Node.js](https://github.com/nodejs/node) for the Data Frog SF3000 handheld console (MIPS32r2 architecture).

## Source Details

- **Upstream Repository:** [nodejs/node](https://github.com/nodejs/node)
- **Target Version:** `v14.21.3`

## Build Instructions

1. Ensure you have your top-level `.env` file configured
2. Build the target binary using Docker Compose

```bash
docker compose run --rm sf3000-node-builder
```

### Output

Upon a successful build, the compiled and stripped binary will be located in your root project directory:

```bash
./project/node-mips-dist/node
```

## Compilation Features & Configuration

- **Embedded Python Build Support:** Automatically builds and uses Python 3.10 inside the container, satisfying Node 14's strict build-system requirements.
- **V8 Engine Tuning:** Configured for `mipsel` using `-march=mips32r2`, Hard Float ABI (`fp32`), and OpenSSL without assembly optimizations (`--openssl-no-asm`).
- **Optimized Footprint:** Built with `small-icu` support and stripped of debugging symbols.

## Testing on Device

A shell script (`node-test.sh`) is provided to verify the compiled `node` executable on the physical SF3000 handheld.

### Running the Test Suite

1. Copy the `node-mips-dist` directory to your SD card (e.g., `/mnt/sdcard/node-mips/`).
2. Run the test script on FrogShell:

### What the Test Suite Verifies

The script runs a small check covering:

- **Binary Initialization:** Executes `node -v` to verify basic startup.
- **Core Engine:** Basic arithmetic, JSON parsing, and array processing.
- **CommonJS Modules:** Local file imports via `require()` and `module.exports`.
- **System Modules:** Native bindings for the core `os` module.
- **Filesystem Verification:** Synchronous file write and read operations using the `fs` module on SD card storage.

Test results are output to the terminal and saved to `/mnt/sdcard/node_test.log` for troubleshooting.
