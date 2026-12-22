# Profiling

Collecting needs broadcast-linux running and the NVIDIA Container Toolkit. A run
records `scripts/run-autofdo-workload.sh` and your desktop use with perf, in 5-minute
cycles, for 10 to 60 minutes. It stops when the profile density reaches 100 and a
cycle adds under 2% new entries.

```sh
docker compose run --rm --build kernel-autofdo
# Install the packages from out/autofdo/ and boot linux-profiler.
docker compose run --rm --build kernel-autofdo-profile
```

The result replaces `profiles/kernel.afdo`. Add `-e AUTOFDO_SMOKE=1` for a short test
that keeps the old profile.

## Checks

After a kernel update, `scripts/check-hot-path.py 7.3.8-1..7.3.9-1` prints the share of
`kernel.afdo` samples in functions the update changed. Use the version in
`profiles/README.md` as the old tag to see the total drift. It fetches the tags into
`~/.cache/cachyos-linux`.

After the final build, `scripts/check-hot-text.py` prints the hot text size and the
number of `.cold` symbols. It fails if the profile was not applied.
