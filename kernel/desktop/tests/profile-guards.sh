#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
test_root=$(mktemp -d)
trap 'rm -rf "$test_root"' EXIT
mkdir -p "$test_root/scratch" "$test_root/archive/usr/src/debug/linux-profiler"

reject() {
    local expected=$1
    if bash -c 'source "$1"; check_profile_kernel autofdo "$2" "$3"' -- \
        "$root/scripts/check-profile-kernel.sh" "$test_root/out" \
        "$test_root/scratch" > "$test_root/result" 2>&1; then
        echo "FAIL: accepted $expected" >&2
        exit 1
    fi
    grep -Fq "$expected" "$test_root/result" || { cat "$test_root/result"; exit 1; }
}

mkdir -p "$test_root/out/autofdo"
reject 'found 0'
touch "$test_root/out/autofdo/linux-profiler-dbg-1-1-x86_64.pkg.tar.zst" \
    "$test_root/out/autofdo/linux-profiler-dbg-2-1-x86_64.pkg.tar.zst"
reject 'found 2'
rm "$test_root/out/autofdo/"*.pkg.tar.zst

printf '\nLinux version deliberately-wrong (test)\n' > "$test_root/archive/usr/src/debug/linux-profiler/vmlinux"
tar --zstd -cf "$test_root/out/autofdo/linux-profiler-dbg-1-1-x86_64.pkg.tar.zst" \
    -C "$test_root/archive" usr/src/debug/linux-profiler/vmlinux
reject 'does not match booted'

# Match the release but deliberately use a different ELF build ID.
cp /bin/ls "$test_root/archive/usr/src/debug/linux-profiler/vmlinux"
printf '\nLinux version %s (test)\n' "$(uname -r)" >> "$test_root/archive/usr/src/debug/linux-profiler/vmlinux"
tar --zstd -cf "$test_root/out/autofdo/linux-profiler-dbg-1-1-x86_64.pkg.tar.zst" \
    -C "$test_root/archive" usr/src/debug/linux-profiler/vmlinux
reject 'build identity mismatch or unavailable'
printf 'PASS: the profiling stage rejects missing, ambiguous, wrong-release and wrong-build artifacts\n'
