#!/bin/sh
# Builds the Android version into builds/android. Needs Java, Android's build tools and the signing key in Godot's data folder.
# Keep scenic-route.keystore and scenic-route.pass: phones only accept an update signed with the same key.
cd "$(dirname "$0")/game" || exit 1
K="${XDG_DATA_HOME:-$HOME/.local/share}/godot/keystores"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$K/scenic-route.keystore" GODOT_ANDROID_KEYSTORE_RELEASE_USER=scenicroute
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(cat "$K/scenic-route.pass")"; export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
mkdir -p ../builds/android
exec ../godot/godot --headless --path . --export-release Android "$PWD/../builds/android/Tabletop-Town.apk"
