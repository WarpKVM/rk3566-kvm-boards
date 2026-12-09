#!/bin/bash
# Build a Debian 12 (bookworm) microSD image for the RK3566 KVM board.
#
#   ./image/build.sh [reva|revb]      (default: reva)
#
# No root needed: the host fetches and unpacks Debian, and the board finishes
# the install itself on its first boot (several minutes, then it reboots once).
# Run on an x86_64 Debian 12 or Ubuntu 22.04+ machine. The work tree goes to
# ./work (about 10 GB) and the image to ./out/rk3566-kvm-<rev>.img.
#
# Host packages:
#   apt install git make gcc gcc-aarch64-linux-gnu bc bison flex libssl-dev \
#     libgnutls28-dev uuid-dev python3 python3-dev python3-pyelftools python3-setuptools \
#     swig device-tree-compiler debootstrap fakeroot fdisk e2fsprogs kmod \
#     rsync curl
set -euo pipefail
export PATH=$PATH:/usr/sbin:/sbin

REV=${1:-reva}
case "$REV" in reva|revb) ;; *) echo "usage: $0 [reva|revb]"; exit 1;; esac

TOP=$(cd "$(dirname "$0")/.." && pwd)
BSP=$TOP/bsp
WORK=${WORK:-$TOP/work}
OUT=${OUT:-$TOP/out}
JOBS=${JOBS:-$(nproc)}
CROSS=aarch64-linux-gnu-
mkdir -p "$WORK" "$OUT"

KERNEL_REPO=https://github.com/rockchip-linux/kernel
KERNEL_REV=77168c8d5ab82399f65a80e9f807b50ba37cf483
UBOOT_REPO=https://github.com/u-boot/u-boot
UBOOT_REV=f919c3a889f0ec7d63a48b5d0ed064386b0980bd
AIC_REPO=https://github.com/radxa-pkg/aic8800
AIC_REV=516e3b087763d80c44f5e3b6d2dd63e0d925c91d
RKBIN_RAW=https://raw.githubusercontent.com/rockchip-linux/rkbin
TPL_REV=171b4c6da86d1449d6ae3c161fe65e29a5155400
TPL_PATH=bin/rk35/rk3566_ddr_1056MHz_v1.26.bin
BL31_REV=0fbbfa3a3dabd37c8d1524b330a3d3ab8b641694
BL31_PATH=bin/rk35/rk3568_bl31_v1.46.elf

PACKAGES=systemd-sysv,systemd-timesyncd,dbus,dbus-user-session,udev,kmod,openssh-server,ifupdown,isc-dhcp-client,iproute2,iputils-ping,ethtool,i2c-tools,v4l-utils,gpiod,python3-libgpiod,usbutils,sudo,ca-certificates,wpasupplicant,iw,rfkill,wireless-regdb,bluez,mtd-utils,gstreamer1.0-tools,gstreamer1.0-plugins-base,gstreamer1.0-plugins-good,alsa-utils,nano,less,memtester,evtest,libdrm-tests

DTB=rk3566-kvm-board-$REV.dtb
IMG=$OUT/rk3566-kvm-$REV.img
DISK_ID=524b3636          # "RK66"; root is PARTUUID=524b3636-01
ROOT_MB=2400              # root partition size; it starts at 16 MiB

log() { printf '\n=== %s\n' "$*"; }

# Fetch one commit of a repository, shallow, onto a clean tree.
fetch() {
    local repo=$1 rev=$2 dir=$3
    if [ ! -d "$dir/.git" ]; then
        git init -q "$dir"
        git -C "$dir" remote add origin "$repo"
    fi
    git -C "$dir" fetch -q --depth 1 origin "$rev"
    git -C "$dir" checkout -q -f FETCH_HEAD
    git -C "$dir" clean -qfdx
}

log "sources"
fetch "$KERNEL_REPO" "$KERNEL_REV" "$WORK/kernel"
fetch "$UBOOT_REPO" "$UBOOT_REV" "$WORK/u-boot"
fetch "$AIC_REPO" "$AIC_REV" "$WORK/aic8800"
mkdir -p "$WORK/rkbin"
curl -fsSL -o "$WORK/rkbin/tpl.bin" "$RKBIN_RAW/$TPL_REV/$TPL_PATH"
curl -fsSL -o "$WORK/rkbin/bl31.elf" "$RKBIN_RAW/$BL31_REV/$BL31_PATH"

log "kernel"
K=$WORK/kernel
git -C "$K" apply "$BSP/patches/0001-clk-rk808-match-rk817-clkout-child-ids.patch"
git -C "$K" apply "$BSP/patches/0003-rtl8365mb-rtl8363nb-ext-port-type3-init-demo.patch"
cp "$BSP"/dts/rk3566-kvm-board-*.dts "$BSP"/dts/rk3566-kvm-board-rk628h.dtsi "$K/arch/arm64/boot/dts/rockchip/"
printf 'dtb-y += rk3566-kvm-board-reva.dtb\ndtb-y += rk3566-kvm-board-revb.dtb\n' >> "$K/arch/arm64/boot/dts/rockchip/Makefile"
cp "$BSP/configs/kernel.config" "$K/.config"
make -C "$K" ARCH=arm64 CROSS_COMPILE=$CROSS olddefconfig
make -C "$K" ARCH=arm64 CROSS_COMPILE=$CROSS -j"$JOBS" Image modules \
    rockchip/rk3566-kvm-board-reva.dtb rockchip/rk3566-kvm-board-revb.dtb
