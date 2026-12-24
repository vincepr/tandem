#!/usr/bin/env bash
# All test suites, or the named ones (tools/test.sh battle), each in its own process, faster than real time.
cd "$(dirname "$0")/.." || exit 1
export GODOT="${GODOT:-$HOME/Documents/games/Godot_v4.8-stable_mono_win64/Godot_v4.8-stable_mono_win64_console.exe}"
suites=${*:-$(ls test/*_test.gd | xargs -n1 basename | sed 's/_test.gd//')}
echo $suites | tr ' ' '\n' | xargs -P3 -I{} bash -c '
	out=$(timeout 100 "$GODOT" --headless --fixed-fps 60 --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://test/{}_test.gd --ignoreHeadlessMode -rd res://reports/{} 2>&1); code=$?
	out=$(echo "$out" | sed "s/\x1b\[[0-9;]*m//g")
	# A test whose parameters do not fit is skipped, and the runner calls that a success.
	skipped=$(ls -t reports/{}/*/results.xml 2>/dev/null | head -1 | xargs grep -c "<skipped")
	[ "$skipped" != 0 ] && [ $code -eq 0 ] && code="$skipped skipped"
	if [ "$code" = 0 ]; then echo "ok   {}"; else echo "FAIL {} ($code)"; echo "$out" | grep -vE "GdUnit|gdUnit|push_warning|^ *$" | awk "/Parse Error/{print; exit} /FAILED|SCRIPT ERROR/{show=6} /STARTED|PASSED/{show=0} show-- > 0" | head -24; exit 1; fi'
