#!/usr/bin/env bash

DATA_FOLDERS=(Documents Downloads Music Pictures Videos)

# Same options as genfstab's root line. nofail because root is locked, so emergency
# mode would give no shell.
render_data_fstab() {
    local fstab=$1 home=/home/$2 line source options folder
    local extra=nofail,x-systemd.before=local-fs.target
    line=$(awk '$2 == "/" && $3 == "btrfs" { print $1, $4; exit }' "$fstab")
    [[ -n $line ]] || die "no Btrfs root line in $fstab"
    read -r source options <<<"$line"
    options=$(sed -E 's/(^|,)subvol=[^,]*//; s/^,//' <<<"$options")
    printf '\n# User data\n'
    printf '%s %s btrfs %s,subvol=/@data,%s 0 0\n' "$source" "$home/Data" "$options" "$extra"
    printf '%s %s btrfs %s,subvol=/@vm,%s 0 0\n' "$source" "$home/Data/VMs" "$options" "$extra"
    for folder in "${DATA_FOLDERS[@]}"; do
        printf '%s %s none bind,nofail,x-systemd.requires-mounts-for=%s,x-systemd.before=local-fs.target 0 0\n' \
            "$home/Data/$folder" "$home/$folder" "$home/Data"
    done
}

# Creates only what is missing, so kept folders keep their owner and mode.
make_user_dirs() {
    local mode=$1 group dir
    shift
    group=$(id -gn "$INSTALL_USER")
    for dir; do
        [[ -d $dir ]] || install -d -m "$mode" -o "$INSTALL_USER" -g "$group" "$dir"
    done
}

# A subvolume this install created is still owned by root.
claim_new_subvolume() {
    local dir=$1 mode=$2
    [[ $(stat -c %u -- "$dir") == 0 ]] || return 0
    chown "$INSTALL_USER:$(id -gn "$INSTALL_USER")" "$dir"
    chmod "$mode" "$dir"
}

# getfacl prints a number for a uid without an account.
stale_acl_entries() {
    sed -nE 's/^(default:)?user:([0-9]+):.*/\1user:\2/p'
}

drop_stale_acl_entries() {
    local dir=$1 entry
    while IFS= read -r entry; do
        setfacl -x "$entry" "$dir"
    done < <(getfacl -c -- "$dir" 2>/dev/null | stale_acl_entries)
}

# The libvirt-qemu uid is dynamic. A kept folder can still name the old uid, which
# the new system may have given to another account.
set_vm_acls() {
    local home=$1 vm=$2 dir
    for dir in "$home" "$vm" "$vm/disks" "$vm/iso"; do
        drop_stale_acl_entries "$dir"
    done
    if ! id libvirt-qemu >/dev/null 2>&1; then
        warn "there is no libvirt-qemu user, so the VM folders get no ACLs"
        return 0
    fi
    setfacl -m u:libvirt-qemu:x "$home" "$vm"
    setfacl -m u:libvirt-qemu:rwx,d:u::rwx,d:u:libvirt-qemu:rwx,d:g::-,d:m::rwx,d:o::- "$vm/disks"
    setfacl -m u:libvirt-qemu:rx,d:u::rwx,d:u:libvirt-qemu:rx,d:g::-,d:m::rx,d:o::- "$vm/iso"
}

# Runs last in the chroot, so names resolve against the new system and no user step
# meets an immutable folder. Mountpoints are reached through the top level because
# chattr on a mounted path would change the mounted subvolume instead.
prepare_data_layout() {
    [[ $ROOT_FS == btrfs ]] || return 0
    section "Setting up @data and @vm"
    local top=${1:-/mnt} home data vm dir
    local -a mountpoints
    mountpoint -q "$top" || mount -o subvolid=5 "/dev/disk/by-partuuid/$ROOT_PARTUUID" "$top"
    home=$top/@home/$INSTALL_USER
    data=$top/@data
    vm=$top/@vm
    mountpoints=("$home/Data" "${DATA_FOLDERS[@]/#/$home/}" "$data/VMs")
    for dir in "${mountpoints[@]}"; do
        [[ ! -d $dir ]] || chattr -i "$dir"
    done

    claim_new_subvolume "$data" 755
    claim_new_subvolume "$vm" 700
    make_user_dirs 755 "${mountpoints[@]}" "${DATA_FOLDERS[@]/#/$data/}"
    if [[ ! -d $vm/disks ]]; then
        make_user_dirs 700 "$vm/disks"
        chattr +C "$vm/disks"
    fi
    make_user_dirs 700 "$vm/iso"
    [[ -d $data/.snapshots ]] || btrfs subvolume create "$data/.snapshots"
    chmod 750 "$data/.snapshots"
    setfacl -m "u:$INSTALL_USER:rx" "$data/.snapshots"
    set_vm_acls "$home" "$vm"

    for dir in "${mountpoints[@]}"; do
        [[ -z $(ls -A -- "$dir") ]] || warn "${dir#"$top"/} is not empty; the mount on it hides its files"
        chattr +i "$dir"
    done
    umount "$top"
}
