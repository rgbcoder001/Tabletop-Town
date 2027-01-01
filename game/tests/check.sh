#!/bin/sh
# Checks that every script parses. Prints the errors and fails if there are any.
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-../godot/godot}"; export G
found=$(find scripts games tests server_main.gd -name '*.gd' | xargs -P "$(nproc)" -I{} sh -c 'timeout 60 "$G" --headless --path . --check-only -s {} 2>&1 | grep -A1 "Parse Error\|Compile Error"' | grep -v "Failed to compile depended" | sort -u)
[ -z "$found" ] && echo "scripts: all good" && exit 0
echo "$found"; exit 1
