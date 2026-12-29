#!/usr/bin/env bash
# Render gate: a parse error in any script makes Godot draw nothing, and an empty frame looks
# exactly like a bad render. `--quit` does NOT parse the scripts (it lied about this today);
# `--check-only --script` does, in about a second, and names the exact line. So every render goes
# through this: check first, render only if the check is clean.
set -e
G=${GODOT:-/workspace/tc/Godot_v4.8-stable_linux.x86_64}
cd "$(dirname "$0")/.."
fail=0
for f in $(find scripts -name '*.gd'); do
  out=$("$G" --headless --path . --check-only --script "$f" 2>&1 | grep -E "Parse Error" || true)
  if [ -n "$out" ]; then echo "PARSE FAIL $f"; echo "$out"; fail=1; fi
done
if [ "$fail" = "1" ]; then echo "GATE: parse failed, not rendering"; exit 3; fi
echo "GATE: parse ok"
