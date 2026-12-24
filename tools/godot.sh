#!/usr/bin/env bash
# Headless Godot in this project: tools/godot.sh --import, tools/godot.sh -s res://tools/duel.gd -- rounds=5
cd "$(dirname "$0")/.." || exit 1
"${GODOT:-$HOME/Documents/games/Godot_v4.8-stable_mono_win64/Godot_v4.8-stable_mono_win64_console.exe}" --headless --path . "$@" 2>&1 | grep -vE "^(Godot Engine|\[ *[0-9]+% \]|\[ DONE \]| *$)"
