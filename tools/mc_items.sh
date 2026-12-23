#!/bin/bash
# Use immutable historical MC2 bakes. Never check out a different branch.
set -euo pipefail
G=/Applications/Godot.app/Contents/MacOS/Godot
mkdir -p .mc-cache/tests
replay=$(mktemp -d "$PWD/.mc-cache/items.XXXXXX")
git archive HEAD | tar -xf - -C "$replay"
cp -cR .godot "$replay/"
cp tools/mc_cost.gd "$replay/tools/"
i=0
for rev in 009bb3e 43d3551 6f89f35 4dc39b7 9eacb48 a942892 8276cb3 3c58fa0 f87a247 HEAD; do
    for f in scripts/{mc_ribbon,world,ground_map}.gd monte/MC2.ribbon monte/art/ridge.jpg; do
        git show "$rev:$f" > "$replay/$f"
    done
    if pgrep -x Godot >/dev/null; then echo 'Another game is open'; exit 1; fi
    log=".mc-cache/tests/item$i.log"
    git rev-parse "$rev" > "$log"
    pmset -g batt | grep 'AC Power' >> "$log"
    pmset -g therm >> "$log"
    "$G" --path "$replay" --script res://tools/mc_cost.gd -- --mc=2 --item >> "$log" 2>&1
    pmset -g batt | grep 'AC Power' >> "$log"
    grep '^COST item' "$log"
    i=$((i+1))
    sleep 8
done
