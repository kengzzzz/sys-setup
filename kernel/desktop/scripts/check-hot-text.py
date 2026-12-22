#!/usr/bin/env python3
import argparse
import subprocess
import sys
from pathlib import Path

here = Path(__file__).resolve().parent

parser = argparse.ArgumentParser(
    description="Print the final kernel's hot text size and .cold symbol count.")
parser.add_argument("--headers", help="headers package (default: the one in out/kernel)")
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
    addresses[name] = int(address, 16)
    cold += name.endswith(".cold")
size = addresses["__hot_text_end"] - addresses["__hot_text_start"]
print(f"hot text {size / 2**20:.2f} MiB, {cold} .cold symbols")
if not size or not cold:
    sys.exit("The AutoFDO profile was not applied.")
