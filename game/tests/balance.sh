#!/bin/sh
# Runs the balance simulation in parallel. Add a word to run one part:
# classic, goals (Party), track (Party: is one tactic too strong?) or targets (new goal targets).
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-../godot/godot}"
T=$(mktemp -d); export G T
for s in life fantasy space; do for q in "1 1600" "2 800" "4 400" "8 200"; do
  for k in classic goals track targets; do
    [ "$k" = targets ] && [ "${1:-}" != targets ] && continue
    case "$k" in "${1:-$k}") echo "$k $s $q";; esac
  done
done; done | xargs -P 12 -I{} sh -c 'n=$(echo "{}" | tr -d " "); timeout 100 $G --headless --path . -s tests/sim.gd -- {} >"$T/$n" 2>&1'
for f in "$T"/*; do grep -v "^Godot\|^$" "$f" | head -12; done; rm -r "$T"
