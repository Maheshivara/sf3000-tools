# QuickJS

This directory contains the Docker-based setup to cross-compile [QuickJS](https://github.com/bellard/quickjs) for the Data Frog SF3000 handheld console (MIPS32r2 architecture).

## Source Details

- **Upstream Repository:** [bellard/quickjs](https://github.com/bellard/quickjs)
- **Target Commit:** [`04be246001599f5995fa2f2d8c91a0f198d3f34c`](https://github.com/bellard/quickjs/tree/04be246001599f5995fa2f2d8c91a0f198d3f34c)

## Build Instructions

1. Ensure you have your top-level `.env` file configured.
2. Build the target binary using Docker Compose:

```bash
docker compose run --rm sf3000-quickjs-builder
```

### Output

Upon a successful build, the compiled and stripped binary will be located in your root project directory:

```bash
./project/quickjs-mips-dist/qjs
```

## Testing on Device

A shell script (`test-qjs.sh`) is provided to verify the compiled `qjs` executable on the physical SF3000 handheld.

### Running the Test Suite

1. Copy the `quickjs-mips-dist` directory to your SD card (e.g., `/mnt/sdcard/quickjs-mips/`)
2. Run the test script on the FrogShell

### What the Test Suite Verifies

The script runs a small check covering:

- **Core Engine:** Basic arithmetic, JSON parsing, and ES6 array operations
- **ES Modules:** Module imports, exports, and function calls
- **Standard Library (`std`):** File handling, loading, and stdio operations
- **OS Operations (`os`):** System-level bindings, working directory queries, and file descriptors
- **Filesystem Verification:** Real read/write tests using the `std` module on device storage

Test results are output to the terminal and saved to `/mnt/sdcard/quickjs_test.log` for troubleshooting.
