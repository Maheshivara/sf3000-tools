#!/usr/bin/env bash

set -e

OPENJDK_VERSION="${OPENJDK_VERSION:-8u504-b01}"
OPENJDK_TAG="${OPENJDK_TAG:-jdk8u504-b01}"

SRC_ARCHIVE="/var/cache/openjdk-${OPENJDK_VERSION}.tar.gz"
BUILD_ROOT="${BUILD_DIR:-/tmp/openjdk-build}"
SRC_DIR="${BUILD_ROOT}/jdk8u-${OPENJDK_TAG}"

OUTPUT_DIR="${DIST_PREFIX:-/project/openjdk-mips-dist}"
BOOT_JDK="${BOOT_JDK:-/opt/boot-jdk}"

TOOLCHAIN="${TOOLCHAIN:-/opt/mipsel-buildroot-linux-gnu_sdk-buildroot/bin}"
SYSROOT="${SYSROOT:-/opt/mipsel-buildroot-linux-gnu_sdk-buildroot/mipsel-buildroot-linux-gnu/sysroot}"
CROSS_COMPILE="${CROSS_COMPILE:-${TOOLCHAIN}/mips-mti-linux-gnu-}"

TARGET_TRIPLE="${TARGET_TRIPLE:-mipsel-linux-gnu}"

LIBFFI_PREFIX="${LIBFFI_PREFIX:-/opt/mipsel-deps}"

JOBS="${JOBS:-$(nproc)}"

TARGET_CC="${CROSS_COMPILE}gcc"
TARGET_CXX="${CROSS_COMPILE}g++"
TARGET_AR="${CROSS_COMPILE}ar"
TARGET_AS="${CROSS_COMPILE}as"
TARGET_LD="${CROSS_COMPILE}ld"
TARGET_NM="${CROSS_COMPILE}nm"
TARGET_RANLIB="${CROSS_COMPILE}ranlib"
TARGET_STRIP="${CROSS_COMPILE}strip"
TARGET_OBJCOPY="${CROSS_COMPILE}objcopy"
TARGET_OBJDUMP="${CROSS_COMPILE}objdump"
TARGET_READELF="${CROSS_COMPILE}readelf"

TARGET_CFLAGS="-mips32r2 -mabi=32 -march=mips32r2 -mtune=mips32r2 -EL -fno-stack-protector"
TARGET_CXXFLAGS="${TARGET_CFLAGS}"
TARGET_LDFLAGS="-mips32r2 -mabi=32 -EL -fno-stack-protector -Wl,-rpath,\$ORIGIN"

export PATH="${TOOLCHAIN}:${BOOT_JDK}/bin:${PATH}"
export JAVA_HOME="${BOOT_JDK}"

export CC="${TARGET_CC}"
export CXX="${TARGET_CXX}"
export AR="${TARGET_AR}"
export AS="${TARGET_AS}"
export LD="${TARGET_LD}"
export NM="${TARGET_NM}"
export RANLIB="${TARGET_RANLIB}"
export STRIP="${TARGET_STRIP}"
export OBJCOPY="${TARGET_OBJCOPY}"
export OBJDUMP="${TARGET_OBJDUMP}"

export LIBFFI_CFLAGS="-I${LIBFFI_PREFIX}/include"
export LIBFFI_LIBS="-L${LIBFFI_PREFIX}/lib -lffi"

export PKG_CONFIG_PATH="${LIBFFI_PREFIX}/lib/pkgconfig:${LIBFFI_PREFIX}/share/pkgconfig${PKG_CONFIG_PATH:+:${PKG_CONFIG_PATH}}"

mkdir -p "${BUILD_ROOT}"
rm -rf "${SRC_DIR}"

tar -xzf "${SRC_ARCHIVE}" -C "${BUILD_ROOT}"

cd "${SRC_DIR}"

GENERATED_CONFIGURE="common/autoconf/generated-configure.sh"

# Make mipsel be one og the supported archs and ignore CUPS requirement
python3 - "${GENERATED_CONFIGURE}" <<'PY'
import sys
import re

path = sys.argv[1]

with open(path, "r") as f:
    text = f.read()


