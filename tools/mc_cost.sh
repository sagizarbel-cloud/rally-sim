#!/bin/bash
set -eu
G=/Applications/Godot.app/Contents/MacOS/Godot
mkdir -p .mc-cache/tests
for i in "$@"; do
    pmset -g batt | grep 'AC Power' || exit 1
    if pgrep -x Godot >/dev/null; then echo 'Another game is open'; exit 1; fi
    pmset -g therm >".mc-cache/tests/power$i.log"
    "$G" --path . --script res://tools/mc_cost.gd -- --mc="$i" >".mc-cache/tests/cost$i.log" 2>&1
    grep -E '^SCREEN|^COST (start|heavy|stack|col)' ".mc-cache/tests/cost$i.log"
    sleep 8
done
