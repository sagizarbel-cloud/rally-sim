#!/bin/bash
# Use the existing benchmark, same settings for both stages, one game at a time.
set -eu
G=/Applications/Godot.app/Contents/MacOS/Godot
logs=.mc-cache/tests
mkdir -p "$logs"
for i in "${@}"; do
    pmset -g batt | grep 'AC Power' || exit 1
    if pgrep -x Godot >/dev/null; then
        echo 'A Godot process is already running.'
        exit 1
    fi
    pmset -g therm >"$logs/power$i.txt"
    args=()
    if [ "$i" != 0 ]; then args+=(--mc="$i"); fi
    "$G" --path . -- --bench --bench-quick --bench-rows=baseline ${args[@]+"${args[@]}"} >"$logs/bench$i.log" 2>&1
    grep '^BENCH baseline ' "$logs/bench$i.log"
    pmset -g batt >>"$logs/power$i.txt"
    sleep 8
done
