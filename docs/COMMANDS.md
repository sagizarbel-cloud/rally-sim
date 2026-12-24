# Commands you should know

**Updated after every PR or big change** (rule in `CLAUDE.md`). Last updated 2026-12-24, PR 14 (night headlights and
brake lights on the WRC97; a test for them), after PR 13 (automatic road reset on stages; [F] close fog).

All commands run in Terminal on the Mac. `G` below is shorthand for Godot:

```
G="/Applications/Godot.app/Contents/MacOS/Godot"
```

Paste that line once per Terminal window, or type the full path each time.

## Get a branch and play it

| What | Command |
|---|---|
| Go to the project | `cd ~/rally-sim` |
| See which branch you're on and what's changed | `git status` |
| Switch to a PR's branch | `git fetch origin <branch> && git checkout <branch>` |
| Get the latest of the branch you're on | `git pull` |
| Back to the main game | `git checkout main && git pull` |
| Park your own unsaved edits before switching | `git stash push -m "what it is"` |
| Bring them back | `git stash pop` (`git stash list` shows what's parked) |
| Undo the whitespace change `--import` leaves in vehicle_m2.gd | `git checkout scripts/vehicle_m2.gd` |

The current test branch is **`claude/project-thread-vrb3mt`** (PRs 5, 8 and 9 combined). Once that PR is
merged there is no test branch: play `main`.

## Run the game

| What | Command |
|---|---|
| Import new assets (run after a pull that adds models, textures or shaders, or if the car looks like the old boxy one) | `"$G" --headless --path ~/rally-sim --import` |
| Play | `"$G" --path ~/rally-sim` |
| Check the code compiles (prints nothing when fine) | `./check.sh` |
| Test the WRC97 lights (prints PASS) | `"$G" --headless --path ~/rally-sim --script res://tests/test_wrc97_lights.gd` |

## Benchmarks (measure frame cost, nobody driving)

Run them plugged in, on a cool Mac. Each goes fullscreen and quits by itself, and results land in
`~/Library/Application Support/Godot/app_userdata/Rally Sim (M0)/bench-*.txt`.

| What | Command | Time |
|---|---|---|
| Rendering systems (shadows, trees, sky, fog, SSAO, glow, resolution) | `"$G" --path ~/rally-sim -- --bench` | ~7 min |
| Close fog only, off against on | `"$G" --path ~/rally-sim -- --bench "--bench-rows=baseline,CLOSE"` | ~2 min |
| Dust plumes (old material, Astra, game shader, square vs 8-sided, big vs normal) | `"$G" --path ~/rally-sim -- --bench --bench-plumes` | ~3 min |
| Asphalt smoke at a ~20 km/h slide (old material vs plume shader) | `"$G" --path ~/rally-sim -- --bench --bench-smoke` | ~2 min |
| Only some rows (names starting with these, comma-separated) | add `--bench-rows=baseline,BIG` | |
| Shorter version of either | add `--bench-quick` | about half |
| Don't quit at the end | add `--bench-stay` | |

## Frame log (records your drive)

It is **on in every normal launch**: just play and quit normally (not during a
bench). It saves `framelog-<time>.csv` in the same folder as the bench files. To read one:

```
python3 tools/framelog_report.py "$HOME/Library/Application Support/Godot/app_userdata/Rally Sim (M0)/framelog-<time>.csv"
```

## Keys in the game

| Key | Does |
|---|---|
| W / S / A / D or arrows | throttle, brake, steer |
| Space | handbrake |
| E / Q | shift up / down |
| Shift | clutch (manual-clutch mode) |
| I | ignition (restart a stalled engine) |
| T | drive mode |
| 1 / 2 / 3 | diff presets: open / viscous / rally |
| R | restart from the start line (fresh tyres). On a stage, going 12 m off the road puts you back on it by itself |
| B | next circuit / stage: dirt circle, rally loop, asphalt ring, SHAKEDOWN |
| C | camera: chase, cockpit, dash, hood |
| V | look back |
| F | close fog on / off: past 100 m, or 20 m below you (above you on a climb), nothing is seen or drawn. Distance and height are in the Tab panel |
| L | time of day: noon, morning, evening, night (the WRC97's headlights come on at night) |
| Tab | tuning panel (first row: car model - Box car, Astra stylised, Astra WRC97; the game starts in WRC97) |
| H | HUD menu (keys can be rebound inside it) |
| + / - | HUD bigger / smaller |
| P | debug: puncture a tyre |
| G | all surface effects off / on |
| J | performance read-out (fps, frame ms, plume material and size) |
| K | dust plume material: game shader, old material, Astra |
| N | big dust plumes on / off |

The PS4 pad works too. Its layout is in `scripts/world.gd` `_setup_input()`.
