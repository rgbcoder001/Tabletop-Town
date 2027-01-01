#!/bin/sh
# Checks the Choose a game screen: alone, and with two copies whose room moves between games.
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-../godot/godot}"; T=$(mktemp -d)
timeout 80 "$G" --headless --path . -s tests/hub.gd >"$T/alone" 2>&1 &
timeout 80 "$G" --headless --path . -s tests/hub.gd -- host "$T" >"$T/host" 2>&1 &
timeout 80 "$G" --headless --path . -s tests/hub.gd -- join "$T" >"$T/join" 2>&1 &
wait
for k in alone host join; do echo "== $k"; grep -hE "FAILED|hub:|SCRIPT ERROR|  at: |WARN" "$T/$k" | head -14; grep -q "hub:" "$T/$k" || { echo "never finished; last:"; tail -3 "$T/$k"; }; done
rm -r "$T"
