# Profiles

## AutoFDO

- File: `kernel.afdo`
- Collected: 2026-12-07 on `linux-profiler 7.3.8-1` (EEVDF, ThinLTO) with `kernel-autofdo-profile`, 20 min
- SHA-256: `f2f6bd83892f208234d37648dc3ce85744d94db7e62dc6b83d83e80dbaf9054c`

## Propeller

- Files: `propeller_cc_profile.txt`, `propeller_ld_profile.txt`
- Collected: 2026-12-21 on `linux-profiler 7.3.10-1` (EEVDF, ThinLTO, the `kernel.afdo` above) with `propeller`, 25 min, path cloning on
- Profiled build ID: `0395b943c9e75358e02267af65300f1c577bf5ee`
- SHA-256 cc: `fe9912dcbd1aa2b97a6414ef3122bc46596aab3fbf0fb4a51938f0b57749de40`
- SHA-256 ld: `83f137d9e0db291a659f12b3a0d32eb576a4f242a35db9b6d8da6c38f8384156`

Update this file when you replace a profile, then rebuild with `--build`. A new
`kernel.afdo` needs a new Propeller profile.
