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
# GDScript compile and runtime failures. The llvmpipe/ALSA noise lines (index_array_len,
# "Parameter \"iw\" is null", ERR_CANT_OPEN from ALSA) are the software renderer, not the game, and
# are filtered out - otherwise the gate cries wolf on every run and stops being read.
bad="$(printf '%s' "$out" | grep -E "SCRIPT ERROR|Parse Error|Invalid call|Invalid get index|null instance|out of bounds|Trying to assign" \
  | grep -vE "ALSA|iw\" is null|index_array_len|ERR_CANT_OPEN")"
if [ -n "$bad" ]; then
  printf '%s\n' "$bad" | head -10
  echo "PARSE GATE FAILED (compile or runtime)"
  exit 1
fi
echo "PARSE GATE OK"
