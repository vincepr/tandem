#!/usr/bin/env bash
# The PC and two phones for real, all on this machine: phone 2 drops out in the middle of a flight and comes back,
# then the network of the PC goes for a moment. Takes 32 seconds.
# Good: the PC ends with two phones seated, nothing lost, flight time running, both crew members have walked, and no script errors.
cd "$(dirname "$0")/.." || exit 1
mkdir -p reports/net; O=reports/net
bash tools/godot.sh -- quiet phones sector=yard cut=14 seconds=29 > $O/pc.txt &
sleep 3; bash tools/godot.sh -- pad join=127.0.0.1 thumbs quiet seconds=29 > $O/phone1.txt &
sleep 1; bash tools/godot.sh -- pad join=127.0.0.1 thumbs quiet seconds=5 > $O/phone2.txt
sleep 2; bash tools/godot.sh -- pad join=127.0.0.1 thumbs quiet seconds=23 > $O/phone2_again.txt &
wait; head -12 $O/*.txt
