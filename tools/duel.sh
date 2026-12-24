#!/usr/bin/env bash
# tools/duel.gd for all ships and sectors, four at a time: tools/duel.sh rounds=4 skill=0.7 [solo]. SHIPS="wren" SECTORS="yard gate" for less.
cd "$(dirname "$0")/.." || exit 1
for s in ${SHIPS:-wren anvil lantern}; do for q in ${SECTORS:-yard embers picket gate}; do echo "$s $q $*"; done; done |
	LIMIT="${LIMIT:-55}" xargs -P4 -L1 bash -c 'bash tools/godot.sh --fixed-fps 60 -s res://tools/duel.gd -- ship=$0 sector=$1 "${@:2}" | grep -E "won|hurt|SCRIPT ERROR: [^PC]|flight|foe_mind"'
