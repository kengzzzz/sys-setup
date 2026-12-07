# Profiles

## AutoFDO

- File: `kernel.afdo`
- Collected: 2026-12-07 on `linux-profiler 7.3.8-1` (EEVDF, ThinLTO) with `kernel-autofdo-profile`, 20 min
- SHA-256: `f2f6bd83892f208234d37648dc3ce85744d94db7e62dc6b83d83e80dbaf9054c`

## Propeller

- Files: `propeller_cc_profile.txt`, `propeller_ld_profile.txt`
- Collected: 2026-12-07 on `linux-profiler 7.3.8-1` (EEVDF, ThinLTO, the `kernel.afdo` above) with `propeller`, 30 min, path cloning on
- Profiled build ID: `bd83d5317c728de96fa02ba0cfd187afd8aa289a`
- SHA-256 cc: `92c38e5e23aac4950b9da4cd4579694fa150224251be055bef32cca9e4bf581e`
- SHA-256 ld: `7d2d8bd10a56f4f2d80eef8c558f982da0169ae9e15873a76db24589b59f462d`

Update this file when you replace a profile, then rebuild with `--build`. A new
`kernel.afdo` needs a new Propeller profile.
