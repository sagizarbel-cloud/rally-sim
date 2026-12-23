#!/bin/bash
# Recreate raw section data and complete visual bakes in an isolated output tree.
set -eu
root=$PWD
python tools/monte.py "$1" repeat
replay=$(mktemp -d "$root/.mc-cache/replay.XXXXXX")
mkdir -p "$replay/monte/art"
cp .mc-cache/repeat/MC* "$replay/monte/"
cp monte/art/sky.jpg "$replay/monte/art/"
mkdir -p "$replay/.mc-cache"
cp .mc-cache/*batiment.json .mc-cache/*haie.json "$replay/.mc-cache/"
cd "$replay"
for i in 3 1 4 8 7 5 6 9 2; do
    python "$root/tools/mc_ribbon.py" "$i"
    cmp "monte/MC$i.ribbon" "$root/monte/MC$i.ribbon"
    pic=MC$i
    if [ "$i" = 2 ]; then pic=ridge; fi
    cmp "monte/art/$pic.jpg" "$root/monte/art/$pic.jpg"
    echo "REPEAT MC$i matched"
done