KREL=$(make -C "$K" -s ARCH=arm64 CROSS_COMPILE=$CROSS kernelrelease)

log "aic8800 WiFi driver"
A=$WORK/aic8800
git -C "$A" apply "$BSP/patches/0005-aic8800-radxa-sdio-build-and-clock.patch"
AD=$A/src/SDIO/driver_fw/driver/aic8800
make -C "$K" M="$AD" ARCH=arm64 CROSS_COMPILE=$CROSS -j"$JOBS" modules

log "u-boot"
U=$WORK/u-boot
git -C "$U" apply "$BSP/patches/0004-u-boot-rock-3c-x1-nor-reads-no-gmac1.patch"
cp "$BSP/configs/u-boot.config" "$U/.config"
make -C "$U" CROSS_COMPILE=$CROSS olddefconfig
make -C "$U" CROSS_COMPILE=$CROSS -j"$JOBS" \
    ROCKCHIP_TPL="$WORK/rkbin/tpl.bin" BL31="$WORK/rkbin/bl31.elf"
cp "$U/u-boot-rockchip.bin" "$OUT/u-boot-rockchip-sd.bin"
cp "$U/u-boot-rockchip-spi.bin" "$OUT/u-boot-rockchip-spi.bin"

log "root filesystem, first stage (arm64 bookworm)"
RFS=$WORK/rootfs-$REV
FR=$WORK/fakeroot-$REV.state
rm -rf "$RFS" "$FR"
fakeroot -s "$FR" debootstrap --foreign --arch=arm64 --variant=minbase \
    --include="$PACKAGES" --components=main,non-free-firmware \
    bookworm "$RFS" http://deb.debian.org/debian

log "kernel, modules, firmware and board files"
LEDS=rtl8363-leds.service
[ "$REV" = reva ] || LEDS=
fakeroot -i "$FR" -s "$FR" /bin/bash -e <<EOF
mkdir -p "$RFS/boot/extlinux" "$RFS/etc/modules-load.d"
cp "$K/arch/arm64/boot/Image" "$RFS/boot/Image"
cp "$K/arch/arm64/boot/dts/rockchip/$DTB" "$RFS/boot/$DTB"
make -s -C "$K" ARCH=arm64 CROSS_COMPILE=$CROSS INSTALL_MOD_PATH="$RFS" INSTALL_MOD_STRIP=1 modules_install
rm -f "$RFS/lib/modules/$KREL/build" "$RFS/lib/modules/$KREL/source"
install -d "$RFS/lib/modules/$KREL/extra"
install -m 644 "$AD/aic8800_bsp/aic8800_bsp.ko" "$AD/aic8800_fdrv/aic8800_fdrv.ko" "$RFS/lib/modules/$KREL/extra/"
${CROSS}strip --strip-debug "$RFS/lib/modules/$KREL/extra/"*.ko
depmod -b "$RFS" -F "$K/System.map" "$KREL"
install -d "$RFS/lib/firmware/aic8800"
cp "$A"/src/SDIO/driver_fw/fw/aic8800D80/* "$A"/src/SDIO/driver_fw/fw/aic8800D80N/* "$RFS/lib/firmware/aic8800/"
printf 'aic8800_bsp\naic8800_fdrv\n' > "$RFS/etc/modules-load.d/aic8800.conf"
rsync -a --no-owner --no-group "$BSP/rootfs/" "$RFS/"
chown -R 0:0 "$RFS/etc/systemd" "$RFS/usr/local"
chmod 755 "$RFS/usr/local/sbin/"* "$RFS/usr/local/bin/"*
install -m 755 "$TOP/image/firstboot" "$RFS/usr/local/sbin/firstboot"
echo "$REV" > "$RFS/etc/kvm-board-rev"
echo "$LEDS" > "$RFS/etc/kvm-board-services"
cat > "$RFS/boot/extlinux/extlinux.conf" <<EXT
timeout 10
default linux

label linux
    menu label RK3566 KVM board $REV
    kernel /boot/Image
    fdt /boot/$DTB
    append root=PARTUUID=$DISK_ID-01 rootwait rw console=ttyS2,1500000n8 earlycon=uart8250,mmio32,0xfe660000 net.ifnames=0 init=/usr/local/sbin/firstboot
EXT
EOF

log "image"
PART=$WORK/root-$REV.ext4
rm -f "$PART" "$IMG"
fakeroot -i "$FR" mke2fs -q -t ext4 -L rootfs -d "$RFS" "$PART" "${ROOT_MB}M"
truncate -s $((16 + ROOT_MB))M "$IMG"
sfdisk -q "$IMG" <<EOF
label: dos
label-id: 0x$DISK_ID
unit: sectors
start=32768, type=83, bootable
EOF
dd if="$OUT/u-boot-rockchip-sd.bin" of="$IMG" bs=512 seek=64 conv=notrunc status=none
dd if="$PART" of="$IMG" bs=1M seek=16 conv=notrunc status=none
rm -f "$PART"

log "done"
ls -la "$IMG" "$OUT"/u-boot-rockchip-*.bin
echo "Write it with: sudo dd if=$IMG of=/dev/sdX bs=4M conv=fsync status=progress"
echo "The first boot finishes the Debian install (several minutes) and reboots once."
