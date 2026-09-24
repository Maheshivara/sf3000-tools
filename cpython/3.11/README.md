# CPython 3.11

This directory contains the Docker-based setup to cross-compile [CPython 3.11](https://github.com/python/cpython) for the Data Frog SF3000 handheld console (MIPS32r2 architecture).

## Source Details

- **Upstream Repository:** [python/cpython](https://github.com/python/cpython)
- **Target Version:** `3.11.16`

## Build Instructions

1. Ensure you have your top-level `.env` file configured
2. Build the target CPython runtime and native dependencies using Docker Compose

```bash
docker compose run --rm sf3000-python-builder
```

### Output

Upon a successful build, the compiled Python environment, standard libraries, and shared object dependencies will be located in your root project directory:

```bash
./project/python-mips-dist/
├── bin/
│   └── python3.11
└── lib/
    ├── python3.11/          # Standard library and C-extensions (.so)
    └── lib*.so*             # Bundled native libraries (ffi, readline, ncurses, etc.)
```

## Compilation Features & Configuration

- **Bundled Dependency Toolchain:** Automatically builds target dependencies from source for `mipsel` prior to CPython compilation:
  - `libffi` 3.4.4 (Foreign Function Interface)
  - `zlib` 1.3.1 (Compression)
  - `bzip2` 1.0.8 (Compression)
  - `xz`/`lzma` 5.4.6 (Compression)
  - `ncurses` 6.4 (Terminal UI & wide-character support)
  - `readline` 8.2 (Command-line input/history engine)
- **Host Bootstrap:** Uses host CPython `3.11` (`--with-build-python`) during cross-compilation for build compatibility.

## Testing on Device

A shell script (`test_py.sh`) is provided to verify the compiled CPython runtime directly on the physical SF3000 handheld.

### Running the Test Suite

1. Copy the `python-mips-dist` directory to your SD card (e.g., `/mnt/sdcard/python-mips-3.11.16/`)
2. Run the test script on FrogShell

### What the Test Suite Verifies

The script executes an embedded Python test runner covering:

- **Runtime Initialization:** Verifies CPython startup and prints interpreter metadata.
- **C-Extension Loading:** Tests dynamic loading of native modules (`ctypes`, `readline`, `_curses`, `zlib`, `bz2`, `lzma`, `math`).
- **Readline Functionality:** Validates history operations without requiring interactive keypresses.

Test results are output to the terminal and saved to `/mnt/sdcard/python_test.log`.
