#!/bin/bash
# Launch from repo root on a cool Mac. No adjustment of power or other processes.
set -eu
G=/Applications/Godot.app/Contents/MacOS/Godot
dir=.mc-cache/pairs-$(date +%Y%m%d-%H%M%S)
mkdir -p "$dir"
echo "Reports in $dir"
for round in 1 2 3
do
  for stage in MC2 SHAKEDOWN
  do
    pmset -g batt | grep 'AC Power' || exit 1
    if pgrep -x Godot >/dev/null; then
      echo "Another Godot process is running. Pausing before $round $stage"
      while pgrep -x Godot >/dev/null; do sleep 5; done
    fi
    pmset -g batt | grep 'AC Power' || exit 1
    pmset -g therm >"$dir/$round-$stage-power.txt"
    if grep -E 'CPU_Speed_Limit = ([0-9]|[0-9][0-9])$' "$dir/$round-$stage-power.txt"; then exit 1; fi
    args=()
    if [ "$stage" = MC2 ]; then args+=(--mc=2); fi
    rows='baseline,omit,no sun shadows,no trees at all,plain sky,no fog'
    "$G" --path . -- --bench --bench-quick "--bench-rows=$rows" ${args[@]+"${args[@]}"} >"$dir/$round-$stage.log" 2>&1
    grep '^BENCH baseline ' "$dir/$round-$stage.log"
    pmset -g batt >>"$dir/$round-$stage-power.txt"
    sleep 15
  done
done
