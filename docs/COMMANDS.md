# Commands you should know

**Updated after every PR or big change** (rule in `CLAUDE.md`). Last updated 2026-12-24, Monte Carlo with the WRC97 lights, jumping along a section and switching sections while driving.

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
local branch **`astra/monte-carlo-3`** in `~/rally-monte-carlo-3` (see Monte Carlo preview below).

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

## Monte Carlo at night: jump along a section, switch section

Branch **`claude/project-thread-j5mogj`** (Astra's nine sections plus the WRC97 lights, not merged).

```
"$G" --path ~/rally-sim -- --mc=2 --night
```

`--mc=1` to `--mc=9` picks the first section. `--night` starts in the dark with the headlights on (leave it out for daylight).

| Key | Pad | Does |
|---|---|---|
| ] / [ | d-pad right / left | next / previous point: one every 500 m, and it wraps round at the ends |
| ' / ; | d-pad up / down | next / previous section, MC1 to MC9. Press several times quickly to skip ahead; loading takes a few seconds |
| L | (none) | time of day; night turns the headlights on |

A jump keeps tyre wear and damage, and cancels the timed run: the clock starts again at the START gate.
Only in sessions started with `--mc=`: the d-pad does its normal job everywhere else. Here the
next circuit, time of day and HUD size stay on B, L and + / -.
Test it with nobody driving (prints JUMP PASS): `"$G" --headless --path ~/rally-sim --script res://tools/mc_jump.gd -- --mc=2 --night`

## Monte Carlo preview

Worktree `/Users/sgyzrbl/rally-monte-carlo-3` on the local branch `astra/monte-carlo-3`: the eight-section follow-up to the approved MC2 build. Keep the original checkout separate.

```sh
cd /Users/sgyzrbl/rally-monte-carlo-3
git status -sb
G=/Applications/Godot.app/Contents/MacOS/Godot
"$G" --headless --path . --import
"$G" --path . -- --mc=2
```

The Map row in H or Tab switches sections and resets the weather to the selected section’s default. The launch argument selects a single imported stage in the fourth slot. MC2 starts 45 m before the timed gate. B cycles through DIRT CIRCLE, RALLY LOOP, ASPHALT RING and the selected stage. R resets the car. Tab opens tuning, including MC line cleaning and MC fresh ice grip. The SHAKEDOWN generator sliders and portal are inactive in imported sessions. Numbers 1–9 select a single section. MC1–MC4 start with MC winter at 0.48. MC5–MC9 start at 0.66, an inferred colder morning on the Sisteron route. Use Tab to change it. Launch without an MC argument for SHAKEDOWN. The original MC2 worktree is still at `~/rally-monte-carlo-2`.

| Argument | Stage |
|---|---|
| `--mc=1` | LA BOLLENE |
| `--mc=2` | COL DE TURINI |
| `--mc=3` | TURINI DESCENT |
| `--mc=4` | MOULINET |
| `--mc=5` | SISTERON |
| `--mc=6` | SAINT-GENIEZ |
| `--mc=7` | AUTHON |
| `--mc=8` | FONTBELLE |
| `--mc=9` | THOARD |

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

### Eight-section review

Each numbered test selects the same section as the game. Use the installed environment from the offline setup below. A 15 Hz headless frame contains eight 120 Hz physics ticks. The test driver still updates inputs every physics tick.

```sh
export PATH="/tmp/mcenv/bin:$PATH"
mkdir -p .mc-cache/tests
for i in 3 1 4 8 7 5 6 9; do
  python tools/mc_audit.py "$i"
  "$G" --headless --path . --script res://tools/mc_surface.gd -- --mc="$i"
  "$G" --headless --path . --fixed-fps 15 --quit-after 20000 --script res://tools/mc_drive.gd -- --mc="$i"
  "$G" --path . --resolution 1280x720 --script res://tools/mc_views.gd -- --mc="$i" > ".mc-cache/tests/views$i.log"
done
python tools/mc_sections.py
open .mc-cache/sections.html
bash tools/mc_bench_sections.sh 0 3 1 4 8 7 5 6 9
```

The benchmark's 0 selects SHAKEDOWN. Use AC power with no other Godot process open. The script runs one fullscreen game at a time with the existing quick baseline rows. Results go to `.mc-cache/tests/benchN.log`.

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
PATH="/tmp/mcenv/bin:$PATH" bash tools/mc_repeat.sh "$BRIEF"
"$P" tools/mc_audit.py
"$G" --headless --path . --script res://tools/mc_export.gd
"$P" tools/mc_check.py "$BRIEF"
"$G" --headless --path . --script res://tools/mc_collision.gd
```

The geometric checker exits nonzero for any failed threshold. Run the collision sweep even if the geometric checks fail. See [MC2 review](MC2_REVIEW.md) for the limits of these checks.

### MC2 comparison and full checks

Run these from the Monte Carlo worktree with MC2 selected. The comparison first writes the original car poses and then reuses them. The surface check with `--before` should fail. For a 300 m development bake, use `"$P" tools/mc_ribbon.py 2 --pilot` and pass `--pilot` to the capture and surface scripts. Restore the full bake with `"$P" tools/mc_ribbon.py 2` before driving.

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

### Monte Carlo fix pass 2

From `~/rally-monte-carlo-3`, use `"$G" --headless --path . --script res://tools/mc_verge.gd -- --mc=2` to compare the shoulder with the edge, centre and wheel tracks in six weathers. Substitute any section number.

[Results, limitations and picture index](MC_FIX2.md). Use the local branch `astra/monte-carlo-3`. In the Python environment described above, run these from the worktree root.

```bash
cd ~/rally-monte-carlo-3
G=/Applications/Godot.app/Contents/MacOS/Godot
"$G" --path . -- --mc=2
# After closing the game
mkdir -p .mc-cache/tests
"$G" --headless --path . --script res://tools/mc_picker.gd -- --mc=2
"$G" --path . --script res://tools/mc_shadow.gd -- --mc=2
for i in 2 3 1 4 8 7 5 6 9; do
  python tools/mc_audit.py "$i"
  for test in surface verge; do
    "$G" --headless --path . --script "res://tools/mc_$test.gd" -- --mc="$i"
  done
  "$G" --headless --fixed-fps 15 --quit-after 5000 --path . --script res://tools/mc_ram.gd -- --mc="$i"
  "$G" --headless --fixed-fps 15 --quit-after 26000 --path . --script res://tools/mc_drive.gd -- --mc="$i"
  "$G" --path . --windowed --resolution 1440x900 --script res://tools/mc_review.gd -- --mc="$i"
done
python tools/mc_fix_gallery.py
open .mc-cache/fix2.html
bash tools/mc_repeat.sh ../rally-sim/monte_carlo_brief
```

Add `--cautious` after `--mc=3` for the slower automated driver. Place the earlier MC2 JPEGs in `.mc-cache/before` for paired views. The full bake also uses cached IGN hedge and building layers. With AC connected, no other game running and the machine cool, run each benchmark separately.

```bash
bash tools/mc_cost.sh 2 3 1 4 8 7 5 6 9
bash tools/mc_items.sh
```

The section benchmark scans every 100 m and replays the slowest candidates. The item comparison needs local Git history and imported assets. Its snapshots and both sets of logs stay under `.mc-cache`.

Use `--spots` after `--mc=N` in the impact command to replay the reported sites on MC1–5 and MC7–9. Each ESCAPE includes the length of continuous coverage on the exit side, sampled every half metre to 20 m. A missing rail is reported separately. The default test retains the stricter original lateral excursion rule.

The surface check also measures contiguous faces steeper than 60 degrees at quarter-metre intervals across the bank. Use `--faces-only` after the section flag to isolate that test. A rise above 2.5 m fails even if it crosses mesh boundaries.
