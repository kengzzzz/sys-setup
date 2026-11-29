# Recovery

Snapper takes a Btrfs snapshot before and after each package change. The "before"
snapshots appear in the Limine menu. A restore replaces `/` and its boot files and
keeps home, logs and caches.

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

If "UEFI OS" fails too, boot an Arch ISO in UEFI mode, check the disk names with `lsblk`
and run:

```sh
ls /sys/firmware/efi/efivars >/dev/null   # fails if the ISO did not boot in UEFI mode
mount -o subvol=@ /dev/nvme0n1p2 /mnt
mount /dev/nvme0n1p1 /mnt/boot
arch-chroot /mnt sh -c 'limine-install --no-efi-register && limine-entry'
efibootmgr
```

`limine-install --no-efi-register` redeploys the Limine files. `limine-entry` then adds
the firmware boot entry if it is missing and makes sure it is active and first.
`limine-update` never adds the entry.

## Failed installation

The failure menu retries the step. Running the installer again reuses what
`/root/sys-setup-state` holds. The log is `/tmp/sys-setup-arch-install.log`.

## Login screen

The greeter only takes a YubiKey PIN. If it fails, press Enter to retry, or press
Ctrl+Alt+F2 for a text login. Logs: `journalctl -b -t deskshell-greeter`.

## Locked out

If no YubiKey works, boot the ISO, mount the root subvolume at `/mnt` and add a key:

```sh
pacman -Sy pam-u2f
cred=$(pamu2fcfg -N -u keng -o pam://arch-pc -i pam://arch-pc | cut -d: -f2-)
sed -i "s|\$|:$cred|" /mnt/etc/Yubico/u2f_mappings
```

Or run `arch-chroot /mnt passwd keng`, uncomment the `pam_unix.so` auth line in
`/mnt/etc/pam.d/system-auth`, and log in on the text login.
