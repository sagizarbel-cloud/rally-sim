# Rally Sim commands

Last updated 2026-12-22

## Monte Carlo preview

Worktree `/Users/sgyzrbl/rally-monte-carlo` on `astra/monte-carlo`, based on `origin/main` at `221d158`. Keep the original checkout separate.

```sh
cd /Users/sgyzrbl/rally-monte-carlo
git status -sb
G=/Applications/Godot.app/Contents/MacOS/Godot
"$G" --headless --path . --import
"$G" --path . -- --mc=2
```

The launch argument selects a single imported stage in the fourth slot. MC2 starts 45 m before the timed gate. B cycles through DIRT CIRCLE, RALLY LOOP, ASPHALT RING and the selected stage. R resets the car. Tab opens tuning, including the MC winter and grip sliders. The SHAKEDOWN generator sliders and portal are inactive in imported sessions. Launch without `--mc=2` for the usual SHAKEDOWN session. Numbers 1–9 select section data for inspection. Only MC2 has scenery work.

## Checks and benchmarks

Run these from the worktree with G set as above. The original check.sh targets the original checkout.

```sh
"$G" --headless --path . --quit-after 60
"$G" --headless --path . --quit-after 60 -- --mc=2
"$G" --headless --path . --fixed-fps 60 --quit-after 65000 --script res://tools/mc_drive.gd -- --mc=2
"$G" --path . --resolution 1280x720 --script res://tools/mc_views.gd -- --mc=2
"$G" --path . -- --bench
"$G" --path . -- --bench --mc=2
```

Compare the two baseline rows at the same resolution. The benchmark prints its log path. Camera captures go to `.mc-cache/views/`. The physics test must print `MC DRIVE finish` with a positive last time. The camera survey freezes the car and does not test driving.

## Offline survey pipeline

The game runs from committed data. Rebuilding uses Python 3.13 and the two supplied GeoJSON files. The download command contacts IGN. Keep the cache to reproduce the same survey vintage.

```sh
python3 -m venv /tmp/mcenv
/tmp/mcenv/bin/pip install -r tools/monte-requirements.txt
P=/tmp/mcenv/bin/python
BRIEF=/Users/sgyzrbl/rally-sim/monte_carlo_brief
"$P" tools/monte.py "$BRIEF" download
"$P" tools/monte.py "$BRIEF" bake
"$P" tools/monte.py "$BRIEF" repeat
"$G" --headless --path . --script res://tools/mc_export.gd
"$P" tools/mc_check.py "$BRIEF"
"$G" --headless --path . --script res://tools/mc_collision.gd
```

The geometric checker exits nonzero for any failed threshold. Run the collision sweep even if the geometric checks fail. See [survey notes](MONTE_CARLO.md) for the limits of these checks.
