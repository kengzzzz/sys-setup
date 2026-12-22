#!/usr/bin/env bash
set -euo pipefail

stage=${1:-}
case "$stage" in
    kernel|autofdo) ;;
    *) echo "Usage: $0 <kernel|autofdo>" >&2; exit 2 ;;
esac
[[ $# == 1 ]] || exit 2

expect() {
    local symbol=$1 expected=$2 actual
    actual=$(scripts/config --state "$symbol")
    if [[ $actual != "$expected" ]]; then
        printf 'Stage %s: CONFIG_%s expected %q, actual %q\n' "$stage" "$symbol" "$expected" "$actual" >&2
        exit 1
    fi
}

test -f .config
test -x scripts/config
export LLVM=1 LLVM_IAS=1

make olddefconfig
before=$(mktemp)
trap 'rm -f "$before"' EXIT
cp .config "$before"

# Keep AMDGPU: it selects DRM_DISPLAY_HDCP_HELPER needed by nvidia-drm.
disable=(
    X86_INTEL_LPSS X86_MCE_INTEL PERF_EVENTS_INTEL_UNCORE
    PERF_EVENTS_INTEL_CSTATE X86_SGX KVM_INTEL EFI_HANDOVER_PROTOCOL
    AGP VGA_SWITCHEROO DRM_AST DRM_GMA500 DRM_GUD DRM_I915
    DRM_MGAG200 DRM_NOUVEAU DRM_RADEON DRM_XE
    WARN_CONTEXT_ANALYSIS
)
if [[ $stage == kernel ]]; then
    disable+=(
        ATH5K ATH6KL ATH9K ATH9K_HTC ATH10K ATH11K AR5523 CARL9170 WCN36XX WIL6210
        MEDIA_ANALOG_TV_SUPPORT MEDIA_DIGITAL_TV_SUPPORT MEDIA_PCI_SUPPORT
        MEDIA_PLATFORM_SUPPORT MEDIA_RADIO_SUPPORT MEDIA_TEST_SUPPORT VIDEO_CAMERA_SENSOR
        ATM CAN DRM_ACCEL FIREWIRE FUSION IEEE802154 IIO INFINIBAND MEMSTICK MTD
        NET_DSA NFC PCMCIA SND_SOC STAGING
    )
    # SCSI drivers select the Broadcom and Chelsio vendor options.
    mapfile -t vendors < <(sed -nE 's/^CONFIG_((NET|WLAN)_VENDOR_[A-Z0-9_]+)=y$/\1/p' .config |
        grep -vxE 'NET_VENDOR_(BROADCOM|CHELSIO|REALTEK)|WLAN_VENDOR_ATH')
    ((${#vendors[@]} > 0)) || { echo "Stage $stage: found no network vendor options; review Kconfig." >&2; exit 1; }
    disable+=("${vendors[@]}")
fi
for symbol in "${disable[@]}" IOSF_MBI DEFAULT_HOSTNAME; do
    if [[ $(scripts/config --state "$symbol") == undef ]]; then
        echo "Stage $stage: CONFIG_$symbol expected present for modification, actual undef; review Kconfig." >&2
        exit 1
    fi
done
for symbol in "${disable[@]}"; do
    scripts/config --disable "$symbol"
done
scripts/config --module IOSF_MBI --set-str DEFAULT_HOSTNAME ""

make olddefconfig
for symbol in "${disable[@]}"; do
    [[ $(scripts/config --state "$symbol") == undef ]] || expect "$symbol" n
done
expect IOSF_MBI m
expect DEFAULT_HOSTNAME ''

keep=(DRM DRM_KMS_HELPER DRM_SIMPLEDRM DRM_TTM DRM_TTM_HELPER
      DRM_DISPLAY_HELPER DRM_DISPLAY_HDCP_HELPER
      KVM_AMD SND_HDA_INTEL SND_USB_AUDIO
      R8169 ATH12K BT_HCIBTUSB_QCOM USB_VIDEO_CLASS V4L2_LOOPBACK
      NVME_CORE USB_XHCI_HCD USB4 XFS_FS BTRFS_FS)
for symbol in "${keep[@]}"; do
    previous=$(scripts/config --file "$before" --state "$symbol")
    current=$(scripts/config --state "$symbol")
    if [[ $previous != y && $previous != m ]] || [[ $current != "$previous" ]]; then
        echo "Stage $stage: CONFIG_$symbol expected enabled and unchanged ($previous), actual $current." >&2
        exit 1
    fi
done

# Update these expectations together with the stage patches.
expect SCHED_BORE undef
expect SCHED_CLASS_EXT y
expect LTO_NONE n
expect AUTOFDO_CLANG y
expect PROPELLER_CLANG n
expect LTO_CLANG_FULL y
expect LTO_CLANG_THIN n
expect LTO_CLANG_THIN_DIST n
if [[ $stage != kernel ]]; then
    expect DEBUG_INFO y
    expect DEBUG_INFO_NONE n
fi

scripts/diffconfig "$before" .config
