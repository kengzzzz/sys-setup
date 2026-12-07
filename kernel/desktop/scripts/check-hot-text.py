#!/usr/bin/env python3
import argparse
import subprocess
from pathlib import Path

here = Path(__file__).resolve().parent

parser = argparse.ArgumentParser(
    description="Check the final kernel's hot text against the Propeller ld profile.")
parser.add_argument("--headers", help="headers package (default: the one in out/kernel)")
parser.add_argument("--ld-profile", default=here.parent / "profiles/propeller_ld_profile.txt")
args = parser.parse_args()

if args.headers is None:
    found = sorted((here.parent / "out/kernel").glob("*-headers-[0-9]*.pkg.tar.zst"))
    if len(found) != 1:
        parser.error(f"expected one headers package in out/kernel, found {len(found)}")
    args.headers = found[0]
listing = subprocess.run(["bsdtar", "-tf", str(args.headers)], check=True, text=True, capture_output=True).stdout
member = next(m for m in listing.splitlines() if m.endswith("/build/System.map"))
system_map = subprocess.run(["bsdtar", "-xOf", str(args.headers), member],
                            check=True, text=True, capture_output=True).stdout

addresses = {}
cold = 0
for line in system_map.splitlines():
    address, _, name = line.split()[:3]
    addresses.setdefault(name, []).append(int(address, 16))
    cold += name.endswith(".cold")
start, end = addresses["__hot_text_start"][0], addresses["__hot_text_end"][0]


def hot(name):
    inside = [a for a in addresses.get(name, ()) if start <= a < end]
    return min(inside) if inside else None


ld = [s for s in Path(args.ld_profile).read_text().split() if not s.startswith("#")]
placed = [(n, a) for n in ld if (a := hot(n)) is not None]
inversions = [(p, n) for (p, pa), (n, a) in zip(placed, placed[1:]) if a < pa]
print(f"hot text {(end - start) / 2**20:.2f} MiB, {len(placed)} of {len(ld)} ld profile symbols inside, "
      f"{cold} .cold symbols, {len(inversions)} order inversions")
for p, n in inversions[:10]:
    print(f"  {p} after {n}")
