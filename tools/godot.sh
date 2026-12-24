#!/usr/bin/env bash
# Headless Godot in this project: tools/godot.sh --import, tools/godot.sh -s res://tools/duel.gd -- rounds=5
# Ends by itself after LIMIT seconds (a script that does not load would wait forever).
cd "$(dirname "$0")/.." || exit 1
timeout -k 2 "${LIMIT:-60}" "${GODOT:-$HOME/Documents/games/Godot_v4.8-stable_mono_win64/Godot_v4.8-stable_mono_win64_console.exe}" --headless --path . "$@" 2>&1 | grep -vE "^(Godot Engine|\[ *[0-9]+% \]|\[ DONE \]| *$)"
