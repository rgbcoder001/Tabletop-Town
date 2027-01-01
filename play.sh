#!/bin/sh
# Starts Tabletop Town.
cd "$(dirname "$0")" || exit 1
exec ./godot/godot --path game "$@"
