# Kernels

- [Desktop](desktop/README.md): the Ryzen and NVIDIA kernel, with profiling
- [Raspberry Pi](rpi/README.md): the lean headless Pi 5 kernel
- [Benchmarks](benchmark/README.md)
- [Old WSL2 kernel](deprecated/wsl2/README.md)

To build the desktop kernel, run `docker compose run --rm --build kernel-builder` in
`kernel/desktop`.
