#!/usr/bin/env bash

MIN_ROOT_BYTES=$((32 * 1024 ** 3))
ESP_PARTTYPE=c12a7328-f81f-11d2-ba4b-00a0c93ec93b
KEPT_SUBVOLUMES=(@home @data @vm)
# @ goes last, so an existing @.pre-reinstall means the whole old system is set aside.
SYSTEM_SUBVOLUMES=(@log @cache @docker @containerd @snapshots @)
OLD_SYSTEM_SUFFIX=.pre-reinstall
# Written into @ when an install finishes, to tell it from a partial one.
FINISHED_MARKER=root/sys-setup-install/finished

partition_suffix() {
    local disk=$1

    if [[ $disk =~ [0-9]$ ]]; then
        printf 'p'
    fi
}

# TARGET_DISK is a by-id path because NVMe names can change between boots.
resolve_target_disk() {
    TARGET_DEVICE=$(readlink -f -- "$TARGET_DISK")
    derive_partitions
}

derive_partitions() {
    local suffix
    suffix=$(partition_suffix "$TARGET_DEVICE")
    EFI_PARTITION="${TARGET_DEVICE}${suffix}1"
    ROOT_PARTITION="${TARGET_DEVICE}${suffix}2"
}

stable_disk_path() {
    local device=$1
    local by_id=${2:-/dev/disk/by-id}
    local link

    for link in "$by_id"/*; do
        # Prefer model_serial links.
        case ${link##*/} in
            *-part[0-9]* | nvme-eui.* | nvme-nvme.* | wwn-* | *_[0-9]) continue ;;
        esac
        if [[ $(readlink -f -- "$link") == "$device" ]]; then
            printf '%s\n' "$link"
            return 0
        fi
    done
    printf '%s\n' "$device"
}

live_boot_disk() {
    local source
    source=$(findmnt -no SOURCE /run/archiso/bootmnt 2>/dev/null) || return 0
    # Walk up from a partition or Ventoy's device-mapper node to the disk.
    lsblk -snro NAME,TYPE "$(readlink -f -- "$source")" 2>/dev/null | awk '$2 == "disk" { print $1; exit }'
}

# Still detects the boot USB after copytoram unmounted it.
is_arch_install_medium() {
    [[ $(lsblk -dno FSTYPE "$1" 2>/dev/null) == iso9660 && $(lsblk -dno LABEL "$1" 2>/dev/null) == ARCH_* ]]
}

disk_candidates() {
    local boot name type
    boot=$(live_boot_disk)
    while read -r name type; do
        [[ $type == disk && $name != zram* && $name != "$boot" ]] || continue
        ! is_arch_install_medium "/dev/$name" || continue
        printf '/dev/%s\n' "$name"
    done < <(lsblk -dn -o NAME,TYPE)
}

disk_property() {
    lsblk -dn -o "$1" "$2" 2>/dev/null | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'
}

describe_disk() {
    local device=$1 model serial
    model=$(disk_property MODEL "$device")
    serial=$(disk_property SERIAL "$device")
    printf '%s  %s  %s%s' "$device" "$(disk_property SIZE "$device")" "${model:-unknown model}" \
        "${serial:+  (serial $serial)}"
}

show_disk_contents() {
    local device=$1 indent=${2:-       } contents line
    contents=$(lsblk -n -o NAME,FSTYPE,SIZE,LABEL,MOUNTPOINTS "$device" 2>/dev/null | tail -n +2)
    if [[ -n $contents ]]; then
        while IFS= read -r line; do
            printf '%s%s\n' "$indent" "$line"
        done <<<"$contents"
    else
        printf '%s(no partitions)\n' "$indent"
    fi
}

disk_in_use() {
    lsblk -nr -o MOUNTPOINTS "$1" | grep -q '[^[:space:]]'
}

