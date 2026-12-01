# Profiles

## AutoFDO

- File: `kernel.afdo`
- Collected: 2026-11-17 on `linux-profiler 7.3.5-1` (EEVDF, ThinLTO) with `kernel-autofdo-profile`, 20 min
- SHA-256: `4805f9be2768388f608ffc6a0bb8d1523382433d644c1f626d3565c0c94e082a`

## Propeller

- Files: `propeller_cc_profile.txt`, `propeller_ld_profile.txt`
- Collected: 2026-12-01 on `linux-profiler 7.3.7-1` (CachyOS 7.3.7-2 source, EEVDF, ThinLTO, the `kernel.afdo` above) with `propeller`, 30 min, path cloning on
- Profiled build ID: `b9c9dafa99679422a614ee0d607c986ee23b891f`
- SHA-256 cc: `3bec9dd0bc5fdcc0b67b76dd976bde20acacb971adf8fb8df411da87fecbd727`
- SHA-256 ld: `cb8a71e93a2fd9247c538b947e6c37f2e12d1be1f9ba52be942d5641d2099168`

Update this file when you replace a profile, then rebuild with `--build`. A new
`kernel.afdo` needs a new Propeller profile.
