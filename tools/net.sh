#!/usr/bin/env bash
# Two real games on this PC, played by bots over the real connection. The guest drops out in the middle and comes back. Takes 50 seconds.
# Good: both end in phase=battle or later, the host never says "lost", and no script errors.
cd "$(dirname "$0")/.." || exit 1
bash tools/godot.sh -- host bot name=Ada mode=fight seconds=48 > /tmp/tandem_host.txt &
sleep 2; bash tools/godot.sh -- join=127.0.0.1 bot name=Bo seconds=18 > /tmp/tandem_guest1.txt
sleep 3; bash tools/godot.sh -- join=127.0.0.1 bot name=Bo seconds=18 > /tmp/tandem_guest2.txt
wait; head -12 /tmp/tandem_host.txt /tmp/tandem_guest1.txt /tmp/tandem_guest2.txt
