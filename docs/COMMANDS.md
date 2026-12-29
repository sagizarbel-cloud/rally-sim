# Commands you should know

**Updated after every PR or big change** (rule in `CLAUDE.md`). Last updated 2026-12-29, pace notes on
stages (what each word means: bottom of this file; `tests/test_pace_notes.gd`), before that liveries for WRC97 v6
(`--livery=`), looks (Tab: Graphics ground detail, Paint flakes, Paint mirror; bench row `GROUND`), wheel tracks on SHAKEDOWN (Tab: Stage track grip), SHAKEDOWN pace notes regraded, after PR 16 (WRC97 v6, `--car=` and `--map=`) and PR 15 (wired Xbox pad and sagi's button layout, listed at the bottom).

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

The current test branches are **`claude/project-thread-dabmsg`** (WRC97 v6 looks) and **`claude/project-thread-m2ud0a`**
(the same plus the new pace notes). Once their PRs are merged there is no test branch: play `main`.

## Run the game

| What | Command |
|---|---|
| Import new assets (run after a pull that adds models, textures or shaders, or if the car looks like the old boxy one) | `"$G" --headless --path ~/rally-sim --import` |
| Play | `"$G" --path ~/rally-sim` |
| Play, starting in a given car | `"$G" --path ~/rally-sim -- --car=v6` (or `astra`, `stylised`, `box`) |
| Play, starting on a given map | `"$G" --path ~/rally-sim -- --map=shakedown` (or `rally-loop`, `asphalt-ring`, `dirt-circle`) |
| Both at once: WRC97 v6 on SHAKEDOWN | `"$G" --path ~/rally-sim -- --map=shakedown --car=v6` |
| WRC97 v6 in a given livery | `"$G" --path ~/rally-sim -- --car=v6 --livery=555` (or `works` = 1998 Monte Carlo, the default; `plain` = no stickers) |
| Check the code compiles (prints nothing when fine) | `./check.sh` |
| Test the pace notes on roads of known shape (prints PASS) | `"$G" --headless --path ~/rally-sim --script res://tests/test_pace_notes.gd` |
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
| Tab | tuning panel (first rows: map, then car model - Box car, Astra stylised, Astra WRC97, WRC97 v6; the game starts in Astra WRC97 unless `--car=` says otherwise; then the livery, for WRC97 v6 only) |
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

## What the co-driver says on a stage

| Word | Means |
|---|---|
| 1 to 6, hairpin | how fast the bend is, 6 fastest |
| tightens to 3 / opens to 4 | the bend changes grade on the way round |
| closes / opens | it changes, but stays in its grade |
| crest, over crest | the road behind it is hidden, or the car goes light. "jump" = the wheels leave the ground |
| into | the next bend follows directly, no real braking |
| slowing | get on the brakes before this note is over |
| immediate | the bend you are slowing for, less than 50 m on |
| brake | a straight, then a bend that needs a lot of speed off |
| 50, 100 ... | metres of road to the next note |
