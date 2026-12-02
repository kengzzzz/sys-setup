# Raspberry Pi kernel

A lean full LTO kernel for my headless Pi 5. It cross-compiles on x86_64 with clang and targets
the Cortex-A76.

## Build

```sh
docker compose run --rm --build kernel-config   # config only
docker compose run --rm --build kernel-builder
```

The archive goes to `out/`. `.env` holds the version pins, and `scripts/configure-kernel.sh`
the config changes. To build on GitHub instead, run the `rpi kernel` workflow and download the
`linux-rpi` artifact.

## Install

Install each kernel under a new `os_prefix` so the current one stays as a fallback. Never
install over the running release, because its modules would be replaced.

```sh
release=7.3.7-lto-g94ea6b7cef16
prefix=custom-7.3.7
old=$(sed -n 's/^os_prefix=//p' /boot/firmware/config.txt)
mkdir ~/kernel && tar -xzf linux-rpi-$release.tar.gz -C ~/kernel
sudo cp -r ~/kernel/lib/modules/$release /lib/modules/
sudo cp -r ~/kernel/boot /boot/firmware/$prefix
sudo cp /boot/firmware/${old}cmdline.txt /boot/firmware/$prefix/
```

Then set `os_prefix=custom-7.3.7/` in `/boot/firmware/config.txt` and reboot. To roll back,
set the old prefix again.
