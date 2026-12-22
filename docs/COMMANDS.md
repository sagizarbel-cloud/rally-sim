# Commands you should know

**Updated after every PR or big change** (rule in `CLAUDE.md`). Last updated 2026-12-22, the
Monte Carlo map merged with main (`--mc=1` to `--mc=9`), PR 13 (pace notes, automatic road reset on
stages; [F] close fog), and wired Xbox pad support with sagi's button layout (listed under Gamepad). Includes Astra's second pass on MC2 (road, winter line, col).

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

PRs 5, 8 and 9 are merged, so play `main`. To test the Monte Carlo map with main's car and effects, use the
local branch **`astra/monte-carlo-2`** in `~/rally-monte-carlo-2` (see Monte Carlo preview below).

## Run the game

| What | Command |
|---|---|
| Import new assets (run after a pull that adds models, textures or shaders, or if the car looks like the old boxy one) | `"$G" --headless --path ~/rally-sim --import` |
| Play | `"$G" --path ~/rally-sim` |
| Check the code compiles (prints nothing when fine) | `./check.sh` |

## Benchmarks (measure frame cost, nobody driving)

Run them plugged in, on a cool Mac. Each goes fullscreen and quits by itself, and results land in
`~/Library/Application Support/Godot/app_userdata/Rally Sim (M0)/bench-*.txt`.

| What | Command | Time |
|---|---|---|
| Rendering systems (shadows, trees, sky, fog, SSAO, glow, resolution) | `"$G" --path ~/rally-sim -- --bench` | ~7 min |
| Close fog only, off against on | `"$G" --path ~/rally-sim -- --bench "--bench-rows=baseline,CLOSE"` | ~2 min |
| Dust plumes (old material, Astra, game shader, square vs 8-sided, big vs normal) | `"$G" --path ~/rally-sim -- --bench --bench-plumes` | ~3 min |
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
| L | time of day: noon, morning, evening, night |
| Tab | tuning panel (first rows: map, then car model - Box car, Astra stylised, Astra WRC97; the game starts in WRC97) |
| H | menu: map, HUD, resolution, and the tuning panel (its key can be rebound inside it) |
| + / - | HUD bigger / smaller |
| P | debug: puncture a tyre |
| G | all surface effects off / on |
| J | performance read-out (fps, frame ms, plume material and size) |
| K | dust plume material: game shader, old material, Astra |
| N | big dust plumes on / off |

## Gamepad

A PS4 pad or a wired Xbox One / Series pad. Plug it in before or after starting the game.

| Xbox | PS4 | Does |
|---|---|---|
| RT / LT | R2 / L2 | throttle / brake |
| left stick | left stick | steer |
| left stick click | L3 | look back on / off |
| right stick | right stick | look around |
| right stick click | R3 | change camera |
| A | Cross | gear up |
| X | Square | gear down |
| B | Circle | handbrake |
| Y, tap | Triangle | back onto the nearest road (tyre wear and damage kept, clock keeps running) |
| Y, hold 0.6 s | Triangle | restart the track, same as R |
| View (left of the Xbox button) | Share | drive mode |
| Menu (right of the Xbox button) | Options | open / close the menu |
| LB | L1 | clutch (manual-clutch mode) |
| RB | R1 | ignition (restart a stalled engine) |
| D-pad left / right | same | next circuit / time of day |
| D-pad up / down | same | HUD bigger / smaller |
| (none) | touchpad click | next diff preset |

**While a menu is open:** d-pad up / down moves, left / right changes the value, A selects, B goes
back. Hold the d-pad to run through a long list. The first row picks the map. The tuning panel is inside the menu, under "Car
model and tuning". The game keeps running behind it, but these buttons no longer reach the car.

## Monte Carlo preview

Worktree `/Users/sgyzrbl/rally-monte-carlo-2` on the local branch `astra/monte-carlo-2`: the combined map plus the project-thread merge and the MC2 pass. Keep the original checkout separate.

```sh
cd /Users/sgyzrbl/rally-monte-carlo-2
git status -sb
G=/Applications/Godot.app/Contents/MacOS/Godot
"$G" --headless --path . --import
"$G" --path . -- --mc=2
```

The launch argument selects a single imported stage in the fourth slot. To change section without restarting, use the Map row at the top of the H or Tab menu: it lists MC1 to MC9 and holds the game for 3-4 seconds while the new one is built. MC2 starts 45 m before the timed gate. B cycles through DIRT CIRCLE, RALLY LOOP, ASPHALT RING and the selected stage. R resets the car. Tab opens tuning, including MC line cleaning and MC fresh ice grip. The SHAKEDOWN generator sliders and portal are inactive in imported sessions. Launch without `--mc=2` for the usual SHAKEDOWN session. Numbers 1–9 select section data for inspection. Only MC2 has scenery work.

### Monte Carlo checks and benchmarks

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

### Offline survey pipeline

The game runs from committed data. Rebuilding uses Python 3.13 and the two supplied GeoJSON files. The download command contacts IGN. Keep the cache to reproduce the same survey vintage.

```sh
python3 -m venv /tmp/mcenv
/tmp/mcenv/bin/pip install -r tools/monte-requirements.txt
P=/tmp/mcenv/bin/python
BRIEF=/Users/sgyzrbl/rally-sim/monte_carlo_brief
"$P" tools/monte.py "$BRIEF" download
"$P" tools/monte.py "$BRIEF" bake
"$P" tools/monte.py "$BRIEF" repeat
"$P" tools/mc_art.py download pictures
for section in {1..9}; do "$P" tools/mc_ribbon.py "$section"; done
"$P" tools/mc_audit.py
"$G" --headless --path . --script res://tools/mc_export.gd
"$P" tools/mc_check.py "$BRIEF"
"$G" --headless --path . --script res://tools/mc_collision.gd
```

The geometric checker exits nonzero for any failed threshold. Run the collision sweep even if the geometric checks fail. See [MC2 review](MC2_REVIEW.md) for the limits of these checks.

### MC2 comparison and full checks

Run these from the MC2 worktree. The comparison first writes the original car poses and then reuses them. The surface check with `--before` should fail. For a 300 m development bake, use `"$P" tools/mc_ribbon.py 2 --pilot` and pass `--pilot` to the capture and surface scripts. Restore the full bake with `"$P" tools/mc_ribbon.py 2` before driving.

```sh
mkdir -p .mc-cache
"$G" --headless --path . --script res://tools/mc_surface.gd -- --mc=2 --before
"$G" --headless --path . --script res://tools/mc_surface.gd -- --mc=2
"$G" --path . --resolution 1280x720 --script res://tools/mc_compare.gd -- --mc=2 --before > .mc-cache/old.log
"$G" --path . --resolution 1280x720 --script res://tools/mc_compare.gd -- --mc=2 --pilot > .mc-cache/pilot.log
"$G" --path . --resolution 1280x720 --script res://tools/mc_compare.gd -- --mc=2
"$P" tools/mc_gallery.py
open .mc-cache/mc2.html
bash tools/mc_pairs.sh
```

The paired benchmark requires AC power. Start it on a cool machine. It waits for Godot processes to exit, runs MC2 then SHAKEDOWN three times and writes logs under `.mc-cache/pairs-*`. The MC2-only bench rows `omit road`, `omit snow`, `omit beam` and `omit front` hide the roadway, terrain, barriers and buildings respectively. They leave collision active.
