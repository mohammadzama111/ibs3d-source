#!/usr/bin/env bash
# Gate for the whole project: load it headless and fail on ANY script error.
#
# Two things this replaces. (1) `godot --check-only --script FILE | grep "Parse Error"` passed a file
# that printed "SCRIPT ERROR: Parse Error: Function "desaturated()" not found" - the grep looked for
# a different string and a broken build was pushed. (2) Checking one script at a time also cannot
# resolve autoloads: world.gd alone reports "Identifier not found: GameState" and that is not a bug.
# Loading the real project resolves autoloads and compiles every script that is actually used, so a
# clean run here means the game can build a world.
set -u
G="${G:-/workspace/tc/Godot_v4.8-stable_linux.x86_64}"
out="$(timeout 120 "$G" --headless --path . --quit-after 240 scenes/abstill.tscn -- gate 0 13 2>&1)"
if printf '%s' "$out" | grep -qE "SCRIPT ERROR|Parse Error"; then
  printf '%s\n' "$out" | grep -E "SCRIPT ERROR|Parse Error" | head -10
  echo "PARSE GATE FAILED"
  exit 1
fi
echo "PARSE GATE OK"
