#!/usr/bin/env python3
"""Strip every debug IBS_* environment read out of the project before an export.

Every debug knob in this project is an OS environment read:
    OS.get_environment("IBS_...")   -> ""     (the shipped default)
    OS.has_environment("IBS_...")   -> false
So a release build needs no runtime work: rewrite the two call forms to their
constant default and the branches collapse at parse time. This script does that
in place, so run it on a COPY of the project, never on the working tree.

    python3 tools/release_strip.py --root /path/to/export-copy
    python3 tools/release_strip.py --root . --check     # verify a stripped tree

--check exits 1 if any IBS_ environment read survives, which is the gate that
says "this export carries no debug switch".
"""
import argparse, pathlib, re, sys

PAT = re.compile(r'OS\.(get_environment|has_environment)\(\s*"IBS_[A-Z0-9_]+"\s*\)')
SUFFIXES = {".gd", ".tscn", ".tres", ".cfg"}

def files(root: pathlib.Path):
    for p in root.rglob("*"):
        if p.is_file() and p.suffix in SUFFIXES and ".git" not in p.parts:
            yield p

def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=".")
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    root = pathlib.Path(a.root).resolve()
    hits, changed = [], 0
    for f in files(root):
        try:
            src = f.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        found = PAT.findall(src)
        if not found:
            continue
        hits.append((f, len(found)))
        if a.check:
            continue
        out = PAT.sub(lambda m: 'false' if m.group(1) == "has_environment" else '""', src)
        f.write_text(out, encoding="utf-8")
        changed += 1
    total = sum(n for _, n in hits)
    if a.check:
        if total:
            print("RELEASE CHECK FAILED: %d IBS_ environment reads in %d files" % (total, len(hits)))
            for f, n in hits[:10]:
                print("  %d  %s" % (n, f))
            return 1
        print("RELEASE CHECK OK: no IBS_ environment reads")
        return 0
    print("RELEASE STRIP: %d reads removed from %d files" % (total, changed))
    return 0

if __name__ == "__main__":
    sys.exit(main())
