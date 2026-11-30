#!/usr/bin/env bash

DATA_SNAPPER_SETTINGS=(
    TIMELINE_CREATE=yes TIMELINE_CLEANUP=yes
    TIMELINE_LIMIT_HOURLY=12 TIMELINE_LIMIT_DAILY=7 TIMELINE_LIMIT_WEEKLY=2
    TIMELINE_LIMIT_MONTHLY=0 TIMELINE_LIMIT_QUARTERLY=0 TIMELINE_LIMIT_YEARLY=0
    NUMBER_CLEANUP=yes NUMBER_LIMIT=10 NUMBER_LIMIT_IMPORTANT=5
    SYNC_ACL=yes
)

# Prints the template with KEY=value arguments replacing or adding its settings.
render_snapper_config() {
    local template=$1 setting key line
    local -A values=()
    local -a keys=()
    shift
    for setting; do
        key=${setting%%=*}
        values[$key]=${setting#*=}
        keys+=("$key")
    done
    while IFS= read -r line; do
        key=${line%%=*}
        if [[ $line =~ ^[A-Z_]+= && -v values[$key] ]]; then
            printf '%s="%s"\n' "$key" "${values[$key]}"
            unset "values[$key]"
        else
            printf '%s\n' "$line"
        fi
    done <"$template"
    for key in "${keys[@]}"; do
        [[ ! -v values[$key] ]] || printf '%s="%s"\n' "$key" "${values[$key]}"
    done
}

add_snapper_config() {
    local name=$1 file=${2:-/etc/conf.d/snapper} configs
    configs=$(sed -n 's/^SNAPPER_CONFIGS="\(.*\)"$/\1/p' "$file")
    [[ " $configs " != *" $name "* ]] || return 0
    configs=${configs:+$configs }$name
    if grep -q '^SNAPPER_CONFIGS=' "$file"; then
        sed -i "s/^SNAPPER_CONFIGS=.*/SNAPPER_CONFIGS=\"$configs\"/" "$file"
    else
        printf 'SNAPPER_CONFIGS="%s"\n' "$configs" >>"$file"
    fi
}

# snapper create-config fails on a kept ~/Data, which already has .snapshots with its
# snapshots. So the config comes from the template, and prepare_data_layout creates
# .snapshots with the ACL that SYNC_ACL would set.
configure_data_snapshots() {
    local config=/etc/snapper/configs/data
    render_snapper_config /usr/share/snapper/config-templates/default \
        "SUBVOLUME=/home/$INSTALL_USER/Data" "ALLOW_USERS=$INSTALL_USER" "${DATA_SNAPPER_SETTINGS[@]}" \
        >"$config.new"
    mv "$config.new" "$config"
    add_snapper_config data
}

configure_btrfs_snapshots() {
    [[ $ROOT_FS == btrfs ]] || return 0
    section "Configuring Btrfs recovery"

    if [[ ! -f /etc/snapper/configs/root ]]; then
        # Snapper creates its own .snapshots subvolume. Replace that with the
        # separately mounted @snapshots so root restores keep the snapshot list.
        umount /.snapshots
        rmdir /.snapshots
        snapper --no-dbus -c root create-config /
        btrfs subvolume delete /.snapshots
        mkdir /.snapshots
        mount /.snapshots
    fi
    chmod 700 /.snapshots
    snapper --no-dbus -c root set-config \
        'TIMELINE_CREATE=no' 'TIMELINE_CLEANUP=no' \
        'NUMBER_CLEANUP=yes' 'NUMBER_LIMIT=20' 'NUMBER_LIMIT_IMPORTANT=10' \
        'EMPTY_PRE_POST_CLEANUP=yes'
    configure_data_snapshots

    systemctl enable limine-snapper-sync.service
}

create_initial_snapshot() {
    [[ $ROOT_FS == btrfs ]] || return 0
    section "Taking the initial system snapshot"
    # A plain chroot leaves the final resolv.conf symlink intact; arch-chroot
    # would temporarily bind-mount the live resolver again.
    mountpoint -q /mnt/proc || run mount -t proc proc /mnt/proc
    run chroot /mnt snapper --no-dbus -c root create \
        --description 'Fresh installation' --cleanup-algorithm number --userdata important=yes
    run umount /mnt/proc
}
