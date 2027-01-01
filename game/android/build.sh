#!/bin/sh
# Turns SecondScreen.java into second_screen.dex, which the app loads on Android. Needs Java 17 and Android's build tools.
cd "$(dirname "$0")" || exit 1
D="${XDG_DATA_HOME:-$HOME/.local/share}/godot"; A="${ANDROID_HOME:-$D/android-sdk}"
[ -n "$JAVA_HOME" ] || JAVA_HOME=$(dirname "$(dirname "$(find "$D/java-sdk-17" -name javac -path '*bin/javac' | head -1)")")
export JAVA_HOME PATH="$JAVA_HOME/bin:$PATH"; T=$(mktemp -d); J=$(ls -d "$A"/platforms/*/android.jar | tail -1)
"$JAVA_HOME/bin/javac" -nowarn -source 8 -target 8 -bootclasspath "$J" -d "$T" SecondScreen.java 2>&1 | grep -v '^Note\|^warning\|^[0-9]* warning'
"$(ls -d "$A"/build-tools/* | tail -1)/d8" --release --min-api 24 --lib "$J" --output "$T" $(find "$T" -name '*.class') && mv "$T/classes.dex" second_screen.dex
rm -r "$T"; ls -l second_screen.dex
