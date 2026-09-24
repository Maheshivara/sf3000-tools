# SF3000 Cross-Compiled Tools Blueprints

## Overview

This repository provides Docker-based blueprints (Dockerfiles and Docker Compose files) to cross-compile software tools for the Data Frog SF3000 handheld console (MIPS32r2 architecture).

> [!WARNING]
> Before distributing any compiled binaries or software packages, ensure you review the individual licenses of the tools being compiled to remain fully compliant (e.g., source code redistribution under GPL).

## Common Setup & Usage

- **Output Directory:** All builds export their compiled binaries to the `./project` directory defined in each `compose.yml`.
- **Environment Configuration:** All Docker Compose setups require a `.env` file in the root directory. Copy and adjust the [`.env.example`](./.env.example) template to get started:
- **Test Scripts:** The included test scripts were verified using FrogShell on [TreeFrogUI](https://github.com/tzubertowski/TreeFrogUI). If you are still using the stock UI, upgrading to TreeFrogUI is highly recommended.

> [!IMPORTANT]
> The SF3000 SD card uses the **FAT32** filesystem, which does not support symbolic links (symlinks). When copying compiled tools or dynamic libraries to the device, ensure you use the `-L` flag (e.g., `cp -rL`) to dereference and resolve symlinks into actual files.

## License

The Dockerfiles, Docker Compose configurations, and build scripts in this repository are licensed under the [MIT License](./LICENSE).

Software tools cross-compiled using these blueprints remain governed by their respective original open-source or proprietary licenses.
