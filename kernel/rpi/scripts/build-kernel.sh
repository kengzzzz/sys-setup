#!/usr/bin/env bash
set -euo pipefail
exec </dev/null

config_only=no
if [[ $# == 1 && $1 == --config-only ]]; then
    config_only=yes
elif [[ $# != 0 ]]; then
    echo "Usage: $0 [--config-only]" >&2
    exit 2
fi

if (( EUID == 0 )); then
    test ! -e /build/linux || { echo 'Expected fresh /build scratch space' >&2; exit 1; }
    mkdir /build/linux
    cp -a /src/. /build/linux/
    chown -R builder:builder /build
    chown builder:builder /out
    exec su -s /bin/bash builder -c 'exec bash /scripts/build-kernel.sh "$@"' -- "$0" "$@"
fi

export ARCH=arm64 LLVM=1 KCFLAGS=-mcpu=cortex-a76
cd /build/linux
make bcm2712_defconfig
bash /scripts/configure-kernel.sh
cp .config /build/resolved.config
make olddefconfig
cmp .config /build/resolved.config
make prepare
cmp .config /build/resolved.config
release=$(make -s kernelrelease)
exec 9>/out/.publish.lock
flock -n 9 || { echo 'Another build is running' >&2; exit 1; }
cp /build/resolved.config /out/kernel.config
if [[ $config_only == yes ]]; then
    echo "PASS: $release configuration resolved and stable; /out/kernel.config"
    exit 0
fi
archive=/out/linux-rpi-$release.tar.gz
test ! -e "$archive" || { echo "Archive existing build before rebuilding: $archive" >&2; exit 1; }

make -j"$(nproc)" Image modules dtbs
cmp .config /build/resolved.config
grep -q -- '-mcpu=cortex-a76' init/.main.o.cmd || { echo 'KCFLAGS missing from compile commands' >&2; exit 1; }

stage=/build/stage
mkdir -p "$stage/boot/overlays"
make INSTALL_MOD_PATH="$stage" modules_install
rm "$stage/lib/modules/$release/build"
cp arch/arm64/boot/Image "$stage/boot/kernel_2712.img"
cp arch/arm64/boot/dts/broadcom/*.dtb "$stage/boot/"
cp arch/arm64/boot/dts/overlays/*.dtbo arch/arm64/boot/dts/overlays/README "$stage/boot/overlays/"
cp /build/resolved.config "$stage/boot/config-$release"

publication=$(mktemp /out/.linux-rpi.XXXXXX)
trap 'rm -f "$publication"' EXIT
tar -C "$stage" --owner=0 --group=0 --numeric-owner -czf "$publication" boot lib
chmod 0644 "$publication"
ln "$publication" "$archive"
echo "Archive: $archive"
