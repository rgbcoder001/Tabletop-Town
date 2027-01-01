#!/bin/sh
# Runs a room server for Tabletop Town, for a computer everybody can reach. Optional: a game can host by itself.
# Usage: ./server.sh [port]
cd "$(dirname "$0")" || exit 1
exec ./godot/godot --headless --path game -s server_main.gd -- "$@"
