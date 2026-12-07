#!/usr/bin/env python3
import argparse
import os
import re
import subprocess
from collections import defaultdict
from pathlib import Path

here = Path(__file__).resolve().parent
cache = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "cachyos-linux"

parser = argparse.ArgumentParser(
    description="Share of kernel.afdo samples in functions that a CachyOS/linux update changes.")
parser.add_argument("ranges", nargs="+", metavar="OLD..NEW", help="tags, e.g. 7.3.7-2..7.3.8-1")
parser.add_argument("--profile", default=here.parent / "profiles/kernel.afdo")
parser.add_argument("--repo", default=cache, type=Path)
parser.add_argument("--top", default=15, type=int)
args = parser.parse_args()


def tag(name):
    return name if name.startswith("cachyos-") else f"cachyos-{name}"


def git(*cmd, check=True, **kw):
    return subprocess.run(["git", "-C", str(args.repo), *cmd], check=check, text=True, **kw)


ranges = [tuple(tag(t) for t in r.split("..")) for r in args.ranges]
if not (args.repo / ".git").exists():
    subprocess.run(["git", "init", "-q", str(args.repo)], check=True)
    git("remote", "add", "origin", "https://github.com/CachyOS/linux.git")
    (args.repo / ".git/info/attributes").write_text("*.c diff=cpp\n*.h diff=cpp\n")
missing = [t for t in {t for r in ranges for t in r}
           if git("rev-parse", "-q", "--verify", f"refs/tags/{t}", capture_output=True, check=False).returncode]
if missing:
    git("fetch", "-q", "--depth=1", "--filter=blob:none", "origin",
        *[x for t in missing for x in ("tag", t)])

text = subprocess.run(["llvm-profdata", "merge", "--sample", "--text", str(args.profile), "-o", "-"],
                      check=True, text=True, capture_output=True).stdout
samples = defaultdict(int)
total = 0
stack = []
for line in text.splitlines():
    s = line.strip()
    if not s or s.startswith("!"):
        continue
    depth = len(line) - len(line.lstrip(" "))
    if depth == 0:
        stack = [s.rsplit(":", 2)[0].split(".")[0]]
        continue
    rest = s.split(": ", 1)[1] if ": " in s else ""
    first = rest.split()[0] if rest else ""
    del stack[depth:]
    if first.isdigit():
        samples[stack[depth - 1]] += int(first)
        total += int(first)
    else:
        stack.append(first.rsplit(":", 1)[0].split(".")[0])

header = re.compile(r"^@@ [^@]* @@ ?(.*)$")
call = re.compile(r"([A-Za-z_]\w*)\s*\(")
for old, new in ranges:
    diff = git("diff", "-U0", old, new, "--", "*.c", "*.h",
               ":!tools/", ":!samples/", ":!Documentation/", capture_output=True).stdout
    names = set()
    for line in diff.splitlines():
        m = header.match(line)
        if m and (ids := call.findall(m.group(1))):
            names.add(ids[0])
    hits = sorted(((samples[n], n) for n in names if samples.get(n)), reverse=True)
    share = sum(c for c, _ in hits)
    print(f"{old}..{new}: {100 * share / total:.2f}% of samples in {len(hits)} of {len(names)} changed functions")
    for count, name in hits[:args.top]:
        print(f"  {100 * count / total:6.3f}%  {name}")
