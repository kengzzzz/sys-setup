# Recovery

Snapper takes a Btrfs snapshot before and after each package change. The "before"
snapshots appear in the Limine menu. A restore replaces `/` and its boot files and
keeps `@home`, `@data`, `@vm`, logs and caches. Snapper also takes hourly snapshots of
`~/Data` (`snapper -c data list`).

## Snapshots

```sh
sudo snapper -c root list
sudo snapper -c root create --description 'Before manual changes' --cleanup-algorithm number
```

## Restore

1. In Limine, open Arch Linux, then Snapshots, and boot a working snapshot. It runs
   read-only, and changes are lost at reboot.
2. Run `sudo limine-snapper-restore` and pick the same snapshot.
3. Reboot.

The old root stays in the menu as a "backup" snapshot, so you can undo a restore.
Snapshots live on the same disk, so keep backups elsewhere.

## Limine does not start

A BIOS update wipes all firmware boot entries, including Limine's. It also resets BIOS
settings and clears the Secure Boot keys. The firmware should then boot the Limine
fallback copy (`\EFI\BOOT\BOOTX64.EFI` on the ESP), shown as "UEFI OS" in the firmware
boot menu (F12). Once Linux is up, `limine-entry.timer` adds the entry back, usually one
to two minutes after boot (check with `efibootmgr` or `journalctl -u limine-entry`). It
only touches firmware boot entries, never files on the ESP. To do it by hand:

```sh
sudo limine-entry
efibootmgr
```

If "UEFI OS" fails too, boot an Arch ISO in UEFI mode. NVMe names can change between
boots, so find the partitions with `lsblk -f`. On the install disk, partition 1 is the
vfat ESP and partition 2 is the btrfs root. Set them and run:

```sh
ls /sys/firmware/efi/efivars >/dev/null   # fails if the ISO did not boot in UEFI mode
lsblk -f
esp=/dev/nvme0n1p1    # the vfat partition from lsblk -f
root=/dev/nvme0n1p2   # the btrfs partition on the same disk
mount -o subvol=@ "$root" /mnt
mount "$esp" /mnt/boot
arch-chroot /mnt sh -c 'limine-install --no-efi-register && limine-entry'
efibootmgr
```

`limine-install --no-efi-register` redeploys the Limine files. `limine-entry` then adds
the firmware boot entry if it is missing and makes sure it is active and first.
`limine-update` never adds the entry.

## Reinstall and keep data

Run the installer on the same disk. When it finds `@home` or `@data`, it offers to keep
`@home`, `@data` and `@vm` and replace only the system. To erase the disk instead, you
have to type ERASE.

The installer renames the old system subvolumes to `*.pre-reinstall` and keeps them
after the install. If the install fails, run the installer again. It deletes the unfinished
system and keeps the old one. Once the new system works, copy what you still
need from the old one, such as VM definitions in `/etc/libvirt` and `/var/lib/libvirt`,
then delete it:

```sh
sudo mount -o subvolid=5 UUID=$(findmnt -no UUID /) /mnt
sudo btrfs subvolume delete -R /mnt/*.pre-reinstall
sudo umount /mnt
```

To go back to the old system instead, boot the ISO, find `$root` and `$esp` as above
and run:

```sh
mount -o subvolid=5 "$root" /mnt
cd /mnt
for name in @ @log @cache @docker @containerd @snapshots; do
    [ -e "$name.pre-reinstall" ] || continue
    [ ! -e "$name" ] || btrfs subvolume delete -R "$name"
    mv "$name.pre-reinstall" "$name"
done
cd / && umount /mnt
mount -o subvol=@ "$root" /mnt
mount "$esp" /mnt/boot
old=$(cat /mnt/etc/machine-id)
for id in $(ls /mnt/boot); do
    [ ${#id} = 32 ] && [ "$id" != "$old" ] || continue
    arch-chroot /mnt limine-entry-tool --remove-entry "$id"
    rm -rf "/mnt/boot/$id"
done
arch-chroot /mnt limine-update
```

The installer reformats the ESP. The loop removes the new system's boot entries, and
`limine-update` puts the old kernels back.

## Failed installation

The failure menu retries the step. Running the installer again reuses what
`/root/sys-setup-state` holds. The log is `/tmp/sys-setup-arch-install.log`.

## Login screen

After a boot the desktop starts locked, and the lock is the login screen. After a logout
the greeter is. Both only take a YubiKey PIN. If it fails, press Enter to retry, or press
Ctrl+Alt+F2 for a text login. Logs: `journalctl -b -t deskshell-session -t deskshell-lock
-t deskshell-greeter`.

To always start at the greeter, remove the first session and reboot:

```sh
sudo sed -i '/^\[initial_session\]/,$d' /etc/greetd/config.toml
```

## Locked out

If no YubiKey works, boot the ISO, mount the root subvolume at `/mnt` as above and add
a key:

```sh
pacman -Sy pam-u2f
cred=$(pamu2fcfg -N -u keng -o pam://arch-pc -i pam://arch-pc | cut -d: -f2-)
sed -i "s|\$|:$cred|" /mnt/etc/Yubico/u2f_mappings
```

Or run `arch-chroot /mnt passwd keng`, uncomment the `pam_unix.so` auth line in
`/mnt/etc/pam.d/system-auth`, and log in on the text login.