def patch_cpu_dispatch(text, variable):
    marker = f'case "${variable}" in'
    start = text.find(marker)

    if start < 0:
        raise SystemExit(f"Could not locate {marker}")

    end = text.find("\n  esac", start)

    if end < 0:
        raise SystemExit(
            f"Could not locate end of {variable} CPU dispatch block"
        )

    block = text[start:end]

    block = re.sub(
        r'\n  mips(?:\|mipsel)?\)\n'
        r'(?:.*\n)*?'
        r'    ;;\n',
        '\n',
        block
    )

    mapping = (
        '\n'
        '  mips|mipsel)\n'
        '    VAR_CPU=mips\n'
        '    VAR_CPU_ARCH=mips\n'
        '    VAR_CPU_BITS=32\n'
        '    VAR_CPU_ENDIAN=little\n'
        '    ;;\n'
    )

    default_marker = "\n    *)"
    pos = block.find(default_marker)

    if pos < 0:
        raise SystemExit(
            f"Could not locate default CPU case in {variable} dispatch block"
        )

    block = block[:pos] + mapping + block[pos:]

    return text[:start] + block + text[end:]


text = patch_cpu_dispatch(text, "build_cpu")
text = patch_cpu_dispatch(text, "host_cpu")

cups_error = 'as_fn_error $? "Could not find cups! $HELP_MSG " "$LINENO" 5'

if cups_error not in text:
    raise SystemExit("Could not locate CUPS configure error")

cups_warning = (
    'printf "%s\\n" '
    '"WARNING: Could not find CUPS; continuing without CUPS for headless Zero build." >&2'
)

text = text.replace(cups_error, cups_warning, 1)

fontconfig_marker = "# Check whether --with-fontconfig was given."

if fontconfig_marker not in text:
    raise SystemExit("Could not locate fontconfig configure block")

text = text.replace(
    fontconfig_marker,
    fontconfig_marker + '\nFONTCONFIG_NOT_NEEDED=yes',
    1
)

with open(path, "w") as f:
    f.write(text)
PY

RECT_HEADER="jdk/src/solaris/native/sun/awt/utility/rect.h"

# Remove requirement of x11 libs
python3 - "${RECT_HEADER}" <<'PY'
import sys

path = sys.argv[1]

with open(path, "r") as f:
    text = f.read()

old = """#ifndef MACOSX
#include <X11/Xlib.h>
typedef XRectangle RECT_T;
#else"""

new = """#if !defined(HEADLESS) && !defined(MACOSX)
#include <X11/Xlib.h>
typedef XRectangle RECT_T;
#else"""

if old in text:
    text = text.replace(old, new, 1)
else:
    old = """#if !defined(__mips__) && !defined(MACOSX)
#include <X11/Xlib.h>
typedef XRectangle RECT_T;
#else"""

    if old not in text:
        raise SystemExit("Could not locate X11 Xlib block in rect.h")

    text = text.replace(old, new, 1)

text = text.replace(
    "#endif /* !MACOSX */",
    "#endif /* !HEADLESS && !MACOSX */",
    1
)

text = text.replace(
    "#endif /* !__mips__ && !MACOSX */",
    "#endif /* !HEADLESS && !MACOSX */",
    1
)

with open(path, "w") as f:
    f.write(text)
PY

AWT_HEADER="jdk/src/solaris/native/sun/awt/awt.h"

python3 - "${AWT_HEADER}" <<'PY'
import sys

path = sys.argv[1]

with open(path, "r") as f:
    text = f.read()

mips_block = """#if !defined(__mips__) && !defined(HEADLESS) && !defined(MACOSX)
#include <X11/Intrinsic.h>
#endif /* !__mips__ && !HEADLESS && !MACOSX */"""

headless_block = """#if !defined(HEADLESS) && !defined(MACOSX)
#include <X11/Intrinsic.h>
#endif /* !HEADLESS && !MACOSX */"""

if mips_block in text:
    text = text.replace(mips_block, headless_block, 1)
elif headless_block not in text:
    raise SystemExit(
        "Could not locate X11 Intrinsic.h block in awt.h"
    )

with open(path, "w") as f:
    f.write(text)
PY

AWT_MAKEFILE="jdk/make/lib/Awt2dLibraries.gmk"

python3 - "${AWT_MAKEFILE}" <<'PY'
import sys
import re

path = sys.argv[1]

with open(path, "r") as f:
    text = f.read()

pattern = (
    r'(CFLAGS := \$\(CFLAGS_JDKLIB\) \$\(LIBAWT_CFLAGS\),)'
)

replacement = (
    r'CFLAGS := $(CFLAGS_JDKLIB) $(LIBAWT_CFLAGS) '
    r'-DHEADLESS=true,'
)

text, count = re.subn(
    pattern,
    replacement,
    text,
    count=1
)

if count != 1:
    raise SystemExit(
        "Could not locate BUILD_LIBAWT CFLAGS in Awt2dLibraries.gmk"
    )