target_disk_error() {
    local device type efi_bytes
    [[ -n ${TARGET_DISK:-} ]] || {
        echo "choose the disk to erase"
        return 0
    }
    device=$(readlink -f -- "$TARGET_DISK")
    [[ -b $device ]] || {
        echo "not found: $TARGET_DISK"
        return 0
    }
    type=$(lsblk -dn -o TYPE "$device")
    [[ $type == disk || $type == loop ]] || {
        echo "must be a whole disk, not a $type"
        return 0
    }
    if [[ ${device##*/} == "$(live_boot_disk)" ]] || is_arch_install_medium "$device"; then
        echo "this is the drive the installer booted from"
        return 0
    fi
    if [[ ${DRY_RUN:-0} != 1 ]] && disk_in_use "$device"; then
        echo "a partition on $device is mounted or used as swap"
        return 0
    fi
    efi_bytes=$(numfmt --from=iec "${EFI_SIZE^^}" 2>/dev/null) || return 0
    if (($(lsblk -bdno SIZE "$device") < efi_bytes + MIN_ROOT_BYTES)); then
        echo "too small for a ${EFI_SIZE} EFI partition plus a 32G root"
    fi
}

choose_target_disk() {
    local -a disks
    local i answer default='' current error
    mapfile -t disks < <(disk_candidates)
    ((${#disks[@]} > 0)) || die "no installable disks found"
    current=$(readlink -f -- "${TARGET_DISK:-/nonexistent}")

    section "Choose the disk to install Arch Linux on"
    for i in "${!disks[@]}"; do
        printf '\n  %d) %s\n' $((i + 1)) "$(describe_disk "${disks[i]}")"
        show_disk_contents "${disks[i]}"
        [[ ${disks[i]} != "$current" ]] || default=$((i + 1))
    done
    printf '\n'
    while true; do
        ask answer "Disk number${default:+ [$default]}:"
        answer=${answer:-$default}
        if [[ $answer =~ ^[0-9]+$ ]] && ((answer >= 1 && answer <= ${#disks[@]})); then
            TARGET_DISK=$(stable_disk_path "${disks[answer - 1]}")
            error=$(target_disk_error)
            if [[ -z $error ]]; then
                scan_kept_data
                choose_disk_mode
                return 0
            fi
            warn "$error"
        elif [[ -n $answer ]]; then
            warn "type a number from the list"
        fi
    done
}

# Partition 1 is the ESP and partition 2 Btrfs, as this installer lays them out.
installer_layout() {
    [[ $(lsblk -dno PARTTYPE "$1" 2>/dev/null) == "$ESP_PARTTYPE" \
        && $(lsblk -dno FSTYPE "$1" 2>/dev/null) == vfat \
        && $(lsblk -dno FSTYPE "$2" 2>/dev/null) == btrfs ]]
}

is_btrfs_subvolume() {
    [[ $(stat -c %i -- "$1" 2>/dev/null) == 256 ]]
}

# Prints the kept subvolumes under a mounted top level, if @home or @data is there.
kept_subvolumes() {
    local top=$1 name
    local -a found=()
    for name in "${KEPT_SUBVOLUMES[@]}"; do
        ! is_btrfs_subvolume "$top/$name" || found+=("$name")
    done
    [[ " ${found[*]} " == *" @home "* || " ${found[*]} " == *" @data "* ]] || return 0
    printf '%s\n' "${found[*]}"
}

# The plan screen redraws in subshells, so scan once per chosen disk and keep the result.
scan_kept_data() {
    local device suffix efi root top
    KEPT_DATA=
    KEPT_DATA_ERROR=
    OLD_SYSTEM_SET_ASIDE=0
    [[ -n ${TARGET_DISK:-} ]] || return 0
    device=$(readlink -f -- "$TARGET_DISK")
    suffix=$(partition_suffix "$device")
    efi=$device${suffix}1
    root=$device${suffix}2
    installer_layout "$efi" "$root" || return 0
    top=$(mktemp -d)
    if mount -t btrfs -o ro,subvolid=5 "$root" "$top" 2>/dev/null; then
        KEPT_DATA=$(kept_subvolumes "$top")
        if [[ -d $top/@$OLD_SYSTEM_SUFFIX && -e $top/@/$FINISHED_MARKER ]]; then
            OLD_SYSTEM_SET_ASIDE=1
        fi
        umount "$top" || warn "could not unmount $top"
    else
        KEPT_DATA_ERROR="cannot read the Btrfs partition $root to look for @home and @data"
    fi
    rmdir "$top" 2>/dev/null || true
}

disk_holds_data() {
    [[ -n ${KEPT_DATA:-} || -n ${KEPT_DATA_ERROR:-} ]]
}

choose_disk_mode() {
    local answer
    if [[ -z ${KEPT_DATA:-} ]]; then
        DISK_MODE=erase
        return 0
    fi
    section "This disk has an earlier installation with $KEPT_DATA"
    printf '  Enter  keep @home, @data and @vm and replace only the system\n'
    printf '  ERASE  erase the whole disk, including all of them\n\n'
    while true; do
        ask answer "Press Enter to keep them, or type ERASE:"
        case $answer in
            '')
                DISK_MODE=keep
                return 0
                ;;
            ERASE)
                DISK_MODE=erase
                return 0
                ;;
            *) warn "type ERASE in capitals to erase the disk" ;;
        esac
    done
}

release_target_mounts() {
    local source parent
    mountpoint -q /mnt || return 0
    # Left over from a failed attempt of this step.
    source=$(findmnt -no SOURCE /mnt)
    source=${source%%\[*}
    parent=$(lsblk -no PKNAME "$source" 2>/dev/null | head -n1)
    [[ /dev/$parent == "$TARGET_DEVICE" ]] || die "/mnt holds another filesystem ($source); unmount it first"
    umount -R /mnt
}

prepare_target_disk() {
    local error
    resolve_target_disk
    release_target_mounts
    error=$(target_disk_error)
    [[ -z $error ]] || die "$TARGET_DISK: $error"
    if [[ $DISK_MODE == keep ]]; then
        set_aside_old_system
    else
        partition_disk
    fi
    format_partitions
    mount_target
}

set_aside_old_system() {
    local kept
    section "Setting the old system aside on $ROOT_PARTITION"
    installer_layout "$EFI_PARTITION" "$ROOT_PARTITION" \
        || die "$TARGET_DEVICE has no ESP and Btrfs partition to keep; nothing was changed"
    run mount -t btrfs -o subvolid=5 "$ROOT_PARTITION" /mnt
    kept=$(kept_subvolumes /mnt)
    if [[ -z $kept ]]; then
        run umount /mnt
        die "found no @home or @data on $ROOT_PARTITION; nothing was changed"
    fi
    log "keeping $kept"
    set_aside_system_subvolumes /mnt
    run umount /mnt
}

# Renames the old system subvolumes, so a failed install can be undone. If @ is already
# set aside, an earlier attempt left the current ones half done, unless that attempt
# finished. Then the set-aside copy is older still and the current system replaces it.
set_aside_system_subvolumes() {
    local top=$1 name old
    if [[ -d $top/@$OLD_SYSTEM_SUFFIX ]]; then
        if [[ ! -e $top/@/$FINISHED_MARKER ]]; then
            for name in "${SYSTEM_SUBVOLUMES[@]}"; do
                [[ ! -d $top/$name ]] || run btrfs subvolume delete -R "$top/$name"
            done
            return 0
        fi
        for name in "${SYSTEM_SUBVOLUMES[@]}"; do
            old=$top/$name$OLD_SYSTEM_SUFFIX
            [[ ! -d $old ]] || run btrfs subvolume delete -R "$old"
        done
    fi
    for name in "${SYSTEM_SUBVOLUMES[@]}"; do
        old=$top/$name$OLD_SYSTEM_SUFFIX
        [[ -d $top/$name ]] || continue
        [[ ! -e $old ]] || die "$old is in the way of setting $name aside"
        run mv -T "$top/$name" "$old"
    done
}

partition_disk() {
    section "Partitioning $TARGET_DEVICE"
    run wipefs -a "$TARGET_DEVICE"
    run sgdisk --zap-all "$TARGET_DEVICE"
    run sgdisk -n "1:0:+${EFI_SIZE}" -t 1:ef00 -c 1:"EFI System Partition" "$TARGET_DEVICE"
    run sgdisk -n 2:0:0 -t 2:8304 -c 2:"Linux Root" "$TARGET_DEVICE"
    run partprobe "$TARGET_DEVICE"
    run udevadm settle
}

format_partitions() {
    section "Formatting partitions"
    local id
    local -a efi_options=(-F 32)
    if [[ $DISK_MODE == keep ]]; then
        # The same volume ID keeps the /boot line in the old fstab valid for a rollback.
        id=$(blkid -s UUID -o value "$EFI_PARTITION" 2>/dev/null || true)
        [[ ! $id =~ ^[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}$ ]] || efi_options+=(-i "${id/-/}")
    fi
    retry mkfs.fat "${efi_options[@]}" "$EFI_PARTITION"
    if [[ $DISK_MODE == keep ]]; then
        :
    elif [[ $ROOT_FS == btrfs ]]; then
        retry mkfs.btrfs -f "$ROOT_PARTITION"
    else
        retry mkfs.xfs -f -m crc=1,reflink=1,rmapbt=1 "$ROOT_PARTITION"
    fi
    # Refresh filesystem metadata after replacing a previous filesystem.
    run udevadm trigger --action=change "$EFI_PARTITION" "$ROOT_PARTITION"
    run udevadm settle
}

mount_target() {
    section "Mounting target"
    if [[ $ROOT_FS == btrfs ]]; then
        local options=noatime,compress=zstd:3,discard=async
        local subvolume
        run mount -t btrfs -o "$options,subvolid=5" "$ROOT_PARTITION" /mnt
        for subvolume in @ @home @log @cache @docker @containerd @snapshots @data @vm; do
            [[ -d /mnt/$subvolume ]] || run btrfs subvolume create "/mnt/$subvolume"
        done
        run umount /mnt
        run mount -t btrfs -o "$options,subvol=@" "$ROOT_PARTITION" /mnt
        run mount --mkdir -t btrfs -o "$options,subvol=@home" "$ROOT_PARTITION" /mnt/home
        run mount --mkdir -t btrfs -o "$options,subvol=@log" "$ROOT_PARTITION" /mnt/var/log
        run mount --mkdir -t btrfs -o "$options,subvol=@cache" "$ROOT_PARTITION" /mnt/var/cache
        run mount --mkdir -t btrfs -o "$options,subvol=@docker" "$ROOT_PARTITION" /mnt/var/lib/docker
        run mount --mkdir -t btrfs -o "$options,subvol=@containerd" "$ROOT_PARTITION" /mnt/var/lib/containerd
        run mount --mkdir -t btrfs -o "$options,subvol=@snapshots" "$ROOT_PARTITION" /mnt/.snapshots
        chmod 700 /mnt/.snapshots
    else
        run mount -t xfs -o noatime "$ROOT_PARTITION" /mnt
    fi
    run mount --mkdir -t vfat -o defaults,noatime,umask=0077 "$EFI_PARTITION" /mnt/boot
    mkdir -p /mnt/etc /mnt/var/cache/pacman/pkg /mnt/var/log
    printf 'KEYMAP=%s\n' "$KEYMAP" >/mnt/etc/vconsole.conf
}

mark_install_finished() {
    : >"/mnt/$FINISHED_MARKER"
    [[ $DISK_MODE == keep ]] || return 0
    section "The old system is set aside"
    printf 'Its subvolumes are kept as *%s, so you can still copy files from them,\n' "$OLD_SYSTEM_SUFFIX"
    printf 'such as VM definitions in /etc/libvirt and /var/lib/libvirt. Delete them on the\n'
    printf 'new system when you no longer need them:\n\n'
    printf '  sudo mount -o subvolid=5 UUID=%s /mnt\n' "$(blkid -s UUID -o value "$ROOT_PARTITION")"
    printf '  sudo btrfs subvolume delete -R /mnt/*%s\n' "$OLD_SYSTEM_SUFFIX"
    printf '  sudo umount /mnt\n'
}

setup_mount_cleanup() {
    cleanup_mounts() {
        local status=$?
        remove_install_sudoers /mnt
        copy_install_log_to_target
        if mountpoint -q /mnt; then
            umount -R /mnt || true
        fi
        exit "$status"
    }

    trap cleanup_mounts EXIT
}

final_unmount() {
    section "Unmounting target"
    copy_install_log_to_target
    run umount -R /mnt
    trap - EXIT
}
