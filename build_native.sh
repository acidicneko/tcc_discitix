#!/bin/bash
# build-tcc-discitix.sh
# Builds a native TCC binary for Discitix OS
# Run from inside the tinycc source directory

set -e

SYSLIB=/home/me/Code/discitix_x86_64/userland/source/usr/lib
SYSINCLUDE=/home/me/Code/discitix_x86_64/userland/source/usr/include
ROOTFS=/home/me/Code/discitix_x86_64/userland/source
TCC=./x86_64-tcc

echo "==> Checking cross-compiler..."
if [ ! -f "$TCC" ]; then
    echo "ERROR: $TCC not found. Build x86_64-tcc first with 'make'."
    exit 1
fi

# ---- Step 1: CRT stubs ----
echo "==> Building CRT stubs..."
printf 'void _init(void){}\nvoid _fini(void){}' > /tmp/crti.c
printf '' > /tmp/crtn.c
$TCC -nostdinc -c /tmp/crti.c -o $SYSLIB/crti.o
$TCC -nostdinc -c /tmp/crtn.c -o $SYSLIB/crtn.o
cp $SYSLIB/crt0.o $SYSLIB/crt1.o
echo "    crt0.o crt1.o crti.o crtn.o -> $SYSLIB"

# ---- Step 2: libtcc1.a ----
echo "==> Building libtcc1.a..."
$TCC \
    -nostdinc \
    -Iinclude/ \
    -isystem $SYSINCLUDE \
    -DTCC_TARGET_X86_64 \
    -DTARGETOS_Discitix \
    -c lib/libtcc1.c \
    -o /tmp/libtcc1.o

$TCC \
    -nostdinc \
    -Iinclude/ \
    -isystem $SYSINCLUDE \
    -DTCC_TARGET_X86_64 \
    -c lib/va_list.c \
    -o /tmp/va_list.o

ar rcs $SYSLIB/libtcc1.a /tmp/libtcc1.o /tmp/va_list.o
echo "    libtcc1.a -> $SYSLIB"

# ---- Step 3: OS stubs ----
echo "==> Building Discitix OS stubs..."
cat > /tmp/discitix_stubs.c << 'EOF'
#include <string.h>
#include <stdlib.h>

/* realpath — used by TCC for include path resolution */
char *realpath(const char *path, char *resolved) {
    char *out = resolved ? resolved : malloc(4096);
    if (out) strncpy(out, path, 4096);
    return out;
}

/* execvp — TCC uses this to invoke sub-processes */
int execvp(const char *file, char *const argv[]) {
    (void)file; (void)argv;
    return -1;
}

/* gettimeofday — only used for -bench timing */
int gettimeofday(void *tv, void *tz) {
    (void)tv; (void)tz;
    return 0;
}
EOF

$TCC \
    -nostdinc \
    -Iinclude/ \
    -isystem $SYSINCLUDE \
    -c /tmp/discitix_stubs.c \
    -o /tmp/discitix_stubs.o

# ---- Step 4: Build native TCC ----
echo "==> Building tcc-discitix..."
$TCC \
    -DONE_SOURCE=1 \
    -nostdinc \
    -Iinclude/ \
    -isystem $SYSINCLUDE \
    -B $SYSLIB \
    -L $SYSLIB \
    -static \
    -o tcc-discitix \
    tcc.c \
    /tmp/discitix_stubs.o \
    -lc -lm

echo "==> Verifying binary..."
file tcc-discitix
ls -lh tcc-discitix

# ---- Step 5: Install to rootfs ----
# echo "==> Installing to rootfs..."
# mkdir -p $ROOTFS/usr/lib/tcc/include
# cp tcc-discitix $ROOTFS/tcc
# cp $SYSLIB/libtcc1.a $ROOTFS/usr/lib/tcc/
# cp include/* $ROOTFS/usr/lib/tcc/include/
# echo "    tcc      -> $ROOTFS/tcc"
# echo "    libtcc1  -> $ROOTFS/usr/lib/tcc/"
# echo "    headers  -> $ROOTFS/usr/lib/tcc/include/"
#
# echo ""
# echo "Done. Copy $ROOTFS/tcc to /bin/tcc on Discitix."
