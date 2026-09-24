# OpenJDK 8 (Zero VM)

This directory contains the Docker-based setup to cross-compile [OpenJDK 8](https://github.com/openjdk/jdk8u) with the **Zero Assembly Interpreter** for the Data Frog SF3000 handheld console (MIPS32r2 architecture).

## Source Details

- **Upstream Repository:** [openjdk/jdk8u](https://github.com/openjdk/jdk8u)
- **Target Tag:** [`jdk8u504-b01`](https://github.com/openjdk/jdk8u/releases/tag/jdk8u504-b01)
- **JVM Variant:** `zero` (uses `libffi` for C++ bytecode interpretation instead of a JIT compiler)

## Build Instructions

1. Ensure you have your top-level `.env` file configured
2. Build the target JDK/JRE image using Docker Compose

```bash
docker compose run --rm sf3000-openjdk-builder
```

### Output

Upon a successful build, the compiled JDK/JRE image with bundled `libffi` binaries will be located in your root project directory:

```bash
./project/openjdk-mips-dist/
├── bin/            # javac, javap, jar, etc.
└── jre/
    ├── bin/        # java binary
    └── lib/mips/   # Native libraries, libjvm.so, and bundled libffi.so.8
```

## Compilation Features & Configuration

- **Zero VM Variant:** Built with `--with-jvm-variants=zero` to enable pure bytecode interpretation via `libffi` (v3.4.4) on unsupported architecture targets like MIPS
- **Headless Build:** Patched build configurations to eliminate dependencies on X11, CUPS, Fontconfig, and AWT graphic subsystems for a minimal footprint
- **Automated Bootstrap:** Uses Temurin OpenJDK 8 as a x86_64 host bootstrap JDK during cross-compilation

## Testing on Device

A shell script (`openjdk-test.sh`) is provided to verify the compiled Java runtime and compiler directly on the SF3000 handheld

### Running the Test Suite

1. Copy the `openjdk-mips-dist` directory to your SD card (e.g., `/mnt/sdcard/openjdk-mips/`)
2. Run the test script on FrogShell

### What the Test Suite Verifies

The script runs an end-to-end operational check covering:

- **Critical Files:** Verifies existence of `java`, `javac`, and `libjvm.so`
- **Version output:** Executes `java -version` to ensure the VM initializes
- **Compilation & Execution:** Dynamically writes, compiles (`javac`), and runs (`java`) a test Java program to print runtime properties (`os.arch`, `java.vm.name`)

Test results are output to the terminal and saved to `/mnt/sdcard/java_test.log`