unwanted = [
    "X11Color.c",
    "X11Renderer.c",
    "X11PMBlitLoops.c",
    "X11SurfaceData.c",
    "X11FontScaler_md.c",
    "X11TextRenderer_md.c",
    "GLXGraphicsConfig.c",
    "GLXSurfaceData.c",
    "OGLBlitLoops.c",
    "OGLBufImgOps.c",
    "OGLContext.c",
    "OGLFuncs.c",
    "OGLMaskBlit.c",
    "OGLMaskFill.c",
    "OGLPaints.c",
    "OGLRenderQueue.c",
    "OGLRenderer.c",
    "OGLTextRenderer.c",
    "OGLVertexCache.c",
    "CUPSfuncs.c",
    "fontpath.c",
    "awt_DrawingSurface.c",
]

for filename in unwanted:
    pattern = (
        rf'(?m)^[ \t]*{re.escape(filename)}'
        r'[ \t]*\\?[ \t]*\r?\n'
    )

    text, count = re.subn(pattern, "", text)

    if count == 0:
        raise SystemExit(
            f"Could not locate {filename} in {path}"
        )

text = text.replace(
    """$(CUPS_CFLAGS) \
        $(X_CFLAGS) \\""",
    """\
        \\"""
)

text = text.replace(
    """$(CUPS_CFLAGS) \
        $(FONTCONFIG_CFLAGS) \
        $(X_CFLAGS) \\"""
    ,
    """\
        \\"""
)

text = text.replace(
    """$(FONTCONFIG_CFLAGS) \
        $(X_CFLAGS) \\"""
    ,
    """\
        \\"""
)

with open(path, "w") as f:
    f.write(text)
PY

JAWT_SOURCE="jdk/src/solaris/native/sun/awt/jawt.c"

python3 - "${JAWT_SOURCE}" <<'PY'
import sys

path = sys.argv[1]

with open(path, "r") as f:
    text = f.read()

old = """#if defined(JAVASE_EMBEDDED) && defined(HEADLESS)
    /* there are no AWT libs available at all */
    return JNI_FALSE;
#else"""

new = """#if defined(HEADLESS)
    /* no native AWT drawing surface in headless Zero */
    return JNI_FALSE;
#else"""

if old not in text:
    raise SystemExit(
        "Could not locate existing JAWT headless guard in jawt.c"
    )

text = text.replace(old, new, 1)

with open(path, "w") as f:
    f.write(text)
PY

# Generate configuration
bash configure \
    --openjdk-target="${TARGET_TRIPLE}" \
    --with-boot-jdk="${BOOT_JDK}" \
    --with-jvm-variants=zero \
    --with-sysroot="${SYSROOT}" \
    --with-extra-cflags="${TARGET_CFLAGS}" \
    --with-extra-cxxflags="${TARGET_CXXFLAGS}" \
    --with-extra-ldflags="${TARGET_LDFLAGS}" \
    --with-zlib=system \
    --disable-headful

# Build
make images \
    JOBS="${JOBS}" \
    BUILD_HEADLESS_ONLY=true

IMAGE_DIR="$(find "${SRC_DIR}/build" -type d -name j2sdk-image -print -quit)"

rm -rf "${OUTPUT_DIR}"
mkdir -p "${OUTPUT_DIR}"

cp -a "${IMAGE_DIR}/." "${OUTPUT_DIR}/"

LIBFFI_RUNTIME="$(find "${LIBFFI_PREFIX}/lib" -maxdepth 1 -type f -name 'libffi.so.8*' -print -quit)"

test -n "${LIBFFI_RUNTIME}"
cp -a "${LIBFFI_PREFIX}/lib/libffi.so.8"* \
    "${OUTPUT_DIR}/jre/lib/mips/"

echo "Bundled libffi:"
ls -l "${OUTPUT_DIR}/jre/lib/mips/libffi.so.8"*

rm -rf \
    "${OUTPUT_DIR}/include" \
    "${OUTPUT_DIR}/man" \
    "${OUTPUT_DIR}/demo" \
    "${OUTPUT_DIR}/sample" \
    "${OUTPUT_DIR}/src.zip"

rm -f \
    "${OUTPUT_DIR}/COPYRIGHT" \
    "${OUTPUT_DIR}/LICENSE" \
    "${OUTPUT_DIR}/README" \
    "${OUTPUT_DIR}/README.txt" \
    "${OUTPUT_DIR}/THIRDPARTYLICENSEREADME-JAVAFX.txt" \
    "${OUTPUT_DIR}/THIRDPARTYLICENSEREADME.txt"

rm -rf \
    "${OUTPUT_DIR}/jre/lib/visualvm" \
    "${OUTPUT_DIR}/jre/lib/missioncontrol"

echo "Java compiler:"
echo "${OUTPUT_DIR}/bin/javac"
echo
echo "Java runtime:"
echo "${OUTPUT_DIR}/jre/bin/java"
