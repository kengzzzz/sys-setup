#!/usr/bin/env bash
set -euo pipefail
[[ $# == 0 ]] || { echo "Usage: $0" >&2; exit 2; }

expect() {
    local symbol=$1 expected=$2 actual
    actual=$(scripts/config --state "$symbol")
    if [[ $actual != "$expected" ]]; then
        printf 'CONFIG_%s expected %q, actual %q\n' "$symbol" "$expected" "$actual" >&2
        exit 1
    fi
}

test -f .config
test -x scripts/config

make olddefconfig
before=$(mktemp)
trap 'rm -f "$before"' EXIT
cp .config "$before"

disable=(
    PREEMPT HZ_250 LTO_NONE MODULE_COMPRESS_XZ SCHED_SMT SCHED_CLUSTER SCHED_MC
    BT CFG80211 WLAN SSB BCMA CORDIC USB_SUPPORT EXTCON RESET_RASPBERRYPI
    DRM FB BACKLIGHT_CLASS_DEVICE SYNC_FILE MEDIA_SUPPORT MEDIA_CEC_SUPPORT
    BCM2835_VCHIQ_MMAL SOUND MMC NEW_LEDS AUXDISPLAY ACCESSIBILITY VT_HW_CONSOLE_BINDING
    HID_SUPPORT INPUT_KEYBOARD INPUT_MOUSEDEV INPUT_JOYDEV INPUT_JOYSTICK
    INPUT_TOUCHSCREEN INPUT_MISC INPUT_FF_MEMLESS INPUT_MATRIXKMAP GAMEPORT
    REGULATOR_RASPBERRYPI_TOUCHSCREEN_V2 AX88796B_PHY MICROCHIP_PHY SMSC_PHY
    REALTEK_PHY_HWMON PCI_DYNAMIC_OF_NODES PINCTRL_BRCMSTB
    JFS_FS XFS_FS GFS2_FS OCFS2_FS BTRFS_FS NILFS2_FS F2FS_FS EXFAT_FS NTFS3_FS
    QUOTA NETWORK_FILESYSTEMS DNS_RESOLVER NET_ACT_CTINFO IOSCHED_BFQ
    ASYMMETRIC_KEY_TYPE CRYPTO_RSA CRYPTO_ECDH CRYPTO_CMAC CRYPTO_BLAKE2B CRYPTO_XXHASH
    BLK_DEV_RBD CEPH_LIB CRYPTO_KRB5 CRYPTO_KRB5ENC CRYPTO_CAMELLIA BCM_VC_SM_CMA
    IIO MTD W1 NFC CAN IEEE802154 ATM 6LOWPAN BATMAN_ADV NET_9P RFKILL ATA SCSI
    SERIO RC_CORE BLK_DEV_NBD MD STAGING
)
enable=(
    PREEMPT_LAZY HZ_100 LTO_CLANG_FULL MODULE_COMPRESS_ZSTD LOCALVERSION_AUTO
    TRIM_UNUSED_KSYMS STRIP_ASM_SYMS
)
for symbol in "${disable[@]}" "${enable[@]}" LOCALVERSION DEFAULT_HOSTNAME; do
    if [[ $(scripts/config --state "$symbol") == undef ]]; then
        echo "CONFIG_$symbol expected present for modification, actual undef; review Kconfig." >&2
        exit 1
    fi
done
for symbol in "${disable[@]}"; do
    scripts/config --disable "$symbol"
done
for symbol in "${enable[@]}"; do
    scripts/config --enable "$symbol"
done
scripts/config --set-str LOCALVERSION -lto --set-str DEFAULT_HOSTNAME ""

make olddefconfig
for symbol in "${disable[@]}"; do
    expect "$symbol" n
done
for symbol in "${enable[@]}"; do
    expect "$symbol" y
done
expect LOCALVERSION -lto
expect DEFAULT_HOSTNAME ''
expect HZ 100

# No initramfs: the boot path must stay built in.
builtin=(PCIE_BRCMSTB BLK_DEV_NVME EXT4_FS MFD_RP1 PINCTRL_RP1 MACB BROADCOM_PHY BCM2835_WDT)
keep=(VFAT_FS AUTOFS_FS OVERLAY_FS FUSE_FS BRIDGE VETH TUN IPV6 NF_TABLES
      NFT_COMPAT IP_SET XFRM_USER BRIDGE_NETFILTER BINFMT_MISC SENSORS_PWM_FAN
      SENSORS_RASPBERRYPI_HWMON SENSORS_RP1_ADC MQ_IOSCHED_DEADLINE)
for symbol in "${builtin[@]}"; do
    expect "$symbol" y
done
for symbol in "${keep[@]}"; do
    previous=$(scripts/config --file "$before" --state "$symbol")
    current=$(scripts/config --state "$symbol")
    if [[ $previous != y && $previous != m ]] || [[ $current != "$previous" ]]; then
        echo "CONFIG_$symbol expected enabled and unchanged ($previous), actual $current." >&2
        exit 1
    fi
done

scripts/diffconfig "$before" .config
